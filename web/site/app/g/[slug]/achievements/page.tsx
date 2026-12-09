import { guildFor, latestExport } from "@/lib/auth";
import { ago, num } from "@/lib/format";
import Name from "@/components/Name";
import NoData from "@/components/NoData";

export default async function RepTitles({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const e = ex.data;
  const cls = new Map(e.roster.map((m) => [m.name.toLowerCase(), m.class]));
  const rep = [...e.roster].sort((a, b) => b.rep - a.rep).slice(0, 25);
  const titled = e.roster.filter((m) => m.title).sort((a, b) => a.name.localeCompare(b.name));
  return (
    <>
      <div className="head"><div><div className="label">PvP &amp; glory</div><h1>Rep &amp; titles</h1></div></div>
      <div className="grid cols-2" style={{ marginBottom: 14 }}>
        <div className="card">
          <h2>Guild rep</h2>
          <table><thead><tr><th>#</th><th>Name</th><th>Rank</th><th className="num">Rep</th></tr></thead><tbody>
            {rep.map((m, i) => <tr key={m.name}><td className="faint">{i + 1}</td><td><Name name={m.name} cls={m.class} /></td><td className="muted">{m.repRank}</td><td className="num">{num(m.rep)}</td></tr>)}
          </tbody></table>
        </div>
        <div className="card">
          <h2>Titles shown</h2>
          {titled.length === 0 && <p className="muted">Nobody shows a title yet.</p>}
          <table><tbody>{titled.map((m) => <tr key={m.name}><td><Name name={m.name} cls={m.class} title={m.title} /></td></tr>)}</tbody></table>
        </div>
      </div>
      <div className="card">
        <h2>Recent achievements</h2>
        <table><thead><tr><th>Who</th><th>Achievement</th><th>Title</th><th className="num">When</th></tr></thead><tbody>
          {e.achievements.slice(0, 80).map((a, i) => <tr key={i}><td><Name name={a.name} cls={cls.get(a.name.toLowerCase())} /></td><td>{a.achievement}</td><td className="muted">{a.title ?? ""}</td><td className="num muted small">{ago(a.t)}</td></tr>)}
        </tbody></table>
      </div>
    </>
  );
}
