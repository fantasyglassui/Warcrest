import Link from "next/link";
import { notFound } from "next/navigation";
import { guildFor, atLeast, latestExport } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import Name from "@/components/Name";
import {
  signupsFor, absencesBetween, awayOn, roleCounts, zonedDate, timeIn, dateIn, defaultRole,
  ROLES, ROLE_NAME, STATUS_NAME, type SiteRaid, type RaidStatus,
} from "@/lib/schedule";
import { raidSignUp, removeSignup, setRaidStatus, editRaid } from "../../schedule/actions";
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
  return (
    <>
      <div className="head">
        <div>
          <div className="label"><Link href={`/g/${slug}/schedule`}>Raid schedule</Link></div>
          <h1>{raid.title}{raid.split ? <span className="muted"> · {raid.split}</span> : null}</h1>
          <div className="muted">{dateIn(raid.starts_at, tz)} at {localTime} · {raid.duration_min / 60} h · {raid.size}-man{raid.instance ? ` · ${raid.instance}` : ""}</div>
        </div>
        <div className="row" style={{ display: "flex", gap: 6, alignItems: "center" }}>
          <Link className="btn small" href={`/g/${slug}/r/${raid.id}/groups`}>Parties</Link>
          <Link className="btn small" href={`/g/${slug}/r/${raid.id}/plan`}>Boss plans</Link>
        <span className={`pill ${raid.status === "open" ? "accept" : raid.status === "locked" ? "tentative" : "decline"}`}>{raid.status === "open" ? "Sign-ups open" : raid.status === "locked" ? "Sign-ups closed" : "Cancelled"}</span>
        </div>
      </div>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      {raid.notes && <div className="card" style={{ marginBottom: 14, whiteSpace: "pre-wrap" }}>{raid.notes}</div>}
      <div className="grid cols-4" style={{ marginBottom: 14 }}>
        {ROLES.map((r) => <div key={r} className="card"><div className="label">{ROLE_NAME[r]}</div><div style={{ fontSize: 26, fontWeight: 700 }}>{counts[r]}</div></div>)}
      </div>
      {role && (
        <div className="card" style={{ marginBottom: 14 }}>
          <h2>{me ? `You're ${me.status === "signed" ? "signed up" : me.status} as ${mine}` : `Sign up as ${mine || "your character"}`}</h2>
          <form action={raidSignUp} className="row">
            <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={raid.id} /><input type="hidden" name="class" value={myClass} />
            {officer && <input name="character" placeholder={`Character (blank: ${mine})`} style={{ flex: "0 1 180px" }} />}
            <select name="role" defaultValue={me?.role ?? defaultRole(myClass)}>{ROLES.map((r) => <option key={r} value={r}>{ROLE_NAME[r].replace(/s$/, "")}</option>)}</select>
            <input name="note" placeholder="Note (optional)" defaultValue={me?.note ?? ""} />
            <button className="btn primary" name="status" value="signed">Sign up</button>
            <button className="btn" name="status" value="bench">Bench</button>
            <button className="btn" name="status" value="tentative">Tentative</button>
            <button className="btn" name="status" value="absent">Absent</button>
          </form>
        </div>
      )}
      <div className="grid cols-2">
        <div className="card">
          <h2>Signed up ({by("signed").length}/{raid.size})</h2>
          {ROLES.map((r) => {
            const list = by("signed").filter((s) => s.role === r);
            return list.length ? (
              <div key={r} style={{ marginBottom: 10 }}>
                <div className="label">{ROLE_NAME[r]}</div>
                {list.map((s) => <SignupRow key={s.id} s={s} cls={s.class || classOf(s.character)} can={officer || s.user_id === user?.id} slug={slug} raidId={raid.id} />)}
              </div>
            ) : null;
          })}
          {by("signed").length === 0 && <p className="muted small">Nobody yet.</p>}
        </div>
        <div className="list">
          {(["bench", "tentative", "absent"] as RaidStatus[]).map((st) => by(st).length > 0 && (
            <div key={st} className="card">
              <h2>{STATUS_NAME[st]} ({by(st).length})</h2>
              {by(st).map((s) => <SignupRow key={s.id} s={s} cls={s.class || classOf(s.character)} can={officer || s.user_id === user?.id} slug={slug} raidId={raid.id} />)}
            </div>
          ))}
          {officer && (
            <div className="card">
              <h2>Before you plan</h2>
              <p className="small"><b>Away that day:</b> {away.length ? away.map((a) => `${a.character}${a.note ? ` (${a.note})` : ""}`).join(", ") : <span className="muted">nobody</span>}</p>
              <p className="small"><b>Haven't answered:</b> {silent.length ? silent.join(", ") : <span className="muted">everyone has</span>}</p>
            </div>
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

function SignupRow({ s, cls, can, slug, raidId }: { s: { id: number; character: string; note: string; source: string; role: string }; cls: string; can: boolean; slug: string; raidId: string }) {
  return (
    <div className="row" style={{ display: "flex", gap: 8, alignItems: "center", padding: "3px 0" }}>
      <span style={{ flex: 1 }}><Name name={s.character} cls={cls} />{s.note ? <span className="muted small"> · {s.note}</span> : null}{s.source === "discord" ? <span className="faint small"> · Discord</span> : null}</span>
      {can && <form action={removeSignup}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={raidId} /><input type="hidden" name="signup" value={s.id} /><button className="btn small" title="Remove">×</button></form>}
    </div>
  );
}
