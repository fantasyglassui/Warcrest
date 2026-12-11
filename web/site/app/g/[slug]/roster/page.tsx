import { admin } from "@/lib/supabase/admin";
import Link from "next/link";
import { guildFor, latestExport } from "@/lib/auth";
import { className, num, ago } from "@/lib/format";
import { characterSlug } from "@/lib/blizzard";
import { syncRoster, blizzardRoster } from "@/lib/characters";
import Name from "@/components/Name";
import NoData from "@/components/NoData";

const SORTS = { name: "Name", rank: "Rank", level: "Level", dkp: "DKP", rep: "Rep", seen: "Last seen" } as const;

const charLink = (slug: string, name: string, surname?: string) => `/g/${slug}/c/${encodeURIComponent(characterSlug(surname ? `${name}-${surname}` : name))}`;

export default async function Roster({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ q?: string; sort?: string; mine?: string }> }) {
  const { slug } = await params;
  const { q = "", sort = "rank", mine: mineOnly } = await searchParams;
  const { guild, user } = await guildFor(slug);
  await syncRoster(guild);
  const [ex, bz] = await Promise.all([latestExport(guild), blizzardRoster(guild.id)]);
  const needle = q.toLowerCase();

  // No add-on upload yet: show Blizzard's roster.
  if (!ex) {
    if (!bz) return <NoData slug={slug} />;
    const list = bz.members.filter((m) => !needle || m.name.toLowerCase().includes(needle) || m.class.toLowerCase().includes(needle))
      .sort(sort === "level" ? (a, b) => b.level - a.level : sort === "name" ? (a, b) => a.name.localeCompare(b.name) : (a, b) => a.rank - b.rank || a.name.localeCompare(b.name));
    return (
      <>
        <div className="head"><div><div className="label">Guild</div><h1>Roster</h1></div><span className="muted">{bz.members.length} members · from Blizzard {ago(bz.fetched_at)}</span></div>
        <p className="notice">This roster is from Blizzard's armory. Upload from the add-on (<code>/wc export</code>) for DKP, rep, titles and who's online.</p>
        <form className="row" style={{ margin: "12px 0" }}>
          <input name="q" defaultValue={q} placeholder="Search name or class" />
          <select name="sort" defaultValue={sort}><option value="rank">Sort: Rank</option><option value="name">Sort: Name</option><option value="level">Sort: Level</option></select>
          <button className="btn">Show</button>
        </form>
        <div className="card scroll" style={{ padding: 0 }}>
          <table>
            <thead><tr><th>Name</th><th>Class</th><th className="num">Level</th><th className="num">Rank</th></tr></thead>
            <tbody>{list.map((m) => (
              <tr key={m.slug}>
                <td><Link href={`/g/${slug}/c/${encodeURIComponent(m.slug)}`}><Name name={m.name} cls={m.class} /></Link></td>
                <td className="muted">{className(m.class)}</td><td className="num">{m.level}</td><td className="num">{m.rank === 0 ? "Guild Master" : m.rank}</td>
              </tr>))}
            </tbody>
          </table>
        </div>
      </>
    );
  }

  // "My characters": the ones linked to you (Battle.net or typed in) and your main here.
  const myNames = new Set<string>();
  if (user && mineOnly) {
    const db = admin();
    const [{ data: chars }, { data: me }] = await Promise.all([
      db.from("characters").select("name").eq("user_id", user.id),
      db.from("guild_members").select("character").eq("guild_id", guild.id).eq("user_id", user.id).maybeSingle<{ character: string }>(),
    ]);
    for (const c of chars ?? []) myNames.add(String(c.name).split(" ")[0].split("-")[0].toLowerCase());
    if (me?.character) myNames.add(me.character.split(" ")[0].toLowerCase());
  }
  const list = ex.data.roster.filter((m) => (!mineOnly || !user || myNames.has(m.name.split(" ")[0].toLowerCase()))
    && (!needle || m.name.toLowerCase().includes(needle) || m.rank.toLowerCase().includes(needle) || m.class.toLowerCase().includes(needle)));
  const by: Record<string, (a: typeof list[0], b: typeof list[0]) => number> = {
    name: (a, b) => a.name.localeCompare(b.name), rank: (a, b) => a.rankIndex - b.rankIndex || a.name.localeCompare(b.name),
    level: (a, b) => b.level - a.level, dkp: (a, b) => b.dkp - a.dkp, rep: (a, b) => b.rep - a.rep,
    seen: (a, b) => Number(b.online) - Number(a.online) || a.offlineDays - b.offlineDays,
  };
  list.sort(by[sort] ?? by.rank);
  // Blizzard knows some members the last upload doesn't (joined since, or the uploader's roster was filtered).
  const known = new Set(ex.data.roster.map((m) => characterSlug(m.surname ? `${m.name}-${m.surname}` : m.name)));
  const extra = (bz?.members ?? []).filter((m) => !known.has(m.slug) && !known.has(m.slug.split("-")[0]));
  // Raid attendance comes with exports from add-on 5.5.2 on.
  const att = typeof ex.data.nights30 === "number" && ex.data.nights30 > 0;
  return (
    <>
      <div className="head"><div><div className="label">Guild</div><h1>Roster</h1></div>
        <div style={{ display: "flex", gap: 12, alignItems: "center", flexWrap: "wrap" }}>
          <span className="muted">{ex.data.roster.length} members</span>
          {user && <nav className="seg" aria-label="Whose characters">
            <Link href={`/g/${slug}/roster?mine=1${sort !== "rank" ? `&sort=${sort}` : ""}`} className={mineOnly ? "on" : undefined}>My characters</Link>
            <Link href={`/g/${slug}/roster${sort !== "rank" ? `?sort=${sort}` : ""}`} className={mineOnly ? undefined : "on"}>Whole guild</Link>
          </nav>}
        </div>
      </div>
      {mineOnly && list.length === 0 && <p className="notice">None of your characters are on the last upload. Add them on <Link href="/me">your page</Link>.</p>}
      <form className="row" style={{ marginBottom: 12 }}>
        {mineOnly && <input type="hidden" name="mine" value="1" />}
        <input name="q" defaultValue={q} placeholder="Search name, rank or class" />
        <select name="sort" defaultValue={sort}>{Object.entries(SORTS).map(([k, v]) => <option key={k} value={k}>Sort: {v}</option>)}</select>
        <button className="btn">Show</button>
      </form>
      <div className="card scroll" style={{ padding: 0 }}>
        <table>
          <thead><tr><th>Name</th><th>Class</th><th className="num">Level</th><th>Rank</th><th className="num">DKP</th><th>Rep</th>
            {att && <th className="num" title="Raid nights attended in the last 30 days, from the add-on">Raids (30 days)</th>}<th>Last seen</th></tr></thead>
          <tbody>
            {list.map((m) => (
              <tr key={m.name}>
                <td><Link href={charLink(slug, m.name, m.surname)}><Name name={m.name} cls={m.class} title={m.title} /></Link>{m.main && m.main !== m.name && <div className="faint small">alt of {m.main}</div>}</td>
                <td className="muted">{className(m.class)}</td>
                <td className="num">{m.level}</td>
                <td>{m.rank}</td>
                <td className="num">{num(m.dkp)}</td>
                <td><span className="muted">{m.repRank}</span> <span className="faint small">{num(m.rep)}</span></td>
                {att && <td className="num">{m.nights30 ?? 0}<span className="faint small">/{ex.data.nights30}</span></td>}
                <td className={m.online ? "good" : "muted"}>{m.online ? "Online" : m.offlineDays < 1 ? "Today" : `${Math.floor(m.offlineDays)} days ago`}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {extra.length > 0 && (
        <div className="card" style={{ marginTop: 14 }}>
          <h2>Also on Blizzard's roster</h2>
          <p className="muted small">In the guild on the armory but not in the last upload.</p>
          <p>{extra.map((m, i) => <span key={m.slug}>{i > 0 && ", "}<Link href={`/g/${slug}/c/${encodeURIComponent(m.slug)}`}><Name name={m.name} cls={m.class} /></Link></span>)}</p>
        </div>
      )}
    </>
  );
}
