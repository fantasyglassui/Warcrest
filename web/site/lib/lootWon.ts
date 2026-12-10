// Items a character won: from the site's loot history (RCLootCouncil, council,
// awards typed in) and from the add-on's export (DKP auctions, rolls, council
// in game), merged so the same item on the same day shows once.
import type { LootWon } from "./exportCode";

export type WonRow = { item: string; itemId: number | null; at: string; how: string; where: string; source: string };
type HistoryRow = { character: string; item: string; item_id: number | null; boss: string; response: string; source: string; awarded_at: string };

export function lootFor(name: string, history: HistoryRow[], fromGame: LootWon[] = []): WonRow[] {
  const who = name.toLowerCase();
  const game: WonRow[] = fromGame.filter((l) => l.name.toLowerCase() === who).map((l) => ({
    item: l.item, itemId: l.id ?? null, at: new Date(l.t * 1000).toISOString(),
    how: l.how === "roll" ? "Free roll" : l.how === "council" ? "Council" : `${l.dkp} DKP`, where: l.raid ?? "", source: "addon",
  }));
  const key = (r: WonRow) => `${r.item.toLowerCase()}|${r.at.slice(0, 10)}`;
  const seen = new Set(game.map(key));
  const site: WonRow[] = history.filter((h) => h.character.toLowerCase() === who).map((h) => ({
    item: h.item, itemId: h.item_id, at: h.awarded_at, how: h.response, where: h.boss, source: h.source,
  })).filter((r) => !seen.has(key(r)));
  return [...game, ...site].sort((a, b) => b.at.localeCompare(a.at));
}
