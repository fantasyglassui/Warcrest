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
import SetupChecklist from "@/components/SetupChecklist";
import { atLeast } from "@/lib/auth";
import { raidSignUp } from "./schedule/actions";
import { raidArt, raidSquare } from "@/lib/raidArt";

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
  const officer = role ? atLeast(role, "officer") : false;
  const need = next && counts ? ROLES.filter((r) => counts[r] < want[r]).map((r) => `${want[r] - counts[r]} ${ROLE_NAME[r].toLowerCase().replace(/s$/, "")}${want[r] - counts[r] === 1 ? "" : (r === "melee" || r === "ranged" ? "" : "s")}`) : [];
  const myRole = myNext?.role ?? defaultRole(classOf(mine));
  const hour = Number(new Date().toLocaleTimeString("en-GB", { hour: "2-digit", hourCycle: "h23", timeZone: tz }).slice(0, 2));
  const hello = hour < 5 ? "Good evening" : hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening";
  // One feed: loot, titles and rep, PvP kills and who's away, newest first.
  type Ev = { t: number; who: string; what: string; dot: string };
  const feed: Ev[] = [
    ...(loot ?? []).map((l) => ({ t: Date.parse(l.awarded_at) / 1000, who: l.character.split(" ")[0], what: `won ${l.item}`, dot: "#a335ee" })),
    ...(ex ? [...ex.data.achievements].sort((a, b) => b.t - a.t).slice(0, 6).map((a) => ({ t: a.t, who: a.name, what: `earned ${a.achievement}${a.title ? ` (${a.title})` : ""}`, dot: "#e3ad57" })) : []),
    ...kills.slice().sort((a, b) => b.t - a.t).slice(0, 6).filter((k) => k.killingBlow).map((k) => ({ t: k.t, who: k.killingBlow, what: `killed ${k.victim}${k.zone ? ` in ${k.zone}` : ""}`, dot: "#e0664f" })),
  ].sort((a, b) => b.t - a.t).slice(0, 8);
  return (
    <>
      <div className="head" style={{ alignItems: "flex-end" }}>
        <div>
          <div className="muted small">{user && mine ? `${hello}, ${mine.split(" ")[0]}` : guild.realm || "Guild"}</div>
          <h1 style={{ margin: "2px 0 2px" }}>{guild.name}</h1>
          <div className="faint small">
            {[memberCount ? `${memberCount} members` : null, online != null ? `${online} online at the last upload` : null, `weekly reset ${WEEKDAYS[guild.reset_weekday ?? 2]}`, ex ? null : "no add-on upload yet"].filter(Boolean).join(" · ")}
          </div>
          {ex?.data.renown && (
            <Link href={`/g/${slug}/seasons`} className="renown" title="Guild renown: one level for the whole guild, earned in game by everything you do together">
              <b>Renown {ex.data.renown.level}</b>{ex.data.renown.epithet ? <span>{guild.name} {ex.data.renown.epithet}</span> : null}
              {ex.data.renown.need > 0 && <span className="bar"><i style={{ width: `${Math.min(100, (ex.data.renown.into / ex.data.renown.need) * 100)}%` }} /></span>}
              {ex.data.renown.need > 0 && <span className="faint small">{ex.data.renown.into.toLocaleString("en-US")} / {ex.data.renown.need.toLocaleString("en-US")}</span>}
            </Link>
          )}
        </div>
        <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
          {role && <Link className="btn" href={`/g/${slug}/upload`}>Upload</Link>}
          {officer && <Link className="btn primary" href={`/g/${slug}/schedule`}>Plan a raid</Link>}
        </div>
      </div>
      {officer && guild.slug !== "demo" && <SetupChecklist guild={guild} slug={slug} />}

      {next ? (
        <section className="rhero" style={{ marginBottom: 20 }}>
          <div className="pic" style={{ background: raidArt(next.title) }}>
            <div className="k">Next raid · {ago(next.starts_at).includes("ago") ? "now" : relTime(next.starts_at)}</div>
            <h2><Link href={`/g/${slug}/r/${next.id}`}>{next.title}{next.split ? ` · ${next.split}` : ""}</Link></h2>
            <div className="w">{dateIn(next.starts_at, tz)} · {timeIn(next.starts_at, tz)} · {next.size}-man · {signedNext}/{next.size} signed up</div>
          </div>
          <div className="info">
            <div className="roles4">
              {ROLES.map((r) => (
                <div key={r}>
                  <div className="t">{ROLE_NAME[r]}<b style={{ color: counts![r] < want[r] ? "var(--warn)" : undefined }}>{counts![r]}/{want[r]}</b></div>
                  <div className="bar"><i style={{ width: `${Math.min(100, want[r] ? (counts![r] / want[r]) * 100 : 100)}%`, background: BAR[r] }} /></div>
                </div>))}
            </div>
            {!role ? (
              <div className="youbox"><span className="ic">?</span><div className="txt"><b>{user ? "Join the guild to sign up" : "Sign in to sign up"}</b><span>Members sign up here, in Discord or in game.</span></div>
                <Link className="btn small" href={user ? "/my-guilds" : `/signin?next=/g/${slug}`}>{user ? "Join" : "Sign in"}</Link></div>
            ) : myNext ? (
              <div className={`youbox${myNext.status === "signed" ? " in" : ""}`}>
                <span className="ic">{myNext.status === "signed" ? <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="3" aria-hidden="true"><path d="m5 12 5 5 9-10" /></svg> : "–"}</span>
                <div className="txt"><b>{myNext.status === "signed" ? `You're in as ${myNext.role} on ${myNext.character}` : `You're ${myNext.status} for this one`}</b><span>{myNext.status === "signed" ? "Nothing to do. See you there." : "Change it any time before the raid."}</span></div>
                <Link className="btn small" href={`/g/${slug}/r/${next.id}`}>Change</Link>
              </div>
            ) : next.status === "open" ? (
              <form action={raidSignUp} className="youbox ask">
                <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={next.id} /><input type="hidden" name="class" value={classOf(mine)} /><input type="hidden" name="role" value={myRole} /><input type="hidden" name="back" value={`/g/${slug}`} />
                <span className="ic">!</span>
                <div className="txt"><b>You haven't answered yet</b><span>One tap: you'll be down as {myRole}{mine ? ` on ${mine}` : ""}.</span></div>
                <button className="btn primary small" name="status" value="signed">I'm going</button>
                <button className="btn small" name="status" value="absent">Can't make it</button>
                <Link className="small" href={`/g/${slug}/r/${next.id}`}>More options</Link>
              </form>
            ) : (
              <div className="youbox"><span className="ic">–</span><div className="txt"><b>Sign-ups are closed</b><span>Ask an officer if you still want in.</span></div></div>
            )}
            {need.length > 0 && <div className="need">Still need <b>{need.join(" · ")}</b></div>}
          </div>
        </section>
      ) : (
        <section className="card" style={{ marginBottom: 20 }}>
          <div className="eyebrow">Next raid</div>
          <h2 style={{ fontSize: 24, margin: "6px 0" }}>Nothing planned yet</h2>
          <p className="muted" style={{ margin: "0 0 14px" }}>Officers plan raids on the schedule; they're posted in Discord with sign-up buttons.</p>
          <Link className="btn primary" href={`/g/${slug}/schedule`}>Open the raid schedule</Link>
        </section>
      )}

      <div style={{ display: "flex", flexWrap: "wrap", gap: 20, marginBottom: 20 }}>
        <section className="card" style={{ flex: "3 1 420px" }}>
          <div className="ph"><h2>This week</h2><Link href={`/g/${slug}/schedule`}>Calendar</Link></div>
          {live.length === 0 && <p className="muted small" style={{ margin: 0 }}>No raids in the next 7 days.</p>}
          {live.map((r) => {
            const s = myIn(r.id);
            const n = signups.filter((x) => x.raid_id === r.id && x.status === "signed").length;
            return (
              <div key={r.id} className="wk">
                <span className="sq" style={{ background: raidSquare(r.title) }} />
                <div className="nm"><Link href={`/g/${slug}/r/${r.id}`}>{r.title}{r.split ? <span className="faint" style={{ fontWeight: 500 }}> · {r.split}</span> : null}</Link>
                  <div>{dateIn(r.starts_at, tz).split(",")[0]} {timeIn(r.starts_at, tz)} · {n}/{r.size}</div></div>
                {s ? <span className={`tag ${s.status === "signed" ? "good" : s.status === "absent" ? "bad" : "warn"}`}>{s.status === "signed" ? "Going" : s.status[0].toUpperCase() + s.status.slice(1)}</span>
                  : role && r.status === "open" ? <Link href={`/g/${slug}/r/${r.id}`} className="btn primary small">Sign up</Link>
                  : <Link href={`/g/${slug}/r/${r.id}`} className="small">View</Link>}
              </div>);
          })}
        </section>
        <section className="card" style={{ flex: "2 1 300px" }}>
          <div className="ph"><h2>Guild activity</h2><Link href={`/g/${slug}/loot`}>Loot</Link></div>
          {feed.length === 0 && <p className="muted small" style={{ margin: 0 }}>{ex ? "Quiet week so far." : "Loot, titles and PvP show up here after an upload from the add-on."}</p>}
          {feed.map((f, i) => (
            <div key={i} className="feed"><span className="d" style={{ background: f.dot }} />
              <div style={{ flex: 1 }}><b style={{ color: classColor(classOf(f.who)) || "var(--text)" }}>{f.who}</b> <span className="muted">{f.what}</span><div className="when">{ago(f.t)}</div></div></div>))}
        </section>
      </div>

      <div className="grid cols-3" style={{ gap: 20 }}>
        <section className="card">
          <div className="ph"><h2>Away this week</h2><Link href={`/g/${slug}/absences`}>Absences</Link></div>
          {abs.length === 0 && <p className="muted small" style={{ margin: 0 }}>Nobody's away.</p>}
          {abs.map((a) => <div key={a.id} className="li"><span style={{ color: classColor(classOf(a.character)), fontWeight: 600, flex: 1 }}>{a.character}</span><span className="faint">{a.from_date === a.to_date ? a.from_date.slice(5) : `${a.from_date.slice(5)} to ${a.to_date.slice(5)}`}</span></div>)}
          {role && <Link className="btn" href={`/g/${slug}/absences`} style={{ width: "100%", marginTop: 10 }}>I'll be away</Link>}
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
