// The talent calculator's rules (WoW: Forever): 51 points by level 60, the first
// at level 10; each row of a tree opens after 5 more points in that tree; a
// talent with an arrow into it needs the talent the arrow comes from at full rank.
import type { TalentLayout, TalentNode } from "./exportCode";

export const MAX_POINTS = 51;
export const PER_ROW = 5;
export type Ranks = Record<number, number>;

export type Placed = TalentNode & { row: number; col: number; from: number[] };

// Each tree's talents with their row and column, and what leads into them.
export function place(layout: TalentLayout): { trees: { name: string; nodes: Placed[]; cols: number; rows: number }[]; byId: Map<number, Placed> } {
  const from = new Map<number, number[]>();
  for (const n of layout.nodes) for (const t of n.to) from.set(t, [...(from.get(t) ?? []), n.id]);
  const byId = new Map<number, Placed>();
  const trees = [1, 2, 3].map((t) => {
    const nodes = layout.nodes.filter((n) => n.tree === t);
    const ys = [...new Set(nodes.map((n) => n.y))].sort((a, b) => a - b);
    const xs = [...new Set(nodes.map((n) => n.x))].sort((a, b) => a - b);
    const placed = nodes.map((n) => ({ ...n, row: ys.indexOf(n.y), col: xs.indexOf(n.x), from: from.get(n.id) ?? [] }));
    for (const p of placed) byId.set(p.id, p);
    return { name: layout.trees[t - 1]?.name ?? `Tree ${t}`, nodes: placed, cols: Math.max(1, xs.length), rows: Math.max(1, ys.length) };
  });
  return { trees, byId };
}

export const spent = (ranks: Ranks) => Object.values(ranks).reduce((a, b) => a + b, 0);

export function treeSpent(ranks: Ranks, byId: Map<number, Placed>, tree: number, beforeRow = Infinity) {
  let n = 0;
  for (const [id, r] of Object.entries(ranks)) {
    const node = byId.get(Number(id));
    if (node && node.tree === tree && node.row < beforeRow) n += r;
  }
  return n;
}

// Is every point in this build allowed?
export function valid(ranks: Ranks, byId: Map<number, Placed>, max = MAX_POINTS) {
  if (spent(ranks) > max) return false;
  for (const [id, r] of Object.entries(ranks)) {
    const node = byId.get(Number(id));
    if (!node || r < 0 || r > node.max) return false;
    if (r === 0) continue;
    if (treeSpent(ranks, byId, node.tree, node.row) < node.row * PER_ROW) return false;
    for (const f of node.from) if ((ranks[f] ?? 0) < (byId.get(f)?.max ?? 1)) return false;
  }
  return true;
}

// Add (+1) or take away (-1) a point; the build back unchanged if that isn't allowed.
export function change(ranks: Ranks, byId: Map<number, Placed>, id: number, by: 1 | -1, max = MAX_POINTS): Ranks {
  const node = byId.get(id);
  if (!node) return ranks;
  const r = (ranks[id] ?? 0) + by;
  if (r < 0 || r > node.max) return ranks;
  const next = { ...ranks, [id]: r };
  if (r === 0) delete next[id];
  return valid(next, byId, max) ? next : ranks;
}

// Can a point go into this talent now?
export const canAdd = (ranks: Ranks, byId: Map<number, Placed>, id: number, max = MAX_POINTS) => change(ranks, byId, id, 1, max) !== ranks;

// "11.5-12.1" for a link, and back.
export const encodeRanks = (ranks: Ranks) => Object.entries(ranks).filter(([, r]) => r > 0).map(([id, r]) => `${id}.${r}`).join("-");
export function decodeRanks(text: string | undefined): Ranks {
  const out: Ranks = {};
  for (const part of (text ?? "").split("-")) {
    const m = /^(\d+)\.(\d+)$/.exec(part);
    if (m) out[Number(m[1])] = Number(m[2]);
  }
  return out;
}

export const levelFor = (points: number) => (points > 0 ? points + 9 : 10);

// The talent layout a newer upload should replace: an older game build (or the same, sent earlier).
export function newerBuild(a: string, b: string) {
  const pa = a.split(".").map(Number), pb = b.split(".").map(Number);
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    const d = (pa[i] || 0) - (pb[i] || 0);
    if (d) return d > 0;
  }
  return false;
}
