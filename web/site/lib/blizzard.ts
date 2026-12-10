// Blizzard's Battle.net API for WoW: Forever. Forever has no realms: a character is
// "first-surname" in lower case and a guild is its slug. Blizzard hasn't documented the
// Forever namespace (profile-forever-{region}), so everything here fails soft: a miss or
// an error answers null and the site carries on with add-on data.

export type Region = "us" | "eu";
export const REGIONS: Region[] = ["us", "eu"];

const CLIENT_ID = () => process.env.BLIZZARD_CLIENT_ID || "";
const CLIENT_SECRET = () => process.env.BLIZZARD_CLIENT_SECRET || "";
const NS_PREFIX = () => process.env.BLIZZARD_NAMESPACE_PREFIX || "forever";
export const blizzardOn = () => Boolean(CLIENT_ID() && CLIENT_SECRET());
export const defaultRegion = (): Region => (process.env.BLIZZARD_REGION === "eu" ? "eu" : "us");

const CLASSES: Record<number, string> = {
  1: "WARRIOR", 2: "PALADIN", 3: "HUNTER", 4: "ROGUE", 5: "PRIEST", 6: "DEATHKNIGHT",
  7: "SHAMAN", 8: "MAGE", 9: "WARLOCK", 10: "MONK", 11: "DRUID",
};
export const classFromId = (id?: number) => (id && CLASSES[id]) || "";
export const classToken = (name?: string) => (name || "").toUpperCase().replace(/[^A-Z]/g, "");

