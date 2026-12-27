// The add-on's website export: "WCX1:" then base64 of JSON (see Guild/SiteExport.lua).

export type Member = {
  name: string; surname?: string; class: string; level: number; rank: string; rankIndex: number;
  online: boolean; offlineDays: number; main: string; dkp: number; rep: number; repRank: string;
  title?: string; since?: number;
  nights30?: number; lastRaid?: number; // raid nights attended in the last 30 days (add-on 5.5.2+)
};
export type Kill = { t: number; victim: string; killers: string[]; killingBlow: string; zone: string; kind: string; level?: number; guild?: string };
export type Death = { t: number; who: string; kind: string; sub?: string; killer?: string; zone: string };
export type Battle = { from: number; to: number; zone: string; ourKills: number; theirKills: number; result: string; top?: string; guilds: string };
export type Signup = { name: string; status: "accept" | "tentative" | "decline"; role: "tank" | "healer" | "dps" };
export type Reserve = { name: string; item: string; id?: number };
export type Raid = { id: string; title: string; start: number; notes: string; by: string; signups: Signup[]; srPer?: number; reserves?: Reserve[] };
export type Lockout = { name: string; raid: string; raidName: string; id: number; done: number; total: number; reset: number };
export type GuildEvent = { id: string; title: string; start: number; type: string; mins: number; notes: string; by: string; going: { name: string; status: string }[] };
export type Achievement = { t: number; name: string; id: string; achievement: string; title?: string };
export type LootWon = { t: number; name: string; item: string; id?: number; dkp: number; raid?: string; how: "dkp" | "roll" | "council" };
export type BankItem = { id: number; n: number; name: string };
export type BankTab = { i: number; name: string; t: number; items: BankItem[] };
export type BankRequest = { by: string; item: number; name: string; n: number; t: number };
export type TalentNode = { id: number; x: number; y: number; tree: number; max: number; spell?: number; name: string; desc: string; to: number[] };
export type TalentLayout = { class: string; build: string; t: number; trees: { id: number; name: string }[]; nodes: TalentNode[] };
export type TalentBuild = { name: string; class: string; trees: string[]; split: number[]; ranks: Record<string, number>; import?: string; t: number };
export type GuildTalentBuild = TalentBuild & { role: string; note: string; by: string };
export type Talents = { layout?: TalentLayout; builds: TalentBuild[]; guild: GuildTalentBuild[] };
// 6.5: a month of the Annals, guild wars, renown and the season.
export const PLAYER_FIELDS = ["k", "d", "n", "b", "r", "a", "l", "w"] as const;
export type PlayerMonth = Partial<Record<(typeof PLAYER_FIELDS)[number], number>>;
export const GUILD_FIELDS = ["kills", "deaths", "nights", "bosses", "events", "ach", "loot", "joined", "bwon", "blost", "rep", "active"] as const;
export type GuildMonth = Partial<Record<(typeof GUILD_FIELDS)[number], number>> & { firsts?: string[]; rivals?: { guild: string; k: number; d: number }[] };
export type Annal = { key: string; guild: GuildMonth; p: Record<string, PlayerMonth> };
export type WarTop = { name: string; n: number };
export type War = { guild: string; from: number; to: number; days: number; by: string; us: number; them: number; result?: "won" | "lost" | "even"; top: WarTop[]; theirTop: WarTop[] };
export type Renown = { points: number; level: number; into: number; need: number; epithet?: string };
export type Season = { n: number; label: string; from: number; to: number };
export type Bank = { money?: number; moneyT?: number; tabs: BankTab[]; requests: BankRequest[] };
export type Export = {
  v: number; addon: string; t: number; guild: string; realm: string; by: string;
  roster: Member[]; kills: Kill[]; deaths: Death[]; battles: Battle[]; raids: Raid[]; events: GuildEvent[];
  achievements: Achievement[];
  nights30?: number; lockouts?: Lockout[]; // add-on 5.5.2+
  loot?: LootWon[]; bank?: Bank; talents?: Talents; // add-on 5.6.0+
  annals?: Annal[]; wars?: War[]; renown?: Renown; season?: Season; // add-on 6.5.0+
};

