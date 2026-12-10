import Link from "next/link";
import { guildFor, latestExport } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { topHunters, DAY, nowSec } from "@/lib/guildData";
import { ago, classColor } from "@/lib/format";
import { blizzardRoster } from "@/lib/characters";
import {
  materializeSeries, raidsBetween, signupsFor, absencesBetween, roleCounts, timeIn, dateIn, zonedDate, addDays, defaultRole,
  WEEKDAYS, ROLES, ROLE_NAME, type RaidRole,
} from "@/lib/schedule";
import { targetsFor, type Targets } from "@/lib/autosplit";
import ClassBadge from "@/components/ClassBadge";
import SetupChecklist from "@/components/SetupChecklist";
import { atLeast } from "@/lib/auth";
import { raidSignUp } from "./schedule/actions";

const BAR: Record<RaidRole, string> = { tank: "#7ab8ff", healer: "#6fd08c", melee: "#ff8c6b", ranged: "#c79cff" };
const QUALITY = ["#a335ee", "#0070dd"];

export default async function GuildHome({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { guild, role, user } = await guildFor(slug);
  const tz = guild.timezone || "America/New_York";
  const db = admin();
  await materializeSeries(guild.id, tz);
  const now = new Date();
  const today = zonedDate(now, tz).date;
  const [ex, bz, raids, abs, { data: me }, { data: loot }] = await Promise.all([
    latestExport(guild), blizzardRoster(guild.id),
    raidsBetween(guild.id, new Date(now.getTime() - 3 * 3600_000), new Date(now.getTime() + 8 * 86400_000)),
    absencesBetween(guild.id, today, addDays(today, 7)),
    user ? db.from("guild_members").select("character").eq("guild_id", guild.id).eq("user_id", user.id).maybeSingle<{ character: string }>() : Promise.resolve({ data: null }),
    db.from("loot_history").select("character, item, item_id, awarded_at").eq("guild_id", guild.id).order("awarded_at", { ascending: false }).limit(5),
  ]);
  const live = raids.filter((r) => r.status !== "cancelled");
  const signups = await signupsFor(live.map((r) => r.id));
  const mine = me?.character ?? "";
  const myIn = (rid: string) => signups.find((s) => s.raid_id === rid && s.character.toLowerCase() === mine.toLowerCase());
  const next = live.find((r) => Date.parse(r.starts_at) > now.getTime() - 3600_000);
  const { data: tpl } = next && (next as { template_id?: string }).template_id
    ? await db.from("comp_templates").select("targets").eq("id", (next as { template_id?: string }).template_id!).maybeSingle<{ targets: Targets }>() : { data: null };
  const want = tpl?.targets ?? targetsFor(next?.size ?? 40);
  const counts = next ? roleCounts(signups.filter((s) => s.raid_id === next.id)) : null;
  const signedNext = next ? signups.filter((s) => s.raid_id === next.id && s.status === "signed").length : 0;
  const myNext = next ? myIn(next.id) : undefined;
  const roster = new Map((ex?.data.roster ?? []).map((m) => [m.name.toLowerCase(), m]));
  const bzClass = new Map((bz?.members ?? []).map((m) => [m.name.split(" ")[0].toLowerCase(), m.class]));
  const classOf = (n: string) => roster.get(n.toLowerCase())?.class || roster.get(n.split(" ")[0].toLowerCase())?.class || bzClass.get(n.split(" ")[0].toLowerCase()) || "";
  const memberCount = ex?.data.roster.length ?? bz?.members.length ?? 0;
  const online = ex ? ex.data.roster.filter((m) => m.online).length : null;
  const { data: myRes } = mine && live.length ? await db.from("site_reserves").select("item, raid_id").eq("character", mine).in("raid_id", live.map((r) => r.id)) : { data: [] };
  const { data: allRes } = (myRes ?? []).length ? await db.from("site_reserves").select("item, raid_id").in("raid_id", [...new Set((myRes ?? []).map((r) => r.raid_id))]) : { data: [] };
  const week = nowSec() - 7 * DAY;
  const kills = ex ? ex.data.kills.filter((k) => k.t >= week) : [];
  const deaths = ex ? ex.data.deaths.filter((d) => d.t >= week && d.kind === "pvp") : [];
  const hunters = ex ? topHunters(ex.data, week, 3) : [];
  const earned = ex ? [...ex.data.achievements].sort((a, b) => b.t - a.t).slice(0, 3) : [];
  return (
    <>
      <div style={{ display: "flex", gap: 18, alignItems: "center", marginBottom: 24, flexWrap: "wrap" }}>
        <div className="crestbox">{guild.name.charAt(0)}</div>
        <div style={{ flex: 1, minWidth: 240 }}>
          <h1 style={{ margin: 0 }}>{guild.name}</h1>
          <div className="muted small" style={{ marginTop: 2 }}>
            {[memberCount ? `${memberCount} members` : null, online != null ? `${online} online at the last upload` : null, `weekly reset ${WEEKDAYS[guild.reset_weekday ?? 2]}`, ex ? `add-on data from ${ago(ex.at)}` : "no add-on upload yet"].filter(Boolean).join(" · ")}
          </div>
        </div>
        {role && <Link className="btn" href={`/g/${slug}/upload`}>Upload from the add-on</Link>}
      </div>
      {role && atLeast(role, "officer") && guild.slug !== "demo" && <SetupChecklist guild={guild} slug={slug} />}
      <div className="gh">
        <div className="l">
          {next ? (
            <section className="card next">
              <div style={{ display: "flex", justifyContent: "space-between", flexWrap: "wrap", gap: 12 }}>
                <div>
                  <div className="eyebrow">Next raid · {ago(next.starts_at).includes("ago") ? "now" : relTime(next.starts_at)}</div>
                  <h2 style={{ fontSize: 28, margin: "6px 0 2px" }}><Link href={`/g/${slug}/r/${next.id}`} style={{ color: "var(--text)" }}>{next.title}{next.split ? ` · ${next.split}` : ""}</Link></h2>
                  <div className="muted small">{dateIn(next.starts_at, tz)} · {timeIn(next.starts_at, tz)} · {next.size}-man{next.status === "locked" ? " · sign-ups closed" : ""}</div>
                </div>
                <div style={{ textAlign: "right" }}><div style={{ fontFamily: "var(--f-head)", fontSize: 32, fontWeight: 700 }}>{signedNext}<span className="faint" style={{ fontSize: 18 }}> / {next.size}</span></div><div className="faint small">signed up</div></div>
              </div>
              <div className="grid cols-4" style={{ gap: 12, margin: "20px 0" }}>
                {ROLES.map((r) => (
                  <div key={r}>
                    <div style={{ display: "flex", justifyContent: "space-between", fontSize: 13, marginBottom: 6 }}><span className="muted">{ROLE_NAME[r]}</span><b style={{ color: counts![r] < want[r] ? "var(--warn)" : undefined }}>{counts![r]} / {want[r]}</b></div>
                    <div className="bar"><i style={{ width: `${Math.min(100, want[r] ? (counts![r] / want[r]) * 100 : 100)}%`, background: BAR[r] }} /></div>
                  </div>))}
              </div>
              {role && next.status === "open" && (
                <form action={raidSignUp} style={{ display: "flex", flexWrap: "wrap", gap: 10, alignItems: "center", paddingTop: 16, borderTop: "1px solid #222b38" }}>
                  <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={next.id} /><input type="hidden" name="class" value={classOf(mine)} />
                  <span style={{ fontSize: 14, marginRight: 6 }}>You: {myNext ? <b className={myNext.status === "signed" ? "good" : ""}>{myNext.status === "signed" ? `signed up as ${myNext.role}` : myNext.status}</b> : <b className="muted">not signed up</b>}</span>
                  <select name="role" defaultValue={myNext?.role ?? defaultRole(classOf(mine))} style={{ width: "auto" }} aria-label="Role">{ROLES.map((r) => <option key={r} value={r}>{ROLE_NAME[r].replace(/s$/, "")}</option>)}</select>
                  <button className={`btn${myNext?.status === "signed" ? " primary" : ""}`} name="status" value="signed">Sign up</button>
                  <button className="btn" name="status" value="bench">Bench</button>
                  <button className="btn" name="status" value="tentative">Tentative</button>
                  <button className="btn" name="status" value="absent">Absent</button>
                  <Link href={`/g/${slug}/r/${next.id}/groups`} style={{ marginLeft: "auto", fontSize: 14, fontWeight: 600 }}>Parties and boss plans</Link>
                </form>
              )}
            </section>
          ) : (
            <section className="card next">
              <div className="eyebrow">Next raid</div>
              <h2 style={{ fontSize: 24, margin: "6px 0" }}>Nothing planned yet</h2>
              <p className="muted" style={{ margin: "0 0 14px" }}>Officers plan raids on the schedule; they're posted in Discord with sign-up buttons.</p>
              <Link className="btn primary" href={`/g/${slug}/schedule`}>Open the raid schedule</Link>
            </section>
          )}

          <section className="card">
            <div className="ph"><h2>This week</h2><Link href={`/g/${slug}/schedule`}>Raid schedule</Link></div>
            {live.length === 0 && <p className="muted small" style={{ margin: 0 }}>No raids in the next 7 days.</p>}
            {live.map((r) => {
              const s = myIn(r.id);
              const n = signups.filter((x) => x.raid_id === r.id && x.status === "signed").length;
              return (
                <div key={r.id} className="li">
                  <span className="faint" style={{ width: 110 }}>{dateIn(r.starts_at, tz).split(",")[0]} {timeIn(r.starts_at, tz)}</span>
                  <Link href={`/g/${slug}/r/${r.id}`} style={{ flex: 1, color: "var(--text)", fontWeight: 600 }}>{r.title}{r.split ? <span className="faint" style={{ fontWeight: 500 }}> · {r.split}</span> : null}</Link>
                  <span className="muted">{n}/{r.size}</span>
                  {s ? <span className={`small ${s.status === "signed" ? "good" : s.status === "absent" ? "bad" : ""}`} style={{ fontWeight: 700, width: 74, textAlign: "right" }}>{s.status === "signed" ? "You're in" : s.status[0].toUpperCase() + s.status.slice(1)}</span>
                    : <Link href={`/g/${slug}/r/${r.id}`} className="small" style={{ fontWeight: 700, width: 74, textAlign: "right" }}>{role ? "Sign up" : "View"}</Link>}
                </div>);
            })}
          </section>

          <div className="grid cols-2" style={{ gap: 20 }}>
            <section className="card">
              <div className="ph"><h2>Recent loot</h2><Link href={`/g/${slug}/loot`}>Loot history</Link></div>
              {(loot ?? []).length === 0 && <p className="muted small" style={{ margin: 0 }}>Nothing recorded yet.</p>}
              {(loot ?? []).map((l, i) => (
                <div key={i} className="li"><ClassBadge cls={classOf(l.character)} /><span style={{ color: classColor(classOf(l.character)), fontWeight: 600 }}>{l.character.split(" ")[0]}</span>
                  <span style={{ color: QUALITY[0], flex: 1, textAlign: "right" }}>{l.item}</span></div>))}
            </section>
            <section className="card">
              <div className="ph"><h2>Your soft reserves</h2>{next && <Link href={`/g/${slug}/r/${next.id}`}>Change</Link>}</div>
              {(myRes ?? []).length === 0 && <p className="muted small" style={{ margin: 0 }}>{role ? "None for the raids coming up." : "Members reserve items here."}</p>}
              {(myRes ?? []).map((r, i) => {
                const contested = (allRes ?? []).filter((a) => a.raid_id === r.raid_id && a.item.toLowerCase() === r.item.toLowerCase()).length > 1;
                return <div key={i} className="li"><span style={{ color: QUALITY[0], flex: 1 }}>{r.item}</span>{contested ? <span className="bad small" style={{ fontWeight: 700 }}>contested</span> : <span className="faint small">only you</span>}</div>;
              })}
              <div className="muted small" style={{ paddingTop: 10, borderTop: "1px solid var(--line)" }}><Link href={`/g/${slug}/bis`}>Your BiS lists</Link> · <Link href={`/g/${slug}/gear`}>Gear planner</Link></div>
            </section>
          </div>
        </div>

        <div className="r">
          <section className="card">
            <div className="ph"><h2>Away this week</h2><Link href={`/g/${slug}/absences`}>Absences</Link></div>
            {abs.length === 0 && <p className="muted small" style={{ margin: 0 }}>Nobody's away.</p>}
            {abs.map((a) => <div key={a.id} className="li"><span style={{ color: classColor(classOf(a.character)), fontWeight: 600, flex: 1 }}>{a.character}</span><span className="faint">{a.from_date === a.to_date ? a.from_date.slice(5) : `${a.from_date.slice(5)} to ${a.to_date.slice(5)}`}</span></div>)}
            {role && <Link className="btn" href={`/g/${slug}/absences`} style={{ width: "100%", marginTop: 10 }}>I'll be away</Link>}
          </section>
          <section className="card">
            <div className="ph"><h2>PvP this week</h2><Link href={`/g/${slug}/pvp`}>PvP</Link></div>
            {ex ? <>
              <div style={{ display: "flex", gap: 22, marginBottom: 8 }}>
                <div><div style={{ fontFamily: "var(--f-head)", fontSize: 26, fontWeight: 700 }}>{kills.length}</div><div className="faint small">kills</div></div>
                <div><div style={{ fontFamily: "var(--f-head)", fontSize: 26, fontWeight: 700 }}>{deaths.length ? (kills.length / deaths.length).toFixed(1) : kills.length ? "∞" : "–"}</div><div className="faint small">guild K/D</div></div>
              </div>
              {hunters.map(([n, c], i) => <div key={n} className="li"><span className="faint" style={{ width: 14 }}>{i + 1}</span><span style={{ color: classColor(classOf(n)), fontWeight: 600, flex: 1 }}>{n}</span><b>{c}</b></div>)}
              {hunters.length === 0 && <p className="muted small" style={{ margin: 0 }}>No kills this week.</p>}
            </> : <p className="muted small" style={{ margin: 0 }}>Comes from the add-on: upload with <code>/wc export</code>.</p>}
          </section>
          <section className="card">
            <div className="ph"><h2>Just earned</h2><Link href={`/g/${slug}/achievements`}>Rep and titles</Link></div>
            {earned.length === 0 && <p className="muted small" style={{ margin: 0 }}>{ex ? "Nothing new." : "Comes from the add-on."}</p>}
            {earned.map((a, i) => (
              <div key={i} className="li" style={{ alignItems: "flex-start" }}><span style={{ color: "var(--accent)", fontWeight: 700 }}>◆</span>
                <span><span style={{ color: classColor(classOf(a.name)), fontWeight: 600 }}>{a.name}</span> {a.achievement}{a.title ? <span className="muted"> ({a.title})</span> : null}<div className="faint small">{ago(a.t)}</div></span></div>))}
          </section>
        </div>
      </div>
    </>
  );
}

function relTime(iso: string) {
  const ms = Date.parse(iso) - Date.now();
  const h = Math.round(ms / 3600_000);
  if (h < 1) return "starting soon";
  if (h < 24) return `in ${h} hour${h === 1 ? "" : "s"}`;
  const d = Math.round(h / 24);
  return `in ${d} day${d === 1 ? "" : "s"}`;
}
