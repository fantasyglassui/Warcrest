import { guildFor, latestExport } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { mergedSignups, rosterMap, nowSec, type WebSignup } from "@/lib/guildData";
import { day, when } from "@/lib/format";
import Name from "@/components/Name";
import NoData from "@/components/NoData";
import { signUp, reserve, unreserve } from "../actions";

type Reserve = { id: number; raid_id: string; character: string; item: string; user_id: string };

export default async function Raids({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug } = await params;
  const { ok, error } = await searchParams;
  const { guild, role, user } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const db = admin();
  const [{ data: web }, { data: res }, { data: me }] = await Promise.all([
    db.from("web_signups").select("*").eq("guild_id", guild.id),
    db.from("soft_reserves").select("*").eq("guild_id", guild.id),
    user ? db.from("guild_members").select("character").eq("guild_id", guild.id).eq("user_id", user.id).maybeSingle<{ character: string }>() : Promise.resolve({ data: null }),
  ]);
  const roster = rosterMap(ex.data);
  const raids = ex.data.raids.filter((r) => r.start >= nowSec() - 6 * 3600).sort((a, b) => a.start - b.start);
  const reserves = (res ?? []) as Reserve[];
  return (
    <>
      <div className="head"><div><div className="label">Raids &amp; loot</div><h1>Raids</h1></div><span className="muted small">Raids are planned in game. Sign-ups here show for officers on the site and in Discord.</span></div>
      {ok && <p className="notice">{ok}</p>}
      {error && <p className="notice error">{error}</p>}
      {raids.length === 0 && <div className="card"><p className="muted">No raids planned. Officers plan them in game (Raids tab), then upload.</p></div>}
      <div className="list">
        {raids.map((r) => {
          const list = mergedSignups(r, (web ?? []) as WebSignup[]);
          const coming = list.filter((s) => s.status === "accept");
          const roles = { tank: 0, healer: 0, dps: 0 } as Record<string, number>;
          for (const s of coming) roles[s.role]++;
          const mine = reserves.filter((x) => x.raid_id === r.id);
          const counts = new Map<string, number>();
          for (const x of mine) counts.set(x.item.toLowerCase(), (counts.get(x.item.toLowerCase()) ?? 0) + 1);
          return (
            <div className="card" key={r.id}>
              <div className="head" style={{ marginBottom: 6 }}>
                <div><h2>{r.title || "Raid"}</h2><div className="muted small">{day(r.start)}, {when(r.start).split(", ").pop()} · by {r.by}</div></div>
                <div className="small"><b>{coming.length} coming</b> <span className="muted">· {roles.tank} tanks, {roles.healer} healers, {roles.dps} DPS</span></div>
              </div>
              {r.notes && <p className="small" style={{ whiteSpace: "pre-wrap" }}>{r.notes}</p>}
              <div className="grid cols-2">
                <div>
                  <div className="label" style={{ marginBottom: 6 }}>Sign-ups</div>
                  <table><tbody>
                    {list.map((s) => (
                      <tr key={s.name}><td><Name name={s.name} cls={roster.get(s.name.toLowerCase())?.class} />{s.note && <div className="faint small">{s.note}</div>}</td>
                        <td className="muted small">{s.role}</td><td><span className={`pill ${s.status}`}>{s.status === "accept" ? "coming" : s.status}</span></td>
                        <td className="faint small">{s.from === "game" ? "" : s.from}</td></tr>
                    ))}
                  </tbody></table>
                  {list.length === 0 && <p className="muted small">No sign-ups yet.</p>}
                  {role && (
                    <form action={signUp} className="row" style={{ marginTop: 10 }}>
                      <input type="hidden" name="slug" value={slug} /><input type="hidden" name="raid" value={r.id} />
                      <input name="character" defaultValue={me?.character ?? ""} placeholder="Character" />
                      <select name="role" defaultValue="dps"><option value="tank">Tank</option><option value="healer">Healer</option><option value="dps">DPS</option></select>
                      <select name="status" defaultValue="accept"><option value="accept">Coming</option><option value="tentative">Maybe</option><option value="decline">Can't come</option></select>
                      <input name="note" placeholder="Note (optional)" />
                      <button className="btn primary">Sign up</button>
                    </form>
                  )}
                </div>
                <div>
                  <div className="label" style={{ marginBottom: 6 }}>Soft reserves</div>
                  <table><tbody>
                    {mine.map((x) => (
                      <tr key={x.id}>
                        <td>{x.item}{(counts.get(x.item.toLowerCase()) ?? 0) > 1 && <span className="pill tentative" style={{ marginLeft: 6 }}>contested</span>}</td>
                        <td><Name name={x.character} cls={roster.get(x.character.toLowerCase())?.class} /></td>
                        <td className="num">{role && (role !== "member" || x.user_id === user?.id) && (
                          <form action={unreserve}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={x.id} /><button className="btn small">Remove</button></form>
                        )}</td>
                      </tr>
                    ))}
                  </tbody></table>
                  {mine.length === 0 && <p className="muted small">No reserves yet. Two items each.</p>}
                  {role && (
                    <form action={reserve} className="row" style={{ marginTop: 10 }}>
                      <input type="hidden" name="slug" value={slug} /><input type="hidden" name="raid" value={r.id} />
                      <input name="item" placeholder="Item name" required />
                      <button className="btn">Reserve</button>
                    </form>
                  )}
                </div>
              </div>
            </div>
          );
        })}
      </div>
    </>
  );
}
