"use server";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { admin } from "@/lib/supabase/admin";
import { guildFor, requireUser, atLeast, type Role } from "@/lib/auth";
import { zonedToUtc } from "@/lib/schedule";

const text = (f: FormData, k: string, max = 60) => String(f.get(k) ?? "").trim().slice(0, max);
const int = (f: FormData, k: string, lo: number, hi: number, d = 0) => { const n = Math.round(Number(f.get(k))); return Number.isFinite(n) ? Math.min(hi, Math.max(lo, n)) : d; };
const go = (path: string, msg?: string, ok = false) => redirect(`${path}${msg ? `${path.includes("?") ? "&" : "?"}${ok ? "ok" : "error"}=${encodeURIComponent(msg)}` : ""}`);
const ROLES = ["tank", "healer", "melee", "ranged"];

async function member(slug: string, need: Role = "member") {
  const user = await requireUser();
  const ctx = await guildFor(slug, need);
  if (!ctx.role) redirect(`/g/${slug}`);
  const { data } = await admin().from("guild_members").select("character").eq("guild_id", ctx.guild.id).eq("user_id", user.id).single<{ character: string }>();
  return { ...ctx, user, character: data?.character ?? "", officer: atLeast(ctx.role!, "officer") };
}

// ---- Guild bank ----
export async function bankRequest(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, character } = await member(slug);
  const kind = text(form, "kind");
  if (!["item", "gold", "loan"].includes(kind)) go(`/g/${slug}/bank`);
  const item = text(form, "item", 80), gold = int(form, "gold", 0, 100000);
  if (kind === "item" && !item) go(`/g/${slug}/bank`, "Say which item.");
  if (kind !== "item" && gold <= 0) go(`/g/${slug}/bank`, "Say how much gold.");
  const due = text(form, "due", 10);
  await admin().from("bank_requests").insert({ guild_id: guild.id, user_id: user.id, character, kind, item, qty: int(form, "qty", 1, 200, 1), gold,
    due: kind === "loan" && /^\d{4}-\d{2}-\d{2}$/.test(due) ? due : null, reason: text(form, "reason", 300) });
  revalidatePath(`/g/${slug}/bank`);
  go(`/g/${slug}/bank`, "Request sent to the officers.", true);
}

export async function bankDecide(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await member(slug, "officer");
  const status = text(form, "status");
  if (!["approved", "declined", "given", "repaid"].includes(status)) go(`/g/${slug}/bank`);
  const patch: Record<string, unknown> = { status, decided_by: user.id, decided_at: new Date().toISOString() };
  if (status === "repaid") patch.repaid = int(form, "gold", 0, 100000);
  await admin().from("bank_requests").update(patch).eq("id", Number(form.get("id"))).eq("guild_id", guild.id);
  revalidatePath(`/g/${slug}/bank`);
  go(`/g/${slug}/bank`);
}

export async function loanPayment(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const db = admin();
  const id = Number(form.get("id"));
  const { data: r } = await db.from("bank_requests").select("gold, repaid").eq("id", id).eq("guild_id", guild.id).maybeSingle<{ gold: number; repaid: number }>();
  if (!r) go(`/g/${slug}/bank`);
  const repaid = Math.min(r!.gold, r!.repaid + int(form, "paid", 0, 100000));
  await db.from("bank_requests").update({ repaid, status: repaid >= r!.gold ? "repaid" : "given" }).eq("id", id);
  revalidatePath(`/g/${slug}/bank`);
  go(`/g/${slug}/bank`, repaid >= r!.gold ? "Loan paid off." : `${r!.gold - repaid}g still owed.`, true);
}

export async function cancelBankRequest(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await member(slug);
  await admin().from("bank_requests").delete().eq("id", Number(form.get("id"))).eq("guild_id", guild.id).eq("user_id", user.id).eq("status", "pending");
  go(`/g/${slug}/bank`);
}

// ---- Recruiting ----
export async function saveListing(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const wanted: Record<string, string> = {};
  for (const c of ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"]) {
    const v = text(form, `w_${c}`, 10);
    if (["low", "medium", "high"].includes(v)) wanted[c] = v;
  }
  const invite = text(form, "discord_invite", 120);
  await admin().from("guilds").update({
    listed: form.get("listed") === "on", faction: text(form, "faction", 20), pitch: text(form, "pitch", 2000), raid_times: text(form, "raid_times", 200),
    language: text(form, "language", 30) || "English", wanted, discord_invite: /^https:\/\/(discord\.gg|discord\.com\/invite)\//.test(invite) ? invite : "",
  }).eq("id", guild.id);
  revalidatePath(`/finder`);
  go(`/g/${slug}/recruit`, "Listing saved.", true);
}

