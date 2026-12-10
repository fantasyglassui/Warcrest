"use server";
import { keepLayout } from "@/lib/talents";
import { createHash, randomBytes } from "node:crypto";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { admin } from "@/lib/supabase/admin";
import { guildFor, requireUser, type Role } from "@/lib/auth";
import { decodeExport, sameGuild, ExportError } from "@/lib/exportCode";
import { syncRoster } from "@/lib/characters";
import { botStatus, botTest } from "@/lib/discordBot";

const text = (f: FormData, k: string, max = 60) => String(f.get(k) ?? "").trim().slice(0, max);
const back = (slug: string, page: string, msg?: string, ok = false) =>
  redirect(`/g/${slug}/${page}${msg ? `?${ok ? "ok" : "error"}=${encodeURIComponent(msg)}` : ""}`);

async function member(slug: string, need: Role = "member") {
  const user = await requireUser();
  const ctx = await guildFor(slug, need);
  if (!ctx.role) redirect(`/g/${slug}`);
  const { data } = await admin().from("guild_members").select("character").eq("guild_id", ctx.guild.id).eq("user_id", user.id).single<{ character: string }>();
  return { ...ctx, user, character: data?.character ?? "" };
}

// Paste a /wc export code.
export async function uploadCode(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, character } = await member(slug);
  let data;
  try {
    data = decodeExport(String(form.get("code") ?? ""));
  } catch (e) {
    back(slug, "upload", e instanceof ExportError ? e.message : "That export couldn't be read.");
  }
  if (!sameGuild(data!.guild, guild.name)) back(slug, "upload", `That export is from <${data!.guild}>, not <${guild.name}>.`);
  const db = admin();
  const { data: up, error } = await db.from("uploads").insert({
    guild_id: guild.id, user_id: user.id, character: data!.by || character, source: "code", addon_version: data!.addon,
    exported_at: new Date((data!.t || Date.now() / 1000) * 1000).toISOString(), data: data!,
  }).select("id").single<{ id: number }>();
  if (error || !up) back(slug, "upload", "Saving the upload didn't work. Try again.");
  await db.from("guilds").update({ latest_upload_id: up!.id }).eq("id", guild.id);
  await keepLayout(data!).catch(() => {});
  revalidatePath(`/g/${slug}`, "layout");
  back(slug, "upload", `Uploaded: ${data!.roster.length} members, ${data!.kills.length} kills, ${data!.raids.length} raids.`, true);
}

// Sign up for a raid from the site.
export async function signUp(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, character } = await member(slug);
  const status = text(form, "status");
  const role = text(form, "role");
  if (!["accept", "tentative", "decline"].includes(status) || !["tank", "healer", "dps"].includes(role)) back(slug, "raids");
  await admin().from("web_signups").upsert({
    guild_id: guild.id, raid_id: text(form, "raid", 80), user_id: user.id, character: text(form, "character", 40) || character,
    status, role, note: text(form, "note", 120), source: "web", updated_at: new Date().toISOString(),
  }, { onConflict: "guild_id,raid_id,character" });
  revalidatePath(`/g/${slug}/raids`);
  back(slug, "raids", "Signed up.", true);
}

// Soft reserve an item (two per raid).
export async function reserve(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, character } = await member(slug);
  const raid = text(form, "raid", 80);
  const item = text(form, "item", 80);
  if (!item) back(slug, "raids");
  const db = admin();
  const { count } = await db.from("soft_reserves").select("id", { count: "exact", head: true })
    .eq("guild_id", guild.id).eq("raid_id", raid).eq("character", character);
  if ((count ?? 0) >= 2) back(slug, "raids", "You've already reserved two items for this raid. Remove one first.");
  await db.from("soft_reserves").insert({ guild_id: guild.id, raid_id: raid, user_id: user.id, character, item });
  revalidatePath(`/g/${slug}/raids`);
  back(slug, "raids", `Reserved ${item}.`, true);
}

export async function unreserve(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, role } = await member(slug);
  const q = admin().from("soft_reserves").delete().eq("guild_id", guild.id).eq("id", Number(form.get("id")));
  await (role === "member" ? q.eq("user_id", user.id) : q);
  revalidatePath(`/g/${slug}/raids`);
  back(slug, "raids");
}

// "Away from ... to ...".
export async function addAbsence(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, character } = await member(slug);
  const from = text(form, "from", 10), to = text(form, "to", 10);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(from) || !/^\d{4}-\d{2}-\d{2}$/.test(to) || to < from) back(slug, "absences", "Pick a start and end date (the end on or after the start).");
  await admin().from("absences").insert({ guild_id: guild.id, user_id: user.id, character, from_date: from, to_date: to, note: text(form, "note", 120) });
  revalidatePath(`/g/${slug}/absences`);
  back(slug, "absences", "Saved.", true);
}

export async function removeAbsence(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, role } = await member(slug);
  const q = admin().from("absences").delete().eq("guild_id", guild.id).eq("id", Number(form.get("id")));
  await (role === "member" ? q.eq("user_id", user.id) : q);
  revalidatePath(`/g/${slug}/absences`);
  back(slug, "absences");
}

// Officer: a new upload key for the companion app (shown once).
export async function newUploadKey(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const key = `wck_${randomBytes(24).toString("base64url")}`;
  await admin().from("guilds").update({ upload_token_hash: createHash("sha256").update(key).digest("hex") }).eq("id", guild.id);
  redirect(`/g/${slug}/upload?key=${encodeURIComponent(key)}`);
}

export async function newJoinCode(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  await admin().from("guilds").update({ join_code: randomBytes(6).toString("hex") }).eq("id", guild.id);
  back(slug, "settings", "New join code made. The old one no longer works.", true);
}

