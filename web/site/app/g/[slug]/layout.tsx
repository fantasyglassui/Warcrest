import Link from "next/link";
import { guildFor, atLeast } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { GuildTabs, GuildSubnav } from "@/components/GuildNav";
import QuickJump, { JumpButton } from "@/components/QuickJump";
import LiveRefresh from "@/components/LiveRefresh";

export default async function GuildLayout({ children, params }: { children: React.ReactNode; params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { guild, role, user } = await guildFor(slug);
  const base = `/g/${guild.slug}`;
  const officer = role ? atLeast(role, "officer") : false;
  const db = admin();
  const [{ data: me }, { data: raids }, { data: people }] = await Promise.all([
    user ? db.from("guild_members").select("character").eq("guild_id", guild.id).eq("user_id", user.id).maybeSingle<{ character: string }>() : Promise.resolve({ data: null }),
    db.from("site_raids").select("id, title, split, starts_at").eq("guild_id", guild.id).gte("starts_at", new Date(Date.now() - 6 * 3600e3).toISOString()).order("starts_at").limit(12),
    db.from("guild_members").select("character").eq("guild_id", guild.id).limit(500),
  ]);
  return (
    <>
      <header className="topbar">
        <div className="in">
          <Link href="/" className="wordmark">WARCREST</Link>
          <Link href="/my-guilds" className="btn" style={{ minHeight: 38, padding: "0 12px" }} title="Your guilds">
            <span className="crestbox sm">{guild.name.charAt(0)}</span>{guild.name}
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true"><path d="M6 9l6 6 6-6" /></svg>
          </Link>
          <GuildTabs base={base} officer={officer} />
          <JumpButton />
          {user ? <Link href="/me" className="muted" style={{ fontSize: 14, fontWeight: 600 }}>{me?.character || "Your characters"}</Link>
            : <Link href={`/signin?next=${encodeURIComponent(base)}`} className="btn primary">Sign in</Link>}
        </div>
      </header>
      <main className="main">
        {guild.slug === "demo" ? (
          <p className="notice" style={{ marginBottom: 16, display: "flex", gap: 12, alignItems: "center", flexWrap: "wrap" }}>
            <span style={{ flex: "1 1 260px" }}><b>This is the demo guild.</b> The people, raids, loot and PvP are made up and look the same every day. Click around; nothing here can be changed.</span>
            <Link className="btn primary small" href={user ? "/my-guilds" : "/signin"}>{user ? "Add your guild" : "Sign in to bring your guild"}</Link>
          </p>
        ) : !role && <p className="notice" style={{ marginBottom: 16 }}>You're looking at {guild.name}'s public page.{user ? "" : " Sign in to sign up for raids."}</p>}
        <GuildSubnav base={base} officer={officer} />
        {children}
      </main>
      <QuickJump base={base} officer={officer} raids={(raids ?? []) as { id: string; title: string; split?: string; starts_at: string }[]}
        people={[...new Set(((people ?? []) as { character: string }[]).map((p) => p.character).filter(Boolean))].sort()} />
      <LiveRefresh />
    </>
  );
}
