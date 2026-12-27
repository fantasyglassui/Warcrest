import Link from "next/link";
import { guildFor, latestExport } from "@/lib/auth";
import { seasonBoards, seasonsKept, seasonOfKey, num } from "@/lib/legacy";
import Name from "@/components/Name";
import NoData from "@/components/NoData";
import { NeedsNewAddon } from "@/components/Legacy";

export default async function Seasons({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ s?: string }> }) {
  const { slug } = await params;
  const { s: pick } = await searchParams;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const annals = ex.data.annals ?? [];
  if (!annals.length) return <><div className="head"><div><div className="label">Legacy</div><h1>Seasons</h1></div></div><NeedsNewAddon slug={slug} what="Seasons" /></>;
  const kept = seasonsKept(annals);
  const now = new Date();
  const nowKey = `${now.getUTCFullYear()}-${String(now.getUTCMonth() + 1).padStart(2, "0")}`;
  const current = seasonOfKey(nowKey);
  const s = kept.find((k) => k.first === pick) ?? kept.find((k) => k.first === current.first) ?? kept[0];
  const boards = seasonBoards(annals, s.first, s.last);
  const cls = new Map(ex.data.roster.map((m) => [m.name.toLowerCase(), m.class]));
  const live = s.first === current.first;
  return (
    <>
      <div className="head">
        <div><div className="label">Legacy · {s.label}{live ? " · running" : ""}</div><h1>{s.n >= 1 ? s.name : live ? "Preseason" : `Before Season 1: ${s.label}`}</h1></div>
        <div style={{ display: "flex", gap: 6, flexWrap: "wrap" }}>
          {kept.map((k) => <Link key={k.first} href={`?s=${k.first}`} className={`btn small${k.first === s.first ? " on" : ""}`}>{k.n >= 1 ? k.name : k.label}</Link>)}
        </div>
      </div>
      {current.n < 1 && <p className="notice" style={{ marginBottom: 14 }}>Season 1 starts on January 1, 2027. Until then the boards count the preseason.</p>}
      <div className="grid cols-4">
        {boards.map((b) => (
          <div key={b.key} className="card">
            <h2 style={{ marginBottom: 2 }}>{b.label}</h2>
            <div className="label" style={{ marginBottom: 8 }}>{b.unit}</div>
            {b.rows.length === 0 && <p className="muted small">Nobody yet.</p>}
            <table><tbody>{b.rows.map((r, i) => (
              <tr key={r.name}><td className={i < 3 ? "accent" : "faint"} style={{ width: 22 }}>{i + 1}</td><td><Name name={r.name} cls={cls.get(r.name.toLowerCase())} /></td><td className="num">{num(r.n)}</td></tr>
            ))}</tbody></table>
          </div>
        ))}
      </div>
      <p className="faint small" style={{ marginTop: 10 }}>Three months each, from January 1, 2027. Topping a board earns the title Season Champion in game.</p>
    </>
  );
}
