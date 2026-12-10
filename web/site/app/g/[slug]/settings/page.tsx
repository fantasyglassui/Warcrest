import { guildFor, atLeast } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { newJoinCode, setRole, setPublic, saveBlizzard, syncNow, answerRequest, saveDiscord } from "../actions";
import { blizzardOn, guildSlug } from "@/lib/blizzard";
import { ago } from "@/lib/format";
import { BOT_INVITE_URL } from "@/components/SiteChrome";

type Row = { user_id: string; role: string; character: string; profiles: { name: string } | null };

export default async function Settings({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug } = await params;
  const { ok, error } = await searchParams;
  const { guild, role, user } = await guildFor(slug, "officer");
  const { data } = await admin().from("guild_members").select("user_id, role, character, profiles(name)").eq("guild_id", guild.id).order("role");
  const members = (data ?? []) as unknown as Row[];
  const { data: reqData } = await admin().from("join_requests").select("id, character, created_at, profiles(name)").eq("guild_id", guild.id).eq("status", "pending").order("created_at");
  const requests = (reqData ?? []) as unknown as { id: number; character: string; created_at: string; profiles: { name: string } | null }[];
  const owner = role === "owner";
  return (
    <>
      <div className="head"><div><div className="label">Data</div><h1>Settings</h1></div></div>
      {ok && <p className="notice">{ok}</p>}
      {error && <p className="notice error">{error}</p>}
      {requests.length > 0 && (
        <div className="card" style={{ marginBottom: 14 }}>
          <h2>Waiting to join</h2>
          <p className="muted small">They typed a character in this guild instead of linking Battle.net. Check it's really them before letting them in.</p>
          <table><tbody>{requests.map((r) => (
            <tr key={r.id}><td><b>{r.character}</b></td><td className="muted">{r.profiles?.name}</td><td className="muted small">{ago(r.created_at)}</td>
              <td className="num"><form action={answerRequest} className="row" style={{ justifyContent: "flex-end" }}>
                <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={r.id} />
                <button className="btn small primary" name="answer" value="approve">Let in</button>
                <button className="btn small" name="answer" value="decline">Turn away</button>
              </form></td></tr>))}</tbody></table>
        </div>
      )}
      <div className="grid cols-2" style={{ marginBottom: 14 }}>
        <div className="card">
          <h2>Join code</h2>
          <p className="muted small">Guild members sign in with Discord and enter this code to join the guild on the site.</p>
          <p style={{ fontSize: 22 }}><code>{guild.join_code}</code></p>
          <form action={newJoinCode}><input type="hidden" name="slug" value={slug} /><button className="btn">Make a new code</button></form>
        </div>
        <div className="card">
          <h2>Public page</h2>
          <p className="muted small">Let anyone with the link see the overview, roster and PvP pages (for recruiting). Sign-ups, reserves and absences stay members only.</p>
          <form action={setPublic} className="row">
            <input type="hidden" name="slug" value={slug} />
            <label className="small" style={{ display: "flex", gap: 8, alignItems: "center" }}>
              <input type="checkbox" name="public" defaultChecked={guild.public} style={{ width: "auto" }} /> Public
            </label>
            <button className="btn">Save</button>
          </form>
        </div>
        <div className="card">
          <h2>Blizzard armory</h2>
          {blizzardOn() ? <>
            <p className="muted small">The roster comes from Blizzard every few hours. Members who link Battle.net and have a character in the guild join the site on their own.</p>
            <form action={saveBlizzard} className="list">
              <input type="hidden" name="slug" value={slug} />
              <div className="row" style={{ display: "flex", gap: 8 }}>
                <select name="region" defaultValue={guild.region}><option value="us">Americas</option><option value="eu">Europe</option></select>
                <input name="blizzard_slug" defaultValue={guild.blizzard_slug ?? ""} placeholder={`Armory name: ${guildSlug(guild.name)}`} />
              </div>
              <label className="small" style={{ display: "flex", gap: 8, alignItems: "center" }}>
                <input type="checkbox" name="auto_join" defaultChecked={guild.auto_join} style={{ width: "auto" }} /> Let linked players join on their own
              </label>
              <button className="btn">Save</button>
            </form>
            <form action={syncNow} className="row" style={{ marginTop: 8 }}>
              <input type="hidden" name="slug" value={slug} />
              <span className="muted small">{guild.roster_synced_at ? `Last checked ${ago(guild.roster_synced_at)}` : "Not checked yet"}</span>
              <button className="btn small">Update roster now</button>
            </form>
          </> : <p className="muted small">Blizzard's API isn't set up on this site yet.</p>}
        </div>
        <div className="card">
          <h2>Discord bot</h2>
          <p className="muted small">The bot posts your raids with sign-up buttons, pings who&apos;s coming before the pull, tells officers about applications and absences, and answers <code>/next</code>, <code>/away</code>, <code>/loot</code>, <code>/dkp</code> and more (<code>/help</code> lists them).</p>
          <ol className="steps">
            <li className={guild.discord_server_id ? "done" : ""}>
              <a href={BOT_INVITE_URL} target="_blank" rel="noopener noreferrer">Add Warcrest to your Discord server</a>
            </li>
            <li className={guild.discord_server_id ? "done" : ""}>
              In your raid channel, type <code>/warcrest link {guild.join_code}</code>
              {guild.discord_server_id && <span className="good small"> · linked to {guild.discord_server_name || "a Discord server"}</span>}
            </li>
            <li className={guild.discord_officer_channel_id || guild.discord_announce_channel_id ? "done" : ""}>
              Optional: in other channels, <code>/warcrest channel</code> to send officer news or announcements there
            </li>
          </ol>
          {guild.discord_server_id && (
            <table className="small" style={{ marginTop: 8 }}><tbody>
              {([["Raids and reminders", guild.discord_channel_id, guild.discord_channel_name],
                ["Officers: applications, join requests, absences", guild.discord_officer_channel_id, guild.discord_officer_channel_name],
                ["Announcements: PUG raids, weekly recap", guild.discord_announce_channel_id, guild.discord_announce_channel_name]] as const).map(([what, id, name]) => (
                <tr key={what}><td className="muted">{what}</td><td>{id ? `#${name || "channel"}` : <span className="faint">raid channel</span>}</td></tr>
              ))}
            </tbody></table>
          )}
          {guild.discord_server_id && atLeast(role!, "officer") && (
            <form action={saveDiscord} className="row" style={{ marginTop: 10, flexWrap: "wrap", gap: 10 }}>
              <input type="hidden" name="slug" value={slug} />
              <label className="small"><input type="checkbox" name="discord_recap" defaultChecked={guild.discord_recap !== false} /> Weekly recap on Mondays</label>
              <label className="small">Ping sign-ups <input name="remind_minutes" type="number" min={0} max={240} defaultValue={guild.remind_minutes ?? 60} style={{ width: 64 }} /> minutes before</label>
              <button className="btn small">Save</button>
            </form>
          )}
          {!guild.discord_server_id && <p style={{ marginTop: 10 }}><a className="btn small primary" href={BOT_INVITE_URL} target="_blank" rel="noopener noreferrer">Add Warcrest to Discord</a></p>}
        </div>
      </div>
      <div className="card">
        <h2>Members on the site</h2>
        <table><thead><tr><th>Character</th><th>Discord</th><th>Role</th><th></th></tr></thead><tbody>
          {members.map((m) => (
            <tr key={m.user_id}>
              <td><b>{m.character}</b></td><td className="muted">{m.profiles?.name}</td><td>{m.role}</td>
              <td className="num">{owner && m.role !== "owner" && m.user_id !== user?.id && (
                <form action={setRole} className="row" style={{ justifyContent: "flex-end" }}>
                  <input type="hidden" name="slug" value={slug} /><input type="hidden" name="user" value={m.user_id} />
                  <select name="role" defaultValue={m.role} style={{ width: "auto" }}><option value="member">Member</option><option value="officer">Officer</option><option value="remove">Remove</option></select>
                  <button className="btn small">Save</button>
                </form>)}</td>
            </tr>
          ))}
        </tbody></table>
        {!owner && atLeast(role!, "officer") && <p className="muted small">Only the owner can change roles.</p>}
      </div>
    </>
  );
}