export const PREFIX = "WCX1:";
const MAX_CODE = 3_000_000;

export class ExportError extends Error {}

const arr = (v: unknown) => (Array.isArray(v) ? v : []);
const s = (v: unknown, max = 200) => (typeof v === "string" ? v.slice(0, max) : "");
const n = (v: unknown) => (typeof v === "number" && Number.isFinite(v) ? v : 0);
const CLASSES = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"];
function ranksOf(v: unknown): Record<string, number> {
  const out: Record<string, number> = {};
  if (v && typeof v === "object" && !Array.isArray(v)) {
    for (const [k, r] of Object.entries(v as Record<string, unknown>).slice(0, 200)) {
      if (/^\d+$/.test(k) && typeof r === "number" && r > 0 && r <= 10) out[k] = Math.floor(r);
    }
  }
  return out;
}
function buildOf(b: any): TalentBuild {
  return { name: s(b.name, 40), class: CLASSES.includes(b.class) ? b.class : "", trees: arr(b.trees).slice(0, 3).map((x: any) => s(x, 40)),
    split: arr(b.split).slice(0, 3).map(n), ranks: ranksOf(b.ranks), import: b.import ? s(b.import, 2000) : undefined, t: n(b.t) };
}
function talentsOf(raw: any): Talents | undefined {
  if (!raw || typeof raw !== "object") return undefined;
  const l = raw.layout;
  const layout: TalentLayout | undefined = l && CLASSES.includes(l.class) ? {
    class: l.class, build: s(l.build, 30), t: n(l.t),
    trees: arr(l.trees).slice(0, 3).map((t: any) => ({ id: n(t.id), name: s(t.name, 40) })),
    nodes: arr(l.nodes).slice(0, 200).map((x: any) => ({
      id: n(x.id), x: n(x.x), y: n(x.y), tree: Math.min(3, Math.max(1, n(x.tree) || 1)), max: Math.min(10, Math.max(1, n(x.max) || 1)),
      spell: n(x.spell) || undefined, name: s(x.name, 80), desc: s(x.desc, 600), to: arr(x.to).slice(0, 10).map(n).filter((v: number) => v > 0),
    })).filter((x: TalentNode) => x.id > 0),
  } : undefined;
  return {
    layout: layout && layout.nodes.length ? layout : undefined,
    builds: arr(raw.builds).slice(0, 500).map(buildOf).filter((b: TalentBuild) => b.name && b.class),
    guild: arr(raw.guild).slice(0, 60).map((g: any) => ({ ...buildOf(g), role: s(g.role, 10), note: s(g.note, 200), by: s(g.by, 40) }))
      .filter((g: GuildTalentBuild) => g.class && ["tank", "healer", "dps", "pvp"].includes(g.role)),
  };
}

