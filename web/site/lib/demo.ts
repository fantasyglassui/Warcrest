// The demo guild: made-up people, raids, loot and PvP, rebuilt every day so its dates stay current.
// Anyone can look; only its members could change anything, and it has none but its owner.
import { admin } from "./supabase/admin";
import { zonedDate, zonedToUtc, addDays } from "./schedule";
import type { Export, Member, Annal, War } from "./exportCode";

export const DEMO_SLUG = "demo";
const DEMO_ADDON = "6.5.0"; // the add-on version the demo's data looks like
const TZ = "America/New_York";
const DAY = 86400;

// [first, surname, class, role]
const PEOPLE: [string, string, string, "tank" | "healer" | "melee" | "ranged"][] = [
  ["Bram", "Ironvale", "WARRIOR", "tank"], ["Hesk", "Duneborn", "WARRIOR", "tank"], ["Torv", "Stonehelm", "WARRIOR", "tank"], ["Aldric", "Brightwell", "PALADIN", "tank"],
  ["Mira", "Dawnsong", "PRIEST", "healer"], ["Senna", "Vale", "PRIEST", "healer"], ["Ilsa", "Gracewind", "PRIEST", "healer"], ["Fen", "Oakhart", "DRUID", "healer"],
  ["Bryn", "Mossheart", "DRUID", "healer"], ["Corin", "Lightward", "PALADIN", "healer"], ["Elda", "Sunmere", "PALADIN", "healer"], ["Nyra", "Tidecaller", "SHAMAN", "healer"],
  ["Orla", "Rainsong", "SHAMAN", "healer"], ["Tess", "Quickfen", "ROGUE", "melee"], ["Dax", "Coldwater", "ROGUE", "melee"], ["Rook", "Ashgrove", "ROGUE", "melee"],
  ["Ves", "Nightbloom", "ROGUE", "melee"], ["Garr", "Blackmane", "WARRIOR", "melee"], ["Holt", "Redforge", "WARRIOR", "melee"], ["Kira", "Wildclaw", "DRUID", "melee"],
  ["Thane", "Ember", "PALADIN", "melee"], ["Jorr", "Stormfist", "SHAMAN", "melee"], ["Lyra", "Frostmere", "MAGE", "ranged"], ["Oren", "Ashveil", "MAGE", "ranged"],
  ["Pell", "Brightspark", "MAGE", "ranged"], ["Sable", "Winterbourne", "MAGE", "ranged"], ["Vex", "Morrow", "WARLOCK", "ranged"], ["Morla", "Grimshade", "WARLOCK", "ranged"],
  ["Cass", "Hollowmere", "WARLOCK", "ranged"], ["Kael", "Swiftbrook", "HUNTER", "ranged"], ["Rinna", "Thornfield", "HUNTER", "ranged"], ["Wren", "Fairwind", "HUNTER", "ranged"],
  ["Dorn", "Blackwood", "HUNTER", "ranged"], ["Iris", "Moonfall", "DRUID", "ranged"], ["Quill", "Starling", "PRIEST", "ranged"], ["Zara", "Emberly", "MAGE", "ranged"],
  ["Ulf", "Grayhorn", "WARRIOR", "melee"], ["Nell", "Copperkettle", "ROGUE", "melee"], ["Brann", "Hearthstone", "SHAMAN", "ranged"], ["Tilly", "Fizzwick", "WARLOCK", "ranged"],
  ["Pip", "Underbough", "MAGE", "ranged"], ["Gwen", "Ashdown", "PRIEST", "healer"],
];
const RANKS = ["Guild Master", "Officer", "Raider", "Raider", "Member", "Initiate"];
const ENEMIES = ["Grukk", "Zal'jin", "Morka", "Thrag", "Vol'tesh", "Kazrak", "Urgosh", "Shadra", "Mog'tar", "Rakka", "Drezz", "Hulgar"];
const ZONES = ["Stranglethorn Vale", "Tarren Mill", "Blackrock Mountain", "Arathi Highlands", "Hillsbrad Foothills", "Tanaris", "Winterspring", "Eastern Plaguelands"];
const ITEMS: [string, number][] = [["Onslaught Girdle", 19137], ["Staff of Dominance", 18842], ["Halo of Transcendence", 16921], ["Lifestone", 17064], ["Cenarion Spaulders", 16836],
  ["Azuresong Mageblade", 17103], ["Band of Accuria", 17063], ["Choker of the Fire Lord", 18814], ["Talisman of Ephemeral Power", 18820], ["Quick Strike Ring", 18821],
  ["Brutality Blade", 18832], ["Robe of Volatile Power", 19145], ["Mana Igniting Cord", 19136], ["Earthshaker", 17073], ["Core Hound Tooth", 18805],
  ["Giantstalker's Helmet", 16846], ["Nightslayer Chestpiece", 16820], ["Felheart Gloves", 16805], ["Lawbringer Helm", 16854], ["Wristguards of Stability", 19146]];
