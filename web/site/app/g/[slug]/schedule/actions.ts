"use server";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { admin } from "@/lib/supabase/admin";
import { guildFor, requireUser, type Role } from "@/lib/auth";
import { zonedToUtc, materializeSeries, ROLES, type RaidRole, type RaidStatus } from "@/lib/schedule";

const text = (f: FormData, k: string, max = 60) => String(f.get(k) ?? "").trim().slice(0, max);
const int = (f: FormData, k: string, d: number, lo: number, hi: number) => {
  const n = Math.round(Number(f.get(k)));
  return Number.isFinite(n) ? Math.min(hi, Math.max(lo, n)) : d;
};
const go = (path: string, msg?: string, ok = false) => redirect(`${path}${msg ? `?${ok ? "ok" : "error"}=${encodeURIComponent(msg)}` : ""}`);

async function member(slug: string, need: Role = "member") {
  const user = await requireUser();
  const ctx = await guildFor(slug, need);
  if (!ctx.role) redirect(`/g/${slug}`);
  const { data } = await admin().from("guild_members").select("character").eq("guild_id", ctx.guild.id).eq("user_id", user.id).single<{ character: string }>();
  return { ...ctx, user, character: data?.character ?? "" };
}
const refresh = (slug: string) => revalidatePath(`/g/${slug}`, "layout");

// Officer: plan a raid, once or every week.
export async function createRaid(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await member(slug, "officer");
  const page = `/g/${slug}/schedule`;
  const title = text(form, "title", 80), date = text(form, "date", 10), time = text(form, "time", 5);
  if (!title || !/^\d{4}-\d{2}-\d{2}$/.test(date) || !/^\d{2}:\d{2}$/.test(time)) go(page, "Give the raid a name, a day and a start time.");
  const tz = guild.timezone || "America/New_York";
  const at = zonedToUtc(date, time, tz);
  const base = {
    guild_id: guild.id, title, instance: text(form, "instance", 60), duration_min: int(form, "duration", 180, 30, 600),
    split: text(form, "split", 30), size: int(form, "size", 40, 5, 40), notes: text(form, "notes", 500),
  };
  const db = admin();
  if (form.get("weekly") === "on") {
    const { data: s, error } = await db.from("raid_series").insert({ ...base, weekday: new Date(`${date}T12:00:00Z`).getUTCDay(), start_time: time,
      weeks_ahead: int(form, "weeks", 3, 1, 8), created_by: user.id }).select("id").single();
    if (error || !s) go(page, "Saving didn't work. Try again.");
    await materializeSeries(guild.id, tz);
  } else {
    if (at.getTime() < Date.now() - 3600_000) go(page, "That time has already passed.");
    await db.from("site_raids").insert({ ...base, starts_at: at.toISOString(), created_by: user.id });
  }
  refresh(slug);
  go(page, `${title} is on the schedule.`, true);
}

export async function editRaid(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const id = text(form, "id", 40);
  const page = `/g/${slug}/r/${id}`;
  const tz = guild.timezone || "America/New_York";
  const date = text(form, "date", 10), time = text(form, "time", 5);
  const patch: Record<string, unknown> = {
    title: text(form, "title", 80), instance: text(form, "instance", 60), split: text(form, "split", 30),
    size: int(form, "size", 40, 5, 40), duration_min: int(form, "duration", 180, 30, 600), notes: text(form, "notes", 500), updated_at: new Date().toISOString(),
  };
  if (/^\d{4}-\d{2}-\d{2}$/.test(date) && /^\d{2}:\d{2}$/.test(time)) patch.starts_at = zonedToUtc(date, time, tz).toISOString();
  if (!patch.title) go(page, "The raid needs a name.");
  await admin().from("site_raids").update(patch).eq("id", id).eq("guild_id", guild.id);
  refresh(slug);
  go(page, "Saved.", true);
}

export async function setRaidStatus(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const id = text(form, "id", 40);
  const status = text(form, "status");
  const db = admin();
  if (status === "delete") {
    await db.from("site_raids").delete().eq("id", id).eq("guild_id", guild.id);
    refresh(slug);
    go(`/g/${slug}/schedule`, "Raid deleted.", true);
  }
  if (!["open", "locked", "cancelled"].includes(status)) go(`/g/${slug}/r/${id}`);
  await db.from("site_raids").update({ status, updated_at: new Date().toISOString() }).eq("id", id).eq("guild_id", guild.id);
  refresh(slug);
  go(`/g/${slug}/r/${id}`, status === "cancelled" ? "Raid cancelled." : status === "locked" ? "Sign-ups closed." : "Sign-ups open.", true);
}

