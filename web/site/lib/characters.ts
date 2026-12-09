import { admin } from "./supabase/admin";
import {
  blizzardOn, guildRoster, guildSlug, characterSummary, characterEquipment, classToken, displayName,
  type Region, type CharacterSummary, type EquippedItem,
} from "./blizzard";

const HOUR = 3600_000;
const ROSTER_EVERY = 3 * HOUR;
const PROFILE_EVERY = 6 * HOUR;

export type Character = {
  id: number; region: Region; slug: string; name: string; user_id: string | null; verified: boolean;
  level: number; class: string; race: string; guild_name: string; guild_rank: number | null; item_level: number | null; updated_at: string;
  blizzard_id?: number | null;
};

type GuildRef = { id: string; name: string; region: Region; blizzard_slug: string | null; auto_join: boolean; roster_synced_at: string | null };

export const sameName = (a: string, b: string) => a.trim().toLocaleLowerCase() === b.trim().toLocaleLowerCase();

// Fill in a character's level, class and guild from Blizzard; keeps what we had on a miss.
export async function refreshCharacter(region: Region, slug: string, extra: Partial<Character> = {}) {
  const s = await characterSummary(region, slug);
  const row: Partial<Character> & { region: Region; slug: string; name: string } = {
    region, slug, name: extra.name || displayName(slug), ...extra, updated_at: new Date().toISOString(),
  };
  if (s) {
    row.level = s.level ?? row.level ?? 0;
    row.class = classToken(s.character_class?.name) || row.class || "";
    row.race = s.race?.name ?? row.race ?? "";
    row.guild_name = s.guild?.name ?? "";
    row.item_level = s.equipped_item_level ?? s.average_item_level ?? null;
    if (s.id) row.blizzard_id = s.id;
  }
  const { data } = await admin().from("characters").upsert(row, { onConflict: "region,slug" }).select("*").single<Character>();
  return { character: data, found: Boolean(s) };
}

// Put a linked player into every guild on the site that one of their verified characters is in.
// Returns the guild names they were added to.
export async function autoJoin(userId: string) {
  const db = admin();
  const { data: chars } = await db.from("characters").select("*").eq("user_id", userId).eq("verified", true).neq("guild_name", "");
  if (!chars?.length) return [];
  const { data: guilds } = await db.from("guilds").select("id, name, region, auto_join").eq("auto_join", true);
  const { data: mine } = await db.from("guild_members").select("guild_id").eq("user_id", userId);
  const already = new Set((mine ?? []).map((m) => m.guild_id));
  const joined: string[] = [];
  for (const g of guilds ?? []) {
    if (already.has(g.id)) continue;
    const best = (chars as Character[]).filter((c) => c.region === g.region && sameName(c.guild_name, g.name)).sort((a, b) => b.level - a.level)[0];
    if (!best) continue;
    const { error } = await db.from("guild_members").insert({ guild_id: g.id, user_id: userId, role: "member", character: best.name });
    if (!error) { joined.push(g.name); already.add(g.id); }
  }
  return joined;
}

// Pull the guild's roster from Blizzard (at most every few hours unless forced), note every
// member as a character, and add linked players who are in it.
export async function syncRoster(guild: GuildRef, force = false) {
  if (!blizzardOn()) return { ok: false, reason: "off" as const };
  if (!force && guild.roster_synced_at && Date.now() - Date.parse(guild.roster_synced_at) < ROSTER_EVERY) return { ok: true, reason: "fresh" as const };
  const db = admin();
  const slug = guild.blizzard_slug || guildSlug(guild.name);
  const members = await guildRoster(guild.region, slug);
  await db.from("guilds").update({ roster_synced_at: new Date().toISOString() }).eq("id", guild.id);
  if (!members) return { ok: false, reason: "missing" as const };
  await db.from("blizzard_rosters").upsert({ guild_id: guild.id, members, fetched_at: new Date().toISOString() });
  const now = new Date().toISOString();
  for (let i = 0; i < members.length; i += 200) {
    const rows = members.slice(i, i + 200).map((m) => ({
      region: guild.region, slug: m.slug, name: m.name, level: m.level, class: m.class, guild_name: guild.name, guild_rank: m.rank,
      blizzard_id: m.id ?? null, updated_at: now,
    }));
    await db.from("characters").upsert(rows, { onConflict: "region,slug" });
  }
  // Characters that left: clear the guild so they stop matching.
  const inRoster = new Set(members.map((m) => m.slug));
  const { data: listed } = await db.from("characters").select("slug").eq("region", guild.region).ilike("guild_name", guild.name);
  const gone = (listed ?? []).map((c) => c.slug).filter((s) => !inRoster.has(s));
  if (gone.length) await db.from("characters").update({ guild_name: "", guild_rank: null }).eq("region", guild.region).in("slug", gone);
  // Linked players in this guild who aren't members on the site yet.
  if (guild.auto_join) {
    const { data: linked } = await db.from("characters").select("user_id").eq("region", guild.region).ilike("guild_name", guild.name)
      .eq("verified", true).not("user_id", "is", null);
    for (const u of new Set((linked ?? []).map((c) => c.user_id as string))) await autoJoin(u);
  }
  return { ok: true, reason: "synced" as const, count: members.length };
}

export async function blizzardRoster(guildId: string) {
  const { data } = await admin().from("blizzard_rosters").select("members, fetched_at").eq("guild_id", guildId)
    .maybeSingle<{ members: { slug: string; name: string; level: number; class: string; rank: number }[]; fetched_at: string }>();
  return data;
}

// A character's page data, cached for a few hours.
export async function characterProfile(region: Region, slug: string) {
  const db = admin();
  const { data: cached } = await db.from("character_profiles").select("*").eq("region", region).eq("slug", slug)
    .maybeSingle<{ summary: CharacterSummary | null; equipment: { equipped_items?: EquippedItem[] } | null; fetched_at: string }>();
  if (cached && Date.now() - Date.parse(cached.fetched_at) < PROFILE_EVERY) return cached;
  if (!blizzardOn()) return cached;
  const [summary, equipment] = await Promise.all([characterSummary(region, slug), characterEquipment(region, slug)]);
  if (!summary && cached) return cached;
  const row = { region, slug, summary, equipment, fetched_at: new Date().toISOString() };
  await db.from("character_profiles").upsert(row);
  return row;
}
