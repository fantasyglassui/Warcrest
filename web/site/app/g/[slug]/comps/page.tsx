import { guildFor } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { className } from "@/lib/format";
import { targetsFor, type Targets } from "@/lib/autosplit";
import { saveComp, deleteComp, deleteBossPlan } from "../plan-actions";

type Comp = { id: string; name: string; size: number; targets: Targets; classes: Record<string, number> };
const CLASSES = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"];

function CompForm({ slug, c }: { slug: string; c?: Comp }) {
  const t = c?.targets ?? targetsFor(40);
  return (
    <form action={saveComp} className="list">
      <input type="hidden" name="slug" value={slug} />{c && <input type="hidden" name="id" value={c.id} />}
      <div className="row" style={{ display: "flex", gap: 8 }}>
        <input name="name" defaultValue={c?.name ?? ""} placeholder="Name, like Molten Core 40" required />
        <label className="small" style={{ flex: "0 0 110px" }}>Size <input type="number" name="size" defaultValue={c?.size ?? 40} min={5} max={40} /></label>
      </div>
      <div className="grid cols-4">
        {(["tank", "healer", "melee", "ranged"] as const).map((r) => (
          <label key={r} className="small">{r[0].toUpperCase() + r.slice(1)}s <input type="number" name={r} defaultValue={t[r]} min={0} max={40} /></label>
        ))}
      </div>
      <div className="label">At least this many of a class (optional)</div>
      <div className="grid cols-4">
        {CLASSES.map((k) => <label key={k} className="small">{className(k)} <input type="number" name={`c_${k}`} defaultValue={c?.classes?.[k] ?? ""} min={0} max={40} /></label>)}
      </div>
      <button className="btn primary">{c ? "Save" : "Add template"}</button>
    </form>
  );
}

export default async function Comps({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug } = await params;
  const q = await searchParams;
  const { guild } = await guildFor(slug, "officer");
  const db = admin();
  const [{ data: comps }, { data: plans }] = await Promise.all([
    db.from("comp_templates").select("*").eq("guild_id", guild.id).order("name"),
    db.from("boss_plans").select("id, name, boss").eq("guild_id", guild.id).eq("is_template", true).order("name"),
  ]);
  return (
    <>
      <div className="head"><div><div className="label">Raids &amp; loot</div><h1>Raid templates</h1></div></div>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      <p className="muted small">A comp template says how many of each role (and class) a raid wants. Pick one on a raid's Parties page; auto split fills raids to it.</p>
      <div className="grid cols-2">
        {((comps ?? []) as Comp[]).map((c) => (
          <div key={c.id} className="card">
            <h2>{c.name}</h2>
            <CompForm slug={slug} c={c} />
            <form action={deleteComp} style={{ marginTop: 8 }}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={c.id} /><button className="btn small">Delete</button></form>
          </div>
        ))}
        <div className="card"><h2>New comp template</h2><CompForm slug={slug} /></div>
        <div className="card">
          <h2>Boss plan templates</h2>
          <p className="muted small">Saved from a raid's Boss plans page ("Save and keep as template").</p>
          {((plans ?? []) as { id: string; name: string; boss: string }[]).map((p) => (
            <form key={p.id} action={deleteBossPlan} className="row"><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={p.id} />
              <span style={{ flex: 1 }}><b>{p.name}</b> <span className="muted small">{p.boss}</span></span><button className="btn small">Delete</button></form>
          ))}
          {(plans ?? []).length === 0 && <p className="muted small">None yet.</p>}
        </div>
      </div>
    </>
  );
}
