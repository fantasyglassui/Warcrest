// 6.5: the guild's story on the site, from the uploaded Annals. The same rules
// as the add-on (Guild/Chronicle.lua, Wrapped.lua, Seasons.lua), in English.
import type { Annal, GuildMonth, PlayerMonth } from "./exportCode.ts";
import { GUILD_FIELDS, PLAYER_FIELDS } from "./exportCode.ts";

export type PlayerTotals = Required<PlayerMonth> & { months: number };
export type GuildTotals = Record<(typeof GUILD_FIELDS)[number], number> & { firsts: string[] };

const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
const SHORT = MONTHS.map((m) => m.slice(0, 3));

export function monthName(key: string, withYear = true) {
  const [y, m] = key.split("-");
  const name = MONTHS[Number(m) - 1] ?? key;
  return withYear ? `${name} ${y}` : name;
}

export const num = (n: number) => Math.floor(n).toLocaleString("en-US");
const plural = (n: number, one: string, many: string) => (n === 1 ? one : many.replace("%d", num(n)));

export function listWords(list: string[]) {
  if (list.length <= 1) return list[0] ?? "";
  return `${list.slice(0, -1).join(", ")} and ${list[list.length - 1]}`;
}

export function between(annals: Annal[], fromKey: string, toKey: string) {
  const players: Record<string, PlayerTotals> = {};
  const guild = { firsts: [] as string[] } as GuildTotals;
  for (const f of GUILD_FIELDS) guild[f] = 0;
  for (const m of annals) {
    if (m.key < fromKey || m.key > toKey) continue;
    for (const f of GUILD_FIELDS) guild[f] += m.guild[f] ?? 0;
    guild.firsts.push(...(m.guild.firsts ?? []));
    for (const [name, r] of Object.entries(m.p)) {
      const t = (players[name] ??= { k: 0, d: 0, n: 0, b: 0, r: 0, a: 0, l: 0, w: 0, months: 0 });
      t.months++;
      for (const f of PLAYER_FIELDS) t[f] += r[f] ?? 0;
    }
  }
  guild.active = Object.keys(players).length;
  return { players, guild };
}

export function ranking(players: Record<string, PlayerMonth>, field: (typeof PLAYER_FIELDS)[number], max = 10) {
  return Object.entries(players)
    .map(([name, r]) => ({ name, n: r[field] ?? 0 }))
    .filter((r) => r.n > 0)
    .sort((a, b) => b.n - a.n || a.name.localeCompare(b.name))
    .slice(0, max);
}

const top = (players: Record<string, PlayerMonth>, field: (typeof PLAYER_FIELDS)[number]) => ranking(players, field, 1)[0];

// ---- Renown (the same weights as Guild/Renown.lua)
const WEIGHTS: Partial<Record<(typeof GUILD_FIELDS)[number], number>> = { rep: 0.1, bosses: 50, nights: 100, kills: 2, ach: 10, joined: 25, bwon: 20, events: 30 };
export const renownOfMonth = (g: GuildMonth) => Math.floor(Object.entries(WEIGHTS).reduce((s, [f, w]) => s + (g[f as keyof GuildMonth] as number ?? 0) * w!, 0));
export const RENOWN_UNLOCKS: [number, string][] = [
  [3, "Bronze crest frame"], [6, "Banner skin for the quick bar"], [9, "Silver crest frame"], [12, "Epithet: the Steadfast"],
  [15, "Victory banner"], [18, "Gold crest frame"], [21, "Epithet: the Renowned"], [25, "Gilded skin for the quick bar"],
  [30, "Epithet: the Storied, and a glowing crest"],
];

// ---- The Chronicle
export type Chapter = { key: string; number: number; title: string; month: string; paragraphs: string[]; heroes: { name: string; why: string }[] };

function chapterTitle(g: GuildMonth) {
  const firsts = g.firsts ?? [];
  if (firsts.length) return `The Month ${firsts[firsts.length - 1]} Fell`;
  const won = (g.rivals ?? []).filter((r) => r.k > r.d).sort((a, b) => b.k - b.d - (a.k - a.d))[0];
  if (won) return `The War with <${won.guild}>`;
  if ((g.kills ?? 0) >= 100) return "A Month of Blood";
  if ((g.joined ?? 0) >= 5) return "New Faces";
  if ((g.nights ?? 0) >= 4) return "Steady Raiding";
  if ((g.events ?? 0) >= 3) return "Gatherings";
  return "A Quiet Month";
}

