import { guildFor, latestExport } from "@/lib/auth";
import { day, when } from "@/lib/format";
import { nowSec } from "@/lib/guildData";
import NoData from "@/components/NoData";

export default async function Events({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const list = ex.data.events.filter((e) => e.start + e.mins * 60 >= nowSec()).sort((a, b) => a.start - b.start);
  return (
    <>
      <div className="head"><div><div className="label">Guild</div><h1>Events</h1></div><span className="muted small">Make events in game: Events tab</span></div>
      {list.length === 0 && <div className="card"><p className="muted">No events coming up.</p></div>}
      <div className="list">
        {list.map((e) => {
          const going = e.going.filter((g) => g.status === "going");
          return (
            <div className="card" key={e.id}>
              <div className="head" style={{ marginBottom: 4 }}><h2>{e.title}</h2><span className="pill">{e.type}</span></div>
              <div className="muted small">{day(e.start)}, {when(e.start).split(", ").pop()} · {e.mins} min · by {e.by}</div>
              {e.notes && <p className="small">{e.notes}</p>}
              <div className="small"><b>{going.length} going</b>{going.length > 0 && <span className="muted">: {going.map((g) => g.name).join(", ")}</span>}</div>
            </div>
          );
        })}
      </div>
    </>
  );
}
