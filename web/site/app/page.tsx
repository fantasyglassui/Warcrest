import Link from "next/link";
import { redirect } from "next/navigation";
import { currentUser } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { blizzardOn } from "@/lib/blizzard";
import { classColor } from "@/lib/format";
import { raidArt } from "@/lib/raidArt";
import { DOWNLOAD_URL } from "@/components/SiteChrome";

// The front page is the way in: sign in, or look around the demo. Signed in, it
// goes straight to your guild. What Warcrest is lives on /about.
const ROLES: [string, number, number, string][] = [["Tanks", 4, 4, "#5b8def"], ["Healers", 9, 10, "#4fbf7a"], ["Melee", 12, 14, "#e0664f"], ["Ranged", 11, 12, "#a77ff0"]];
const PEOPLE: [string, string, string][] = [["Bram", "WARRIOR", "Tank"], ["Aldric", "PALADIN", "Healer"], ["Mira", "PRIEST", "Healer"], ["Tess", "ROGUE", "Melee"],
  ["Lyra", "MAGE", "Ranged"], ["Vex", "WARLOCK", "Ranged"], ["Kael", "HUNTER", "Ranged"], ["Fen", "DRUID", "Healer"]];

export default async function Front({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  const { error } = await searchParams;
  const user = await currentUser();
  if (user && !error) {
    const { data } = await admin().from("guild_members").select("guilds(slug)").eq("user_id", user.id).limit(2);
    const slugs = ((data ?? []) as unknown as { guilds: { slug: string } | null }[]).map((m) => m.guilds?.slug).filter(Boolean);
    redirect(slugs.length === 1 ? `/g/${slugs[0]}` : "/my-guilds");
  }
  const bnet = blizzardOn();
  return (
    <div style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
      <header className="topbar" style={{ background: "transparent" }}>
        <div className="in">
          <Link href="/" className="wordmark">WAR<span style={{ color: "var(--accent)" }}>CREST</span></Link>
          <nav className="topnav" style={{ justifyContent: "flex-end" }}>
            <Link href="/about">What is Warcrest?</Link>
            <Link href="/finder">Guild finder</Link>
            <Link href="/talents">Talents</Link>
            <a href={DOWNLOAD_URL} target="_blank" rel="noopener noreferrer">Download the add-on</a>
          </nav>
        </div>
      </header>
      <main style={{ flex: 1, display: "flex", flexWrap: "wrap", gap: 48, alignItems: "center", maxWidth: 1240, width: "100%", margin: "0 auto", padding: "56px 28px 40px" }}>
        <section style={{ flex: "1 1 440px", minWidth: 0, display: "flex", flexDirection: "column", gap: 20 }}>
          <div className="eyebrow">The guild manager for WoW: Forever</div>
          <h1 style={{ fontSize: "clamp(36px, 5vw, 54px)", lineHeight: 1.05, margin: 0 }}>Your guild, fed straight from the game.</h1>
          <p className="lead" style={{ margin: 0, maxWidth: 520 }}>Raids, sign-ups, DKP, loot and PvP in one place, kept up to date by the Warcrest add-on and posted to your Discord.</p>
          <div className="card" style={{ maxWidth: 440, padding: 22, display: "flex", flexDirection: "column", gap: 12 }}>
            <b style={{ fontSize: 15 }}>Sign in to your guild</b>
            {error && <p className="notice error" style={{ margin: 0 }}>Signing in didn't work. Try again.</p>}
            <a className="btn discord big" href="/login?next=%2F">
              <svg width="22" height="17" viewBox="0 0 26 20" aria-hidden="true"><path fill="#fff" d="M22 1.7A21 21 0 0 0 16.8 0l-.7 1.4a19.6 19.6 0 0 0-6.2 0L9.2 0A21 21 0 0 0 4 1.7C.7 6.6-.2 11.4.2 16.1A21.3 21.3 0 0 0 6.6 19.4l1.4-2.2a13.7 13.7 0 0 1-2.2-1l.5-.4a15 15 0 0 0 13.4 0l.5.4c-.7.4-1.4.7-2.2 1l1.4 2.2a21.2 21.2 0 0 0 6.4-3.3c.5-5.4-.9-10.2-3.8-14.4ZM8.7 13.3c-1.3 0-2.3-1.2-2.3-2.6s1-2.6 2.3-2.6 2.3 1.2 2.3 2.6-1 2.6-2.3 2.6Zm8.6 0c-1.3 0-2.3-1.2-2.3-2.6s1-2.6 2.3-2.6 2.3 1.2 2.3 2.6-1 2.6-2.3 2.6Z" /></svg>
              Continue with Discord
            </a>
            {bnet && <a className="btn big" href="/bnet/login?next=%2F" style={{ background: "var(--bnet)", borderColor: "var(--bnet)", color: "#fff" }}>Continue with Battle.net</a>}
            <div className="faint small" style={{ display: "flex", alignItems: "center", gap: 10 }}><span style={{ flex: 1, height: 1, background: "var(--card-edge)" }} />or<span style={{ flex: 1, height: 1, background: "var(--card-edge)" }} /></div>
            <Link className="btn big" href="/g/demo">Look around the demo guild</Link>
            <p className="faint small" style={{ margin: 0, lineHeight: 1.5 }}>We only see your name and picture. No ads, no tracking. <Link href="/privacy">Privacy</Link> · <Link href="/terms">Terms</Link></p>
          </div>
        </section>
        <section aria-label="What a raid looks like" style={{ flex: "1 1 480px", minWidth: 0 }}>
          <div className="card" style={{ padding: 0, overflow: "hidden" }}>
            <div style={{ height: 120, background: raidArt("Molten Core"), padding: "18px 22px", display: "flex", flexDirection: "column", justifyContent: "flex-end" }}>
              <div className="eyebrow" style={{ color: "rgba(255,255,255,.8)" }}>Thursday · 8:00 PM · Group A</div>
              <div style={{ fontSize: 26, fontWeight: 700, color: "#fff" }}>Molten Core</div>
            </div>
            <div className="roles4" style={{ padding: "18px 22px" }}>
              {ROLES.map(([k, have, need, c]) => (
                <div key={k}><div className="t">{k}<b>{have}/{need}</b></div><div className="bar"><i style={{ width: `${(have / need) * 100}%`, background: c }} /></div></div>
              ))}
            </div>
            <div style={{ padding: "0 22px 22px", display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(180px, 1fr))", gap: 8 }}>
              {PEOPLE.map(([n, cls, r]) => (
                <div key={n} className="slot2"><span className="cls" style={{ background: classColor(cls) }}>{cls.slice(0, 2)}</span><span className="n" style={{ color: classColor(cls) }}>{n}</span><span className="s">{r}</span></div>
              ))}
            </div>
          </div>
          <p className="faint small" style={{ textAlign: "center", marginTop: 12 }}>Sign-ups from the site, Discord and the game land in one list.</p>
        </section>
      </main>
      <footer style={{ maxWidth: 1240, width: "100%", margin: "0 auto", padding: "8px 28px 32px", display: "flex", gap: 18, flexWrap: "wrap", fontSize: 13 }} className="faint">
        <Link href="/about">What is Warcrest?</Link><Link href="/guilds/">Guild boards</Link><a href="/changelog/">What's new</a>
        <span style={{ marginLeft: "auto" }}>Free and open source · made by Fantasy Glass UI</span>
      </footer>
    </div>
  );
}
