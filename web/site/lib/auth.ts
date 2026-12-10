import { redirect, notFound } from "next/navigation";
import { supabaseServer } from "./supabase/server";
import { admin } from "./supabase/admin";
import { decodeExport, type Export } from "./exportCode";

export type Role = "owner" | "officer" | "member";
export type Guild = {
  id: string; slug: string; name: string; realm: string; owner: string; join_code: string;
  discord_server_id: string | null; discord_channel_id: string | null; latest_upload_id: number | null;
  public: boolean; upload_token_hash: string | null;
  timezone: string; reset_weekday: number; remind_minutes: number; sr_per_raid: number; sr_weights: boolean; split_priority: string;
  listed: boolean; faction: string; pitch: string; raid_times: string; wanted: Record<string, string>; discord_invite: string; language: string;
  discord_server_name?: string; discord_channel_name?: string; discord_officer_channel_id?: string | null; discord_officer_channel_name?: string;
  discord_announce_channel_id?: string | null; discord_announce_channel_name?: string; discord_recap?: boolean;
  region: "us" | "eu"; blizzard_slug: string | null; auto_join: boolean; roster_synced_at: string | null;
};

// The signed-in person, or null.
export async function currentUser() {
  const supabase = await supabaseServer();
  const { data } = await supabase.auth.getUser();
  return data.user ?? null;
}

export async function requireUser() {
  const user = await currentUser();
  if (!user) redirect("/signin");
  return user;
}

const RANK: Record<Role, number> = { member: 1, officer: 2, owner: 3 };
export const atLeast = (role: Role, need: Role) => RANK[role] >= RANK[need];

// A guild and the visitor's role in it; 404 if it doesn't exist or they're not in it
// (unless it's public and they only need to read).
export async function guildFor(slug: string, need: Role = "member") {
  const user = await currentUser();
  const db = admin();
  const { data: guild } = await db.from("guilds").select("*").eq("slug", slug).maybeSingle<Guild>();
  if (!guild) notFound();
  let role: Role | null = null;
  if (user) {
    const { data: m } = await db.from("guild_members").select("role").eq("guild_id", guild.id).eq("user_id", user.id)
      .maybeSingle<{ role: Role }>();
    role = m?.role ?? null;
  }
  if (!role && !(guild.public && need === "member")) {
    if (!user) redirect(`/signin?next=${encodeURIComponent(`/g/${slug}`)}`);
    notFound();
  }
  if (need !== "member" && (!role || !atLeast(role, need))) notFound();
  return { guild, role, user };
}

// The guild's newest upload, read.
export async function latestExport(guild: Guild): Promise<{ data: Export; at: string; by: string; source: string } | null> {
  if (!guild.latest_upload_id) return null;
  const { data } = await admin().from("uploads").select("data, created_at, character, source")
    .eq("id", guild.latest_upload_id).maybeSingle<{ data: Export; created_at: string; character: string; source: string }>();
  if (!data) return null;
  return { data: data.data, at: data.created_at, by: data.character, source: data.source };
}

export { decodeExport };
