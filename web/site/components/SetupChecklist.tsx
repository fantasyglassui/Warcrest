import Link from "next/link";
import { admin } from "@/lib/supabase/admin";
import type { Guild } from "@/lib/auth";

// Officers, on the guild's home page: what's left to set up. Each step ticks
// itself off; the card goes away when they're all done.
export default async function SetupChecklist({ guild, slug }: { guild: Guild & Record<string, any>; slug: string }) {
  const { data } = await admin().from("guild_members").select("role").eq("guild_id", guild.id);
  const roles = (data ?? []) as { role: string }[];
  const steps = [
    { done: roles.length > 1, text: "Members join on the site", how: "Share the join code with your guild", href: `/g/${slug}/settings` },
    { done: roles.filter((r) => r.role !== "member").length > 1, text: "Another officer", how: "Make a trusted member an officer", href: `/g/${slug}/settings` },
    { done: Boolean(guild.latest_upload_id), text: "First upload from the add-on", how: "/wc export in game, then paste it", href: `/g/${slug}/upload` },
    { done: Boolean(guild.upload_token_hash), text: "Uploads by themselves", how: "Get Warcrest Companion and an upload key", href: `/g/${slug}/upload` },
    { done: Boolean(guild.discord_server_id && guild.discord_channel_id), text: "Discord bot", how: "Add it and pick its channels", href: `/g/${slug}/settings#discord` },
    { done: Boolean(guild.blizzard_slug || guild.roster_synced_at), text: "Roster from Blizzard", how: "Check the armory name in Settings", href: `/g/${slug}/settings` },
  ];
  const done = steps.filter((s) => s.done).length;
  if (done === steps.length) return null;
  return (
    <section className="card setup" style={{ marginBottom: 18 }}>
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline", gap: 12, flexWrap: "wrap" }}>
        <h2 style={{ margin: 0 }}>Setting up {guild.name}</h2>
        <span className="muted small">{done} of {steps.length} done</span>
      </div>
      <div className="setup-bar"><span style={{ width: `${(done / steps.length) * 100}%` }} /></div>
      <ol className="setup-steps">
        {steps.map((s) => (
          <li key={s.text} className={s.done ? "done" : ""}>
            <span className="tick" aria-hidden="true">{s.done ? "✓" : ""}</span>
            <span><b>{s.text}</b>{!s.done && <span className="muted small"> · {s.how}</span>}</span>
            {!s.done && <Link className="btn small" href={s.href}>Do it</Link>}
          </li>
        ))}
      </ol>
    </section>
  );
}
