import Link from "next/link";
import { notFound } from "next/navigation";
import { guildFor, atLeast } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { dateIn, timeIn, signupsFor, type SiteRaid } from "@/lib/schedule";
import { rowsToText, type PlanRow } from "@/lib/plans";
import { addBossPlan, saveBossPlan, deleteBossPlan } from "../../../plan-actions";

type Plan = { id: string; boss: string; name: string; map_url: string; rows: PlanRow[]; notes: string; position: number };

export default async function BossPlans({ params, searchParams }: { params: Promise<{ slug: string; id: string }>; searchParams: Promise<{ ok?: string; error?: string; edit?: string }> }) {
  const { slug, id } = await params;
  const q = await searchParams;
  const { guild, role } = await guildFor(slug);
  const tz = guild.timezone || "America/New_York";
  const db = admin();
  const { data: raid } = await db.from("site_raids").select("*").eq("id", id).eq("guild_id", guild.id).maybeSingle<SiteRaid>();
  if (!raid) notFound();
  const officer = role ? atLeast(role, "officer") : false;
  const [{ data: plans }, { data: tpls }, signups] = await Promise.all([
    db.from("boss_plans").select("*").eq("raid_id", raid.id).order("position"),
    officer ? db.from("boss_plans").select("id, name, boss").eq("guild_id", guild.id).eq("is_template", true).order("name") : Promise.resolve({ data: [] }),
    signupsFor([raid.id]),
  ]);
  const list = (plans ?? []) as Plan[];
  const templates = (tpls ?? []) as { id: string; name: string; boss: string }[];
  const coming = new Set(signups.filter((s) => s.status === "signed").map((s) => s.character.toLowerCase()));
  return (
    <>
      <div className="head">
        <div>
          <div className="label"><Link href={`/g/${slug}/r/${raid.id}`}>{raid.title}</Link></div>
          <h1>Boss plans</h1>
          <div className="muted">{dateIn(raid.starts_at, tz)} at {timeIn(raid.starts_at, tz)}</div>
        </div>
        <Link className="btn small" href={`/g/${slug}/r/${raid.id}/groups`}>Parties</Link>
      </div>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      {list.length === 0 && <p className="muted">No boss plans yet.{officer ? " Add one below, or start from a saved template." : ""}</p>}
      <div className="list">
        {list.map((p) => {
          const editing = officer && q.edit === p.id;
          return (
            <div key={p.id} className="card">
              <div className="head" style={{ marginBottom: 8 }}>
                <h2 style={{ margin: 0 }}>{p.boss}</h2>
                {officer && !editing && <Link className="btn small" href={`?edit=${p.id}`}>Edit</Link>}
              </div>
              {editing ? (
                <form action={saveBossPlan} className="list">
                  <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={p.id} /><input type="hidden" name="raid" value={raid.id} />
                  <input name="boss" defaultValue={p.boss} placeholder="Boss" />
                  <label className="small muted">One job per line: <code>Main tank: Bob</code>, <code>Interrupts: Ann, Cid</code>, <code>Left side: Group 1, Group 2</code></label>
                  <textarea name="rows" rows={Math.max(6, p.rows.length + 2)} defaultValue={rowsToText(p.rows)} />
                  <input name="map_url" defaultValue={p.map_url} placeholder="Map picture link (https://...), optional" />
                  <textarea name="notes" rows={3} defaultValue={p.notes} placeholder="Tactics, cooldowns, positions" />
                  <div className="row" style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                    <button className="btn primary">Save</button>
                    <input name="template_name" placeholder="Template name" style={{ flex: "0 1 200px" }} />
                    <button className="btn" name="as" value="template">Save and keep as template</button>
                    <Link className="btn" href="?">Cancel</Link>
                  </div>
                </form>
              ) : (
                <div className="grid cols-2">
                  <div>
                    <table><tbody>{p.rows.map((r, i) => (
                      <tr key={i}><td className="muted small" style={{ whiteSpace: "nowrap" }}>{r.label}</td>
                        <td>{r.players.map((n, j) => <span key={j} className={coming.has(n.toLowerCase()) || /^group \d/i.test(n) ? "" : "bad"} title={coming.has(n.toLowerCase()) ? "" : "Not signed up"}>{j > 0 && ", "}{n}</span>)}</td></tr>))}
                    </tbody></table>
                    {p.notes && <p className="small" style={{ whiteSpace: "pre-wrap" }}>{p.notes}</p>}
                  </div>
                  {p.map_url && <a href={p.map_url} target="_blank" rel="noopener noreferrer"><img src={p.map_url} alt={`${p.boss} map`} style={{ width: "100%", borderRadius: 4, border: "1px solid var(--edge)" }} /></a>}
                </div>
              )}
              {officer && editing && (
                <form action={deleteBossPlan} style={{ marginTop: 8 }}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={p.id} /><input type="hidden" name="raid" value={raid.id} /><button className="btn small">Remove this boss</button></form>
              )}
            </div>
          );
        })}
      </div>
      {officer && (
        <div className="card" style={{ marginTop: 14 }}>
          <h2>Add a boss</h2>
          <form action={addBossPlan} className="row">
            <input type="hidden" name="slug" value={slug} /><input type="hidden" name="raid" value={raid.id} />
            <input name="boss" placeholder="Boss name, like Ragnaros" />
            {templates.length > 0 && <select name="template" defaultValue=""><option value="">Blank</option>{templates.map((t) => <option key={t.id} value={t.id}>From template: {t.name}</option>)}</select>}
            <button className="btn primary">Add</button>
          </form>
          <p className="muted small">Names in red aren't signed up for this raid.</p>
        </div>
      )}
    </>
  );
}
