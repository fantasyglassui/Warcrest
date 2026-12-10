import Link from "next/link";
import { guildFor, atLeast, latestExport } from "@/lib/auth";
import { itemUrl } from "@/lib/format";
import { admin } from "@/lib/supabase/admin";
import { addAward, deleteAward, importRclc, saveLootSettings } from "../loot-actions";

type Award = { id: number; character: string; item: string; item_id: number | null; boss: string; response: string; note: string; source: string; awarded_at: string };

export default async function Loot({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string; q?: string }> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const { guild, role } = await guildFor(slug);
  const officer = role ? atLeast(role, "officer") : false;
  const q = (sp.q ?? "").trim();
  let query = admin().from("loot_history").select("*").eq("guild_id", guild.id).order("awarded_at", { ascending: false }).limit(300);
  if (q) query = query.or(`character.ilike.%${q.replace(/[%,()]/g, "")}%,item.ilike.%${q.replace(/[%,()]/g, "")}%`);
  const [{ data }, ex] = await Promise.all([query, latestExport(guild)]);
  // Items won in game (DKP auctions, rolls, council), from the add-on's latest upload.
  const qq = q.toLowerCase();
  const fromGame: Award[] = (ex?.data.loot ?? [])
    .filter((l) => !qq || l.name.toLowerCase().includes(qq) || l.item.toLowerCase().includes(qq))
    .map((l, i) => ({ id: -1 - i, character: l.name, item: l.item, item_id: l.id ?? null, boss: l.raid ?? "",
      response: l.how === "roll" ? "Free roll" : l.how === "council" ? "Council" : `${l.dkp} DKP`, note: "", source: "addon",
      awarded_at: new Date(l.t * 1000).toISOString() }));
  const seen = new Set(fromGame.map((a) => `${a.character.toLowerCase()}|${a.item.toLowerCase()}|${a.awarded_at.slice(0, 10)}`));
  const list = [...((data ?? []) as Award[]).filter((a) => !seen.has(`${a.character.toLowerCase()}|${a.item.toLowerCase()}|${a.awarded_at.slice(0, 10)}`)), ...fromGame]
    .sort((a, b) => b.awarded_at.localeCompare(a.awarded_at)).slice(0, 400);
  const counts = new Map<string, number>();
  for (const a of list) counts.set(a.character, (counts.get(a.character) ?? 0) + 1);
  return (
    <>
      <div className="head">
        <div><div className="label">Raids &amp; loot</div><h1>Loot history</h1></div>
        <div className="row" style={{ display: "flex", gap: 6 }}>
          {officer && <Link className="btn small" href={`/g/${slug}/loot/council`}>Loot council</Link>}
          <Link className="btn small" href={`/g/${slug}/bis`}>BiS lists</Link>
        </div>
      </div>
      {sp.ok && <p className="notice">{sp.ok}</p>}
      {sp.error && <p className="notice error">{sp.error}</p>}
      <form className="row" style={{ marginBottom: 12 }}><input name="q" defaultValue={q} placeholder="Search a character or item" /><button className="btn">Search</button></form>
      <div className="card scroll" style={{ padding: 0, marginBottom: 14 }}>
        <table>
          <thead><tr><th>When</th><th>Who</th><th>Item</th><th>Boss</th><th>Response</th><th></th></tr></thead>
          <tbody>{list.map((a) => (
            <tr key={a.id}>
              <td className="muted small">{new Date(a.awarded_at).toLocaleDateString("en-US", { month: "short", day: "numeric", year: "2-digit", timeZone: guild.timezone || "America/New_York" })}</td>
              <td><b>{a.character}</b> <span className="faint small">{counts.get(a.character)}</span></td>
              <td>{a.item_id ? <a href={itemUrl(a.item_id)} target="_blank" rel="noopener noreferrer">{a.item}</a> : a.item}</td>
              <td className="muted small">{a.boss}</td>
              <td className="small">{a.response}{a.source === "rclc" ? <span className="faint"> · RCLC</span> : a.source === "council" ? <span className="faint"> · council</span> : a.source === "addon" ? <span className="faint"> · in game</span> : null}</td>
              <td className="num">{officer && a.id > 0 && <form action={deleteAward}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={a.id} /><button className="btn small">×</button></form>}</td>
            </tr>))}</tbody>
        </table>
        {list.length === 0 && <p className="muted" style={{ padding: 14 }}>No loot recorded{q ? " for that search" : " yet"}.</p>}
      </div>
      {officer && (
        <div className="grid cols-3">
          <div className="card">
            <h2>Record an award</h2>
            <form action={addAward} className="list">
              <input type="hidden" name="slug" value={slug} />
              <input name="character" placeholder="Who" required />
              <input name="item" placeholder="Item (add #id for a link)" required />
              <input name="boss" placeholder="Boss (optional)" />
              <select name="response" defaultValue="Need"><option>BiS</option><option>Need</option><option>Off spec</option><option>Greed</option><option>Council</option><option>Disenchant</option></select>
              <button className="btn primary">Save</button>
            </form>
          </div>
          <div className="card">
            <h2>Import from RCLootCouncil</h2>
            <p className="muted small">In game: RCLootCouncil history, Export, CSV. Copy it all and paste here. Awards already here are skipped.</p>
            <form action={importRclc} className="list"><input type="hidden" name="slug" value={slug} /><textarea name="csv" rows={5} placeholder="player,date,time,id,item,itemID,..." required /><button className="btn">Import</button></form>
          </div>
          <div className="card">
            <h2>Soft reserve rules</h2>
            <form action={saveLootSettings} className="list">
              <input type="hidden" name="slug" value={slug} />
              <label className="small">Reserves per raid <input type="number" name="sr_per_raid" defaultValue={guild.sr_per_raid ?? 2} min={0} max={5} /></label>
              <label className="small" style={{ display: "flex", gap: 8, alignItems: "center" }}><input type="checkbox" name="sr_weights" defaultChecked={guild.sr_weights !== false} style={{ width: "auto" }} /> Weights: +1 for each raid in a row on the same item</label>
              <button className="btn">Save</button>
            </form>
          </div>
        </div>
      )}
    </>
  );
}
