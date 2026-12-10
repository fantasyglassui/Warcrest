// Raids planned on the site: Discord posts that keep themselves up to date, sign-up
// buttons (role, bench, tentative, absent), and a reminder that pings who's coming.
import { createHash } from "node:crypto";
import { ActionRowBuilder, ButtonBuilder, ButtonStyle, EmbedBuilder } from "discord.js";

export const ROLES = ["tank", "healer", "melee", "ranged"];
const ROLE_NAME = { tank: "Tanks", healer: "Healers", melee: "Melee", ranged: "Ranged" };
const ROLE_ONE = { tank: "Tank", healer: "Healer", melee: "Melee", ranged: "Ranged" };
const ICON = { tank: "🛡️", healer: "✚", melee: "⚔️", ranged: "🏹" };

export const raidButtonId = (raidId, action) => `sr|${raidId}|${action}`;
export function parseRaidButton(id) {
  const [kind, raidId, action] = String(id).split("|");
  if (kind !== "sr" || !raidId || !action) return null;
  if (![...ROLES, "bench", "tentative", "absent"].includes(action)) return null;
  return { raidId, action };
}

export const postKey = (raidId) => `site:${raidId}`;
const unix = (iso) => Math.floor(Date.parse(iso) / 1000);

// The embed for a raid and its sign-ups.
export function raidEmbed(raid, signups, site, slug) {
  const signed = signups.filter((s) => s.status === "signed");
  const lines = ROLES.map((r) => {
    const list = signed.filter((s) => s.role === r).map((s) => s.character);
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
    .setColor(raid.status === "cancelled" ? 0xff6b6b : raid.status === "locked" ? 0xffad33 : 0xe0b94c);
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
    signups.map((s) => [s.character, s.role, s.status]).sort()]);
  return createHash("sha1").update(key).digest("hex");
}

// What a button press does to a sign-up: roles sign up; the others keep the last role.
export function signupFromButton(action, previous, defaultRole = "ranged") {
  if (ROLES.includes(action)) return { status: "signed", role: action };
  return { status: action, role: previous?.role || defaultRole };
}
