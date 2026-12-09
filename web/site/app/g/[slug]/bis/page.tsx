import { guildFor, atLeast } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { characterSlug } from "@/lib/blizzard";
import { characterProfile } from "@/lib/characters";
import { SLOTS, PHASES, ALL_SPECS, bisCode, type BisItems } from "@/lib/loot";
import { saveBis } from "../loot-actions";

type List = { character: string; spec: string; phase: number; items: BisItems; updated_at: string };

export default async function Bis({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<Record<string, string | undefined>> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const { guild, role, user } = await guildFor(slug);
  const officer = role ? atLeast(role, "officer") : false;
  const db = admin();
  const { data: me } = user ? await db.from("guild_members").select("character").eq("guild_id", guild.id).eq("user_id", user.id).maybeSingle<{ character: string }>() : { data: null };
  const who = (officer && sp.c) || me?.character || "";
  const { data: all } = await db.from("bis_lists").select("character, spec, phase, items, updated_at").eq("guild_id", guild.id).order("updated_at", { ascending: false });
  const lists = (all ?? []) as List[];
  const mineLists = lists.filter((l) => l.character === who);
  const spec = sp.spec && ALL_SPECS.includes(sp.spec) ? sp.spec : mineLists[0]?.spec ?? ALL_SPECS[0];
  const phase = Math.min(6, Math.max(1, Number(sp.phase) || mineLists.find((l) => l.spec === spec)?.phase || 1));
  const current = lists.find((l) => l.character === who && l.spec === spec && l.phase === phase);
  // What they have: worn now (Blizzard), or awarded (loot history).
  const [prof, { data: won }] = await Promise.all([
    who ? characterProfile(guild.region, characterSlug(who)) : Promise.resolve(null),
    db.from("loot_history").select("item, item_id").eq("guild_id", guild.id).ilike("character", who.split(" ")[0] || "-"),
  ]);
  const worn = new Set((prof?.equipment?.equipped_items ?? []).flatMap((g) => [String(g.item?.id ?? ""), (g.name ?? "").toLowerCase()]));
  const got = new Set((won ?? []).flatMap((w) => [String(w.item_id ?? ""), w.item.toLowerCase()]));
  const has = (v?: { name: string; id?: number }) => v && (worn.has(String(v.id ?? "-")) || worn.has(v.name.toLowerCase()) || got.has(String(v.id ?? "-")) || got.has(v.name.toLowerCase()));
  const filled = current ? SLOTS.filter((s) => current.items[s]) : [];
  const done = filled.filter((s) => has(current!.items[s])).length;
  const needle = (sp.item ?? "").trim().toLowerCase();
  const wanters = needle ? lists.filter((l) => Object.values(l.items).some((v) => v.name.toLowerCase().includes(needle))) : [];
  return (
    <>
      <div className="head"><div><div className="label">Raids &amp; loot</div><h1>BiS lists</h1></div></div>
      {sp.ok && <p className="notice">{sp.ok}</p>}
      {sp.error && <p className="notice error">{sp.error}</p>}
      <form className="row card" style={{ marginBottom: 14 }}>
        {officer && <input name="c" defaultValue={who} placeholder="Character" />}
        <select name="spec" defaultValue={spec}>{ALL_SPECS.map((s) => <option key={s}>{s}</option>)}</select>
        <select name="phase" defaultValue={phase}>{PHASES.map((p) => <option key={p} value={p}>Phase {p}</option>)}</select>
        <button className="btn">Show</button>
      </form>
      <div className="grid cols-2">
        <div className="card">
          <h2>{who || "You"} · {spec} · phase {phase}</h2>
          {current && <p className="small"><b className={done === filled.length ? "good" : ""}>{done}/{filled.length}</b> <span className="muted">collected (worn now or awarded)</span></p>}
          {role && (
            <form action={saveBis} className="list">
              <input type="hidden" name="slug" value={slug} /><input type="hidden" name="character" value={who} />
              <input type="hidden" name="spec" value={spec} /><input type="hidden" name="phase" value={phase} />
              {SLOTS.map((s) => {
                const v = current?.items[s];
                return (
                  <label key={s} className="small" style={{ display: "grid", gridTemplateColumns: "90px 1fr 20px", gap: 8, alignItems: "center" }}>
                    <span className="muted">{s}</span>
                    <input name={`slot_${s}`} defaultValue={v ? `${v.name}${v.id ? ` #${v.id}` : ""}` : ""} placeholder="Item name #id" />
                    <span className={has(v) ? "good" : "faint"}>{v ? (has(v) ? "✓" : "·") : ""}</span>
                  </label>
                );
              })}
              <button className="btn primary">Save list</button>
            </form>
          )}
        </div>
        <div className="list">
          {current && (
            <div className="card">
              <h2>Share this list</h2>
              <p className="muted small">Copy the code to share it; anyone can paste it below to start from it.</p>
              <textarea readOnly rows={3} value={bisCode(spec, phase, current.items)} />
            </div>
          )}
          {role && (
            <div className="card">
              <h2>Import a list</h2>
              <form action={saveBis} className="list"><input type="hidden" name="slug" value={slug} /><input type="hidden" name="character" value={who} /><textarea name="code" rows={2} placeholder="WCB1:..." required /><button className="btn">Import</button></form>
            </div>
          )}
          <div className="card">
            <h2>Who wants an item?</h2>
            <form className="row"><input name="item" defaultValue={sp.item ?? ""} placeholder="Item name" /><button className="btn">Find</button></form>
            {needle && <ul className="small">{wanters.map((l, i) => <li key={i}><b>{l.character}</b> <span className="muted">{l.spec}, phase {l.phase}</span></li>)}{wanters.length === 0 && <li className="muted">Nobody has it on a list.</li>}</ul>}
          </div>
          <div className="card">
            <h2>{who ? `${who}'s lists` : "Lists"}</h2>
            <ul className="small">{mineLists.map((l, i) => <li key={i}><a href={`?c=${encodeURIComponent(l.character)}&spec=${encodeURIComponent(l.spec)}&phase=${l.phase}`}>{l.spec}, phase {l.phase}</a></li>)}{mineLists.length === 0 && <li className="muted">None yet.</li>}</ul>
          </div>
        </div>
      </div>
    </>
  );
}
