import Link from "next/link";
import { guildFor, atLeast } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { cookies } from "next/headers";
import { GuildTabs, GuildSubnav, GuildSidebar, PhoneTabs } from "@/components/GuildNav";
import { ago } from "@/lib/format";
import QuickJump, { JumpButton } from "@/components/QuickJump";
import LiveRefresh from "@/components/LiveRefresh";

export default async function GuildLayout({ children, params }: { children: React.ReactNode; params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { guild, role, user } = await guildFor(slug);
  const base = `/g/${guild.slug}`;
  const officer = role ? atLeast(role, "officer") : false;
  const db = admin();
  const classic = (await cookies()).get("wc_layout")?.value === "classic";
  const [{ data: me }, { data: raids }, { data: people }, { data: up }] = await Promise.all([
    user ? db.from("guild_members").select("character").eq("guild_id", guild.id).eq("user_id", user.id).maybeSingle<{ character: string }>() : Promise.resolve({ data: null }),
    db.from("site_raids").select("id, title, split, starts_at").eq("guild_id", guild.id).gte("starts_at", new Date(Date.now() - 6 * 3600e3).toISOString()).order("starts_at").limit(12),
    db.from("guild_members").select("character").eq("guild_id", guild.id).limit(500),
    guild.latest_upload_id ? db.from("uploads").select("created_at").eq("id", guild.latest_upload_id).maybeSingle<{ created_at: string }>() : Promise.resolve({ data: null }),
  ]);
  const notice = guild.slug === "demo" ? (
    <p className="notice" style={{ marginBottom: 16, display: "flex", gap: 12, alignItems: "center", flexWrap: "wrap" }}>
      <span style={{ flex: "1 1 260px" }}><b>This is the demo guild.</b> The people, raids, loot and PvP are made up and look the same every day. Click around; nothing here can be changed.</span>
      <Link className="btn primary small" href={user ? "/my-guilds" : "/signin"}>{user ? "Add your guild" : "Sign in to bring your guild"}</Link>
    </p>
  ) : !role && <p className="notice" style={{ marginBottom: 16 }}>You're looking at {guild.name}'s public page.{user ? "" : " Sign in to sign up for raids."}</p>;
  const jump = (
    <QuickJump base={base} officer={officer} raids={(raids ?? []) as { id: string; title: string; split?: string; starts_at: string }[]}
      people={[...new Set(((people ?? []) as { character: string }[]).map((p) => p.character).filter(Boolean))].sort()} />
  );
  if (!classic) {
    return (
      <div className="gshell">
        <aside className="gside">
          <Link href="/" className="wordmark">WAR<b>CREST</b></Link>
          <Link href="/my-guilds" className="gswitch" title="Your guilds">
            <span className="crestbox sm">{guild.name.charAt(0)}</span>
            <span style={{ flex: 1, minWidth: 0 }}><b>{guild.name}</b><span className="k">{role ? role[0].toUpperCase() + role.slice(1) : "Visitor"}</span></span>
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true"><path d="M6 9l6 6 6-6" /></svg>
          </Link>
          <GuildSidebar base={base} officer={officer} />
          <div className="gfoot">
            <a href={`/layout-switch?to=classic&back=${encodeURIComponent(base)}`}>Switch to the classic layout</a>
          </div>
        </aside>
        <div className="gbody">
          <header className="gtop">
            <Link href="/my-guilds" className="gname"><span className="crestbox sm">{guild.name.charAt(0)}</span>{guild.name}</Link>
            <JumpButton />
            <span className="status" title={guild.discord_channel_id ? "The Discord bot posts raids for this guild" : "Discord isn't connected"}>
              <span className={`dot${guild.discord_channel_id ? " on" : ""}`} />
              <span className="t">{guild.discord_channel_id ? "Discord connected" : "No Discord"}{up?.created_at ? ` · last upload ${ago(up.created_at)}` : ""}</span>
            </span>
            {user ? <Link href="/me" className="me"><span className="av">{(me?.character || "?").charAt(0)}</span><span className="t">{me?.character || "Your characters"}</span></Link>
              : <Link href={`/signin?next=${encodeURIComponent(base)}`} className="btn primary small">Sign in</Link>}
          </header>
          <main className="main">
            {notice}
            {children}
          </main>
        </div>
        <PhoneTabs base={base} />
        {jump}
        <LiveRefresh />
      </div>
    );
  }
  return (
    <div className="classic">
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
        {notice}
        <GuildSubnav base={base} officer={officer} />
        {children}
        <p className="faint small" style={{ marginTop: 32 }}><a href={`/layout-switch?to=new&back=${encodeURIComponent(base)}`}>Try the new layout</a></p>
      </main>
      {jump}
      <LiveRefresh />
    </div>
  );
}
