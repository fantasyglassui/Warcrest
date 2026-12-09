import { redirect } from "next/navigation";
import { currentUser } from "@/lib/auth";

export default async function Home({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  if (await currentUser()) redirect("/guilds");
  const { error } = await searchParams;
  return (
    <main className="hero">
      <div className="label">Warcrest</div>
      <h1>Your guild, outside the game.</h1>
      <p className="muted" style={{ fontSize: 17 }}>
        Raids and sign-ups, DKP, PvP kills and battles, guild rep and titles, all from the Warcrest add-on,
        on your phone or in Discord. For WoW: Forever guilds.
      </p>
      {error && <p className="notice error">Signing in didn't work. Try again.</p>}
      <p style={{ marginTop: 28 }}>
        <a className="btn primary" href="/login">Sign in with Discord</a> <a className="btn" href="/finder">Guild finder</a> <a className="btn" href="/pugs">PUG raids</a>
      </p>
      <div className="grid cols-3" style={{ marginTop: 48 }}>
        <div className="card"><h3>From the add-on</h3><p className="muted small">Type <code>/wc export</code> in game and paste it on the site, or let the companion app upload it for you after you log out.</p></div>
        <div className="card"><h3>Raids</h3><p className="muted small">See who's coming, sign up from the site or Discord, soft reserve your items and mark when you're away.</p></div>
        <div className="card"><h3>Everyone</h3><p className="muted small">Roster, DKP, kills and battles, rep and titles, for every guild member with a Discord account.</p></div>
      </div>
    </main>
  );
}
