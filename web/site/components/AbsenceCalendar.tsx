"use client";
import { useState } from "react";

type Day = { date: string; inMonth: boolean; away: string[]; mine: boolean; raids: string[]; past: boolean };

// Drag across days (or tap the first day, then the last) to pick when you're away.
export default function AbsenceCalendar({ days, slug, action, canAdd }: { days: Day[]; slug: string; action: (f: FormData) => void; canAdd: boolean }) {
  const [start, setStart] = useState<string | null>(null);
  const [end, setEnd] = useState<string | null>(null);
  const [dragging, setDragging] = useState(false);
  const lo = start && end ? (start < end ? start : end) : start;
  const hi = start && end ? (start < end ? end : start) : start;
  const pick = (d: string) => {
    if (!canAdd) return;
    if (!start || (start && end && !dragging)) { setStart(d); setEnd(d); return; }
    setEnd(d);
  };
  return (
    <>
      <div className="cal" onMouseLeave={() => setDragging(false)} onMouseUp={() => setDragging(false)}>
        {["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"].map((d) => <div key={d} className="cal-head">{d}</div>)}
        {days.map((d) => {
          const sel = lo && hi && d.date >= lo && d.date <= hi;
          return (
            <div key={d.date}
              className={`cal-day cal-pick${d.inMonth ? "" : " past"}${d.mine ? " away" : ""}${sel ? " sel" : ""}`}
              onMouseDown={(e) => { e.preventDefault(); if (!canAdd) return; setStart(d.date); setEnd(d.date); setDragging(true); }}
              onMouseEnter={() => { if (dragging) setEnd(d.date); }}
              onClick={(e) => { if (e.detail === 0) pick(d.date); }}
              onTouchStart={() => pick(d.date)}
              title={d.away.length ? `Away: ${d.away.join(", ")}` : undefined}>
              <div className="cal-date">{Number(d.date.slice(8))}{d.mine && <span className="pill decline">you</span>}</div>
              {d.raids.map((r, i) => <div key={i} className="cal-raid">{r}</div>)}
              {d.away.length > 0 && <div className="small muted">{d.away.length <= 3 ? d.away.join(", ") : `${d.away.length} away`}</div>}
            </div>
          );
        })}
      </div>
      {canAdd && (
        <form action={action} className="row card" style={{ marginTop: 12 }}>
          <input type="hidden" name="slug" value={slug} />
          <span className="small muted" style={{ flex: "0 0 auto" }}>{lo ? "Away" : "Drag across the days you'll be away, or pick them here:"}</span>
          <input type="date" name="from" value={lo ?? ""} onChange={(e) => { setStart(e.target.value); if (!end) setEnd(e.target.value); }} required />
          <input type="date" name="to" value={hi ?? ""} onChange={(e) => setEnd(e.target.value)} required />
          <input name="note" placeholder="Note (optional)" />
          <button className="btn primary">Save</button>
        </form>
      )}
    </>
  );
}
