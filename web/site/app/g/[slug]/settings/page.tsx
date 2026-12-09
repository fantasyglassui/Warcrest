import { guildFor, atLeast } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { newJoinCode, setRole, setPublic } from "../actions";

type Row = { user_id: string; role: string; character: string; profiles: { name: string } | null };

export default async function Settings({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string }> }) {
  const { slug } = await params;
  const { ok } = await searchParams;
  const { guild, role, user } = await guildFor(slug, "officer");
  const { data } = await admin().from("guild_members").select("user_id, role, character, profiles(name)").eq("guild_id", guild.id).order("role");
  const members = (data ?? []) as unknown as Row[];
  const owner = role === "owner";
  return (
    <>
      <div className="head"><div><div className="label">Data</div><h1>Settings</h1></div></div>
      {ok && <p className="notice">{ok}</p>}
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
          <h2>Discord bot</h2>
          <p className="muted small">Invite the Warcrest bot to your Discord server, then in your raid channel type <code>/warcrest link {guild.join_code}</code>. The bot posts raids with sign-up buttons and answers <code>/dkp</code> and <code>/raids</code>.</p>
          <p className="small">{guild.discord_server_id ? <span className="good">Linked to a Discord server.</span> : <span className="muted">Not linked yet.</span>}</p>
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