const BOSSES = ["Lucifron", "Magmadar", "Gehennas", "Garr", "Baron Geddon", "Shazzrah", "Sulfuron Harbinger", "Golemagg", "Majordomo Executus", "Ragnaros"];
const ACHIEVEMENTS: [string, string?][] = [["Reached level 60", "Really Did"], ["Exalted with the guild"], ["100 honorable kills", "the Bloodied"], ["First Molten Core clear"],
  ["Killed a Wanted player"], ["Ended a 10-kill streak", "Streakbreaker"], ["Attuned to Onyxia"], ["Survived a world boss"]];

// A steady pseudo-random number generator, so the demo looks the same through a day.
function rng(seed: number) {
  let s = seed >>> 0;
  return () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
}

async function ownerId() {
  const db = admin();
  const email = "demo@bnet.warcrest-addon.com";
  const { data: p } = await db.from("profiles").select("id").eq("name", "Warcrest Demo").maybeSingle<{ id: string }>();
  if (p) return p.id;
  const { data, error } = await db.auth.admin.createUser({ email, email_confirm: true, user_metadata: { full_name: "Warcrest Demo", name: "Warcrest Demo" } });
  if (error || !data.user) throw new Error(`demo owner: ${error?.message}`);
  await db.from("profiles").upsert({ id: data.user.id, name: "Warcrest Demo" }, { onConflict: "id" });
  return data.user.id;
}

