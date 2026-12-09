import { guildFor, latestExport } from "@/lib/auth";
import { rosterMap, topHunters, deathCounts, DAY, nowSec } from "@/lib/guildData";
import { when } from "@/lib/format";
import Name from "@/components/Name";
import NoData from "@/components/NoData";

const PERIODS = { "7": "7 days", "30": "30 days" } as const;

export default async function PvP({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ days?: string }> }) {
  const { slug } = await params;
  const { days = "30" } = await searchParams;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const e = ex.data;
  const roster = rosterMap(e);
  const since = nowSec() - (days === "7" ? 7 : 30) * DAY;
  const board = topHunters(e, since, 15);
  const deaths = deathCounts(e, since);
  const kills = e.kills.filter((k) => k.t >= since);
  const battles = e.battles.filter((b) => b.from >= since);
  const cls = (n: string) => roster.get(n.toLowerCase())?.class;
  return (
    <>
      <div className="head">
        <div><div className="label">PvP &amp; glory</div><h1>PvP</h1></div>
        <div className="row" style={{ display: "flex", gap: 6 }}>
          {Object.entries(PERIODS).map(([k, v]) => <a key={k} className={`btn small${days === k ? " on" : ""}`} href={`?days=${k}`}>{v}</a>)}
        </div>
      </div>
      <div className="grid cols-2" style={{ marginBottom: 14 }}>
        <div className="card">
          <h2>Top head hunters</h2>
          <table><thead><tr><th>#</th><th>Name</th><th className="num">Kills</th><th className="num">K/D</th></tr></thead><tbody>
            {board.map(([n, c], i) => (
              <tr key={n}><td className="faint">{i + 1}</td><td><Name name={n} cls={cls(n)} /></td><td className="num"><b>{c}</b></td><td className="num muted">{(c / Math.max(1, deaths.get(n) ?? 0)).toFixed(1)}</td></tr>
            ))}
          </tbody></table>
          {board.length === 0 && <p className="muted">No kills in this period.</p>}
        </div>
        <div className="card">
          <h2>Battles</h2>
          <table><thead><tr><th>Where</th><th className="num">Score</th><th>Result</th></tr></thead><tbody>
            {battles.map((b, i) => (
              <tr key={i}>
                <td><b>{b.zone}</b><div className="muted small">{when(b.from)} · {Math.max(1, Math.round((b.to - b.from) / 60))} min{b.top ? ` · top: ${b.top}` : ""}</div><div className="faint small">{b.guilds}</div></td>
                <td className="num">{b.ourKills} - {b.theirKills}</td>
                <td className={b.result === "won" ? "good" : b.result === "lost" ? "bad" : "muted"}>{b.result === "won" ? "Won" : b.result === "lost" ? "Lost" : "Even"}</td>
              </tr>
            ))}
          </tbody></table>
          {battles.length === 0 && <p className="muted">No battles in this period.</p>}
        </div>
      </div>
      <div className="grid cols-2">
        <div className="card scroll">
          <h2>Kills</h2>
          <table><thead><tr><th>Killer</th><th>Victim</th><th>Where</th><th className="num">When</th></tr></thead><tbody>
            {kills.slice(0, 100).map((k, i) => (
              <tr key={i}><td><Name name={k.killingBlow} cls={cls(k.killingBlow)} />{k.killers.length > 1 && <div className="faint small">with {k.killers.filter((x) => x !== k.killingBlow).join(", ")}</div>}</td>
                <td>{k.victim}{k.guild && <div className="faint small">&lt;{k.guild}&gt;</div>}</td><td className="muted small">{k.zone}</td><td className="num muted small">{when(k.t)}</td></tr>
            ))}
          </tbody></table>
        </div>
        <div className="card scroll">
          <h2>Guild deaths</h2>
          <table><thead><tr><th>Who</th><th>Killed by</th><th>Where</th><th className="num">When</th></tr></thead><tbody>
            {e.deaths.filter((d) => d.t >= since).slice(0, 100).map((d, i) => (
              <tr key={i}><td><Name name={d.who} cls={cls(d.who)} /></td><td>{d.killer || <span className="muted">{d.sub || d.kind}</span>}</td><td className="muted small">{d.zone}</td><td className="num muted small">{when(d.t)}</td></tr>
            ))}
          </tbody></table>
        </div>
      </div>
    </>
  );
}