// Read a code; throws ExportError with a message for people if it isn't one.
export function decodeExport(code: string): Export {
  const text = (code || "").trim();
  if (!text.startsWith(PREFIX)) throw new ExportError("That isn't a Warcrest export. In game, type /wc export and copy the whole box.");
  if (text.length > MAX_CODE) throw new ExportError("That export is too big.");
  let raw: any;
  try {
    raw = JSON.parse(Buffer.from(text.slice(PREFIX.length).replace(/\s+/g, ""), "base64").toString("utf8"));
  } catch {
    throw new ExportError("That export is incomplete. Copy the whole box (click it, then Ctrl+A, Ctrl+C).");
  }
  if (!raw || raw.v !== 1) throw new ExportError("This export is from a newer Warcrest than the site knows. Update the site.");
  const guild = s(raw.guild, 60);
  if (!guild) throw new ExportError("This export has no guild in it.");
  return {
    v: 1, addon: s(raw.addon, 20), t: n(raw.t), guild, realm: s(raw.realm, 60), by: s(raw.by, 40),
    roster: arr(raw.roster).slice(0, 1000).map((m: any) => ({
      name: s(m.name, 40), surname: m.surname ? s(m.surname, 40) : undefined, class: s(m.class, 20), level: n(m.level),
      rank: s(m.rank, 40), rankIndex: n(m.rankIndex), online: !!m.online, offlineDays: n(m.offlineDays),
      main: s(m.main, 40) || s(m.name, 40), dkp: n(m.dkp), rep: n(m.rep), repRank: s(m.repRank, 20),
      title: m.title ? s(m.title, 60) : undefined, since: m.since ? n(m.since) : undefined,
      nights30: typeof m.nights30 === "number" ? n(m.nights30) : undefined, lastRaid: m.lastRaid ? n(m.lastRaid) : undefined,
    })).filter((m: Member) => m.name),
    kills: arr(raw.kills).slice(0, 1000).map((k: any) => ({
      t: n(k.t), victim: s(k.victim, 40), killers: arr(k.killers).slice(0, 40).map((x: any) => s(x, 40)),
      killingBlow: s(k.killingBlow, 40), zone: s(k.zone, 80), kind: s(k.kind, 20), level: n(k.level) || undefined,
      guild: k.guild ? s(k.guild, 60) : undefined,
    })),
    deaths: arr(raw.deaths).slice(0, 1000).map((d: any) => ({
      t: n(d.t), who: s(d.who, 40), kind: s(d.kind, 20), sub: d.sub ? s(d.sub, 20) : undefined,
      killer: d.killer ? s(d.killer, 40) : undefined, zone: s(d.zone, 80),
    })),
    battles: arr(raw.battles).slice(0, 200).map((b: any) => ({
      from: n(b.from), to: n(b.to), zone: s(b.zone, 80), ourKills: n(b.ourKills), theirKills: n(b.theirKills),
      result: s(b.result, 10), top: b.top ? s(b.top, 40) : undefined, guilds: s(b.guilds, 300),
    })),
    raids: arr(raw.raids).slice(0, 100).map((r: any) => ({
      id: s(r.id, 80), title: s(r.title, 120), start: n(r.start), notes: s(r.notes, 1000), by: s(r.by, 40),
      signups: arr(r.signups).slice(0, 200).map((x: any) => ({
        name: s(x.name, 40),
        status: ["accept", "tentative", "decline"].includes(x.status) ? x.status : "tentative",
        role: ["tank", "healer", "dps"].includes(x.role) ? x.role : "dps",
      })),
      srPer: r.srPer ? n(r.srPer) : undefined,
      reserves: Array.isArray(r.reserves) ? arr(r.reserves).slice(0, 200).map((x: any) => ({
        name: s(x.name, 40), item: s(x.item, 120), id: n(x.id) || undefined,
      })).filter((x: Reserve) => x.name && x.item) : undefined,
    })).filter((r: Raid) => r.id),
    events: arr(raw.events).slice(0, 100).map((e: any) => ({
      id: s(e.id, 80), title: s(e.title, 120), start: n(e.start), type: s(e.type, 20), mins: n(e.mins) || 120,
      notes: s(e.notes, 1000), by: s(e.by, 40),
      going: arr(e.going).slice(0, 200).map((g: any) => ({ name: s(g.name, 40), status: s(g.status, 10) })),
    })).filter((e: GuildEvent) => e.id),
    achievements: arr(raw.achievements).slice(0, 1000).map((a: any) => ({
      t: n(a.t), name: s(a.name, 40), id: s(a.id, 40), achievement: s(a.achievement, 80),
      title: a.title ? s(a.title, 60) : undefined,
    })),
    nights30: typeof raw.nights30 === "number" ? n(raw.nights30) : undefined,
    lockouts: Array.isArray(raw.lockouts) ? arr(raw.lockouts).slice(0, 2000).map((l: any) => ({
      name: s(l.name, 40), raid: s(l.raid, 60), raidName: s(l.raidName, 80) || s(l.raid, 60), id: n(l.id),
      done: n(l.done), total: n(l.total), reset: n(l.reset),
    })).filter((l: Lockout) => l.name && l.raid) : undefined,
    loot: Array.isArray(raw.loot) ? arr(raw.loot).slice(0, 1000).map((l: any) => ({
      t: n(l.t), name: s(l.name, 40), item: s(l.item, 120), id: n(l.id) || undefined, dkp: n(l.dkp),
      raid: l.raid ? s(l.raid, 120) : undefined,
      how: (["dkp", "roll", "council"].includes(l.how) ? l.how : "dkp") as LootWon["how"],
    })).filter((l: LootWon) => l.name && l.item) : undefined,
    talents: talentsOf(raw.talents),
    bank: raw.bank && typeof raw.bank === "object" ? {
      money: typeof raw.bank.money === "number" ? n(raw.bank.money) : undefined,
      moneyT: typeof raw.bank.moneyT === "number" ? n(raw.bank.moneyT) : undefined,
      tabs: arr(raw.bank.tabs).slice(0, 8).map((t: any) => ({
        i: n(t.i), name: s(t.name, 60), t: n(t.t),
        items: arr(t.items).slice(0, 400).map((x: any) => ({ id: n(x.id), n: n(x.n), name: s(x.name, 120) })).filter((x: BankItem) => x.id > 0),
      })),
      requests: arr(raw.bank.requests).slice(0, 200).map((r: any) => ({
        by: s(r.by, 40), item: n(r.item), name: s(r.name, 120), n: n(r.n) || 1, t: n(r.t),
      })).filter((r: BankRequest) => r.by && r.item > 0),
    } : undefined,
    annals: annalsOf(raw.annals),
    wars: warsOf(raw.wars),
    renown: raw.renown && typeof raw.renown === "object" ? {
      points: n(raw.renown.points), level: Math.max(1, Math.min(30, n(raw.renown.level) || 1)), into: n(raw.renown.into), need: n(raw.renown.need),
      epithet: raw.renown.epithet ? s(raw.renown.epithet, 40) : undefined,
    } : undefined,
    season: raw.season && typeof raw.season === "object" ? { n: n(raw.season.n), label: s(raw.season.label, 40), from: n(raw.season.from), to: n(raw.season.to) } : undefined,
  };
}