function buildExport(nowS: number, r: () => number): Export {
  const roster: Member[] = PEOPLE.map(([n, s, c], i) => {
    const rep = Math.round(200 + r() * 9000);
    return {
      name: n, surname: s, class: c, level: i > 38 ? 52 + Math.floor(r() * 8) : 60, rank: RANKS[Math.min(5, i === 0 ? 0 : i < 4 ? 1 : 2 + Math.floor(r() * 4))],
      rankIndex: i === 0 ? 0 : i < 4 ? 1 : 2 + Math.floor(r() * 4), online: r() < 0.3, offlineDays: r() * 6, main: n, dkp: Math.round(40 + r() * 400),
      rep, repRank: rep > 8000 ? "Exalted" : rep > 5000 ? "Revered" : rep > 2500 ? "Honored" : "Friendly",
      title: r() < 0.15 ? ["the Unbreakable", "Really Did", "the Bloodied", "Streakbreaker"][Math.floor(r() * 4)] : undefined, since: nowS - Math.floor(r() * 200) * DAY,
    };
  });
  const pvpers = roster.filter((m) => ["ROGUE", "MAGE", "WARRIOR", "HUNTER", "WARLOCK"].includes(m.class)).slice(0, 14);
  const kills = Array.from({ length: 160 }, () => {
    const who = pvpers[Math.floor(Math.pow(r(), 1.8) * pvpers.length)];
    return { t: nowS - Math.floor(r() * 14 * DAY), victim: ENEMIES[Math.floor(r() * ENEMIES.length)], killers: [who.name], killingBlow: who.name,
      zone: ZONES[Math.floor(r() * ZONES.length)], kind: "player", level: 55 + Math.floor(r() * 6), guild: r() < 0.5 ? "Blood Legion" : "Iron Horde" };
  }).sort((a, b) => b.t - a.t);
  const deaths = Array.from({ length: 64 }, () => ({ t: nowS - Math.floor(r() * 14 * DAY), who: roster[Math.floor(r() * roster.length)].name, kind: "pvp",
    killer: ENEMIES[Math.floor(r() * ENEMIES.length)], zone: ZONES[Math.floor(r() * ZONES.length)] })).sort((a, b) => b.t - a.t);
  const battles = [0, 2, 5, 9].map((d) => {
    const from = nowS - d * DAY - 3600 * (2 + Math.floor(r() * 6));
    const ours = 6 + Math.floor(r() * 14), theirs = 3 + Math.floor(r() * 12);
    return { from, to: from + 1800, zone: ZONES[Math.floor(r() * ZONES.length)], ourKills: ours, theirKills: theirs, result: ours > theirs ? "won" : "lost", top: pvpers[0].name, guilds: "Blood Legion" };
  });
  const achievements = Array.from({ length: 16 }, () => {
    const [a, title] = ACHIEVEMENTS[Math.floor(r() * ACHIEVEMENTS.length)];
    return { t: nowS - Math.floor(r() * 10 * DAY), name: roster[Math.floor(r() * roster.length)].name, id: a.toLowerCase().replace(/\W+/g, "-"), achievement: a, title };
  }).sort((a, b) => b.t - a.t);
  const events = [{ id: "demo-ev-1", title: "Darkmoon Faire meetup", start: nowS + 3 * DAY, type: "social", mins: 90, notes: "Meet at the faire in Elwynn.", by: "Bram",
    going: roster.slice(0, 12).map((m) => ({ name: m.name, status: "yes" })) }];
  // 6.5: thirteen months of the Annals, a guild war, renown and the season.
  const FIRSTS = ["Lucifron", "Magmadar", "Gehennas", "Garr", "Baron Geddon", "Shazzrah", "Sulfuron Harbinger", "Golemagg", "Majordomo Executus", "Ragnaros", "Onyxia", "Razorgore the Untamed", "Vaelastrasz the Corrupt"];
  const annals: Annal[] = [];
  const today = new Date(nowS * 1000);
  for (let back = 12; back >= 0; back--) {
    const d = new Date(Date.UTC(today.getUTCFullYear(), today.getUTCMonth() - back, 1));
    const key = `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}`;
    const g: Annal["guild"] = { kills: 0, deaths: 0, nights: 6 + Math.floor(r() * 5), bosses: 0, events: 1 + Math.floor(r() * 4), ach: 0, joined: Math.floor(r() * 4), bwon: Math.floor(r() * 4), blost: Math.floor(r() * 3), rep: 0, active: 0 };
    g.bosses = g.nights! * 4 + Math.floor(r() * 6);
    if (r() < 0.8) g.firsts = [FIRSTS[12 - back]];
    if (back % 4 === 1) g.rivals = [{ guild: "Blood Legion", k: 20 + Math.floor(r() * 30), d: 10 + Math.floor(r() * 20) }];
    const p: Annal["p"] = {};
    for (const m of roster) {
      if (r() < 0.2) continue;
      const row = { k: Math.floor(r() * 18), d: Math.floor(r() * 8), n: Math.floor(r() * (g.nights! + 1)), b: 0, r: 800 + Math.floor(r() * 3200), a: Math.floor(r() * 4), l: Math.floor(r() * 3), w: Math.floor(r() * 4) };
      row.b = row.n * 4;
      p[m.name] = row;
      g.kills! += row.k; g.deaths! += row.d; g.rep! += row.r; g.ach! += row.a; g.active! += 1;
    }
    annals.push({ key, guild: g, p });
  }
  const pvpTop = [...roster].sort(() => r() - 0.5).slice(0, 5);
  const wars: War[] = [
    { guild: "Blood Legion", from: nowS - 4 * DAY, to: nowS + 10 * DAY, days: 14, by: "Bram", us: 23, them: 17,
      top: pvpTop.map((m, i) => ({ name: m.name, n: 9 - i * 2 })), theirTop: [{ name: "Grukk", n: 6 }, { name: "Morka", n: 4 }, { name: "Thrag", n: 3 }] },
    { guild: "Night Owls", from: nowS - 40 * DAY, to: nowS - 33 * DAY, days: 7, by: "Mira", us: 31, them: 12, result: "won",
      top: pvpTop.slice(1).map((m, i) => ({ name: m.name, n: 11 - i * 2 })), theirTop: [{ name: "Shadra", n: 5 }] },
  ];
  const renown = { points: 81250, level: 14, into: 3250, need: 8500, epithet: "the Steadfast" };
  return { v: 1, addon: DEMO_ADDON, t: nowS - 2 * 3600, guild: "Warcrest Demo", realm: "", by: "Bram", roster, kills, deaths, battles, raids: [], events, achievements,
    annals, wars, renown };
}

