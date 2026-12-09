import { guildFor, latestExport } from "@/lib/auth";
import { num } from "@/lib/format";
import Name from "@/components/Name";
import NoData from "@/components/NoData";

export default async function DKP({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ q?: string }> }) {
  const { slug } = await params;
  const { q = "" } = await searchParams;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const needle = q.toLowerCase();
  const mains = ex.data.roster.filter((m) => m.main === m.name && (!needle || m.name.toLowerCase().includes(needle)))
    .sort((a, b) => b.dkp - a.dkp || a.name.localeCompare(b.name));
  const top = Math.max(1, ...mains.map((m) => m.dkp));
  return (
    <>
      <div className="head"><div><div className="label">Raids &amp; loot</div><h1>DKP</h1></div><span className="muted small">Alts share their main's DKP</span></div>
      <form className="row" style={{ marginBottom: 12 }}><input name="q" defaultValue={q} placeholder="Find a name" /><button className="btn">Find</button></form>
      <div className="card scroll" style={{ padding: 0 }}>
        <table>
          <thead><tr><th className="num">#</th><th>Name</th><th style={{ width: "40%" }}></th><th className="num">DKP</th></tr></thead>
          <tbody>
            {mains.map((m, i) => (
              <tr key={m.name}>
                <td className="num faint">{i + 1}</td>
                <td><Name name={m.name} cls={m.class} /></td>
                <td><div className="bar"><i style={{ width: `${Math.max(0, (m.dkp / top) * 100)}%` }} /></div></td>
                <td className="num"><b>{num(m.dkp)}</b></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}
