import { admin } from "./supabase/admin";
import { characterPictures, itemIcon, defaultRegion, type Region, type CharacterPictures } from "./blizzard";

const DAY = 86400_000;
const WEEKS4 = 28 * DAY;

// Characters' pictures, cached a day. A miss is cached too (Blizzard may have none),
// so a page never waits on Blizzard for the same character twice in a day.
export async function picturesFor(region: Region, slugs: string[]): Promise<Map<string, CharacterPictures>> {
  const want = [...new Set(slugs.filter(Boolean))].slice(0, 60);
  const out = new Map<string, CharacterPictures>();
  if (!want.length) return out;
  const db = admin();
  const { data } = await db.from("character_media").select("slug, avatar, inset, main, fetched_at").eq("region", region).in("slug", want);
  const fresh = new Set<string>();
  for (const r of data ?? []) {
    out.set(r.slug, { avatar: r.avatar, inset: r.inset, main: r.main });
    if (Date.now() - Date.parse(r.fetched_at) < DAY) fresh.add(r.slug);
  }
  const missing = want.filter((s) => !fresh.has(s)).slice(0, 12);
  if (!missing.length) return out;
  const got = await Promise.all(missing.map((s) => characterPictures(region, s)));
  const rows = missing.map((slug, i) => {
    const p = got[i] ?? out.get(slug) ?? { avatar: null, inset: null, main: null };
    out.set(slug, p);
    return { region, slug, ...p, fetched_at: new Date().toISOString() };
  });
  await db.from("character_media").upsert(rows);
  return out;
}

// Item icons by item id, cached four weeks.
export async function iconsFor(ids: number[]): Promise<Map<number, string>> {
  const want = [...new Set(ids.filter((i) => Number.isInteger(i) && i > 0))].slice(0, 40);
  const out = new Map<number, string>();
  if (!want.length) return out;
  const db = admin();
  const { data } = await db.from("item_icons").select("item_id, url, fetched_at").in("item_id", want);
  const fresh = new Set<number>();
  for (const r of data ?? []) {
    if (r.url) out.set(r.item_id, r.url);
    if (Date.now() - Date.parse(r.fetched_at) < WEEKS4) fresh.add(r.item_id);
  }
  const missing = want.filter((i) => !fresh.has(i));
  if (!missing.length) return out;
  const got = await Promise.all(missing.map((i) => itemIcon(defaultRegion(), i)));
  const rows = missing.map((item_id, i) => {
    if (got[i]) out.set(item_id, got[i]!);
    return { item_id, url: got[i], fetched_at: new Date().toISOString() };
  });
  await db.from("item_icons").upsert(rows);
  return out;
}