function annalsOf(v: unknown): Annal[] | undefined {
  if (!Array.isArray(v)) return undefined;
  return v.slice(-24).map((m: any) => {
    const g: GuildMonth = {};
    const rg = m && typeof m.guild === "object" && m.guild ? m.guild : {};
    for (const f of GUILD_FIELDS) if (typeof rg[f] === "number" && rg[f] > 0) g[f] = n(rg[f]);
    if (Array.isArray(rg.firsts)) g.firsts = arr(rg.firsts).slice(0, 40).map((x: any) => s(x, 80)).filter(Boolean);
    if (Array.isArray(rg.rivals)) g.rivals = arr(rg.rivals).slice(0, 20).map((r: any) => ({ guild: s(r.guild, 60), k: n(r.k), d: n(r.d) })).filter((r) => r.guild);
    const p: Record<string, PlayerMonth> = {};
    const rp = m && typeof m.p === "object" && m.p && !Array.isArray(m.p) ? m.p : {};
    for (const [name, row] of Object.entries(rp as Record<string, any>).slice(0, 1000)) {
      const out: PlayerMonth = {};
      for (const f of PLAYER_FIELDS) if (row && typeof row[f] === "number" && row[f] > 0) out[f] = n(row[f]);
      if (name && Object.keys(out).length) p[s(name, 40)] = out;
    }
    return { key: s(m?.key, 7), guild: g, p };
  }).filter((m) => /^\d{4}-\d{2}$/.test(m.key));
}

function warsOf(v: unknown): War[] | undefined {
  if (!Array.isArray(v)) return undefined;
  const top = (x: unknown) => arr(x).slice(0, 10).map((t: any) => ({ name: s(t.name, 40), n: n(t.n) })).filter((t) => t.name);
  return v.slice(0, 20).map((w: any) => ({
    guild: s(w.guild, 60), from: n(w.from), to: n(w.to), days: n(w.days), by: s(w.by, 40), us: n(w.us), them: n(w.them),
    result: ["won", "lost", "even"].includes(w.result) ? w.result : undefined, top: top(w.top), theirTop: top(w.theirTop),
  })).filter((w) => w.guild);
}

// Whether an export's guild is this site guild (names compared without case or spaces).
export function sameGuild(a: string, b: string) {
  const norm = (x: string) => x.toLowerCase().replace(/\s+/g, "");
  return norm(a) === norm(b);
}
