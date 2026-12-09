import Link from "next/link";
import { admin } from "@/lib/supabase/admin";
import { className } from "@/lib/format";
import PublicHead from "@/components/PublicHead";

type G = { slug: string; name: string; faction: string; pitch: string; raid_times: string; wanted: Record<string, string>; language: string; region: string };

export default async function Finder({ searchParams }: { searchParams: Promise<{ class?: string; faction?: string; region?: string }> }) {
  const q = await searchParams;
  let query = admin().from("guilds").select("slug, name, faction, pitch, raid_times, wanted, language, region").eq("listed", true).order("name");
  if (q.faction) query = query.eq("faction", q.faction);
  if (q.region === "us" || q.region === "eu") query = query.eq("region", q.region);
  const { data } = await query;
  const list = ((data ?? []) as G[]).filter((g) => !q.class || g.wanted?.[q.class]);
  return (
    <main className="main" style={{ margin: "0 auto" }}>
      <PublicHead label="WoW: Forever" title="Guild finder" />
      <form className="row card" style={{ marginBottom: 14 }}>
        <select name="class" defaultValue={q.class ?? ""}><option value="">Any class</option>{["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"].map((c) => <option key={c} value={c}>{className(c)}</option>)}</select>
        <select name="faction" defaultValue={q.faction ?? ""}><option value="">Any faction</option><option>Alliance</option><option>Horde</option></select>
        <select name="region" defaultValue={q.region ?? ""}><option value="">Any region</option><option value="us">Americas</option><option value="eu">Europe</option></select>
        <button className="btn">Find</button>
      </form>
      <div className="grid cols-2">
        {list.map((g) => (
          <Link key={g.slug} href={`/finder/${g.slug}`} className="card" style={{ color: "inherit" }}>
            <h2>{g.name}</h2>
            <div className="muted small">{[g.faction, g.region === "eu" ? "Europe" : "Americas", g.language, g.raid_times].filter(Boolean).join(" · ")}</div>
            <p className="small">{g.pitch.slice(0, 220)}{g.pitch.length > 220 ? "…" : ""}</p>
            <div className="small">{Object.entries(g.wanted ?? {}).map(([c, v]) => <span key={c} className={`pill ${v === "high" ? "accept" : v === "medium" ? "tentative" : ""}`} style={{ marginRight: 4 }}>{className(c)}</span>)}</div>
          </Link>
        ))}
        {list.length === 0 && <p className="muted">No guilds match. Guild officers can list theirs from their guild's Recruiting page.</p>}
      </div>
    </main>
  );
}
