"use server";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { admin } from "@/lib/supabase/admin";
import { guildFor, requireUser, atLeast, type Role } from "@/lib/auth";
import { parseRclc, readBisCode, SLOTS, ALL_SPECS } from "@/lib/loot";

const text = (f: FormData, k: string, max = 60) => String(f.get(k) ?? "").trim().slice(0, max);
const go = (path: string, msg?: string, ok = false) => redirect(`${path}${msg ? `${path.includes("?") ? "&" : "?"}${ok ? "ok" : "error"}=${encodeURIComponent(msg)}` : ""}`);

async function member(slug: string, need: Role = "member") {
  const user = await requireUser();
  const ctx = await guildFor(slug, need);
  if (!ctx.role) redirect(`/g/${slug}`);
  const { data } = await admin().from("guild_members").select("character").eq("guild_id", ctx.guild.id).eq("user_id", user.id).single<{ character: string }>();
  return { ...ctx, user, character: data?.character ?? "", officer: atLeast(ctx.role!, "officer") };
}
// "Lionheart Helm #12640" or "#12640" or "Lionheart Helm"
function itemField(v: string) {
  const m = /#(\d{1,7})\s*$/.exec(v);
  const id = m ? Number(m[1]) : undefined;
  const name = (m ? v.slice(0, m.index) : v).trim().slice(0, 80);
  return { name: name || (id ? `Item ${id}` : ""), id };
}

// ---- Soft reserves on site raids ----
export async function reserveItem(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, character, officer } = await member(slug);
  const raidId = text(form, "raid", 40);
  const page = `/g/${slug}/r/${raidId}`;
  const it = itemField(text(form, "item", 100));
  if (!it.name) go(page, "Type the item's name.");
  const db = admin();
  const { data: raid } = await db.from("site_raids").select("status").eq("id", raidId).eq("guild_id", guild.id).maybeSingle<{ status: string }>();
  if (!raid) go(`/g/${slug}/schedule`);
  if (raid!.status !== "open" && !officer) go(page, "Reserves are closed for this raid.");
  const who = (officer && text(form, "character", 40)) || character;
  const limit = guild.sr_per_raid ?? 2;
  const { count } = await db.from("site_reserves").select("id", { count: "exact", head: true }).eq("raid_id", raidId).eq("character", who);
  if ((count ?? 0) >= limit) go(page, `${who} already has ${limit} reserve${limit === 1 ? "" : "s"} for this raid.`);
  const { error } = await db.from("site_reserves").insert({ raid_id: raidId, guild_id: guild.id, user_id: who === character ? user.id : null, character: who, item: it.name, item_id: it.id ?? null });
  if (error) go(page, "That item is already reserved by them.");
  revalidatePath(page);
  go(page, `${who} reserved ${it.name}.`, true);
}

export async function unreserveItem(form: FormData) {
  const slug = text(form, "slug");
  const { user, officer } = await member(slug);
  const raidId = text(form, "raid", 40);
  const q = admin().from("site_reserves").delete().eq("id", Number(form.get("id"))).eq("raid_id", raidId);
  await (officer ? q : q.eq("user_id", user.id));
  revalidatePath(`/g/${slug}/r/${raidId}`);
  go(`/g/${slug}/r/${raidId}`);
}

// ---- Loot history ----
export async function addAward(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await member(slug, "officer");
  const it = itemField(text(form, "item", 100));
  const who = text(form, "character", 40);
  if (!it.name || !who) go(`/g/${slug}/loot`, "Give the character and the item.");
  await admin().from("loot_history").insert({
    guild_id: guild.id, raid_id: text(form, "raid", 40) || null, character: who, item: it.name, item_id: it.id ?? null,
    boss: text(form, "boss", 60), response: text(form, "response", 40), note: text(form, "note", 120), source: "site", created_by: user.id,
  });
  revalidatePath(`/g/${slug}/loot`);
  go(`/g/${slug}/loot`, `${who} got ${it.name}.`, true);
}

export async function deleteAward(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  await admin().from("loot_history").delete().eq("id", Number(form.get("id"))).eq("guild_id", guild.id);
  go(`/g/${slug}/loot`, "Removed.", true);
}

export async function importRclc(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await member(slug, "officer");
  const { awards, skipped } = parseRclc(String(form.get("csv") ?? "").slice(0, 1_000_000));
  if (!awards.length) go(`/g/${slug}/loot`, "No awards found. In game: RCLootCouncil > History > Export > CSV, then paste it all here.");
  const rows = awards.map((a) => ({ guild_id: guild.id, character: a.character, item: a.item, item_id: a.itemId ?? null, boss: a.boss, response: a.response, note: a.note, source: "rclc", awarded_at: a.at.toISOString(), created_by: user.id }));
  let added = 0;
  for (let i = 0; i < rows.length; i += 200) {
    const { data } = await admin().from("loot_history").upsert(rows.slice(i, i + 200), { onConflict: "guild_id,character,item,awarded_at", ignoreDuplicates: true }).select("id");
    added += data?.length ?? 0;
  }
  revalidatePath(`/g/${slug}/loot`);
  go(`/g/${slug}/loot`, `Imported ${added} award${added === 1 ? "" : "s"}${awards.length - added ? ` (${awards.length - added} were already here)` : ""}${skipped ? `, ${skipped} lines skipped` : ""}.`, true);
}

