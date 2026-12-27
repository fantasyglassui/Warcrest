import Link from "next/link";
import { guildFor, latestExport } from "@/lib/auth";
import { chapter, monthName } from "@/lib/legacy";
import NoData from "@/components/NoData";
import { NeedsNewAddon } from "@/components/Legacy";

export default async function Chronicle({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ m?: string }> }) {
  const { slug } = await params;
  const { m } = await searchParams;
  const { guild } = await guildFor(slug);
  const ex = await latestExport(guild);
  if (!ex) return <NoData slug={slug} />;
  const annals = ex.data.annals ?? [];
  const head = <div className="head"><div><div className="label">Legacy</div><h1>The Guild Chronicle</h1></div></div>;
  if (!annals.length) return <>{head}<NeedsNewAddon slug={slug} what="The Chronicle" /></>;
  const keys = annals.map((a) => a.key).reverse();
  const key = m && keys.includes(m) ? m : keys[0];
  const c = chapter(annals, key)!;
  const i = keys.indexOf(key);
  return (
    <>
      {head}
      <div className="chips" style={{ marginBottom: 14 }}>
        {keys.map((k) => <Link key={k} href={`?m=${k}`} className={`btn small${k === key ? " on" : ""}`}>{monthName(k).replace(/^(\w{3})\w*/, "$1")}</Link>)}
      </div>
      <article className="chronicle">
        <div className="pg">
          <div className="k">Chapter {c.number} · {c.month}</div>
          <h2>{c.title}</h2>
          {c.paragraphs.slice(0, 2).map((p, j) => <p key={j}>{p}</p>)}
        </div>
        <div className="pg">
          {c.paragraphs.slice(2).map((p, j) => <p key={j}>{p}</p>)}
          {c.heroes.length > 0 && <>
            <div className="k" style={{ marginTop: 18 }}>Heroes of the month</div>
            <ul>{c.heroes.map((h, j) => <li key={j}>{h.why}</li>)}</ul>
          </>}
        </div>
        <div className="foot">
          {i < keys.length - 1 ? <Link href={`?m=${keys[i + 1]}`}>← Earlier</Link> : <span />}
          <span>Chapter {c.number} of {keys.length}</span>
          {i > 0 ? <Link href={`?m=${keys[i - 1]}`}>Later →</Link> : <span />}
        </div>
      </article>
      <p className="faint small" style={{ marginTop: 10 }}>Written by Warcrest from the months the add-on keeps (the last 13 are uploaded).</p>
    </>
  );
}
