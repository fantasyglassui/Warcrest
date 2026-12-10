// The bot's text: help, dates typed in commands, loot, reserves, attendance and the
// weekly recap. No Discord or database here, so it can be tested on its own.

export const CHANNEL_KINDS = {
  raids: { column: "discord_channel_id", name: "discord_channel_name", label: "Raids", what: "raid posts and reminders" },
  officers: { column: "discord_officer_channel_id", name: "discord_officer_channel_name", label: "Officers", what: "applications and join requests" },
  announcements: { column: "discord_announce_channel_id", name: "discord_announce_channel_name", label: "Announcements", what: "PUG raids and the weekly recap" },
};

// Where a kind of post goes: its own channel, else the raid channel.
export function channelFor(guild, kind) {
  const k = CHANNEL_KINDS[kind];
  return (k && guild[k.column]) || guild.discord_channel_id || null;
}

export function helpText(site) {
  return [
    "**Warcrest bot**",
    "`/next`: the next raid, and whether you're signed up",
    "`/raids`: upcoming raids, with sign-up buttons",
    "`/away from to note`: tell the officers you'll be away (dates like `dec 12`, `12/12`, `2026-12-12`, `today`, `tomorrow`, `friday`)",
    "`/reserves`: soft reserves for the next raid",
    "`/loot [name]`: recent loot, or one player's",
    "`/dkp [name]`: DKP standings, or one player's",
    "`/attendance [name]`: raid nights attended in the last 30 days",
    "`/lockouts [raid]`: who is saved to which raid this week",
    "`/remind dm|channel|off`: how raid reminders reach you",
    "`/armory name`: a character's gear on the site",
    "`/pvp`: top head hunters this week",
    "",
    "**Officers**",
    "`/warcrest link code`: link this server to your guild (the code is on the site's Settings)",
    "`/warcrest channel type`: post raids, officer news or announcements in this channel",
    "`/warcrest status`: what's linked and where things are posted",
    "`/warcrest recap on|off`: the weekly recap on Mondays",
    "",
    "The buttons on raid posts work once you've signed in on the site with Discord and joined your guild." + (site ? ` ${site}` : ""),
  ].join("\n");
}

const MONTHS = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];
const DAYS = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"];
const pad = (n) => String(n).padStart(2, "0");
const ymd = (d) => `${d.getUTCFullYear()}-${pad(d.getUTCMonth() + 1)}-${pad(d.getUTCDate())}`;

// A date typed in a command, as YYYY-MM-DD, or null. "today", "tomorrow", a weekday
// (the next one), "dec 12" / "12 dec", "12/12" (month/day), "2026-12-12". Dates without a
// year that have already passed mean next year. now: a Date (its UTC day counts).
export function parseDay(text, now = new Date()) {
  const s = String(text || "").trim().toLowerCase().replace(/(\d)(st|nd|rd|th)\b/, "$1");
  if (!s) return null;
  const today = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()));
  const plus = (n) => new Date(today.getTime() + n * 86400000);
  if (s === "today") return ymd(today);
  if (s === "tomorrow") return ymd(plus(1));
  const wd = DAYS.findIndex((d) => d === s || d.slice(0, 3) === s);
  if (wd >= 0) return ymd(plus(((wd - today.getUTCDay() + 7) % 7) || 7));
  let y, m, d;
  let r;
  if ((r = s.match(/^(\d{4})-(\d{1,2})-(\d{1,2})$/))) [y, m, d] = [+r[1], +r[2], +r[3]];
  else if ((r = s.match(/^(\d{1,2})\/(\d{1,2})(?:\/(\d{2,4}))?$/))) [m, d, y] = [+r[1], +r[2], r[3] ? +(r[3].length === 2 ? "20" + r[3] : r[3]) : 0];
  else if ((r = s.match(/^([a-z]{3})[a-z]*\.? (\d{1,2})(?:,? (\d{4}))?$/))) [m, d, y] = [MONTHS.indexOf(r[1]) + 1, +r[2], r[3] ? +r[3] : 0];
  else if ((r = s.match(/^(\d{1,2}) ([a-z]{3})[a-z]*\.?(?: (\d{4}))?$/))) [d, m, y] = [+r[1], MONTHS.indexOf(r[2]) + 1, r[3] ? +r[3] : 0];
  else return null;
  if (!(m >= 1 && m <= 12 && d >= 1 && d <= 31)) return null;
  let date = new Date(Date.UTC(y || today.getUTCFullYear(), m - 1, d));
  if (date.getUTCMonth() !== m - 1) return null; // 31 April and the like
  if (!y && date < today) date = new Date(Date.UTC(today.getUTCFullYear() + 1, m - 1, d));
  return ymd(date);
}

// Loot lines: "Thunderfury · Bob · Ragnaros · Dec 9".
export function lootLines(rows, max = 10) {
  return rows.slice(0, max).map((l) => {
    const when = new Date(l.awarded_at);
    const day = `${MONTHS[when.getUTCMonth()][0].toUpperCase()}${MONTHS[when.getUTCMonth()].slice(1)} ${when.getUTCDate()}`;
    return `**${l.item}** · ${l.character}${l.boss ? ` · ${l.boss}` : ""} · ${day}`;
  });
}

// Reserves grouped by item, contested first: "Item: Bob, Sue (roll)".
export function reserveLines(rows) {
  const by = new Map();
  for (const r of rows) {
    const list = by.get(r.item) || [];
    list.push(r.character);
    by.set(r.item, list);
  }
  return [...by.entries()]
    .sort((a, b) => b[1].length - a[1].length || a[0].localeCompare(b[0]))
    .map(([item, who]) => `**${item}**: ${who.sort().join(", ")}${who.length > 1 ? " (roll)" : ""}`);
}