// Rebuild the demo guild from scratch (dates relative to today).
export async function seedDemo() {
  const db = admin();
  const owner = await ownerId();
  const nowS = Math.floor(Date.now() / 1000);
  const today = zonedDate(new Date(), TZ);
  const r = rng(Number(today.date.replace(/-/g, "")));
  await db.from("guilds").delete().eq("slug", DEMO_SLUG);
  const { data: g, error } = await db.from("guilds").insert({
    slug: DEMO_SLUG, name: "Warcrest Demo", owner, public: true, auto_join: false, region: "us", timezone: TZ, reset_weekday: 2,
    roster_synced_at: new Date(Date.now() + 365 * 86400_000).toISOString(), // never asks Blizzard
  }).select("id").single<{ id: string }>();
  if (error || !g) throw new Error(`demo guild: ${error?.message}`);
  const gid = g.id;
  await db.from("guild_members").insert({ guild_id: gid, user_id: owner, role: "owner", character: "Bram Ironvale" });
  const ex = buildExport(nowS, r);
  const { data: up } = await db.from("uploads").insert({ guild_id: gid, user_id: owner, character: "Bram", source: "app", addon_version: DEMO_ADDON,
    exported_at: new Date((nowS - 7200) * 1000).toISOString(), data: ex }).select("id").single<{ id: number }>();
  await db.from("guilds").update({ latest_upload_id: up?.id ?? null }).eq("id", gid);

  const { data: tpl } = await db.from("comp_templates").insert({ guild_id: gid, name: "Molten Core 40", size: 40, targets: { tank: 4, healer: 10, melee: 13, ranged: 13 },
    classes: { PRIEST: 4, DRUID: 2, MAGE: 4 }, created_by: owner }).select("id").single<{ id: string }>();

  // This week's raids and next Thursday's.
  const dayOf = (wd: number, weekOffset = 0) => { const delta = ((wd - today.weekday + 7) % 7) + weekOffset * 7; return addDays(today.date, delta === 0 ? 7 : delta); };
  const plan = [
    { title: "Molten Core", split: "Group A", date: dayOf(4), time: "20:00", fill: 36 },
    { title: "Molten Core", split: "Group B", date: dayOf(4), time: "20:00", fill: 22 },
    { title: "Zul'Gurub", split: "", date: dayOf(6), time: "15:00", fill: 14, size: 20 },
    { title: "Blackwing Lair", split: "", date: dayOf(0), time: "20:00", fill: 31 },
    { title: "Molten Core", split: "Group A", date: dayOf(4, 1), time: "20:00", fill: 18 },
  ];
  const raidIds: string[] = [];
  for (const p of plan) {
    const { data: raid } = await db.from("site_raids").insert({ guild_id: gid, title: p.title, instance: p.title, split: p.split, size: p.size ?? 40,
      starts_at: zonedToUtc(p.date, p.time, TZ).toISOString(), duration_min: 180, template_id: p.title === "Molten Core" ? tpl?.id ?? null : null,
      notes: p.title === "Molten Core" ? "Fire resistance for Ragnaros. Flasks for the last three bosses. Invites at 7:45." : "" }).select("id").single<{ id: string }>();
    if (!raid) continue;
    raidIds.push(raid.id);
    const pool = [...PEOPLE].sort(() => r() - 0.5).slice(0, p.fill + 4);
    const rows = pool.map(([n, s, c, role], i) => ({ raid_id: raid.id, guild_id: gid, character: `${n} ${s}`, class: c, role,
      status: i < p.fill ? "signed" : ["bench", "tentative", "absent", "tentative"][i - p.fill], source: r() < 0.6 ? "discord" : "web" }));
    await db.from("raid_signups").insert(rows);
  }
  const first = raidIds[0];
  if (first) {
    const { data: signed } = await db.from("raid_signups").select("character, role").eq("raid_id", first).eq("status", "signed");
    const order = ["tank", "healer", "melee", "ranged"].flatMap((role) => (signed ?? []).filter((s) => s.role === role).map((s) => s.character));
    const groups: string[][] = Array.from({ length: 8 }, () => []);
    order.forEach((n, i) => groups[i % 8].length < 5 && groups[i % 8].push(n));
    await db.from("raid_groups").insert({ raid_id: first, layout: { groups, bench: [] } });
    const res = (signed ?? []).slice(0, 18).map((s, i) => ({ raid_id: first, guild_id: gid, character: s.character, item: ITEMS[(i * 3) % ITEMS.length][0], item_id: ITEMS[(i * 3) % ITEMS.length][1] }));
    await db.from("site_reserves").insert(res);
    await db.from("boss_plans").insert([
      { guild_id: gid, raid_id: first, boss: "Lucifron", position: 0, rows: [{ label: "Main tank", players: ["Bram Ironvale"] }, { label: "Adds", players: ["Hesk Duneborn", "Torv Stonehelm"] }, { label: "Decurse", players: ["Lyra Frostmere", "Oren Ashveil", "Iris Moonfall"] }], notes: "Kill the adds first. Mages and druids decurse." },
      { guild_id: gid, raid_id: first, boss: "Magmadar", position: 1, rows: [{ label: "Main tank", players: ["Bram Ironvale"] }, { label: "Tranq Shot", players: ["Kael Swiftbrook", "Rinna Thornfield", "Wren Fairwind"] }, { label: "Fear Ward", players: ["Mira Dawnsong"] }], notes: "Hunters call Tranq in voice. Stay out of the fire." },
      { guild_id: gid, raid_id: first, boss: "Ragnaros", position: 2, rows: [{ label: "Main tank", players: ["Bram Ironvale"] }, { label: "Off tank", players: ["Hesk Duneborn"] }, { label: "Melee", players: ["Group 3", "Group 4"] }, { label: "Sons of Flame", players: ["Group 1", "Group 2"] }], notes: "Melee out before the knockback. Fire resistance gear on." },
    ]);
  }
  const awards = Array.from({ length: 24 }, (_, i) => {
    const [n, s] = PEOPLE[Math.floor(r() * PEOPLE.length)];
    const [item, id] = ITEMS[Math.floor(r() * ITEMS.length)];
    return { guild_id: gid, character: `${n} ${s}`, item, item_id: id, boss: BOSSES[Math.floor(r() * BOSSES.length)], response: ["BiS", "Need", "Need", "Off spec"][Math.floor(r() * 4)],
      source: i % 3 === 0 ? "rclc" : "site", awarded_at: new Date((nowS - Math.floor(r() * 21 * DAY)) * 1000).toISOString() };
  });
  await db.from("loot_history").insert(awards);
  await db.from("absences").insert([
    { guild_id: gid, character: "Kael Swiftbrook", from_date: addDays(today.date, 1), to_date: addDays(today.date, 5), note: "Family trip" },
    { guild_id: gid, character: "Vex Morrow", from_date: dayOf(4), to_date: dayOf(4), note: "Working late" },
  ]);
  await db.from("bank_requests").insert([
    { guild_id: gid, character: "Pip Underbough", kind: "item", item: "Greater Fire Protection Potion", qty: 5, reason: "For Ragnaros", status: "pending" },
    { guild_id: gid, character: "Tilly Fizzwick", kind: "loan", gold: 300, repaid: 120, reason: "Epic mount", status: "given" },
  ]);
  return gid;
}

// Rebuild if it's missing or from an earlier day.
// (Also when its upload is from an older add-on than the demo now makes, so new pages have data at once.)
export async function ensureDemo() {
  const db = admin();
  const { data } = await db.from("guilds").select("created_at, latest_upload_id").eq("slug", DEMO_SLUG).maybeSingle<{ created_at: string; latest_upload_id: number | null }>();
  const { data: up } = data?.latest_upload_id
    ? await db.from("uploads").select("addon_version").eq("id", data.latest_upload_id).maybeSingle<{ addon_version: string }>()
    : { data: null };
  const sameDay = data && zonedDate(new Date(data.created_at), TZ).date === zonedDate(new Date(), TZ).date;
  if (sameDay && up?.addon_version === DEMO_ADDON) return false;
  await seedDemo();
  return true;
}
