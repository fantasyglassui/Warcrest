import { notFound } from "next/navigation";
import { admin } from "@/lib/supabase/admin";
import { currentUser } from "@/lib/auth";
import { className } from "@/lib/format";
import { ALL_SPECS } from "@/lib/loot";
import PublicHead from "@/components/PublicHead";
import { apply } from "../../community-actions";

export default async function GuildListing({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const { data: g } = await admin().from("guilds").select("id, slug, name, faction, pitch, raid_times, wanted, language, region, discord_invite, listed").eq("slug", slug).maybeSingle();
  if (!g || !g.listed) notFound();
  const user = await currentUser();
  const { count } = await admin().from("guild_members").select("user_id", { count: "exact", head: true }).eq("guild_id", g.id);
  return (
    <main className="main" style={{ margin: "0 auto", maxWidth: 900 }}>
      <PublicHead label="Guild finder" title={g.name} />
      {sp.ok && <p className="notice">{sp.ok}</p>}
      {sp.error && <p className="notice error">{sp.error}</p>}
      <div className="card" style={{ marginBottom: 14 }}>
        <div className="muted small">{[g.faction, g.region === "eu" ? "Europe" : "Americas", g.language, g.raid_times, `${count ?? 0} members on the site`].filter(Boolean).join(" · ")}</div>
        <p style={{ whiteSpace: "pre-wrap" }}>{g.pitch}</p>
        <div className="small"><b>Looking for:</b> {Object.entries((g.wanted ?? {}) as Record<string, string>).map(([c, v]) => `${className(c)} (${v})`).join(", ") || "anyone good"}</div>
        {g.discord_invite && <p><a className="btn small" href={g.discord_invite} target="_blank" rel="noopener noreferrer">Their Discord</a></p>}
      </div>
      <div className="card">
        <h2>Apply</h2>
        {!user ? <p><a className="btn primary" href={`/login?next=${encodeURIComponent(`/finder/${slug}`)}`}>Sign in with Discord to apply</a></p> : (
          <form action={apply} className="list">
            <input type="hidden" name="slug" value={slug} />
            <div className="row" style={{ display: "flex", gap: 8 }}>
              <input name="character" placeholder="Character (first name and surname)" required />
              <input type="number" name="level" placeholder="Level" min={1} max={60} style={{ flex: "0 0 90px" }} />
            </div>
            <div className="row" style={{ display: "flex", gap: 8 }}>
              <select name="class" defaultValue=""><option value="">Class</option>{["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"].map((c) => <option key={c} value={c}>{className(c)}</option>)}</select>
              <select name="spec" defaultValue=""><option value="">Spec</option>{ALL_SPECS.map((s) => <option key={s}>{s}</option>)}</select>
            </div>
            <textarea name="about" rows={3} placeholder="About you and what you want from a guild" />
            <textarea name="experience" rows={2} placeholder="Raid experience" />
            <input name="availability" placeholder="When you can raid" />
            <input name="contact" placeholder="Best way to reach you (Discord name, in-game)" />
            <button className="btn primary">Send application</button>
          </form>
        )}
      </div>
    </main>
  );
}
