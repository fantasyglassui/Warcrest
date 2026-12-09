// Loot helpers: specs and slots, BiS export codes, RCLootCouncil import, soft reserve weights.

export const SPECS: Record<string, string[]> = {
  WARRIOR: ["Arms", "Fury", "Protection"], PALADIN: ["Holy", "Protection", "Retribution"], HUNTER: ["Beast Mastery", "Marksmanship", "Survival"],
  ROGUE: ["Assassination", "Combat", "Subtlety"], PRIEST: ["Discipline", "Holy", "Shadow"], SHAMAN: ["Elemental", "Enhancement", "Restoration"],
  MAGE: ["Arcane", "Fire", "Frost"], WARLOCK: ["Affliction", "Demonology", "Destruction"], DRUID: ["Balance", "Feral", "Restoration"],
};
export const ALL_SPECS = Object.entries(SPECS).flatMap(([c, l]) => l.map((s) => `${s} ${c.charAt(0) + c.slice(1).toLowerCase()}`));
export const SLOTS = ["Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger 1", "Finger 2", "Trinket 1", "Trinket 2", "Main Hand", "Off Hand", "Ranged"];
export const PHASES = [1, 2, 3, 4, 5, 6];

// Rough starting weights by role; officers and players adjust them.
export const WEIGHT_PRESETS: Record<string, Record<string, number>> = {
  "Physical (strength)": { STRENGTH: 2, AGILITY: 1, STAMINA: 0.3, ATTACK_POWER: 1, CRIT_RATING: 15, HIT_RATING: 18, DPS: 10 },
  "Physical (agility)": { AGILITY: 2, STRENGTH: 1, STAMINA: 0.3, ATTACK_POWER: 1, CRIT_RATING: 15, HIT_RATING: 18, DPS: 10 },
  "Caster": { INTELLECT: 0.6, SPIRIT: 0.2, STAMINA: 0.3, SPELL_POWER: 1, SPELL_CRIT_RATING: 12, SPELL_HIT_RATING: 14 },
  "Healer": { INTELLECT: 0.8, SPIRIT: 0.6, STAMINA: 0.2, SPELL_POWER: 1, MANA_REGENERATION: 2, SPELL_CRIT_RATING: 6 },
  "Tank": { STAMINA: 1.5, ARMOR: 0.1, AGILITY: 0.8, STRENGTH: 0.6, DEFENSE_SKILL_RATING: 1.5, DODGE_RATING: 1, PARRY_RATING: 0.8, BLOCK_RATING: 0.4 },
};

// "WCB1:" + base64 JSON, so a list can be shared on Discord and imported.
export type BisItems = Record<string, { name: string; id?: number }>;
export function bisCode(spec: string, phase: number, items: BisItems) {
  return "WCB1:" + Buffer.from(JSON.stringify({ spec, phase, items }), "utf8").toString("base64");
}
export function readBisCode(code: string): { spec: string; phase: number; items: BisItems } | null {
  const t = code.trim();
  if (!t.startsWith("WCB1:")) return null;
  try {
    const j = JSON.parse(Buffer.from(t.slice(5), "base64").toString("utf8"));
    const items: BisItems = {};
    for (const s of SLOTS) {
      const v = j.items?.[s];
      if (v && typeof v.name === "string") items[s] = { name: v.name.slice(0, 80), id: Number.isInteger(v.id) ? v.id : undefined };
    }
    return { spec: String(j.spec ?? "").slice(0, 40), phase: Math.min(6, Math.max(1, Number(j.phase) || 1)), items };
  } catch { return null; }
}

// RCLootCouncil's CSV export (or TSV): header row, then one award per line.
export type Award = { character: string; item: string; itemId?: number; boss: string; response: string; note: string; at: Date };
function splitCsv(line: string, sep: string) {
  const out: string[] = []; let cur = ""; let q = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (q) { if (ch === '"' && line[i + 1] === '"') { cur += '"'; i++; } else if (ch === '"') q = false; else cur += ch; }
    else if (ch === '"') q = true; else if (ch === sep) { out.push(cur); cur = ""; } else cur += ch;
  }
  out.push(cur);
  return out.map((s) => s.trim());
}
export function parseRclc(text: string): { awards: Award[]; skipped: number } {
  const lines = text.split(/\r?\n/).filter((l) => l.trim());
  if (lines.length < 2) return { awards: [], skipped: 0 };
  const sep = lines[0].includes("\t") ? "\t" : lines[0].includes(";") && !lines[0].includes(",") ? ";" : ",";
  const head = splitCsv(lines[0], sep).map((h) => h.toLowerCase());
  const col = (...names: string[]) => { for (const n of names) { const i = head.indexOf(n); if (i >= 0) return i; } return -1; };
  const iPlayer = col("player", "name", "winner"), iItem = col("item", "itemname"), iId = col("itemid"),
    iDate = col("date"), iTime = col("time"), iResp = col("response"), iBoss = col("boss"), iNote = col("note");
  if (iPlayer < 0 || iItem < 0) return { awards: [], skipped: lines.length - 1 };
  const awards: Award[] = []; let skipped = 0;
  for (const l of lines.slice(1, 2001)) {
    const c = splitCsv(l, sep);
    const player = (c[iPlayer] || "").split("-")[0].trim();
    let item = (c[iItem] || "").replace(/^\[|\]$/g, "").replace(/\|c[0-9a-f]{8}\|H[^|]*\|h\[?|\]?\|h\|r/gi, "").trim();
    const idFromLink = /item:(\d+)/.exec(c[iItem] || "")?.[1];
    const itemId = Number(iId >= 0 ? c[iId] : idFromLink) || (idFromLink ? Number(idFromLink) : undefined);
    if (!player || !item) { skipped++; continue; }
    if (item.length > 80) item = item.slice(0, 80);
    const at = parseDate(iDate >= 0 ? c[iDate] : "", iTime >= 0 ? c[iTime] : "");
    awards.push({ character: player.slice(0, 40), item, itemId: itemId || undefined, boss: (iBoss >= 0 ? c[iBoss] : "").slice(0, 60), response: (iResp >= 0 ? c[iResp] : "").slice(0, 40), note: (iNote >= 0 ? c[iNote] : "").slice(0, 120), at });
  }
  return { awards, skipped };
}
function parseDate(d: string, t: string) {
  // RCLC writes d/m/y; accept y-m-d too.
  let m = /^(\d{4})[-/](\d{1,2})[-/](\d{1,2})/.exec(d);
  let y = 0, mo = 0, da = 0;
  if (m) { y = +m[1]; mo = +m[2]; da = +m[3]; }
  else if ((m = /^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})/.exec(d))) { da = +m[1]; mo = +m[2]; y = +m[3] < 100 ? 2000 + +m[3] : +m[3]; }
  const [hh, mm, ss] = (t || "00:00:00").split(":").map((n) => Number(n) || 0);
  if (!y) return new Date();
  return new Date(Date.UTC(y, mo - 1, da, hh, mm, ss));
}

// Soft reserve weight: +1 for each earlier raid in a row (newest first) where they reserved the same item.
export function srWeight(history: { raid: string; items: string[] }[], item: string) {
  let n = 0;
  for (const h of history) { if (h.items.includes(item)) n++; else break; }
  return n;
}
