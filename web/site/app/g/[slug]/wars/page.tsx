import { guildFor, latestExport } from "@/lib/auth";
import { when } from "@/lib/format";
import Name from "@/components/Name";
import NoData from "@/components/NoData";
import { NeedsNewAddon } from "@/components/Legacy";

export default async function Wars({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const wars = ex.data.wars;
  const head = <div className="head"><div><div className="label">PvP</div><h1>Guild wars</h1></div></div>;
  if (!wars) return <>{head}<NeedsNewAddon slug={slug} what="War campaigns" /></>;
  const cls = new Map(ex.data.roster.map((m) => [m.name.toLowerCase(), m.class]));
  const now = Date.now() / 1000;
  return (
    <>
      {head}
      {wars.length === 0 && <div className="card"><p className="muted" style={{ margin: 0 }}>No wars yet. Officers declare one in game: PvP &gt; War campaigns, for a week, two weeks or a month.</p></div>}
      <div className="grid cols-2">
        {wars.map((w, i) => {
          const live = !w.result && w.to > now;
          return (
            <div key={i} className="card war">
              <div className="ph"><h2 style={{ color: "#ff8c3a" }}>&lt;{w.guild}&gt;</h2>
                <span className={`tag ${w.result === "won" ? "good" : w.result === "lost" ? "bad" : "warn"}`}>{live ? "Running" : w.result === "won" ? "Won" : w.result === "lost" ? "Lost" : "Even"}</span></div>
              <div className="score"><b className={w.us >= w.them ? "good" : ""}>{w.us}</b><span className="faint"> – </span><b className={w.them > w.us ? "bad" : ""}>{w.them}</b></div>
              <div className="muted small" style={{ marginBottom: 10 }}>{when(w.from)} to {when(w.to)}{w.by ? ` · declared by ${w.by}` : ""}{live ? ` · ${Math.max(1, Math.ceil((w.to - now) / 86400))} days left` : ""}</div>
              <div className="grid cols-2" style={{ gap: 12 }}>
                <div><div className="label">Our top fighters</div>{w.top.length === 0 ? <p className="muted small">None yet.</p> : <table><tbody>{w.top.map((t) => <tr key={t.name}><td><Name name={t.name} cls={cls.get(t.name.toLowerCase())} /></td><td className="num">{t.n}</td></tr>)}</tbody></table>}</div>
                <div><div className="label">Their top killers</div>{w.theirTop.length === 0 ? <p className="muted small">None yet.</p> : <table><tbody>{w.theirTop.map((t) => <tr key={t.name}><td>{t.name}</td><td className="num">{t.n}</td></tr>)}</tbody></table>}</div>
              </div>
            </div>);
        })}
      </div>
    </>
  );
}