export function heroes(m: Annal) {
  const out: { name: string; why: string; field: string }[] = [];
  const add = (field: (typeof PLAYER_FIELDS)[number], why: (name: string, n: number) => string) => {
    const t = top(m.p, field);
    if (t) out.push({ name: t.name, field, why: why(t.name, t.n) });
  };
  add("n", (who, n) => `${who}: the most raid nights (${n})`);
  add("k", (who, n) => `${who}: the most killing blows (${n})`);
  add("r", (who, n) => `${who}: the most rep earned (${num(n)})`);
  add("a", (who, n) => `${who}: the most achievements (${n})`);
  return out;
}

export function chapter(annals: Annal[], key: string): Chapter | null {
  const index = annals.findIndex((m) => m.key === key);
  if (index < 0) return null;
  const m = annals[index];
  const g = m.guild;
  const paras: string[] = [];
  if ((g.nights ?? 0) + (g.bosses ?? 0) > 0) {
    let t = `${plural(g.nights ?? 0, "The guild held 1 raid night", "The guild held %d raid nights")} ${plural(g.bosses ?? 0, "and killed 1 boss.", "and killed %d bosses.")}`;
    if (g.firsts?.length) t += ` For the first time, ${listWords(g.firsts)} fell.`;
    const r = top(m.p, "n");
    if (r && r.n > 1) t += ` ${r.name} came to the most, ${r.n} nights.`;
    paras.push(t);
  }
  if ((g.kills ?? 0) + (g.deaths ?? 0) > 0) {
    let t = `In the open world, guildmates killed ${num(g.kills ?? 0)} enemy players and lost ${num(g.deaths ?? 0)} of their own.`;
    const k = top(m.p, "k");
    if (k) t += ` ${k.name} led the hunt with ${k.n} killing blows.`;
    const w = g.bwon ?? 0, l = g.blost ?? 0;
    if (w && l) t += ` They won ${w} battles and lost ${l}.`;
    else if (w) t += ` ${plural(w, "They won the 1 battle they fought.", "They won all %d battles they fought.")}`;
    else if (l) t += ` ${plural(l, "They lost the 1 battle they fought.", "They lost the %d battles they fought.")}`;
    paras.push(t);
  }
  const wars = [...(g.rivals ?? [])].sort((a, b) => b.k + b.d - (a.k + a.d)).slice(0, 3);
  if (wars.length) {
    paras.push(wars.map((w) => w.k > w.d ? `<${w.guild}> was beaten, ${w.k} kills to ${w.d}.`
      : w.k < w.d ? `<${w.guild}> had the better of us, ${w.d} kills to ${w.k}.` : `<${w.guild}> fought us to a standstill, ${w.k} kills each.`).join(" "));
  }
  const bits: string[] = [];
  if (g.joined) bits.push(plural(g.joined, "1 new member joined.", "%d new members joined."));
  if (g.events) bits.push(plural(g.events, "1 guild event was held.", "%d guild events were held."));
  if (g.ach) bits.push(plural(g.ach, "1 achievement was earned.", "%d achievements were earned."));
  if (g.rep) bits.push(`Together the guild earned ${num(g.rep)} rep.`);
  if (bits.length) paras.push(bits.join(" "));
  if (!paras.length) paras.push("The record for this month is quiet. Perhaps the guild was resting, or Warcrest wasn't watching yet.");
  return { key, number: index + 1, title: chapterTitle(g), month: monthName(key), paragraphs: paras, heroes: heroes(m) };
}

// ---- Wrapped
export type Card = { kicker: string; big: string; text: string; tone: "accent" | "good" | "bad" | "raid" | "event" | "gold" };

export function wrappedGuild(annals: Annal[], year: number, guildName: string, level?: number): Card[] {
  const months = annals.filter((m) => m.key.startsWith(`${year}-`));
  if (!months.length) return [];
  const { players, guild: g } = between(annals, `${year}-01`, `${year}-12`);
  const cards: Card[] = [{ kicker: `${year} in review`, big: guildName, text: "The guild's year, card by card.", tone: "accent" }];
  if (g.kills + g.deaths) cards.push({ kicker: "The hunt", big: num(g.kills), text: `enemy players killed by the guild. They killed ${num(g.deaths)} of ours.`, tone: "bad" });
  if (g.nights + g.bosses) cards.push({ kicker: "The raids", big: num(g.nights), text: `raid nights, and ${num(g.bosses)} bosses killed.${g.firsts.length ? ` First kills: ${listWords(g.firsts)}.` : ""}`, tone: "raid" });
  const best = [...months].sort((a, b) => renownOfMonth(b.guild) - renownOfMonth(a.guild))[0];
  if (best && renownOfMonth(best.guild) > 0) cards.push({ kicker: "The busiest month", big: monthName(best.key, false), text: `In the Chronicle: "${chapter(annals, best.key)?.title}".`, tone: "accent" });
  const lines = ([["k", "Head hunter: %s, %n killing blows"], ["n", "Raider: %s, %n raid nights"], ["r", "Most rep: %s, %n"], ["a", "Achiever: %s, %n achievements"]] as const)
    .map(([f, l]) => { const t = top(players, f); return t ? l.replace("%s", t.name).replace("%n", num(t.n)) : null; }).filter(Boolean) as string[];
  if (lines.length) cards.push({ kicker: "The year's best", big: (top(players, "r") ?? top(players, "k"))?.name ?? "", text: lines.join("\n"), tone: "good" });
  if (g.joined + g.events + g.ach) cards.push({ kicker: "The guild", big: num(g.active), text: `players took part. ${num(g.joined)} new members joined, ${num(g.events)} guild events were held and ${num(g.ach)} achievements were earned.`, tone: "event" });
  cards.push({ kicker: "Guild renown", big: level ? `Level ${level}` : num(months.reduce((s, m) => s + renownOfMonth(m.guild), 0)), text: `Together the guild earned ${num(g.rep)} rep this year. Here's to the next one.`, tone: "gold" });
  return cards;
}

