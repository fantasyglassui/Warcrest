export type ItemStat = { type: string; name: string; value: number };
export type Item = { id: number; name: string; quality: string; slot: string; level: number; stats: ItemStat[]; armor: number; dps: number };

// Equivalence points: the item's stats times the spec's weights.
export function ep(item: Item, weights: Record<string, number>) {
  let n = 0;
  for (const s of item.stats) n += (weights[s.type] ?? 0) * s.value;
  n += (weights.ARMOR ?? 0) * item.armor + (weights.DPS ?? 0) * item.dps;
  return Math.round(n * 10) / 10;
}

export const QUALITY_COLOR: Record<string, string> = { POOR: "#9d9d9d", COMMON: "#e6e6e6", UNCOMMON: "#1eff00", RARE: "#0070dd", EPIC: "#a335ee", LEGENDARY: "#ff8000", ARTIFACT: "#e6cc80" };
