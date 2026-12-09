import type { Export, Member, Raid } from "./exportCode";

export function rosterMap(e: Export) {
  const m = new Map<string, Member>();
  for (const r of e.roster) m.set(r.name.toLowerCase(), r);
  return m;
}

// Kill counts by killing blow since a time, most first.
export function topHunters(e: Export, since: number, n = 10) {
  const counts = new Map<string, number>();
  for (const k of e.kills) if (k.t >= since && k.killingBlow) counts.set(k.killingBlow, (counts.get(k.killingBlow) ?? 0) + 1);
  return [...counts.entries()].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0])).slice(0, n);
}

export function deathCounts(e: Export, since: number) {
  const counts = new Map<string, number>();
  for (const d of e.deaths) if (d.t >= since && d.kind === "pvp") counts.set(d.who, (counts.get(d.who) ?? 0) + 1);
  return counts;
}

export type WebSignup = { raid_id: string; character: string; status: "accept" | "tentative" | "decline"; role: "tank" | "healer" | "dps"; note: string; source: string; updated_at: string };

// A raid's sign-ups: in-game ones, with site and Discord ones added (the game's win for the same name).
export function mergedSignups(raid: Raid, web: WebSignup[]) {
  const byName = new Map<string, { name: string; status: string; role: string; note?: string; from: string }>();
  for (const w of web.filter((w) => w.raid_id === raid.id)) byName.set(w.character.toLowerCase(), { name: w.character, status: w.status, role: w.role, note: w.note, from: w.source });
  for (const s of raid.signups) byName.set(s.name.toLowerCase(), { name: s.name, status: s.status, role: s.role, from: "game" });
  const order: Record<string, number> = { accept: 0, tentative: 1, decline: 2 };
  const roleOrder: Record<string, number> = { tank: 0, healer: 1, dps: 2 };
  return [...byName.values()].sort((a, b) => order[a.status] - order[b.status] || roleOrder[a.role] - roleOrder[b.role] || a.name.localeCompare(b.name));
}

export const DAY = 86400;
export const nowSec = () => Math.floor(Date.now() / 1000);