export function wrappedPlayer(annals: Annal[], year: number, name: string): Card[] {
  const { players } = between(annals, `${year}-01`, `${year}-12`);
  const key = Object.keys(players).find((n) => n.toLowerCase() === name.toLowerCase());
  if (!key) return [];
  const me = players[key];
  const place = (f: (typeof PLAYER_FIELDS)[number]) => ranking(players, f, 10000).findIndex((r) => r.name === key) + 1;
  const cards: Card[] = [{ kicker: `${key}'s ${year}`, big: key, text: "A year with the guild.", tone: "accent" }];
  if (me.k + me.d) cards.push({ kicker: "The hunt", big: num(me.k), text: `killing blows on enemy players, and ${num(me.d)} deaths.${me.k ? ` #${place("k")} in the guild.` : ""}`, tone: "bad" });
  if (me.n + me.b) cards.push({ kicker: "The raids", big: num(me.n), text: `raid nights, ${num(me.b)} boss kills.${me.n ? ` #${place("n")} in the guild.` : ""}`, tone: "raid" });
  if (me.r) cards.push({ kicker: "Rep", big: num(me.r), text: `rep earned with the guild. #${place("r")} in the guild.`, tone: "good" });
  let bestKey = "", bestN = 0;
  for (const m of annals.filter((m) => m.key.startsWith(`${year}-`))) {
    const p = m.p[key];
    if (!p) continue;
    const n = (p.k ?? 0) * 2 + (p.n ?? 0) * 100 + (p.b ?? 0) * 50 + (p.r ?? 0) / 10 + (p.a ?? 0) * 10;
    if (n > bestN) { bestKey = m.key; bestN = n; }
  }
  if (bestKey) cards.push({ kicker: "Best month", big: monthName(bestKey, false), text: `There for ${me.months} of the guild's months this year.`, tone: "accent" });
  if (me.a + me.l + me.w) cards.push({ kicker: "And more", big: num(me.a), text: `achievements. ${num(me.l)} items won, ${num(me.w)} battlegrounds won.`, tone: "event" });
  return cards;
}

// ---- Seasons: three months each, numbered from Jan 2027
export const BOARDS = [
  { key: "k", label: "Head Hunter", unit: "killing blows" }, { key: "n", label: "Raider", unit: "raid nights" },
  { key: "r", label: "Loyal", unit: "rep earned" }, { key: "a", label: "Achiever", unit: "achievements" },
] as const;

export function seasonOfKey(key: string) {
  const [y, m] = key.split("-").map(Number);
  const q = Math.floor((m - 1) / 3);
  const n = (y - 2027) * 4 + q + 1;
  const first = `${y}-${String(q * 3 + 1).padStart(2, "0")}`, last = `${y}-${String(q * 3 + 3).padStart(2, "0")}`;
  return { n: Math.max(0, n), name: n >= 1 ? `Season ${n}` : "Preseason", label: `${SHORT[q * 3]}-${SHORT[q * 3 + 2]} ${y}`, first, last };
}

export function seasonBoards(annals: Annal[], first: string, last: string, max = 10) {
  const { players } = between(annals, first, last);
  return BOARDS.map((b) => ({ ...b, rows: ranking(players, b.key, max) }));
}

// Every season with something kept, newest first.
export function seasonsKept(annals: Annal[]) {
  const seen = new Map<string, ReturnType<typeof seasonOfKey>>();
  for (const m of annals) { const s = seasonOfKey(m.key); seen.set(s.first, s); }
  return [...seen.values()].sort((a, b) => b.first.localeCompare(a.first));
}
