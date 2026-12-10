import Link from "next/link";
import { notFound } from "next/navigation";
import { CLASSES, layoutFor } from "@/lib/talents";
import { spellIconsFor } from "@/lib/armory";
import { decodeRanks } from "@/lib/talentRules";
import { className, ago } from "@/lib/format";
import TalentCalc from "@/components/TalentCalc";

export default async function ClassTalents({ params, searchParams }: { params: Promise<{ class: string }>; searchParams: Promise<{ b?: string; who?: string }> }) {
  const { class: c } = await params;
  const sp = await searchParams;
  const cls = c.toUpperCase();
  if (!CLASSES.includes(cls)) notFound();
  const found = await layoutFor(cls);
  const icons = found ? await spellIconsFor(found.layout.nodes.map((n) => n.spell ?? 0)) : new Map<number, string>();
  return (
    <main className="main" style={{ margin: "0 auto" }}>
      <div className="head">
        <div><div className="label"><Link href="/talents">Talent calculator</Link></div><h1>{className(cls)} talents</h1></div>
      </div>
      {!found && (
        <div className="card"><p className="muted">No {className(cls)} has uploaded their tree yet. It arrives with the next <code>/wc export</code> from a {className(cls)} running Warcrest 5.6 or later, read straight from their game.</p></div>
      )}
      {found && (
        <div className="card">
          <TalentCalc layout={found.layout} icons={Object.fromEntries(icons)} initial={decodeRanks(sp.b)} title={sp.who ? `${sp.who.slice(0, 40)}'s build` : undefined} />
          <p className="faint small" style={{ marginTop: 10 }}>From the game itself (client {found.layout.build}), uploaded {ago(found.updated)}. It updates whenever a {className(cls)} with Warcrest uploads after a patch.</p>
        </div>
      )}
    </main>
  );
}
