import Link from "next/link";
import { admin } from "@/lib/supabase/admin";
import { requireUser } from "@/lib/auth";
import { createGuild, joinGuild } from "./actions";

export default async function Guilds({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  const user = await requireUser();
  const { error } = await searchParams;
  const { data } = await admin().from("guild_members").select("role, character, guilds(slug, name, realm)").eq("user_id", user.id);
  const mine = (data ?? []) as unknown as { role: string; character: string; guilds: { slug: string; name: string; realm: string } }[];
  return (
    <main className="main" style={{ margin: "0 auto" }}>
      <div className="head">
        <div><div className="label">Warcrest</div><h1>Your guilds</h1></div>
        <div style={{ display: "flex", gap: 8 }}>
          <Link className="btn" href="/me">Your characters</Link>
          <form action="/logout" method="post"><button className="btn">Sign out</button></form>
        </div>
      </div>
      {error && <p className="notice error">{error}</p>}
      <div className="grid cols-3" style={{ marginBottom: 24 }}>
        {mine.map((m) => (
          <Link key={m.guilds.slug} href={`/g/${m.guilds.slug}`} className="card" style={{ color: "inherit", display: "flex", gap: 14, alignItems: "center" }}>
            <span className="crestbox" style={{ width: 44, height: 44, fontSize: 20 }}>{m.guilds.name.charAt(0)}</span><span>
            <h2 style={{ margin: 0 }}>{m.guilds.name}</h2>
            <div className="muted small">{m.character} · {m.role}</div></span>
          </Link>
        ))}
        {mine.length === 0 && <p className="muted">You're not in a guild on the site yet. <Link href="/me">Link Battle.net</Link> to join your guild on your own, join with a code from an officer, or add yours.</p>}
      </div>
      <div className="grid cols-2">
        <div className="card">
          <h2>Join your guild</h2>
          <p className="muted small">Ask an officer for the guild's join code (on the site's Settings page).</p>
          <form action={joinGuild} className="list">
            <input name="code" placeholder="Join code" required />
            <input name="character" placeholder="Your main character" required />
            <button className="btn primary">Join</button>
          </form>
        </div>
        <div className="card">
          <h2>Add your guild</h2>
          <p className="muted small">For the Guild Master or an officer. Use the guild's name exactly as in game: exports from other guilds are turned away.</p>
          <form action={createGuild} className="list">
            <input name="name" placeholder="Guild name, as in game" required />
            <select name="region" defaultValue="us"><option value="us">Americas</option><option value="eu">Europe</option></select>
            <input name="character" placeholder="Your main character" required />
            <button className="btn primary">Add guild</button>
          </form>
        </div>
      </div>
    </main>
  );
}
