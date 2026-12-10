import Link from "next/link";
import { CLASSES, layoutsKnown } from "@/lib/talents";
import { className, classColor, ago } from "@/lib/format";

export const metadata = { title: "WoW: Forever talent calculator · Warcrest" };

export default async function Talents() {
  const known = await layoutsKnown();
  return (
    <main className="main" style={{ margin: "0 auto" }}>
      <div className="head"><div><div className="label">WoW: Forever</div><h1>Talent calculator</h1></div></div>
      <p className="muted">Talent trees read straight from players' games by the Warcrest add-on, so they match the live game. Pick a class.</p>
      <div className="grid cols-3">
        {CLASSES.map((c) => {
          const k = known.get(c);
          return (
            <Link key={c} href={`/talents/${c.toLowerCase()}`} className="card" style={{ display: "block" }}>
              <h2 style={{ color: classColor(c), margin: 0 }}>{className(c)}</h2>
              <div className="muted small">{k ? `Client ${k.build}, updated ${ago(k.updated)}` : "Waiting for a player's upload"}</div>
            </Link>
          );
        })}
      </div>
    </main>
  );
}
