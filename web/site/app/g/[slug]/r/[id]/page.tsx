import Link from "next/link";
import { notFound } from "next/navigation";
import { guildFor, atLeast, latestExport } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import Name from "@/components/Name";
import {
  signupsFor, absencesBetween, awayOn, roleCounts, zonedDate, timeIn, dateIn, defaultRole,
  ROLES, ROLE_NAME, STATUS_NAME, type SiteRaid, type RaidStatus,
} from "@/lib/schedule";
import { raidSignUp, removeSignup, setRaidStatus, editRaid, pingMissing } from "../../schedule/actions";
import { raidArt } from "@/lib/raidArt";
import { specsFor, shortSpec } from "@/lib/specs";
import { targetsFor } from "@/lib/autosplit";
import { classColor } from "@/lib/format";
import { reserveItem, unreserveItem } from "../../loot-actions";
import { srWeight } from "@/lib/loot";

export default async function RaidPage({ params, searchParams }: { params: Promise<{ slug: string; id: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug, id } = await params;
  const q = await searchParams;
  const { guild, role, user } = await guildFor(slug);
  const tz = guild.timezone || "America/New_York";
  const db = admin();
  const { data: raid } = await db.from("site_raids").select("*").eq("id", id).eq("guild_id", guild.id).maybeSingle<SiteRaid>();
  if (!raid) notFound();
  const officer = role ? atLeast(role, "officer") : false;
  const date = zonedDate(new Date(raid.starts_at), tz).date;
  const [signups, abs, ex, { data: members }] = await Promise.all([
    signupsFor([raid.id]), absencesBetween(guild.id, date, date), latestExport(guild),
    db.from("guild_members").select("user_id, character").eq("guild_id", guild.id),
  ]);
  // Soft reserves, with a weight for each earlier raid of the same kind in a row on the same item.
  const { data: resData } = await db.from("site_reserves").select("id, character, item, user_id").eq("raid_id", raid.id).order("created_at");
  const reserves = (resData ?? []) as { id: number; character: string; item: string; user_id: string | null }[];
  const { data: earlier } = await db.from("site_raids").select("id").eq("guild_id", guild.id).lt("starts_at", raid.starts_at)
    .eq(raid.series_id ? "series_id" : "title", raid.series_id ?? raid.title).order("starts_at", { ascending: false }).limit(6);
  const earlierIds = (earlier ?? []).map((r) => r.id);
  const { data: oldRes } = earlierIds.length ? await db.from("site_reserves").select("raid_id, character, item").in("raid_id", earlierIds) : { data: [] };
  const weightOf = (who: string, item: string) => guild.sr_weights === false ? 0 : srWeight(earlierIds.map((rid) => ({ raid: rid, items: (oldRes ?? []).filter((o) => o.raid_id === rid && o.character === who).map((o) => o.item) })), item);
  const byItem = new Map<string, typeof reserves>();
  for (const r of reserves) byItem.set(r.item.toLowerCase(), [...(byItem.get(r.item.toLowerCase()) ?? []), r]);
  const roster = new Map((ex?.data.roster ?? []).map((m) => [m.name.toLowerCase(), m]));
  const classOf = (name: string, fallback = "") => roster.get(name.toLowerCase())?.class || roster.get(name.split(" ")[0].toLowerCase())?.class || fallback;
  const mine = (members ?? []).find((m) => m.user_id === user?.id)?.character ?? "";
  const myClass = classOf(mine);
  const me = signups.find((s) => s.character.toLowerCase() === mine.toLowerCase());
  const counts = roleCounts(signups);
  const by = (st: RaidStatus) => signups.filter((s) => s.status === st);
  const answered = new Set(signups.map((s) => s.character.toLowerCase()));
  const away = awayOn(abs, date);
  const silent = (members ?? []).map((m) => m.character).filter((c) => c && !answered.has(c.toLowerCase()));
  const localDate = date, localTime = timeIn(raid.starts_at, tz);
  const hhmm = new Date(raid.starts_at).toLocaleTimeString("en-GB", { hour: "2-digit", minute: "2-digit", timeZone: tz, hourCycle: "h23" });
  const want = targetsFor(raid.size);
  const need = ROLES.filter((r) => counts[r] < want[r]).map((r) => `${want[r] - counts[r]} ${ROLE_NAME[r].toLowerCase().replace(/s$/, "")}${want[r] - counts[r] === 1 || r === "melee" || r === "ranged" ? "" : "s"}`);
  const myRole = me?.role ?? defaultRole(myClass);
  const specs = specsFor(myClass);
  const COLOR: Record<string, string> = { tank: "#5b8def", healer: "#4fbf7a", melee: "#e0664f", ranged: "#a77ff0", bench: "#8a8992", tentative: "#f0c56a", absent: "#e0664f" };
  const picks: [string, string][] = [...ROLES.map((r) => [`signed:${r}`, ROLE_NAME[r].replace(/s$/, "")] as [string, string]), [`bench:${myRole}`, "Bench"], [`tentative:${myRole}`, "Tentative"], [`absent:${myRole}`, "Absent"]];
  const chosen = me ? (me.status === "signed" ? `signed:${me.role}` : `${me.status}:${myRole}`) : "";
  return (
    <>
      <div style={{ marginBottom: 12 }}><Link href={`/g/${slug}/schedule`} className="muted small">← Schedule</Link></div>
      <section className="rhero" style={{ marginBottom: 16 }}>
        <div className="pic" style={{ background: raidArt(raid.title), flex: "1 1 100%", minHeight: 0, gap: 6 }}>
          <div className="k">{dateIn(raid.starts_at, tz)} · {localTime} · {raid.size}-man{raid.instance ? ` · ${raid.instance}` : ""}</div>
          <div style={{ display: "flex", alignItems: "flex-end", gap: 20, flexWrap: "wrap" }}>
            <div style={{ flex: "1 1 320px" }}>
              <h1 style={{ margin: 0, fontSize: 34, color: "#fff" }}>{raid.title}{raid.split ? <span style={{ opacity: .7 }}> · {raid.split}</span> : null}</h1>
              <div className="w">{raid.duration_min / 60} h · {raid.status === "open" ? "Sign-ups open" : raid.status === "locked" ? "Sign-ups closed" : "Cancelled"}</div>
            </div>
            <div style={{ display: "flex", gap: 22, color: "#fff" }}>
              <div><div style={{ fontSize: 26, fontWeight: 700 }}>{by("signed").length}<span style={{ fontSize: 15, opacity: .7 }}>/{raid.size}</span></div><div className="small" style={{ opacity: .75 }}>signed up</div></div>
              <div><div style={{ fontSize: 26, fontWeight: 700 }}>{by("bench").length + by("tentative").length}</div><div className="small" style={{ opacity: .75 }}>bench or maybe</div></div>
              {officer && <div><div style={{ fontSize: 26, fontWeight: 700 }}>{silent.length}</div><div className="small" style={{ opacity: .75 }}>not answered</div></div>}
            </div>
            <div style={{ display: "flex", gap: 6 }}>
              <Link className="btn small" href={`/g/${slug}/r/${raid.id}/groups`}>Parties</Link>
              <Link className="btn small" href={`/g/${slug}/r/${raid.id}/plan`}>Boss plans</Link>
            </div>
          </div>
          {raid.status === "open" && <div className="need" style={{ marginTop: 6, color: "rgba(255,255,255,.8)" }}>{need.length ? <>Still need <b>{need.join(" · ")}</b></> : "Every role is filled."}</div>}
        </div>
      </section>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      {raid.notes && <div className="card" style={{ marginBottom: 14, whiteSpace: "pre-wrap" }}>{raid.notes}</div>}
      {role && (
        <form action={raidSignUp} className="card" style={{ marginBottom: 16, display: "flex", flexDirection: "column", gap: 12 }}>
          <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={raid.id} /><input type="hidden" name="class" value={myClass} />
          <div style={{ display: "flex", justifyContent: "space-between", gap: 10, flexWrap: "wrap", alignItems: "center" }}>
            <b>Your sign-up{mine ? ` · ${mine}` : ""}{myClass ? <span className="muted" style={{ fontWeight: 500 }}> ({myClass[0] + myClass.slice(1).toLowerCase()})</span> : null}</b>
            <span className="muted small">{me ? (me.status === "signed" ? `Signed up as ${me.role}${me.spec ? `, ${me.spec}` : ""}` : `You're ${me.status}`) : "Not answered yet"}</span>
          </div>
          <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
            {officer && <input name="character" placeholder={`Character (blank: ${mine})`} style={{ flex: "0 1 200px" }} />}
            {specs.length > 0 && (
              <select name="spec" defaultValue={me?.spec ?? ""} aria-label="Spec" style={{ flex: "0 1 200px" }}>
                <option value="">Spec (optional)</option>
                {specs.map(([sp, r]) => <option key={sp} value={sp}>{sp} · {r}</option>)}
              </select>
            )}
            <input name="note" placeholder="Note (optional)" defaultValue={me?.note ?? ""} style={{ flex: "1 1 200px" }} />
          </div>
          <div className="signbar">
            {picks.map(([v, label]) => {
              const on = v === chosen, col = COLOR[v.startsWith("signed") ? v.split(":")[1] : v.split(":")[0]];
              return <button key={v} className={`btn${on ? " sel" : ""}`} name="pick" value={v} style={on ? { background: col } : { borderColor: v.startsWith("signed") ? col : undefined }}>{label}</button>;
            })}
          </div>
        </form>
      )}
      <div style={{ display: "flex", flexWrap: "wrap", gap: 16 }}>
        <section className="card" style={{ flex: "3 1 520px", minWidth: 0 }}>
          <div className="ph"><h2>Who's coming ({by("signed").length}/{raid.size})</h2></div>
          <div className="rgrid">
            {ROLES.map((r) => {
              const list = by("signed").filter((s) => s.role === r);
              return (
                <div key={r} className="rcol">
                  <div className="h"><span style={{ color: COLOR[r] }}>{ROLE_NAME[r]}</span><span>{list.length}/{want[r]}</span></div>
                  {list.map((s) => <Slot key={s.id} s={s} cls={s.class || classOf(s.character)} mine={s.character.toLowerCase() === mine.toLowerCase()} bar={COLOR[r]} can={officer || s.user_id === user?.id} slug={slug} raidId={raid.id} />)}
                  {list.length === 0 && <div className="faint small" style={{ padding: "6px 2px" }}>Nobody yet</div>}
                </div>
              );
            })}
          </div>
        </section>
        <div style={{ flex: "1 1 260px", minWidth: 0, display: "flex", flexDirection: "column", gap: 16 }}>
          {(["bench", "tentative", "absent"] as RaidStatus[]).map((st) => by(st).length > 0 && (
            <section key={st} className="card">
              <h2>{STATUS_NAME[st]} ({by(st).length})</h2>
              {by(st).map((s) => <Slot key={s.id} s={s} cls={s.class || classOf(s.character)} mine={s.character.toLowerCase() === mine.toLowerCase()} bar={COLOR[st]} can={officer || s.user_id === user?.id} slug={slug} raidId={raid.id} />)}
            </section>
          ))}
          {officer && (
            <section className="card">
              <div className="ph"><h2>Not answered ({silent.length})</h2>
                {silent.length > 0 && guild.discord_server_id && raid.status === "open" && (
                  <form action={pingMissing}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={raid.id} /><button className="btn small">Ask on Discord</button></form>
                )}</div>
              <p className="small" style={{ margin: "0 0 8px", lineHeight: 1.6 }}>{silent.length ? silent.join(", ") : <span className="muted">Everyone has answered.</span>}</p>
              <p className="small" style={{ margin: 0 }}><b>Away that day:</b> {away.length ? away.map((a) => `${a.character}${a.note ? ` (${a.note})` : ""}`).join(", ") : <span className="muted">nobody</span>}</p>
            </section>
          )}
        </div>
      </div>
      <div className="card" style={{ marginTop: 14 }}>
        <h2>Soft reserves</h2>
        <p className="muted small">Up to {guild.sr_per_raid ?? 2} item{(guild.sr_per_raid ?? 2) === 1 ? "" : "s"} each.{guild.sr_weights !== false ? " +N means they reserved it that many raids in a row before." : ""} Two or more on one item are marked contested.</p>
        {byItem.size === 0 && <p className="muted small">No reserves yet.</p>}
        <table><tbody>{[...byItem.values()].sort((a, b) => b.length - a.length).map((list) => (
          <tr key={list[0].item}><td><b>{list[0].item}</b>{list.length > 1 && <span className="pill decline" style={{ marginLeft: 6 }}>contested</span>}</td>
            <td>{list.map((r, i) => { const w = weightOf(r.character, r.item); return (
              <span key={r.id} className="small">{i > 0 && ", "}<Name name={r.character} cls={classOf(r.character)} />{w ? <b className="good"> +{w}</b> : null}
                {(officer || r.user_id === user?.id) && <form action={unreserveItem} style={{ display: "inline" }}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="raid" value={raid.id} /><input type="hidden" name="id" value={r.id} /><button className="btn small" style={{ padding: "0 6px", marginLeft: 4 }} title="Remove">×</button></form>}
              </span>); })}</td></tr>))}</tbody></table>
        {role && (raid.status === "open" || officer) && (
          <form action={reserveItem} className="row" style={{ marginTop: 8 }}>
            <input type="hidden" name="slug" value={slug} /><input type="hidden" name="raid" value={raid.id} />
            {officer && <input name="character" placeholder={`Character (blank: ${mine})`} style={{ flex: "0 1 180px" }} />}
            <input name="item" placeholder="Item name (add #id for a link, like Staff of Dominance #18842)" required />
            <button className="btn">Reserve</button>
          </form>
        )}
      </div>
      {officer && (
        <div className="grid cols-2" style={{ marginTop: 14 }}>
          <div className="card">
            <h2>Change the raid</h2>
            <form action={editRaid} className="list">
              <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={raid.id} />
              <div className="row" style={{ display: "flex", gap: 8 }}><input name="title" defaultValue={raid.title} required /><input name="instance" defaultValue={raid.instance} placeholder="Instance" /></div>
              <div className="row" style={{ display: "flex", gap: 8 }}><input type="date" name="date" defaultValue={localDate} /><input type="time" name="time" defaultValue={hhmm} /><input type="number" name="duration" defaultValue={raid.duration_min} min={30} max={600} /></div>
              <div className="row" style={{ display: "flex", gap: 8 }}><input name="split" defaultValue={raid.split} placeholder="Group" /><input type="number" name="size" defaultValue={raid.size} min={5} max={40} /></div>
              <textarea name="notes" defaultValue={raid.notes} rows={3} />
              <button className="btn">Save</button>
            </form>
          </div>
          <div className="card">
            <h2>Sign-ups</h2>
            <form action={setRaidStatus} className="row">
              <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={raid.id} />
              {raid.status !== "open" && <button className="btn" name="status" value="open">Open sign-ups</button>}
              {raid.status !== "locked" && <button className="btn" name="status" value="locked">Close sign-ups</button>}
              {raid.status !== "cancelled" && <button className="btn" name="status" value="cancelled">Cancel raid</button>}
              <button className="btn" name="status" value="delete">Delete</button>
            </form>
            {raid.series_id && <p className="muted small">Part of a weekly raid: changes here only affect this night.</p>}
          </div>
        </div>
      )}
    </>
  );
}

function Slot({ s, cls, mine, bar, can, slug, raidId }: { s: { id: number; character: string; note: string; source: string; role: string; spec?: string }; cls: string; mine: boolean; bar: string; can: boolean; slug: string; raidId: string }) {
  return (
    <div className={`slot2${mine ? " me" : ""}`} title={s.note || undefined}>
      <span className="bar4" style={{ background: bar }} />
      <span className="n" style={{ color: classColor(cls) || "var(--text)" }}>{s.character}{mine ? " (you)" : ""}</span>
      <span className="s">{s.spec ? shortSpec(s.spec) : ""}{s.source === "discord" ? " · Discord" : ""}{s.note ? " · ✎" : ""}</span>
      {can && <form action={removeSignup}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={raidId} /><input type="hidden" name="signup" value={s.id} /><button className="btn small x" title="Remove" aria-label={`Remove ${s.character}`}>×</button></form>}
    </div>
  );
}