// Raids someone signed up for out of those held: { signed, of }.
export function attendance(raids, signups, character) {
  const held = new Set(raids.map((r) => r.id));
  const me = String(character || "").toLowerCase();
  const signed = new Set(signups.filter((s) => held.has(s.raid_id) && s.status === "signed" && s.character.toLowerCase() === me).map((s) => s.raid_id));
  return { signed: signed.size, of: held.size };
}

// The weekly recap, or null when there's nothing to say.
// week: { raids: [{title}], loot: [{item, character}], hunters: [[name, kills]], next: [{title, starts_at}], newMembers: [names] }
export function recapText(guildName, week, site, slug) {
  const parts = [];
  if (week.raids.length) parts.push(`⚔️ **${week.raids.length}** raid${week.raids.length === 1 ? "" : "s"}: ${[...new Set(week.raids.map((r) => r.title))].join(", ")}`);
  if (week.loot.length) parts.push(`💰 **${week.loot.length}** item${week.loot.length === 1 ? "" : "s"} won${week.loot.length ? `, including ${week.loot.slice(0, 3).map((l) => `${l.item} (${l.character})`).join(", ")}` : ""}`);
  if (week.hunters.length) parts.push(`🗡️ Top head hunters: ${week.hunters.slice(0, 3).map(([n, c]) => `${n} (${c})`).join(", ")}`);
  if (week.newMembers.length) parts.push(`👋 Welcome ${week.newMembers.join(", ")}`);
  if (!parts.length && !week.next.length) return null;
  if (week.next.length) parts.push(`📅 This week: ${week.next.map((r) => `${r.title} <t:${Math.floor(Date.parse(r.starts_at) / 1000)}:F>`).join(", ")}`);
  return [`**${guildName}: last week**`, ...parts, site ? `${site}/g/${slug}` : ""].filter(Boolean).join("\n");
}

// Mondays from 15:00 UTC, once a week.
export function recapDue(lastAt, now = new Date()) {
  if (now.getUTCDay() !== 1 || now.getUTCHours() < 15) return false;
  return !lastAt || now.getTime() - Date.parse(lastAt) > 3 * 86400000;
}

// Raid names and short names, as the add-on keys them, to match a raid's title.
const RAIDS = [
  ["mc", "Molten Core", "MC"], ["ony", "Onyxia's Lair", "Ony"], ["bwl", "Blackwing Lair", "BWL"], ["zg", "Zul'Gurub", "ZG"],
  ["aq20", "Ruins of Ahn'Qiraj", "AQ20"], ["aq40", "Temple of Ahn'Qiraj", "AQ40"], ["naxx", "Naxxramas", "Naxx"],
  ["barrow", "Barrow Deeps", "Barrow"], ["hyjal", "Hyjal Summit", "Hyjal"],
];

// The raid key for a raid title ("MC Thursday", "Molten Core"), or null.
export function raidKeyForTitle(title) {
  const t = String(title || "").toLowerCase();
  for (const [key, name, short] of RAIDS) {
    if (t.includes(name.toLowerCase()) || new RegExp(`(^|[^a-z0-9])${short.toLowerCase()}([^a-z0-9]|$)`).test(t)) return key;
  }
  return null;
}

// Sign-ups already saved to a raid's instance before it starts: ["Bob (6/10)"].
// lockouts: from the latest add-on export. names: who signed up. start: unix seconds.
export function savedSignups(title, names, lockouts, start) {
  const key = raidKeyForTitle(title);
  if (!key || !lockouts?.length) return [];
  const want = new Set(names.map((n) => n.toLowerCase()));
  return lockouts.filter((l) => l.raid === key && l.reset > start && want.has(l.name.toLowerCase()))
    .map((l) => `${l.name} (${l.done}/${l.total})`).sort();
}

// /lockouts: who is saved to what, raid by raid. Only lockouts that haven't reset.
export function lockoutLines(lockouts, filter, now = Date.now() / 1000) {
  const f = String(filter || "").trim().toLowerCase();
  const key = f ? raidKeyForTitle(f) : null;
  const live = (lockouts || []).filter((l) => l.reset > now && (!f || l.raid === key || l.raidName.toLowerCase().includes(f)));
  const by = new Map();
  for (const l of live) {
    const list = by.get(l.raidName) || [];
    list.push(l);
    by.set(l.raidName, list);
  }
  return [...by.entries()].sort((a, b) => b[1].length - a[1].length).map(([raid, list]) => {
    const ids = new Set(list.map((l) => l.id));
    const people = list.sort((a, b) => a.name.localeCompare(b.name))
      .map((l) => `${l.name} ${l.done}/${l.total}${ids.size > 1 ? ` #${l.id}` : ""}`);
    return `**${raid}** (${list.length}${ids.size > 1 ? `, ${ids.size} lockouts` : ""}): ${people.join(", ")}`;
  });
}

// /attendance from the add-on: "Bob attended 7 of 9 raid nights in the last 30 days".
export function attendanceFromExport(data, name) {
  if (typeof data?.nights30 !== "number") return null;
  const me = String(name || "").toLowerCase();
  const m = (data.roster || []).find((x) => x.name.toLowerCase() === me);
  if (!m || typeof m.nights30 !== "number") return null;
  return { name: m.name, attended: m.nights30, of: data.nights30, last: m.lastRaid || null };
}
