import Link from "next/link";
import type { Card } from "@/lib/legacy";

// An upload from before 6.5 has no Annals: say how to get them.
export function NeedsNewAddon({ slug, what }: { slug: string; what: string }) {
  return (
    <div className="card">
      <h2>Nothing here yet</h2>
      <p className="muted">{what} comes from Warcrest 6.5 or newer. Once someone with 6.5 uploads (<code>/wc export</code> on the <Link href={`/g/${slug}/upload`}>Upload</Link> page, or the companion app), it shows up here.</p>
    </div>
  );
}

const TONE: Record<Card["tone"], string> = {
  accent: "var(--accent)", good: "var(--good)", bad: "var(--bad)", gold: "#e8c15a", raid: "#3d8bff", event: "#2fd3c3",
};

export function WrappedCards({ cards }: { cards: Card[] }) {
  return (
    <div className="wcards">
      {cards.map((c, i) => (
        <div key={i} className="wcard" style={{ ["--tone" as string]: TONE[c.tone] }}>
          <div className="k">{c.kicker}</div>
          <div className="big">{c.big}</div>
          <div className="t">{c.text.split("\n").map((l, j) => <div key={j}>{l}</div>)}</div>
        </div>
      ))}
    </div>
  );
}
