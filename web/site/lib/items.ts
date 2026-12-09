import { admin } from "./supabase/admin";
import { staticApi, defaultRegion } from "./blizzard";

import type { Item } from "./itemMath";
export type { Item, ItemStat } from "./itemMath";

type Raw = {
  id: number; name?: string; quality?: { type?: string }; level?: number; inventory_type?: { type?: string; name?: string };
  preview_item?: { stats?: { type?: { type?: string; name?: string }; value?: number; display?: { display_string?: string } }[]; armor?: { value?: number }; weapon?: { dps?: { value?: number } } };
};

const WEEK = 7 * 86400_000;

function shape(r: Raw): Item {
  return {
    id: r.id, name: r.name ?? `Item ${r.id}`, quality: r.quality?.type ?? "COMMON", slot: r.inventory_type?.name ?? "", level: r.level ?? 0,
    stats: (r.preview_item?.stats ?? []).map((s) => ({ type: s.type?.type ?? "", name: s.type?.name ?? "", value: s.value ?? 0 })).filter((s) => s.type),
    armor: r.preview_item?.armor?.value ?? 0, dps: r.preview_item?.weapon?.dps?.value ?? 0,
  };
}

// Items by id from Blizzard, cached for a week. Unknown ids are left out.
export async function items(ids: number[]): Promise<Map<number, Item>> {
  const want = [...new Set(ids.filter((i) => Number.isInteger(i) && i > 0))].slice(0, 200);
  const out = new Map<number, Item>();
  if (!want.length) return out;
  const db = admin();
  const { data } = await db.from("items_cache").select("item_id, data, fetched_at").in("item_id", want);
  for (const row of data ?? []) if (Date.now() - Date.parse(row.fetched_at) < WEEK) out.set(row.item_id, row.data as Item);
  const missing = want.filter((i) => !out.has(i)).slice(0, 40);
  const got = await Promise.all(missing.map((i) => staticApi<Raw>(defaultRegion(), `/data/wow/item/${i}`)));
  const rows = [];
  for (const r of got) if (r?.id) { const it = shape(r); out.set(it.id, it); rows.push({ item_id: it.id, data: it, fetched_at: new Date().toISOString() }); }
  if (rows.length) await db.from("items_cache").upsert(rows);
  return out;
}

// Search items by name (Blizzard's item search), best matches first.
export async function searchItems(name: string): Promise<{ id: number; name: string; quality: string }[]> {
  const q = name.trim();
  if (q.length < 3) return [];
  const r = await staticApi<{ results?: { data: { id: number; name?: Record<string, string>; quality?: { type?: string } } }[] }>(
    defaultRegion(), `/data/wow/search/item?name.en_US=${encodeURIComponent(q)}&orderby=id&_pageSize=15`);
  return (r?.results ?? []).map((x) => ({ id: x.data.id, name: x.data.name?.en_US ?? `Item ${x.data.id}`, quality: x.data.quality?.type ?? "" }));
}

export { ep, QUALITY_COLOR } from "./itemMath";
