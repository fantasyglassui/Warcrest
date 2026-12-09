import Link from "next/link";
import { guildFor, atLeast } from "@/lib/auth";
import AbsenceCalendar from "@/components/AbsenceCalendar";
import { absencesBetween, awayOn, raidsBetween, zonedDate, zonedToUtc, addDays, timeIn, dateIn, materializeSeries } from "@/lib/schedule";
import { addAbsence, removeAbsence } from "../actions";

export default async function Absences({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string; m?: string }> }) {
  const { slug } = await params;
  const q = await searchParams;
  const { guild, role, user } = await guildFor(slug);
  const tz = guild.timezone || "America/New_York";
  const officer = role ? atLeast(role, "officer") : false;
  await materializeSeries(guild.id, tz);
  const today = zonedDate(new Date(), tz).date;
  const shift = Math.max(-6, Math.min(12, Number(q.m) || 0));
  const [y, mo] = today.split("-").map(Number);
  const first = new Date(Date.UTC(y, mo - 1 + shift, 1, 12)).toISOString().slice(0, 10);
  const month = new Date(`${first}T12:00:00Z`).toLocaleString("en-US", { month: "long", year: "numeric", timeZone: "UTC" });
  const start = addDays(first, -((new Date(`${first}T12:00:00Z`).getUTCDay() + 6) % 7));
  const end = addDays(start, 42);
  const [abs, raids] = await Promise.all([
    absencesBetween(guild.id, start, end),
    raidsBetween(guild.id, zonedToUtc(start, "00:00", tz), zonedToUtc(end, "00:00", tz)),
  ]);
  const days = Array.from({ length: 42 }, (_, i) => {
    const date = addDays(start, i);
    const away = awayOn(abs, date);
    return {
      date, inMonth: date.slice(0, 7) === first.slice(0, 7), past: date < today,
      away: away.map((a) => a.character), mine: away.some((a) => a.user_id === user?.id),
      raids: raids.filter((r) => r.status !== "cancelled" && zonedDate(new Date(r.starts_at), tz).date === date).map((r) => `${timeIn(r.starts_at, tz)} ${r.title}`),
    };
  });
  const upcoming = abs.filter((a) => a.to_date >= today);
  const clashes = raids.filter((r) => r.status !== "cancelled" && new Date(r.starts_at).getTime() > Date.now())
    .map((r) => ({ r, away: awayOn(abs, zonedDate(new Date(r.starts_at), tz).date) })).filter((x) => x.away.length);
  return (
    <>
      <div className="head">
        <div><div className="label">Guild</div><h1>Absences</h1></div>
        <div className="row" style={{ display: "flex", gap: 6, alignItems: "center" }}>
          <Link className="btn small" href={`?m=${shift - 1}`}>‹</Link><b style={{ minWidth: 140, textAlign: "center" }}>{month}</b><Link className="btn small" href={`?m=${shift + 1}`}>›</Link>
        </div>
      </div>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      <AbsenceCalendar days={days} slug={slug} action={addAbsence} canAdd={Boolean(role)} />
      <div className="grid cols-2" style={{ marginTop: 14 }}>
        {officer && (
          <div className="card">
            <h2>Raids with people away</h2>
            {clashes.length === 0 && <p className="muted small">No planned raid clashes with an absence this month.</p>}
            {clashes.map(({ r, away }) => (
              <p key={r.id} className="small"><Link href={`/g/${slug}/r/${r.id}`}><b>{r.title}</b></Link> <span className="muted">{dateIn(r.starts_at, tz)}</span>: {away.map((a) => a.character).join(", ")}</p>
            ))}
          </div>
        )}
        <div className="card">
          <h2>Who's away</h2>
          <table><tbody>
            {upcoming.map((a) => (
              <tr key={a.id}><td><b>{a.character}</b></td><td className="muted small">{a.from_date === a.to_date ? a.from_date : `${a.from_date} to ${a.to_date}`}</td><td className="muted small">{a.note}</td>
                <td className="num">{role && (role !== "member" || a.user_id === user?.id) && (
                  <form action={removeAbsence}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={a.id} /><button className="btn small">Remove</button></form>)}</td></tr>
            ))}
          </tbody></table>
          {upcoming.length === 0 && <p className="muted small">Nobody's away.</p>}
        </div>
      </div>
    </>
  );
}
