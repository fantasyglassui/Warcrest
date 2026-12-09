// Auto split: share the players signed up for a night's raids out between them, filling each
// raid's seats by role, spreading loot wishes, and keeping the same people off the bench.

export type SplitRole = "tank" | "healer" | "melee" | "ranged";
export type Targets = Record<SplitRole, number>;
export type SplitRaid = { id: string; size: number; targets: Targets };
export type SplitPlayer = {
  character: string; role: SplitRole; class: string;
  priority?: boolean;          // officers' list: seat first
  benched?: number;            // times benched lately
  wants?: string[];            // soft reserves (item names)
  from?: string;               // the raid they signed up for
};
export type Fit = "template" | "role" | "anyone";
export type Level = 0 | 1 | 2 | 3; // Off, Low, Normal, High
export type Goals = { priority: Level; loot: Level; fair: Level };
export type SplitResult = { raids: Record<string, SplitPlayer[]>; bench: SplitPlayer[]; notes: string[] };

const ROLES: SplitRole[] = ["tank", "healer", "melee", "ranged"];

export function autoSplit(raids: SplitRaid[], players: SplitPlayer[], fit: Fit = "role", goals: Goals = { priority: 2, loot: 2, fair: 2 }): SplitResult {
  const out: Record<string, SplitPlayer[]> = Object.fromEntries(raids.map((r) => [r.id, []]));
  const bench: SplitPlayer[] = [];
  const notes: string[] = [];
  if (!raids.length) return { raids: out, bench: [...players], notes: ["No raids to split into."] };

  // Who sits first: priority, then whoever has sat out most, then sign-up order. Roles in
  // short supply go first so a tank never loses a seat to the fifth hunter.
  const supply = Object.fromEntries(ROLES.map((r) => [r, players.filter((p) => p.role === r).length])) as Record<SplitRole, number>;
  const demand = Object.fromEntries(ROLES.map((r) => [r, raids.reduce((n, x) => n + (x.targets[r] ?? 0), 0)])) as Record<SplitRole, number>;
  const scarcity = (r: SplitRole) => (demand[r] ? supply[r] / demand[r] : 99);
  const order = players.map((p, i) => ({ p, i })).sort((a, b) =>
    (goals.priority ? Number(Boolean(b.p.priority)) - Number(Boolean(a.p.priority)) : 0)
    || (goals.fair ? (b.p.benched ?? 0) - (a.p.benched ?? 0) : 0)
    || scarcity(a.p.role) - scarcity(b.p.role)
    || a.i - b.i).map((x) => x.p);

  const count = (id: string, role?: SplitRole) => out[id].filter((p) => !role || p.role === role).length;
  const wanted = (id: string) => new Set(out[id].flatMap((p) => p.wants ?? []));

  for (const p of order) {
    let best: { id: string; score: number } | null = null;
    for (const r of raids) {
      if (count(r.id) >= r.size) continue;
      const need = (r.targets[p.role] ?? 0) - count(r.id, p.role);
      if (need <= 0) {
        if (fit === "template") continue;
        // "Same role": go over the role's target only if the raid still has seats nobody else needs.
        const stillNeeded = ROLES.reduce((n, x) => n + Math.max(0, (r.targets[x] ?? 0) - count(r.id, x)), 0);
        if (fit === "role" && r.size - count(r.id) <= stillNeeded) continue;
      }
      let score = need > 0 ? 100 + need * 2 : 0;
      if (goals.loot && p.wants?.length) {
        const w = wanted(r.id);
        score -= p.wants.filter((i) => w.has(i)).length * 10 * goals.loot;
      }
      score -= count(r.id) * 0.5;
      score -= out[r.id].filter((q) => q.class === p.class).length * 0.25;
      if (p.from === r.id) score += 1;
      if (!best || score > best.score) best = { id: r.id, score };
    }
    if (best) out[best.id].push(p);
    else bench.push(p);
  }

  for (const r of raids) {
    for (const role of ROLES) {
      const short = (r.targets[role] ?? 0) - count(r.id, role);
      if (short > 0) notes.push(`${r.id}: ${short} ${role}${short === 1 ? "" : "s"} short`);
    }
  }
  if (bench.length) notes.push(`${bench.length} on the bench`);
  return { raids: out, bench, notes };
}

// A 40-man template's role counts scaled to another size.
export function scaleTargets(t: Targets, from: number, to: number): Targets {
  if (from === to || !from) return { ...t };
  const scaled = Object.fromEntries(ROLES.map((r) => [r, Math.max(r === "tank" ? 1 : 0, Math.round((t[r] * to) / from))])) as Targets;
  return scaled;
}

export const DEFAULT_TARGETS: Record<number, Targets> = {
  40: { tank: 4, healer: 10, melee: 13, ranged: 13 },
  20: { tank: 2, healer: 5, melee: 6, ranged: 7 },
  10: { tank: 2, healer: 2, melee: 3, ranged: 3 },
  5: { tank: 1, healer: 1, melee: 1, ranged: 2 },
};
export const targetsFor = (size: number): Targets => DEFAULT_TARGETS[size] ?? scaleTargets(DEFAULT_TARGETS[40], 40, size);
