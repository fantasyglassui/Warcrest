import Link from "next/link";
import { currentUser } from "@/lib/auth";
import { blizzardOn } from "@/lib/blizzard";
import { admin } from "@/lib/supabase/admin";

export const metadata = { title: "Sign in" };

// Embers rising behind the sign-in box: fixed positions, so every load looks the same.
const EMBERS = Array.from({ length: 28 }, (_, i) => {
  const r = (n: number) => (Math.sin(i * 97.13 + n * 13.7) + 1) / 2;
  const size = 2 + Math.round(r(1) * 3);
  return { left: `${(r(2) * 100).toFixed(1)}%`, width: size, height: size, animationDuration: `${(9 + r(3) * 10).toFixed(1)}s`, animationDelay: `-${(r(4) * 18).toFixed(1)}s`, "--sway": `${Math.round((r(5) - 0.5) * 160)}px` } as React.CSSProperties;
});

export default async function SignIn({ searchParams }: { searchParams: Promise<{ next?: string; error?: string }> }) {
  const q = await searchParams;
  const next = q.next && q.next.startsWith("/") && !q.next.startsWith("//") ? q.next : "/my-guilds";
  const user = await currentUser();
  const bnet = blizzardOn();
  const { data: prof } = user ? await admin().from("profiles").select("discord_id, bnet_linked_at").eq("id", user.id).maybeSingle<{ discord_id: string | null; bnet_linked_at: string | null }>() : { data: null };
  const needBnet = bnet && !(user && prof?.bnet_linked_at);
  const needDiscord = Boolean(user && !prof?.discord_id);
  return (
    <div className="signin">
      <div className="bg" aria-hidden="true">
        <div className="blob b1" /><div className="blob b2" /><div className="blob b3" />
        <div className="floor" />
        <div className="ring" /><div className="ring r2" />
        {EMBERS.map((s, i) => <span key={i} className="ember" style={s} />)}
      </div>
      <header style={{ position: "relative", zIndex: 1, maxWidth: 1240, width: "100%", margin: "0 auto", padding: "20px 32px", display: "flex", alignItems: "center" }}>
        <Link href="/" className="wordmark" style={{ fontSize: 22 }}>WARCREST</Link>
        <Link href="/about" className="muted" style={{ marginLeft: "auto", fontSize: 14 }}>What is Warcrest?</Link>
      </header>
      <main style={{ position: "relative", zIndex: 1, flex: 1, display: "flex", alignItems: "center", justifyContent: "center", padding: "40px 20px 80px" }}>
        <div style={{ width: "100%", maxWidth: 480 }}>
          <div className="crestbox" style={{ width: 64, height: 64, margin: "0 auto 22px", fontSize: 30 }}>W</div>
          <h1 style={{ fontSize: 36, textAlign: "center", margin: "0 0 10px" }}>Sign in to Warcrest</h1>
          <p className="muted" style={{ textAlign: "center", fontSize: 16, lineHeight: 1.5, margin: "0 0 32px" }}>
            {user ? (needBnet || needDiscord ? "You're signed in. Link the other one to get everything." : "You're signed in with both. You're all set.") : "Pick either one. You can link the other any time, and signing in with both gets you everything."}
          </p>
          {q.error && <p className="notice error" style={{ marginBottom: 16 }}>{q.error}</p>}
          <div className="list" style={{ gap: 12 }}>
            {!user && (
              <a className="choice" href={`/login?next=${encodeURIComponent(next)}`}>
                <span className="logo" style={{ background: "var(--discord)" }}><svg width="26" height="20" viewBox="0 0 26 20" aria-hidden="true"><path fill="#fff" d="M22 1.7A21 21 0 0 0 16.8 0l-.7 1.4a19.6 19.6 0 0 0-6.2 0L9.2 0A21 21 0 0 0 4 1.7C.7 6.6-.2 11.4.2 16.1A21.3 21.3 0 0 0 6.6 19.4l1.4-2.2a13.7 13.7 0 0 1-2.2-1l.5-.4a15 15 0 0 0 13.4 0l.5.4c-.7.4-1.4.7-2.2 1l1.4 2.2a21.2 21.2 0 0 0 6.4-3.3c.5-5.4-.9-10.2-3.8-14.4ZM8.7 13.3c-1.3 0-2.3-1.2-2.3-2.6s1-2.6 2.3-2.6 2.3 1.2 2.3 2.6-1 2.6-2.3 2.6Zm8.6 0c-1.3 0-2.3-1.2-2.3-2.6s1-2.6 2.3-2.6 2.3 1.2 2.3 2.6-1 2.6-2.3 2.6Z" /></svg></span>
                <span style={{ flex: 1 }}><b style={{ fontSize: 17, display: "block" }}>Continue with Discord</b><span className="muted small">Sign up for raids from your Discord and get pinged before the pull</span></span>
                <Chevron />
              </a>
            )}
            {needBnet && (
              <a className="choice" href={user ? "/bnet/link" : `/bnet/login?next=${encodeURIComponent(next)}`}>
                <span className="logo" style={{ background: "var(--bnet)" }}><svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="#fff" strokeWidth="1.8" aria-hidden="true"><path d="M7 4c3 2 5 6 5 10 0 3-1 5-3 6" /><path d="M17 4c-3 2-5 6-5 10 0 3 1 5 3 6" /><path d="M3 12c4-2 14-2 18 0" /></svg></span>
                <span style={{ flex: 1 }}><b style={{ fontSize: 17, display: "block" }}>{user ? "Link Battle.net" : "Continue with Battle.net"}</b><span className="muted small">Finds your WoW: Forever characters and puts you in your guild</span></span>
                <Chevron />
              </a>
            )}
            {user && !needBnet && !needDiscord && <Link className="btn primary big" href={next}>Go to your guilds</Link>}
            {needDiscord && <a className="choice" href="/link/discord"><span className="logo" style={{ background: "var(--discord)" }}><b>D</b></span><span style={{ flex: 1 }}><b style={{ fontSize: 17, display: "block" }}>Link Discord</b><span className="muted small">If you signed in with Battle.net: sign-ups and pings in Discord</span></span><Chevron /></a>}
          </div>
          <div className="card" style={{ marginTop: 28, background: "rgba(15,20,28,.82)", backdropFilter: "blur(8px)" }}>
            <div className="eyebrow" style={{ marginBottom: 12 }}>What each one gives you</div>
            <div className="grid" style={{ gridTemplateColumns: "minmax(0, 1fr) 74px 84px", gap: "10px 8px", fontSize: 14, alignItems: "center" }}>
              <span /><span className="faint small" style={{ textAlign: "center" }}>Discord</span><span className="faint small" style={{ textAlign: "center" }}>Battle.net</span>
              <span>Raids, loot, DKP and PvP pages</span><Yes /><Yes />
              <span>Sign-up buttons and pings in Discord</span><Yes /><span className="faint small" style={{ textAlign: "center" }}>Link Discord</span>
              <span>Join your guild without a code</span><span className="faint small" style={{ textAlign: "center" }}>Link Bnet</span><Yes />
              <span>Your characters and gear, filled in</span><span className="faint small" style={{ textAlign: "center" }}>Link Bnet</span><Yes />
            </div>
          </div>
          <p className="faint small" style={{ textAlign: "center", lineHeight: 1.5, margin: "22px 0 0" }}>Warcrest only reads your name and your characters. Your password stays with Discord or Blizzard; we never see it.</p>
        </div>
      </main>
    </div>
  );
}
const Yes = () => <span className="good" style={{ textAlign: "center" }}>Yes</span>;
const Chevron = () => <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#7a8496" strokeWidth="2" aria-hidden="true"><path d="M9 6l6 6-6 6" /></svg>;
