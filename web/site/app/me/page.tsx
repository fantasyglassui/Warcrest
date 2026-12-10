import Link from "next/link";
import { admin } from "@/lib/supabase/admin";
import { requireUser } from "@/lib/auth";
import { blizzardOn, defaultRegion } from "@/lib/blizzard";
import type { Character } from "@/lib/characters";
import Name from "@/components/Name";
import { className } from "@/lib/format";
import { addCharacter, removeCharacter, refreshMine, deleteAccount } from "./actions";
import { picturesFor } from "@/lib/armory";
import { classColor } from "@/lib/format";

type Q = { discord?: string; error?: string; linked?: string; nolist?: string; joined?: string; added?: string; noguild?: string; notonsite?: string; requested?: string; removed?: string; refreshed?: string };

export default async function Me({ searchParams }: { searchParams: Promise<Q> }) {
  const user = await requireUser();
  const q = await searchParams;
  const db = admin();
  const [{ data: profile }, { data: chars }, { data: reqs }] = await Promise.all([
    db.from("profiles").select("name, bnet_battletag, bnet_linked_at, discord_id").eq("id", user.id).maybeSingle<{ name: string; bnet_battletag: string | null; bnet_linked_at: string | null; discord_id: string | null }>(),
    db.from("characters").select("*").eq("user_id", user.id).order("level", { ascending: false }),
    db.from("join_requests").select("character, status, guilds(name)").eq("user_id", user.id).order("created_at", { ascending: false }),
  ]);
  const mine = (chars ?? []) as Character[];
  const requests = (reqs ?? []) as unknown as { character: string; status: string; guilds: { name: string } | null }[];
  const on = blizzardOn();
  const pics = new Map<string, string | null>();
  for (const region of [...new Set(mine.map((c) => c.region))]) {
    const got = await picturesFor(region, mine.filter((c) => c.region === region).map((c) => c.slug));
    for (const [slug, p] of got) pics.set(`${region}:${slug}`, p.avatar);
  }
  return (
    <main className="main" style={{ margin: "0 auto" }}>
      <div className="head">
        <div><div className="label">Warcrest</div><h1>Your characters</h1></div>
        <Link className="btn small" href="/my-guilds">Your guilds</Link>
      </div>
      {q.error && <p className="notice error">{q.error}</p>}
      {q.linked && <p className="notice">Battle.net linked: {q.linked} character{q.linked === "1" ? "" : "s"} found.{q.joined ? ` You joined ${q.joined}.` : ""}{q.nolist ? " Blizzard didn't list your WoW: Forever characters, so add them below by name." : ""}</p>}
      {!q.linked && q.joined && <p className="notice">You joined {q.joined}.</p>}
      {q.added && <p className="notice">Added {q.added}.{q.noguild ? " Blizzard has them in no guild." : ""}{q.notonsite ? ` Their guild, ${q.notonsite}, isn't on the site yet: ask your Guild Master to add it.` : ""}{q.requested ? ` An officer of ${q.requested} has to approve you, since the character isn't linked through Battle.net.` : ""}</p>}
      {q.discord && <p className="notice">Discord linked.</p>}
      {q.refreshed && <p className="notice">Your characters are up to date.</p>}
      <div className="grid cols-2" style={{ marginBottom: 14 }}>
        <div className="card">
          <h2>Battle.net</h2>
          {profile?.bnet_linked_at ? (
            <p className="small">Linked{profile.bnet_battletag ? <> as <b>{profile.bnet_battletag}</b></> : null}. Your characters' guilds on the site add you on their own.</p>
          ) : (
            <p className="muted small">Link Battle.net and the site finds your WoW: Forever characters, and puts you in your guild if it's on the site. No join code needed.</p>
          )}
          {on ? (
            <div className="row" style={{ display: "flex", gap: 8 }}>
              <a className="btn primary" href="/bnet/link">{profile?.bnet_linked_at ? "Link again" : "Link Battle.net"}</a>
              {mine.length > 0 && <form action={refreshMine}><button className="btn">Update from Blizzard</button></form>}
            </div>
          ) : <p className="muted small">Battle.net linking isn't switched on for this site yet.</p>}
        </div>
        {!profile?.discord_id && (
          <div className="card">
            <h2>Discord</h2>
            <p className="muted small">Link Discord to sign up for raids with the buttons in your guild's Discord and get pinged before the pull.</p>
            <a className="btn discord" href="/link/discord">Link Discord</a>
          </div>
        )}
        <div className="card">
          <h2>Add a character by name</h2>
          <p className="muted small">If Battle.net doesn't list a character, type its first name and surname. An officer of its guild approves you.</p>
          <form action={addCharacter} className="row">
            <input name="name" placeholder="First name and surname" required />
            <select name="region" defaultValue={defaultRegion()} style={{ flex: "0 0 auto" }}><option value="us">Americas</option><option value="eu">Europe</option></select>
            <button className="btn">Add</button>
          </form>
        </div>
      </div>
      <div className="card" style={{ padding: 0 }}>
        <table>
          <thead><tr><th>Character</th><th>Class</th><th className="num">Level</th><th>Guild</th><th></th><th></th></tr></thead>
          <tbody>
            {mine.map((c) => (
              <tr key={c.id}>
                <td>
                  <Link href={`/armory/${c.region}/${c.slug}`} style={{ textDecoration: "none" }}>
                    {pics.get(`${c.region}:${c.slug}`)
                      // eslint-disable-next-line @next/next/no-img-element
                      ? <img className="avatar" src={pics.get(`${c.region}:${c.slug}`)!} alt="" />
                      : <span className="avatar none" style={{ color: classColor(c.class) }}>{(c.class || "?").charAt(0)}</span>}
                    <Name name={c.name} cls={c.class} />
                  </Link> <span className="faint small">{c.region.toUpperCase()}</span>
                </td>
                <td className="muted">{className(c.class)}</td>
                <td className="num">{c.level || ""}</td>
                <td>{c.guild_name || <span className="faint">None</span>}</td>
                <td>{c.verified ? <span className="pill accept">Battle.net</span> : <span className="pill">Typed</span>}</td>
                <td className="num"><form action={removeCharacter}><input type="hidden" name="id" value={c.id} /><button className="btn small">Remove</button></form></td>
              </tr>
            ))}
            {mine.length === 0 && <tr><td colSpan={6} className="muted">No characters yet.</td></tr>}
          </tbody>
        </table>
      </div>
      {requests.length > 0 && (
        <div className="card" style={{ marginTop: 14 }}>
          <h2>Requests to join</h2>
          <ul>{requests.map((r, i) => <li key={i}>{r.guilds?.name} as {r.character}: <span className={`pill ${r.status === "approved" ? "accept" : r.status === "declined" ? "decline" : "tentative"}`}>{r.status}</span></li>)}</ul>
        </div>
      )}
      <details className="card" style={{ marginTop: 14 }}>
        <summary style={{ cursor: "pointer" }}><b>Delete my account</b></summary>
        <p className="muted small">Removes your sign-in, your profile and your Battle.net link. Your characters stay in their guilds' rosters but are no longer tied to you. Raids and posts you made for a guild stay, without your name. This can't be undone. <Link href="/privacy">Privacy policy</Link></p>
        <form action={deleteAccount} style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
          <input name="confirm" placeholder="Type DELETE" autoComplete="off" style={{ maxWidth: 200 }} />
          <button className="btn danger">Delete my account</button>
        </form>
      </details>
    </main>
  );
}
