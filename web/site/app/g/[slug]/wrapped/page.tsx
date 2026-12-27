import Link from "next/link";
import { guildFor, latestExport } from "@/lib/auth";
import { between, wrappedGuild, wrappedPlayer } from "@/lib/legacy";
import NoData from "@/components/NoData";
import { NeedsNewAddon, WrappedCards } from "@/components/Legacy";

export default async function Wrapped({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ year?: string; who?: string }> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const annals = ex.data.annals ?? [];
  const head = (title: string) => <div className="head"><div><div className="label">Legacy</div><h1>{title}</h1></div></div>;
  if (!annals.length) return <>{head("Guild Wrapped")}<NeedsNewAddon slug={slug} what="Guild Wrapped" /></>;
  const years = [...new Set(annals.map((a) => Number(a.key.slice(0, 4))))].sort((a, b) => b - a);
  const now = new Date();
  const fallback = now.getUTCMonth() === 0 ? now.getUTCFullYear() - 1 : now.getUTCFullYear();
  const year = years.includes(Number(sp.year)) ? Number(sp.year) : years.includes(fallback) ? fallback : years[0];
  const { players } = between(annals, `${year}-01`, `${year}-12`);
  const names = Object.keys(players).sort();
  const who = sp.who && names.find((n) => n.toLowerCase() === sp.who!.toLowerCase());
  const cards = who ? wrappedPlayer(annals, year, who) : wrappedGuild(annals, year, ex.data.guild, ex.data.renown?.level);
  return (
    <>
      <div className="head">
        <div><div className="label">Legacy</div><h1>{who ? `${who}'s ${year}` : `${year} in review`}</h1></div>
        <form className="row" style={{ display: "flex", gap: 6, flexWrap: "wrap" }}>
          {years.length > 1 && <select name="year" defaultValue={year}>{years.map((y) => <option key={y}>{y}</option>)}</select>}
          {years.length === 1 && <input type="hidden" name="year" value={year} />}
          <select name="who" defaultValue={who || ""}><option value="">The guild</option>{names.map((n) => <option key={n}>{n}</option>)}</select>
          <button className="btn small">Show</button>
        </form>
      </div>
      {who && <p style={{ marginTop: -6 }}><Link href={`?year=${year}`}>← The guild's year</Link></p>}
      <WrappedCards cards={cards} />
    </>
  );
}
