import { raidHue } from "@/lib/raidArt";
import Link from "next/link";
import { guildFor, atLeast } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import {
  materializeSeries, raidsBetween, signupsFor, absencesBetween, awayOn, roleCounts, zonedDate, addDays, zonedToUtc, timeIn,
  WEEKDAYS, type Series,
} from "@/lib/schedule";
import { createRaid, stopSeries, saveScheduleSettings } from "./actions";

const WEEKS = 4;

export default async function Schedule({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string; week?: string }> }) {
  const { slug } = await params;
  const q = await searchParams;
  const { guild, role } = await guildFor(slug);
  const tz = guild.timezone || "America/New_York";
  const officer = role ? atLeast(role, "officer") : false;
  await materializeSeries(guild.id, tz);
  const shift = Math.max(-8, Math.min(12, Number(q.week) || 0));
  const today = zonedDate(new Date(), tz);
  const monday = addDays(today.date, -((today.weekday + 6) % 7) + shift * 7);
  const end = addDays(monday, WEEKS * 7);
  const [raids, abs, { data: seriesData }] = await Promise.all([
    raidsBetween(guild.id, zonedToUtc(monday, "00:00", tz), zonedToUtc(end, "00:00", tz)),
    absencesBetween(guild.id, monday, end),
    officer ? admin().from("raid_series").select("*").eq("guild_id", guild.id).eq("active", true).order("weekday") : Promise.resolve({ data: [] }),
  ]);
  const signups = await signupsFor(raids.map((r) => r.id));
  const series = (seriesData ?? []) as Series[];
  const days = Array.from({ length: WEEKS * 7 }, (_, i) => addDays(monday, i));
  const byDay = new Map<string, typeof raids>();
  for (const r of raids) {
    const d = zonedDate(new Date(r.starts_at), tz).date;
    byDay.set(d, [...(byDay.get(d) ?? []), r]);
  }
  return (
    <>
      <div className="head">
        <div><div className="label">Raids &amp; loot</div><h1>Raid schedule</h1></div>
        <div className="row" style={{ display: "flex", gap: 6 }}>
          <Link className="btn small" href={`?week=${shift - WEEKS}`}>Earlier</Link>
          {shift !== 0 && <Link className="btn small" href="?">This week</Link>}
          <Link className="btn small" href={`?week=${shift + WEEKS}`}>Later</Link>
        </div>
      </div>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      <p className="muted small">Times are {tz.replace(/_/g, " ")}. The weekly reset is on {WEEKDAYS[guild.reset_weekday ?? 2]}. Numbers are tanks / healers / melee / ranged signed up.</p>
      <div className="cal">
        {["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"].map((d) => <div key={d} className="cal-head">{d}</div>)}
        {days.map((d) => {
          const wd = new Date(`${d}T12:00:00Z`).getUTCDay();
          const away = awayOn(abs, d);
          return (
            <div key={d} className={`cal-day${d === today.date ? " today" : ""}${d < today.date ? " past" : ""}`}>
              <div className="cal-date">{Number(d.slice(8))}{d.slice(8) === "01" || d === monday ? ` ${new Date(`${d}T12:00:00Z`).toLocaleString("en-US", { month: "short", timeZone: "UTC" })}` : ""}
                {wd === (guild.reset_weekday ?? 2) && <span className="pill" title="Weekly raid reset">reset</span>}</div>
              {(byDay.get(d) ?? []).map((r) => {
                const list = signups.filter((s) => s.raid_id === r.id);
                const c = roleCounts(list);
                const signed = list.filter((s) => s.status === "signed").length;
                return (
                  <Link key={r.id} href={`/g/${slug}/r/${r.id}`} className={`cal-raid ${r.status}`} style={r.status === "open" ? { borderLeftColor: `hsl(${raidHue(r.title)} 60% 50%)` } : undefined}>
                    <b>{timeIn(r.starts_at, tz)}</b> {r.title}{r.split ? <span className="faint"> · {r.split}</span> : null}
                    <div className="small">{signed}/{r.size} · {c.tank}/{c.healer}/{c.melee}/{c.ranged}{r.status !== "open" ? ` · ${r.status}` : ""}</div>
                  </Link>
                );
              })}
              {away.length > 0 && <div className="faint small" title={away.map((a) => a.character).join(", ")}>{away.length} away</div>}
            </div>
          );
        })}
      </div>
      {officer && (
        <div className="grid cols-2" style={{ marginTop: 16 }}>
          <div className="card">
            <h2>Plan a raid</h2>
            <form action={createRaid} className="list">
              <input type="hidden" name="slug" value={slug} />
              <div className="row" style={{ display: "flex", gap: 8 }}>
                <input name="title" placeholder="Name, like Molten Core" required />
                <input name="instance" placeholder="Instance (optional)" />
              </div>
              <div className="row" style={{ display: "flex", gap: 8 }}>
                <input type="date" name="date" defaultValue={today.date} required />
                <input type="time" name="time" defaultValue="20:00" required />
                <input type="number" name="duration" defaultValue={180} min={30} max={600} title="Length in minutes" />
              </div>
              <div className="row" style={{ display: "flex", gap: 8 }}>
                <input name="split" placeholder="Group (optional), like Group A" />
                <input type="number" name="size" defaultValue={40} min={5} max={40} title="Raid size" />
              </div>
              <textarea name="notes" placeholder="Notes: consumables, meeting point, loot rules" rows={2} />
              <label className="small" style={{ display: "flex", gap: 8, alignItems: "center" }}>
                <input type="checkbox" name="weekly" style={{ width: "auto" }} /> Every week on this day
                <input type="number" name="weeks" defaultValue={3} min={1} max={8} style={{ width: 60 }} title="Weeks ahead to plan" /> weeks ahead
              </label>
              <button className="btn primary">Add to schedule</button>
            </form>
            {(() => {
              const conflicts = awayOn(abs, today.date);
              return conflicts.length ? <p className="muted small">Away today: {conflicts.map((a) => a.character).join(", ")}</p> : null;
            })()}
          </div>
          <div className="list">
            <div className="card">
              <h2>Weekly raids</h2>
              {series.length === 0 && <p className="muted small">None yet. Tick "Every week" when planning a raid.</p>}
              {series.map((s) => (
                <form key={s.id} action={stopSeries} className="row" style={{ borderTop: "1px solid var(--edge)", paddingTop: 8 }}>
                  <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={s.id} />
                  <span style={{ flex: 1 }}><b>{s.title}</b>{s.split ? ` · ${s.split}` : ""} <span className="muted small">{WEEKDAYS[s.weekday]}s at {s.start_time}</span></span>
                  <label className="small" style={{ display: "flex", gap: 4, alignItems: "center" }}><input type="checkbox" name="future" style={{ width: "auto" }} /> and delete planned ones</label>
                  <button className="btn small">Stop</button>
                </form>
              ))}
            </div>
            <div className="card">
              <h2>Schedule settings</h2>
              <form action={saveScheduleSettings} className="list">
                <input type="hidden" name="slug" value={slug} />
                <label className="small">Time zone <input name="timezone" defaultValue={tz} placeholder="America/New_York" /></label>
                <label className="small">Weekly reset <select name="reset" defaultValue={guild.reset_weekday ?? 2}>{WEEKDAYS.map((w, i) => <option key={i} value={i}>{w}</option>)}</select></label>
                <label className="small">Discord reminder, minutes before (0 for none) <input type="number" name="remind" defaultValue={guild.remind_minutes ?? 60} min={0} max={1440} /></label>
                <button className="btn">Save</button>
              </form>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