export async function setRole(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await member(slug, "owner");
  const target = text(form, "user", 64);
  const role = text(form, "role");
  if (target === user.id || !["officer", "member", "remove"].includes(role)) back(slug, "settings");
  const q = admin().from("guild_members");
  if (role === "remove") await q.delete().eq("guild_id", guild.id).eq("user_id", target);
  else await q.update({ role }).eq("guild_id", guild.id).eq("user_id", target).neq("role", "owner");
  back(slug, "settings", "Saved.", true);
}

export async function setPublic(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  await admin().from("guilds").update({ public: form.get("public") === "on" }).eq("id", guild.id);
  back(slug, "settings", "Saved.", true);
}

// The Discord bot: the weekly recap on or off, and how long before a raid it pings sign-ups.
export async function saveDiscord(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const remind = Math.max(0, Math.min(240, Number(form.get("remind_minutes")) || 0));
  await admin().from("guilds").update({ discord_recap: form.get("discord_recap") === "on", remind_minutes: remind }).eq("id", guild.id);
  back(slug, "settings", "Saved.", true);
}

// Where the bot posts: a channel each for raids, officer news and announcements,
// picked on Settings from the channels the bot can see.
const KINDS = {
  raids: ["discord_channel_id", "discord_channel_name"],
  officers: ["discord_officer_channel_id", "discord_officer_channel_name"],
  announcements: ["discord_announce_channel_id", "discord_announce_channel_name"],
} as const;

export async function saveChannels(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  if (!guild.discord_server_id) back(slug, "settings", "Connect Discord first.");
  const status = await botStatus(guild.discord_server_id!);
  if (!status.online || !status.inServer) back(slug, "settings", "Couldn't reach the bot in your server. Try again in a minute.");
  const channels = status.online && status.inServer ? status.channels : [];
  const patch: Record<string, string | null> = {};
  for (const [kind, [idCol, nameCol]] of Object.entries(KINDS)) {
    const id = text(form, kind, 40);
    const ch = channels.find((c) => c.id === id);
    patch[idCol] = ch ? ch.id : null;
    patch[nameCol] = ch ? ch.name : null;
  }
  if (!patch.discord_channel_id) back(slug, "settings", "Pick a channel for raids.");
  await admin().from("guilds").update(patch).eq("id", guild.id);
  revalidatePath(`/g/${slug}`, "layout");
  back(slug, "settings", "Saved. The bot posts there from now on.", true);
}

export async function testChannel(form: FormData) {
  const slug = text(form, "slug");
  const { guild, character } = await member(slug, "officer");
  const kind = text(form, "kind") as keyof typeof KINDS;
  const id = (KINDS[kind] ? (guild as Record<string, unknown>)[KINDS[kind][0]] : null) as string | null
    ?? (guild.discord_channel_id as string | null);
  if (!guild.discord_server_id || !id) back(slug, "settings", "Pick a channel and save it first.");
  const r = await botTest(guild.discord_server_id!, id!, `👋 Warcrest test message from ${character || "an officer"}: this is where ${kind === "officers" ? "officer news" : kind === "announcements" ? "announcements" : "raids"} will be posted.`);
  back(slug, "settings", r.ok ? "Test message sent. Check Discord." : r.reason ?? "Couldn't send it.", r.ok);
}

export async function disconnectDiscord(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  await admin().from("guilds").update({ discord_server_id: null, discord_server_name: null }).eq("id", guild.id);
  revalidatePath(`/g/${slug}`, "layout");
  back(slug, "settings", "Discord disconnected. The bot stays in your server until you remove it there.", true);
}

// Where the guild is on Blizzard's armory, and whether linked players join on their own.
export async function saveBlizzard(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const region = form.get("region") === "eu" ? "eu" : "us";
  const blizzardSlug = text(form, "blizzard_slug", 80).toLowerCase() || null;
  const autoJoin = form.get("auto_join") === "on";
  await admin().from("guilds").update({ region, blizzard_slug: blizzardSlug, auto_join: autoJoin, roster_synced_at: null }).eq("id", guild.id);
  const r = await syncRoster({ ...guild, region, blizzard_slug: blizzardSlug, auto_join: autoJoin, roster_synced_at: null }, true);
  revalidatePath(`/g/${slug}`, "layout");
  back(slug, "settings", rosterMessage(r), r.ok);
}

export async function syncNow(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const r = await syncRoster(guild, true);
  revalidatePath(`/g/${slug}`, "layout");
  back(slug, "settings", rosterMessage(r), r.ok);
}

function rosterMessage(r: Awaited<ReturnType<typeof syncRoster>>) {
  if (r.reason === "off") return "Blizzard's API isn't set up on this site yet.";
  if (r.reason === "missing") return "Blizzard's armory didn't find the guild. Check its name, region and armory name.";
  return `Roster updated from Blizzard${"count" in r && r.count != null ? `: ${r.count} members` : ""}.`;
}

// Let in (or turn away) someone who typed their character's name.
export async function answerRequest(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const id = Number(form.get("id"));
  const yes = form.get("answer") === "approve";
  const db = admin();
  const { data: req } = await db.from("join_requests").select("user_id, character").eq("id", id).eq("guild_id", guild.id).maybeSingle<{ user_id: string; character: string }>();
  if (!req) back(slug, "settings");
  await db.from("join_requests").update({ status: yes ? "approved" : "declined" }).eq("id", id);
  if (yes) await db.from("guild_members").upsert({ guild_id: guild.id, user_id: req!.user_id, role: "member", character: req!.character }, { onConflict: "guild_id,user_id", ignoreDuplicates: true });
  revalidatePath(`/g/${slug}`, "layout");
  back(slug, "settings", yes ? `${req!.character} joined.` : `Turned away ${req!.character}.`, true);
}