// "Erlyn Farthing", "Erlyn-Farthing" or "erlyn farthing" -> "erlyn-farthing".
export function characterSlug(name: string) {
  return name.trim().toLocaleLowerCase().replace(/[\s_]+/g, "-").replace(/-+/g, "-").replace(/^-|-$/g, "");
}
// "erlyn-farthing" -> "Erlyn Farthing".
export function displayName(slugOrName: string) {
  return slugOrName.split(/[-\s]+/).filter(Boolean).map((p) => p.charAt(0).toLocaleUpperCase() + p.slice(1)).join(" ");
}
// Blizzard guild slugs: lower case, spaces to hyphens, apostrophes dropped.
export function guildSlug(name: string) {
  return name.trim().toLocaleLowerCase().replace(/['’]/g, "").replace(/\s+/g, "-");
}
// The last path part of an API link: /profile/wow/character/erlyn-farthing?... -> erlyn-farthing.
export function slugFromHref(href?: string) {
  if (!href) return "";
  try { return decodeURIComponent(new URL(href).pathname.split("/").filter(Boolean).pop() || ""); } catch { return ""; }
}

let appToken: { value: string; until: number } | null = null;

async function token() {
  if (appToken && appToken.until > Date.now()) return appToken.value;
  const res = await fetch("https://oauth.battle.net/token", {
    method: "POST",
    headers: { Authorization: "Basic " + Buffer.from(`${CLIENT_ID()}:${CLIENT_SECRET()}`).toString("base64"), "Content-Type": "application/x-www-form-urlencoded" },
    body: "grant_type=client_credentials",
    cache: "no-store",
  });
  if (!res.ok) throw new Error(`Battle.net token: ${res.status}`);
  const j = (await res.json()) as { access_token: string; expires_in: number };
  appToken = { value: j.access_token, until: Date.now() + (j.expires_in - 300) * 1000 };
  return appToken.value;
}

// GET a static-namespace path (items and other game data).
export async function staticApi<T>(region: Region, path: string): Promise<T | null> {
  if (!blizzardOn()) return null;
  try {
    const sep = path.includes("?") ? "&" : "?";
    const res = await fetch(`https://${region}.api.blizzard.com${path}${sep}namespace=static-${NS_PREFIX()}-${region}&locale=en_US`, {
      headers: { Authorization: `Bearer ${await token()}` }, cache: "no-store", signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) { if (res.status !== 404) console.error("Blizzard static API", res.status, path); return null; }
    return (await res.json()) as T;
  } catch (e) {
    console.error("Blizzard static API failed", path, e instanceof Error ? e.message : e);
    return null;
  }
}

// GET a profile-namespace path. null when Blizzard has nothing (404) or isn't set up.
export async function api<T>(region: Region, path: string, userToken?: string): Promise<T | null> {
  if (!blizzardOn()) return null;
  try {
    const bearer = userToken || (await token());
    const sep = path.includes("?") ? "&" : "?";
    const res = await fetch(`https://${region}.api.blizzard.com${path}${sep}namespace=profile-${NS_PREFIX()}-${region}&locale=en_US`, {
      headers: { Authorization: `Bearer ${bearer}` }, cache: "no-store", signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) {
      if (res.status !== 404) console.error("Blizzard API", res.status, path);
      return null;
    }
    return (await res.json()) as T;
  } catch (e) {
    console.error("Blizzard API failed", path, e instanceof Error ? e.message : e);
    return null;
  }
}

type Ref = { name?: string; id?: number; key?: { href?: string } };

export type RosterMember = { slug: string; name: string; level: number; class: string; rank: number; id?: number };
type RosterRes = { members?: { character: Ref & { level?: number; playable_class?: { id?: number } }; rank: number }[] };

export async function guildRoster(region: Region, slug: string): Promise<RosterMember[] | null> {
  const r = await api<RosterRes>(region, `/data/wow/guild/${encodeURIComponent(slug)}/roster`);
  if (!r?.members) return null;
  return r.members.map((m) => {
    const s = slugFromHref(m.character.key?.href) || characterSlug(m.character.name || "");
    return { slug: s, name: displayName(s.includes("-") ? s : m.character.name || s), level: m.character.level ?? 0, class: classFromId(m.character.playable_class?.id), rank: m.rank, id: m.character.id };
  });
}

export type CharacterSummary = {
  id?: number; name?: string; level?: number;
  character_class?: { name?: string }; race?: { name?: string }; faction?: { name?: string };
  guild?: Ref; equipped_item_level?: number; average_item_level?: number; last_login_timestamp?: number;
  active_title?: { display_string?: string };
};
export const characterSummary = (region: Region, slug: string) =>
  api<CharacterSummary>(region, `/profile/wow/character/${encodeURIComponent(slug)}`);

export type EquippedItem = { slot?: { type?: string; name?: string }; name?: string; item?: { id?: number }; quality?: { type?: string }; level?: { value?: number }; enchantments?: { display_string?: string }[] };
export const characterEquipment = (region: Region, slug: string) =>
  api<{ equipped_items?: EquippedItem[] }>(region, `/profile/wow/character/${encodeURIComponent(slug)}/equipment`);

// The characters on a Battle.net account (needs the player's own token, scope wow.profile).
type AccountRes = { wow_accounts?: { characters?: (Ref & { character?: { href?: string }; level?: number; playable_class?: Ref; playable_race?: Ref })[] }[] };
export async function accountCharacters(region: Region, userToken: string) {
  const r = await api<AccountRes>(region, "/profile/user/wow", userToken);
  if (!r?.wow_accounts) return null;
  return r.wow_accounts.flatMap((a) => a.characters ?? []).map((c) => {
    const s = slugFromHref(c.character?.href) || characterSlug(c.name || "");
    return { slug: s, name: displayName(s.includes("-") ? s : c.name || s), id: c.id, level: c.level ?? 0, class: classToken(c.playable_class?.name) || classFromId(c.playable_class?.id), race: c.playable_race?.name ?? "" };
  });
}

// Battle.net sign-in (for linking an account).
export function authorizeUrl(state: string, redirectUri: string) {
  const q = new URLSearchParams({ response_type: "code", client_id: CLIENT_ID(), redirect_uri: redirectUri, scope: "wow.profile", state });
  return `https://oauth.battle.net/authorize?${q}`;
}

export async function exchangeCode(code: string, redirectUri: string) {
  const res = await fetch("https://oauth.battle.net/token", {
    method: "POST",
    headers: { Authorization: "Basic " + Buffer.from(`${CLIENT_ID()}:${CLIENT_SECRET()}`).toString("base64"), "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "authorization_code", code, redirect_uri: redirectUri }).toString(),
    cache: "no-store",
  });
  if (!res.ok) throw new Error(`Battle.net sign-in: ${res.status}`);
  const j = (await res.json()) as { access_token: string };
  const who = await fetch("https://oauth.battle.net/userinfo", { headers: { Authorization: `Bearer ${j.access_token}` }, cache: "no-store" });
  const info = who.ok ? ((await who.json()) as { id: number; battletag?: string }) : null;
  return { token: j.access_token, id: info?.id ?? null, battletag: info?.battletag ?? "" };
}

// A character's pictures (Blizzard renders them wearing their gear). Two shapes exist:
// assets [{key, value}] and the older avatar_url / bust_url / render_url.
type MediaRes = { assets?: { key?: string; value?: string }[]; avatar_url?: string; bust_url?: string; render_url?: string };
export type CharacterPictures = { avatar: string | null; inset: string | null; main: string | null };
export async function characterPictures(region: Region, slug: string): Promise<CharacterPictures | null> {
  const r = await api<MediaRes>(region, `/profile/wow/character/${encodeURIComponent(slug)}/character-media`);
  if (!r) return null;
  const a = new Map((r.assets ?? []).map((x) => [x.key ?? "", x.value ?? ""]));
  return {
    avatar: a.get("avatar") || r.avatar_url || null,
    inset: a.get("inset") || r.bust_url || null,
    main: a.get("main-raw") || a.get("main") || r.render_url || null,
  };
}

// A spell's icon picture (talents).
export async function spellIcon(region: Region, id: number): Promise<string | null> {
  const r = await staticApi<{ assets?: { key?: string; value?: string }[] }>(region, `/data/wow/media/spell/${id}`);
  return r?.assets?.find((x) => x.key === "icon")?.value ?? null;
}

// An item's icon picture.
export async function itemIcon(region: Region, id: number): Promise<string | null> {
  const r = await staticApi<{ assets?: { key?: string; value?: string }[] }>(region, `/data/wow/media/item/${id}`);
  return r?.assets?.find((x) => x.key === "icon")?.value ?? null;
}
