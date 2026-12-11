// Raids planned on the site: Discord posts that keep themselves up to date, sign-up
// buttons (role, bench, tentative, absent), and a reminder that pings who's coming.
import { createHash } from "node:crypto";
import { ActionRowBuilder, ButtonBuilder, ButtonStyle, EmbedBuilder, StringSelectMenuBuilder } from "discord.js";

export const ROLES = ["tank", "healer", "melee", "ranged"];
const ROLE_NAME = { tank: "Tanks", healer: "Healers", melee: "Melee", ranged: "Ranged" };
const ROLE_ONE = { tank: "Tank", healer: "Healer", melee: "Melee", ranged: "Ranged" };
const ICON = { tank: "🛡️", healer: "✚", melee: "⚔️", ranged: "🏹" };

export const raidButtonId = (raidId, action) => `sr|${raidId}|${action}`;
export function parseRaidButton(id) {
  const [kind, raidId, action] = String(id).split("|");
  if (kind !== "sr" || !raidId || !action) return null;
  if (![...ROLES, "bench", "tentative", "absent", "going", "cant"].includes(action)) return null;
  return { raidId, action };
}

// Talent specs by class and the role each usually fills (the site has the same list).
export const SPECS = {
  WARRIOR: [["Arms", "melee"], ["Fury", "melee"], ["Protection", "tank"]],
  PALADIN: [["Holy", "healer"], ["Protection", "tank"], ["Retribution", "melee"]],
  HUNTER: [["Beast Mastery", "ranged"], ["Marksmanship", "ranged"], ["Survival", "ranged"]],
  ROGUE: [["Assassination", "melee"], ["Combat", "melee"], ["Subtlety", "melee"]],
  PRIEST: [["Discipline", "healer"], ["Holy", "healer"], ["Shadow", "ranged"]],
  SHAMAN: [["Elemental", "ranged"], ["Enhancement", "melee"], ["Restoration", "healer"]],
  MAGE: [["Arcane", "ranged"], ["Fire", "ranged"], ["Frost", "ranged"]],
  WARLOCK: [["Affliction", "ranged"], ["Demonology", "ranged"], ["Destruction", "ranged"]],
  DRUID: [["Balance", "ranged"], ["Feral (bear)", "tank"], ["Feral (cat)", "melee"], ["Restoration", "healer"]],
};
// The specs of a class that fit a role ("Protection" for a warrior tank).
export const specsFor = (cls, role) => (SPECS[String(cls || "").toUpperCase()] || []).filter(([, r]) => !role || r === role).map(([s]) => s);
export const shortSpec = (spec) => String(spec || "").replace("Protection", "Prot").replace("Restoration", "Resto").replace("Retribution", "Ret")
  .replace("Beast Mastery", "BM").replace("Marksmanship", "MM").replace("Assassination", "Assa").replace("Discipline", "Disc")
  .replace("Enhancement", "Enh").replace("Elemental", "Ele").replace("Affliction", "Affli").replace("Demonology", "Demo")
  .replace("Destruction", "Destro").replace("Feral (bear)", "Bear").replace("Feral (cat)", "Cat");

// The spec picker shown after a role button: "sp|raidId|character".
export const specMenuId = (raidId, character) => `sp|${raidId}|${character}`.slice(0, 100);
export function parseSpecMenu(id) {
  const [kind, raidId, ...rest] = String(id).split("|");
  return kind === "sp" && raidId && rest.length ? { raidId, character: rest.join("|") } : null;
}
export function specMenu(raidId, character, specs) {
  return new ActionRowBuilder().addComponents(new StringSelectMenuBuilder().setCustomId(specMenuId(raidId, character))
    .setPlaceholder("Which spec?").addOptions(specs.slice(0, 25).map((sp) => ({ label: sp, value: sp }))));
}

// The buttons in a "are you coming?" direct message.
export function askButtons(raidId) {
  return [new ActionRowBuilder().addComponents(
    new ButtonBuilder().setCustomId(raidButtonId(raidId, "going")).setLabel("I'm going").setStyle(ButtonStyle.Success),
    new ButtonBuilder().setCustomId(raidButtonId(raidId, "cant")).setLabel("Can't make it").setStyle(ButtonStyle.Secondary))];
}

// Each raid's own colour (the site uses the same hues): Molten Core orange, ZG green...
const KNOWN = [[/molten|\bmc\b|ragnaros/i, 16], [/blackwing|\bbwl\b|nefarian/i, 350], [/zul.?gurub|\bzg\b|hakkar/i, 150], [/onyxia|\bony\b/i, 285],
  [/ahn.?qiraj|\baq ?(20|40)?\b|ruins|temple of/i, 42], [/naxx|kel.?thuzad/i, 190], [/karazhan|\bkara\b/i, 265], [/gruul|magtheridon/i, 25],
  [/serpentshrine|\bssc\b/i, 200], [/tempest|\btk\b|kael/i, 220], [/hyjal|black temple|\bbt\b|illidan/i, 120], [/sunwell|kil.?jaeden/i, 50]];