export async function stopSeries(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const id = text(form, "id", 40);
  const db = admin();
  await db.from("raid_series").update({ active: false }).eq("id", id).eq("guild_id", guild.id);
  if (form.get("future") === "on") await db.from("site_raids").delete().eq("series_id", id).gt("starts_at", new Date().toISOString());
  refresh(slug);
  go(`/g/${slug}/schedule`, "Weekly raid stopped.", true);
}

// Sign up, bench, maybe or absent; members for themselves, officers for anyone.
export async function raidSignUp(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, role, character } = await member(slug);
  const id = text(form, "id", 40);
  // Back to the page the form was on (the guild home's quick answer), else the raid.
  const back = text(form, "back", 200);
  const page = back.startsWith(`/g/${slug}`) && !back.includes("//") ? back : `/g/${slug}/r/${id}`;
  // One-tap buttons send both at once: pick = "signed:tank".
  const [pickStatus, pickRole] = text(form, "pick", 30).split(":");
  const status = (pickStatus || text(form, "status")) as RaidStatus;
  const r = (pickRole || text(form, "role")) as RaidRole;
  if (!["signed", "bench", "tentative", "absent"].includes(status) || !ROLES.includes(r)) go(page);
  const db = admin();
  const { data: raid } = await db.from("site_raids").select("status, guild_id").eq("id", id).maybeSingle<{ status: string; guild_id: string }>();
  if (!raid || raid.guild_id !== guild.id) go(`/g/${slug}/schedule`);
  const officer = role === "officer" || role === "owner";
  if (raid!.status !== "open" && !officer) go(page, raid!.status === "locked" ? "Sign-ups are closed for this raid." : "This raid is cancelled.");
  const who = (officer && text(form, "character", 40)) || character;
  if (!who) go(page, "Set your main character first (Your guilds).");
  await db.from("raid_signups").upsert({
    raid_id: id, guild_id: guild.id, user_id: who === character ? user.id : null, character: who, class: text(form, "class", 20).toUpperCase(),
    role: r, status, ...(form.has("note") ? { note: text(form, "note", 120) } : {}), ...(form.has("spec") ? { spec: text(form, "spec", 20) } : {}),
    source: "web", updated_at: new Date().toISOString(),
  }, { onConflict: "raid_id,character" });
  refresh(slug);
  go(page, `${who}: ${status === "signed" ? "signed up" : status}.`, true);
}

export async function removeSignup(form: FormData) {
  const slug = text(form, "slug");
  const { user, role } = await member(slug);
  const id = text(form, "id", 40);
  const q = admin().from("raid_signups").delete().eq("id", Number(form.get("signup"))).eq("raid_id", id);
  await (role === "member" ? q.eq("user_id", user.id) : q);
  refresh(slug);
  go(`/g/${slug}/r/${id}`);
}

export async function saveScheduleSettings(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const tz = text(form, "timezone", 60);
  try { new Intl.DateTimeFormat("en-US", { timeZone: tz }); } catch { go(`/g/${slug}/schedule`, "That time zone isn't one I know."); }
  await admin().from("guilds").update({ timezone: tz, reset_weekday: int(form, "reset", 2, 0, 6), remind_minutes: int(form, "remind", 60, 0, 1440) }).eq("id", guild.id);
  refresh(slug);
  go(`/g/${slug}/schedule`, "Saved.", true);
}

// Officer: direct-message everyone who hasn't answered this raid (the bot does it).
export async function pingMissing(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const id = text(form, "id", 40);
  const page = `/g/${slug}/r/${id}`;
  if (!guild.discord_server_id) go(page, "Connect Discord in Settings first.");
  const { botAsk } = await import("@/lib/discordBot");
  const res = await botAsk(id);
  if (!res.ok) go(page, res.reason || "Couldn't reach the bot.");
  go(page, res.sent ? `Sent ${res.sent} message${res.sent === 1 ? "" : "s"} on Discord.` : "Everyone with Discord linked has answered already.", true);
}