export async function apply(form: FormData) {
  const user = await requireUser();
  const slug = text(form, "slug");
  const db = admin();
  const { data: g } = await db.from("guilds").select("id, listed").eq("slug", slug).maybeSingle<{ id: string; listed: boolean }>();
  if (!g?.listed) go(`/finder`, "That guild isn't recruiting on the site.");
  const character = text(form, "character", 40);
  if (!character) go(`/finder/${slug}`, "Give your character's name.");
  const { count } = await db.from("applications").select("id", { count: "exact", head: true }).eq("guild_id", g!.id).eq("user_id", user.id).in("stage", ["new", "talking", "trial"]);
  if ((count ?? 0) > 0) go(`/finder/${slug}`, "You already have an application open with this guild.");
  await db.from("applications").insert({ guild_id: g!.id, user_id: user.id, character, class: text(form, "class", 20).toUpperCase(), level: int(form, "level", 1, 60, 1),
    spec: text(form, "spec", 40), about: text(form, "about", 2000), experience: text(form, "experience", 2000), availability: text(form, "availability", 300), contact: text(form, "contact", 80) });
  go(`/finder/${slug}`, "Application sent. The officers will get in touch.", true);
}

export async function moveApplication(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const stage = text(form, "stage");
  if (!["new", "talking", "trial", "accepted", "declined"].includes(stage)) go(`/g/${slug}/recruit`);
  const patch: Record<string, unknown> = { stage, updated_at: new Date().toISOString() };
  if (form.has("notes")) patch.notes = text(form, "notes", 2000);
  await admin().from("applications").update(patch).eq("id", text(form, "id", 40)).eq("guild_id", guild.id);
  revalidatePath(`/g/${slug}/recruit`);
  go(`/g/${slug}/recruit`);
}

// ---- PUG raids ----
export async function createPug(form: FormData) {
  const user = await requireUser();
  const title = text(form, "title", 80), date = text(form, "date", 10), time = text(form, "time", 5), tz = text(form, "tz", 60) || "America/New_York";
  if (!title || !/^\d{4}-\d{2}-\d{2}$/.test(date) || !/^\d{2}:\d{2}$/.test(time)) go(`/pugs`, "Give the raid a name, a day and a time.");
  try { new Intl.DateTimeFormat("en-US", { timeZone: tz }); } catch { go(`/pugs`, "Unknown time zone."); }
  const at = zonedToUtc(date, time, tz);
  if (at.getTime() < Date.now()) go(`/pugs`, "That time has passed.");
  const db = admin();
  const guildSlug = text(form, "guild", 60);
  let guildId: string | null = null;
  if (guildSlug) {
    const { data: m } = await db.from("guild_members").select("guild_id, role, guilds!inner(slug)").eq("user_id", user.id).eq("guilds.slug", guildSlug).maybeSingle();
    if (m && (m.role === "officer" || m.role === "owner")) guildId = m.guild_id;
  }
  const { data: p } = await db.from("pug_raids").insert({ guild_id: guildId, host: user.id, host_character: text(form, "character", 40), title, instance: text(form, "instance", 60),
    starts_at: at.toISOString(), size: int(form, "size", 5, 40, 20), min_level: int(form, "min_level", 1, 60, 1), region: text(form, "region", 2) === "eu" ? "eu" : "us",
    notes: text(form, "notes", 1000), loot_rules: text(form, "loot", 80) || "Soft reserve (1)" }).select("id").single();
  go(`/pugs/${p!.id}`, "Your PUG is listed.", true);
}

export async function pugSignUp(form: FormData) {
  const user = await requireUser();
  const id = text(form, "id", 40);
  const db = admin();
  const { data: p } = await db.from("pug_raids").select("status, size").eq("id", id).maybeSingle<{ status: string; size: number }>();
  if (!p || p.status === "cancelled") go(`/pugs`);
  const role = text(form, "role"), status = text(form, "status") || "signed";
  if (!ROLES.includes(role) || !["signed", "bench", "tentative"].includes(status)) go(`/pugs/${id}`);
  const character = text(form, "character", 40);
  if (!character) go(`/pugs/${id}`, "Give your character's name.");
  const { count } = await db.from("pug_signups").select("id", { count: "exact", head: true }).eq("pug_id", id).eq("status", "signed").neq("user_id", user.id);
  const final = status === "signed" && (count ?? 0) >= p!.size ? "bench" : status;
  await db.from("pug_signups").upsert({ pug_id: id, user_id: user.id, character, class: text(form, "class", 20).toUpperCase(), role, status: final, reserve: text(form, "reserve", 80) }, { onConflict: "pug_id,user_id" });
  go(`/pugs/${id}`, final === "bench" && status === "signed" ? "The raid is full: you're on the bench." : "Signed up.", true);
}

export async function pugLeave(form: FormData) {
  const user = await requireUser();
  const id = text(form, "id", 40);
  const db = admin();
  const { data: p } = await db.from("pug_raids").select("host").eq("id", id).maybeSingle<{ host: string }>();
  const target = text(form, "user", 40);
  const q = db.from("pug_signups").delete().eq("pug_id", id);
  await (target && p?.host === user.id ? q.eq("user_id", target) : q.eq("user_id", user.id));
  go(`/pugs/${id}`);
}

export async function pugStatus(form: FormData) {
  const user = await requireUser();
  const id = text(form, "id", 40);
  const status = text(form, "status");
  if (!["open", "full", "cancelled"].includes(status)) go(`/pugs/${id}`);
  await admin().from("pug_raids").update({ status }).eq("id", id).eq("host", user.id);
  go(`/pugs/${id}`);
}
