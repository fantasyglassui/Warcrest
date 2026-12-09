import Link from "next/link";
import { guildFor, latestExport } from "@/lib/auth";
import { rosterMap, topHunters, DAY, nowSec } from "@/lib/guildData";
import { ago, day, when, num } from "@/lib/format";
import Name from "@/components/Name";
import NoData from "@/components/NoData";

export default async function Overview({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return (<><div className="head"><h1>{guild.name}</h1></div><NoData slug={slug} /></>);
  const e = ex.data;
  const roster = rosterMap(e);
  const now = nowSec();
  const month = now - 30 * DAY;
  const kills = e.kills.filter((k) => k.t >= month);
  const deaths = e.deaths.filter((d) => d.t >= month && d.kind === "pvp");
  const hunters = topHunters(e, month, 5);
  const upcoming = [...e.raids.map((r) => ({ ...r, kind: "Raid" })), ...e.events.map((v) => ({ ...v, kind: "Event", signups: [] }))]
    .filter((x) => x.start >= now - 3 * 3600).sort((a, b) => a.start - b.start).slice(0, 5);
  const titles = e.achievements.filter((a) => a.title).slice(0, 6);
  return (
    <>
      <div className="head">
        <div><div className="label">{guild.realm || "WoW: Forever"}</div><h1>{guild.name}</h1></div>
        <div className="muted small">Updated {ago(ex.at)} by {ex.by} ({ex.source === "app" ? "companion app" : "pasted code"})</div>
      </div>
      <div className="grid cols-4" style={{ marginBottom: 14 }}>
        <div className="card stat"><div className="n">{e.roster.length}</div><div className="k label">Members</div></div>
        <div className="card stat"><div className="n">{e.roster.filter((m) => m.online).length}</div><div className="k label">Online at upload</div></div>
        <div className="card stat"><div className="n" style={{ color: "var(--kill)" }}>{kills.length}</div><div className="k label">Kills, 30 days</div></div>
        <div className="card stat"><div className="n" style={{ color: "var(--death)" }}>{deaths.length}</div><div className="k label">PvP deaths, 30 days</div></div>
      </div>
      <div className="grid cols-2">
        <div className="card">
          <div className="head" style={{ marginBottom: 8 }}><h2>Coming up</h2><Link href={`/g/${slug}/raids`} className="small">All raids</Link></div>
          {upcoming.length === 0 && <p className="muted">Nothing planned.</p>}
          <table><tbody>
            {upcoming.map((x) => (
              <tr key={x.id}>
                <td><b>{x.title || x.kind}</b><div className="muted small">{x.kind} · {day(x.start)} {when(x.start).split(", ").pop()}</div></td>
                <td className="num muted small">{x.kind === "Raid" ? `${x.signups.filter((s) => s.status === "accept").length} coming` : ""}</td>
              </tr>
            ))}
          </tbody></table>
        </div>
        <div className="card">
          <div className="head" style={{ marginBottom: 8 }}><h2>Top head hunters</h2><span className="muted small">30 days</span></div>
          {hunters.length === 0 && <p className="muted">No kills yet this month.</p>}
          <div className="list">
            {hunters.map(([name, n], i) => (
              <div key={name}>
                <div style={{ display: "flex", justifyContent: "space-between" }}>
                  <span><span className="faint">{i + 1}</span>&nbsp; <Name name={name} cls={roster.get(name.toLowerCase())?.class} /></span><b>{n}</b>
                </div>
                <div className="bar"><i style={{ width: `${(n / hunters[0][1]) * 100}%` }} /></div>
              </div>
            ))}
          </div>
        </div>
        <div className="card">
          <div className="head" style={{ marginBottom: 8 }}><h2>Latest kills</h2><Link href={`/g/${slug}/pvp`} className="small">PvP</Link></div>
          <table><tbody>
            {e.kills.slice(0, 6).map((k, i) => (
              <tr key={i}><td><Name name={k.killingBlow} cls={roster.get(k.killingBlow.toLowerCase())?.class} /> <span className="muted">killed</span> {k.victim}<div className="muted small">{k.zone}</div></td><td className="num muted small">{ago(k.t)}</td></tr>
            ))}
          </tbody></table>
          {e.kills.length === 0 && <p className="muted">No kills yet.</p>}
        </div>
        <div className="card">
          <div className="head" style={{ marginBottom: 8 }}><h2>New titles</h2><Link href={`/g/${slug}/achievements`} className="small">Rep &amp; titles</Link></div>
          {titles.length === 0 && <p className="muted">No new titles lately.</p>}
          <table><tbody>
            {titles.map((a, i) => (
              <tr key={i}><td><Name name={a.name} cls={roster.get(a.name.toLowerCase())?.class} title={a.title} /><div className="muted small">{a.achievement}</div></td><td className="num muted small">{ago(a.t)}</td></tr>
            ))}
          </tbody></table>
        </div>
      </div>
      <p className="faint small" style={{ marginTop: 16 }}>Total guild rep: {num(e.roster.reduce((s, m) => s + m.rep, 0))}</p>
    </>
  );
}
