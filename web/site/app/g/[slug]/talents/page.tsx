import Link from "next/link";
import { guildFor, latestExport } from "@/lib/auth";
import { className, classColor, when } from "@/lib/format";
import { encodeRanks } from "@/lib/talentRules";
import type { TalentBuild } from "@/lib/exportCode";
import NoData from "@/components/NoData";

const ROLE: Record<string, string> = { tank: "Tank", healer: "Healer", dps: "DPS", pvp: "PvP" };
const specOf = (b: TalentBuild) => { const i = b.split.indexOf(Math.max(...b.split, 0)); return b.trees[i] ?? ""; };
const calcLink = (b: TalentBuild, who: string) =>
  `/talents/${b.class.toLowerCase()}?b=${encodeRanks(Object.fromEntries(Object.entries(b.ranks).map(([k, v]) => [Number(k), v])))}&who=${encodeURIComponent(who)}`;
// Points in the guild's build that this build doesn't have.
function off(have: TalentBuild, want: TalentBuild) {
  let n = 0;
  for (const [id, r] of Object.entries(want.ranks)) n += Math.max(0, r - (have.ranks[id] ?? 0));
  return n;
}

export default async function GuildTalents({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  const t = ex?.data.talents;
  if (!t) return (<><div className="head"><div><div className="label">Guild</div><h1>Talents</h1></div></div><NoData slug={slug} /></>);
  const builds = [...t.builds].sort((a, b) => a.class.localeCompare(b.class) || a.name.localeCompare(b.name));
  return (
    <>
      <div className="head">
        <div><div className="label">Guild</div><h1>Talents</h1></div>
        <Link className="btn small" href="/talents">Talent calculator</Link>
      </div>
      <div className="card" style={{ marginBottom: 14 }}>
        <h2>The guild's builds</h2>
        {t.guild.length === 0 && <p className="muted small">None yet. Officers set them in game, in Guild &gt; Talents: pick a guildmate's build and click Make guild build.</p>}
        <table><tbody>{t.guild.map((g, i) => (
          <tr key={i}>
            <td><b style={{ color: classColor(g.class) }}>{className(g.class)}</b> <span className="pill">{ROLE[g.role] ?? g.role}</span></td>
            <td>{specOf(g)} <span className="muted small">{g.split.join(" / ")}</span>{g.note ? <div className="muted small">{g.note}</div> : null}</td>
            <td className="small muted">{g.name}'s build, set by {g.by}</td>
            <td className="num"><Link className="btn small" href={calcLink(g, `${className(g.class)} ${ROLE[g.role] ?? ""}`)}>View</Link></td>
            <td className="num">{g.import ? <input readOnly defaultValue={g.import} title="The game's import string: in the talent window, click Import and paste it" style={{ width: 150 }} /> : null}</td>
          </tr>))}</tbody></table>
      </div>
      <div className="card scroll" style={{ padding: 0 }}>
        <table>
          <thead><tr><th>Name</th><th>Spec</th><th>Points</th><th>Guild build</th><th>Updated</th><th></th></tr></thead>
          <tbody>{builds.map((b) => {
            const mine = t.guild.filter((g) => g.class === b.class).map((g) => ({ g, d: off(b, g) })).sort((x, y) => x.d - y.d)[0];
            return (
              <tr key={b.name}>
                <td><b style={{ color: classColor(b.class) }}>{b.name}</b></td>
                <td>{specOf(b) || className(b.class)}</td>
                <td className="muted">{b.split.join(" / ")}</td>
                <td className="small">{!mine ? <span className="faint">–</span> : mine.d === 0 ? <span className="good">Matches {ROLE[mine.g.role]}</span> : <span className="warn">{mine.d} points off {ROLE[mine.g.role]}</span>}</td>
                <td className="muted small">{b.t ? when(b.t) : ""}</td>
                <td className="num"><Link className="btn small" href={calcLink(b, b.name)}>View</Link></td>
              </tr>
            );
          })}</tbody>
        </table>
        {builds.length === 0 && <p className="muted" style={{ padding: 14 }}>No builds in the last upload. Talents come from guildmates' Warcrest when they log in.</p>}
      </div>
    </>
  );
}