export function raidHue(title) {
  for (const [re, hue] of KNOWN) if (re.test(title)) return hue;
  let h = 0;
  for (const c of String(title).toLowerCase()) h = (h * 31 + c.charCodeAt(0)) % 360;
  return h;
}
export function raidColor(title) {
  const h = raidHue(title) / 360, s = 0.6, l = 0.5;
  const k = (n) => (n + h * 12) % 12;
  const a = s * Math.min(l, 1 - l);
  const f = (n) => Math.round(255 * (l - a * Math.max(-1, Math.min(k(n) - 3, Math.min(9 - k(n), 1)))));
  return (f(0) << 16) | (f(8) << 8) | f(4);
}

export const postKey = (raidId) => `site:${raidId}`;
const unix = (iso) => Math.floor(Date.parse(iso) / 1000);

// The embed for a raid and its sign-ups.
export function raidEmbed(raid, signups, site, slug) {
  const signed = signups.filter((s) => s.status === "signed");
  const lines = ROLES.map((r) => {
    const list = signed.filter((s) => s.role === r).map((s) => s.spec ? `${s.character} (${shortSpec(s.spec)})` : s.character);
    return { name: `${ICON[r]} ${ROLE_NAME[r]} (${list.length})`, value: list.length ? list.join(", ").slice(0, 1000) : "–", inline: true };
  });
  const other = (st, label) => {
    const list = signups.filter((s) => s.status === st).map((s) => s.character);
    return list.length ? { name: `${label} (${list.length})`, value: list.join(", ").slice(0, 1000), inline: false } : null;
  };
  const status = raid.status === "cancelled" ? "❌ Cancelled" : raid.status === "locked" ? "🔒 Sign-ups closed" : "Sign-ups open";
  const e = new EmbedBuilder()
    .setTitle(`${raid.title}${raid.split ? ` · ${raid.split}` : ""}`)
    .setDescription([`<t:${unix(raid.starts_at)}:F> (<t:${unix(raid.starts_at)}:R>)`, `${signed.length}/${raid.size} signed up · ${status}`,
      // Set by the bot when it knows them: who leads it, sign-ups already saved, and soft reserves.
      raid.leader ? `Led by **${raid.leader}**` : "",
      raid.saved?.length ? `⚠️ Already saved this week: ${raid.saved.join(", ")}` : "",
      raid.reserves ? `${raid.reserves} soft reserve${raid.reserves === 1 ? "" : "s"}: \`/reserves\` to see them, View on site to add yours.` : "",
      raid.notes ? `\n${raid.notes.slice(0, 600)}` : ""].filter(Boolean).join("\n"))
    .addFields(...lines, ...[other("bench", "Bench"), other("tentative", "Tentative"), other("absent", "Absent")].filter(Boolean))
    .setColor(raid.status === "cancelled" ? 0xff6b6b : raid.status === "locked" ? 0xffad33 : raidColor(raid.title));
  if (site) e.setURL(`${site}/g/${slug}/r/${raid.id}`);
  return e;
}

export function raidButtons(raid, site, slug) {
  if (raid.status !== "open") {
    return site ? [new ActionRowBuilder().addComponents(new ButtonBuilder().setStyle(ButtonStyle.Link).setLabel("View on site").setURL(`${site}/g/${slug}/r/${raid.id}`))] : [];
  }
  const row1 = new ActionRowBuilder().addComponents(...ROLES.map((r) =>
    new ButtonBuilder().setCustomId(raidButtonId(raid.id, r)).setLabel(ROLE_ONE[r]).setEmoji(ICON[r]).setStyle(ButtonStyle.Success)));
  const row2 = new ActionRowBuilder().addComponents(
    new ButtonBuilder().setCustomId(raidButtonId(raid.id, "bench")).setLabel("Bench").setStyle(ButtonStyle.Secondary),
    new ButtonBuilder().setCustomId(raidButtonId(raid.id, "tentative")).setLabel("Tentative").setStyle(ButtonStyle.Secondary),
    new ButtonBuilder().setCustomId(raidButtonId(raid.id, "absent")).setLabel("Absent").setStyle(ButtonStyle.Danger));
  if (site) row2.addComponents(new ButtonBuilder().setStyle(ButtonStyle.Link).setLabel("View on site").setURL(`${site}/g/${slug}/r/${raid.id}`));
  return [row1, row2];
}

export function contentHash(raid, signups) {
  const key = JSON.stringify([raid.title, raid.split, raid.starts_at, raid.size, raid.notes, raid.status, raid.leader || "", raid.reserves || 0, raid.saved || [],
    signups.map((s) => [s.character, s.role, s.status, s.spec || ""]).sort()]);
  return createHash("sha1").update(key).digest("hex");
}

// What a button press does to a sign-up: roles sign up; the others keep the last role.
export function signupFromButton(action, previous, defaultRole = "ranged") {
  if (ROLES.includes(action)) return { status: "signed", role: action };
  // From the "are you coming?" message: going keeps the last role (or the class's usual one).
  if (action === "going") return { status: "signed", role: previous?.role || defaultRole };
  if (action === "cant") return { status: "absent", role: previous?.role || defaultRole };
  return { status: action, role: previous?.role || defaultRole };
}

// The "are you coming?" messages: one per raid, between a day and three hours before it.
export const askKey = (raidId) => `ask:${raidId}`;
export function askDue(raid, now) {
  const start = Date.parse(raid.starts_at);
  return raid.status === "open" && now >= start - 24 * 3600_000 && now < start - 3 * 3600_000;
}
