import { guildFor, latestExport } from "@/lib/auth";
import { className, num } from "@/lib/format";
import Name from "@/components/Name";
import NoData from "@/components/NoData";

const SORTS = { name: "Name", rank: "Rank", level: "Level", dkp: "DKP", rep: "Rep", seen: "Last seen" } as const;

export default async function Roster({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ q?: string; sort?: string }> }) {
  const { slug } = await params;
  const { q = "", sort = "rank" } = await searchParams;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const needle = q.toLowerCase();
  const list = ex.data.roster.filter((m) => !needle || m.name.toLowerCase().includes(needle) || m.rank.toLowerCase().includes(needle) || m.class.toLowerCase().includes(needle));
  const by: Record<string, (a: typeof list[0], b: typeof list[0]) => number> = {
    name: (a, b) => a.name.localeCompare(b.name), rank: (a, b) => a.rankIndex - b.rankIndex || a.name.localeCompare(b.name),
    level: (a, b) => b.level - a.level, dkp: (a, b) => b.dkp - a.dkp, rep: (a, b) => b.rep - a.rep,
    seen: (a, b) => Number(b.online) - Number(a.online) || a.offlineDays - b.offlineDays,
  };
  list.sort(by[sort] ?? by.rank);
  return (
    <>
      <div className="head"><div><div className="label">Guild</div><h1>Roster</h1></div><span className="muted">{ex.data.roster.length} members</span></div>
      <form className="row" style={{ marginBottom: 12 }}>
        <input name="q" defaultValue={q} placeholder="Search name, rank or class" />
        <select name="sort" defaultValue={sort}>{Object.entries(SORTS).map(([k, v]) => <option key={k} value={k}>Sort: {v}</option>)}</select>
        <button className="btn">Show</button>
      </form>
      <div className="card scroll" style={{ padding: 0 }}>
        <table>
          <thead><tr><th>Name</th><th>Class</th><th className="num">Level</th><th>Rank</th><th className="num">DKP</th><th>Rep</th><th>Last seen</th></tr></thead>
          <tbody>
            {list.map((m) => (
              <tr key={m.name}>
                <td><Name name={m.name} cls={m.class} title={m.title} />{m.main && m.main !== m.name && <div className="faint small">alt of {m.main}</div>}</td>
                <td className="muted">{className(m.class)}</td>
                <td className="num">{m.level}</td>
                <td>{m.rank}</td>
                <td className="num">{num(m.dkp)}</td>
                <td><span className="muted">{m.repRank}</span> <span className="faint small">{num(m.rep)}</span></td>
                <td className={m.online ? "good" : "muted"}>{m.online ? "Online" : m.offlineDays < 1 ? "Today" : `${Math.floor(m.offlineDays)} days ago`}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}