export async function saveLootSettings(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await member(slug, "officer");
  const n = Math.min(5, Math.max(0, Number(form.get("sr_per_raid")) || 0));
  await admin().from("guilds").update({ sr_per_raid: n, sr_weights: form.get("sr_weights") === "on" }).eq("id", guild.id);
  revalidatePath(`/g/${slug}`, "layout");
  go(`/g/${slug}/loot`, "Saved.", true);
}

// ---- Loot council ----
export async function openCouncil(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await member(slug, "officer");
  const it = itemField(text(form, "item", 100));
  const candidates = [...new Set(String(form.get("candidates") ?? "").split(/[\n,]/).map((s) => s.trim().slice(0, 40)).filter(Boolean))].slice(0, 25);
  if (!it.name || candidates.length < 1) go(`/g/${slug}/loot/council`, "Give the item and at least one candidate.");
  await admin().from("loot_councils").insert({ guild_id: guild.id, raid_id: text(form, "raid", 40) || null, item: it.name, item_id: it.id ?? null, candidates, created_by: user.id });
  go(`/g/${slug}/loot/council`, `Vote open for ${it.name}.`, true);
}

export async function councilVote(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await member(slug, "officer");
  const id = text(form, "id", 40);
  const db = admin();
  const { data: c } = await db.from("loot_councils").select("status, candidates").eq("id", id).eq("guild_id", guild.id).maybeSingle<{ status: string; candidates: string[] }>();
  const pick = text(form, "candidate", 40);
  if (!c || c.status !== "open" || !c.candidates.includes(pick)) go(`/g/${slug}/loot/council`);
  await db.from("loot_votes").upsert({ council_id: id, user_id: user.id, candidate: pick });
  go(`/g/${slug}/loot/council`);
}

export async function closeCouncil(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await member(slug, "officer");
  const id = text(form, "id", 40);
  const winner = text(form, "winner", 40);
  const db = admin();
  const { data: c } = await db.from("loot_councils").select("*").eq("id", id).eq("guild_id", guild.id).maybeSingle();
  if (!c || c.status !== "open") go(`/g/${slug}/loot/council`);
  if (winner && !(c!.candidates as string[]).includes(winner)) go(`/g/${slug}/loot/council`);
  await db.from("loot_councils").update({ status: "closed", winner: winner || null }).eq("id", id);
  if (winner) await db.from("loot_history").insert({ guild_id: guild.id, raid_id: c!.raid_id, character: winner, item: c!.item, item_id: c!.item_id, response: "Council", source: "council", created_by: user.id });
  revalidatePath(`/g/${slug}/loot`);
  go(`/g/${slug}/loot/council`, winner ? `${c!.item} goes to ${winner}.` : "Vote closed with no winner.", true);
}

// ---- BiS lists ----
export async function saveBis(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, character, officer } = await member(slug);
  const who = (officer && text(form, "character", 40)) || character;
  const code = text(form, "code", 20000);
  let spec = text(form, "spec", 40), phase = Math.min(6, Math.max(1, Number(form.get("phase")) || 1));
  let items: Record<string, { name: string; id?: number }> = {};
  if (code) {
    const read = readBisCode(code);
    if (!read) go(`/g/${slug}/bis`, "That isn't a Warcrest BiS code.");
    ({ spec, phase, items } = read!);
  } else {
    for (const s of SLOTS) { const v = itemField(text(form, `slot_${s}`, 100)); if (v.name) items[s] = v; }
  }
  if (!ALL_SPECS.includes(spec)) go(`/g/${slug}/bis`, "Pick a spec.");
  await admin().from("bis_lists").upsert({ guild_id: guild.id, user_id: who === character ? user.id : null, character: who, spec, phase, items, updated_at: new Date().toISOString() }, { onConflict: "guild_id,character,spec,phase" });
  go(`/g/${slug}/bis?c=${encodeURIComponent(who)}&spec=${encodeURIComponent(spec)}&phase=${phase}`, "BiS list saved.", true);
}

// ---- Gear planner ----
export async function saveGearPlan(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user, character, officer } = await member(slug);
  const who = (officer && text(form, "character", 40)) || character;
  const spec = text(form, "spec", 40);
  if (!ALL_SPECS.includes(spec)) go(`/g/${slug}/gear`, "Pick a spec.");
  const weights: Record<string, number> = {};
  for (const part of text(form, "weights", 2000).split(/[\n,]/)) {
    const m = /^\s*([A-Za-z_ ]+?)\s*[=:]\s*(-?\d+(?:\.\d+)?)\s*$/.exec(part);
    if (m) weights[m[1].trim().toUpperCase().replace(/\s+/g, "_")] = Number(m[2]);
  }
  const candidates: Record<string, number[]> = {};
  for (const s of SLOTS) {
    const ids = text(form, `c_${s}`, 400).split(/[\s,]+/).map((x) => Number(x.replace("#", ""))).filter((n) => Number.isInteger(n) && n > 0).slice(0, 12);
    if (ids.length) candidates[s] = ids;
  }
  await admin().from("gear_plans").upsert({ guild_id: guild.id, user_id: who === character ? user.id : null, character: who, spec, weights, candidates, updated_at: new Date().toISOString() }, { onConflict: "guild_id,character,spec" });
  go(`/g/${slug}/gear?c=${encodeURIComponent(who)}&spec=${encodeURIComponent(spec)}`, "Saved.", true);
}
