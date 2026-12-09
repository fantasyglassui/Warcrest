import Link from "next/link";
import { guildFor } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { openCouncil, councilVote, closeCouncil } from "../../loot-actions";

type Council = { id: string; item: string; item_id: number | null; candidates: string[]; status: string; winner: string | null; created_at: string };

export default async function LootCouncil({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const { guild, user } = await guildFor(slug, "officer");
  const db = admin();
  const { data } = await db.from("loot_councils").select("*").eq("guild_id", guild.id).order("created_at", { ascending: false }).limit(40);
  const list = (data ?? []) as Council[];
  const { data: votes } = list.length ? await db.from("loot_votes").select("council_id, user_id, candidate, profiles(name)").in("council_id", list.map((c) => c.id)) : { data: [] };
  const vs = (votes ?? []) as unknown as { council_id: string; user_id: string; candidate: string; profiles: { name: string } | null }[];
  const { data: hist } = await db.from("loot_history").select("character").eq("guild_id", guild.id).gte("awarded_at", new Date(Date.now() - 30 * 86400000).toISOString());
  const recent = new Map<string, number>();
  for (const h of hist ?? []) recent.set(h.character.toLowerCase(), (recent.get(h.character.toLowerCase()) ?? 0) + 1);
  const open = list.filter((c) => c.status === "open"), closed = list.filter((c) => c.status === "closed");
  return (
    <>
      <div className="head"><div><div className="label"><Link href={`/g/${slug}/loot`}>Loot history</Link></div><h1>Loot council</h1></div></div>
      {sp.ok && <p className="notice">{sp.ok}</p>}
      {sp.error && <p className="notice error">{sp.error}</p>}
      <div className="card" style={{ marginBottom: 14 }}>
        <h2>Put an item to the vote</h2>
        <form action={openCouncil} className="list">
          <input type="hidden" name="slug" value={slug} />
          <input name="item" placeholder="Item (add #id for a link)" required />
          <textarea name="candidates" rows={2} placeholder="Candidates, comma-separated" required />
          <button className="btn primary">Open the vote</button>
        </form>
      </div>
      <div className="grid cols-2">
        {open.map((c) => {
          const mine = vs.find((v) => v.council_id === c.id && v.user_id === user?.id)?.candidate;
          const tally = (n: string) => vs.filter((v) => v.council_id === c.id && v.candidate === n);
          const lead = [...c.candidates].sort((a, b) => tally(b).length - tally(a).length)[0];
          return (
            <div key={c.id} className="card">
              <h2>{c.item}</h2>
              <table><tbody>{c.candidates.map((n) => (
                <tr key={n}><td><b>{n}</b> <span className="faint small">{recent.get(n.toLowerCase()) ?? 0} items in 30 days</span></td>
                  <td className="small muted">{tally(n).map((v) => v.profiles?.name).filter(Boolean).join(", ")}</td>
                  <td className="num">{tally(n).length}</td>
                  <td className="num"><form action={councilVote}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={c.id} /><input type="hidden" name="candidate" value={n} /><button className={`btn small${mine === n ? " on" : ""}`}>{mine === n ? "Your vote" : "Vote"}</button></form></td></tr>))}</tbody></table>
              <form action={closeCouncil} className="row" style={{ marginTop: 8 }}>
                <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={c.id} />
                <select name="winner" defaultValue={lead}>{c.candidates.map((n) => <option key={n} value={n}>{n}</option>)}<option value="">No one</option></select>
                <button className="btn primary">Close and award</button>
              </form>
            </div>
          );
        })}
        {open.length === 0 && <p className="muted">No open votes.</p>}
      </div>
      {closed.length > 0 && (
        <div className="card" style={{ marginTop: 14 }}>
          <h2>Decided</h2>
          <table><tbody>{closed.map((c) => <tr key={c.id}><td>{c.item}</td><td><b>{c.winner ?? "No one"}</b></td><td className="muted small">{new Date(c.created_at).toLocaleDateString("en-US")}</td></tr>)}</tbody></table>
        </div>
      )}
    </>
  );
}
