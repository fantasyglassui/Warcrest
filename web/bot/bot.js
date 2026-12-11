// Warcrest Discord bot: raid posts with sign-up buttons and reminders; /next, /raids,
// /away, /reserves, /loot, /dkp, /attendance, /armory, /pvp and /help; officer news
// (applications, join requests, absences) and announcements (PUGs, the weekly recap),
// each in the channel the guild picked with /warcrest channel.
import {
  Client, GatewayIntentBits, ActionRowBuilder, ButtonBuilder, ButtonStyle,
  SlashCommandBuilder, PermissionFlagsBits, MessageFlags, ActivityType,
} from "discord.js";
import { createClient } from "@supabase/supabase-js";
import { ROLE_LABEL, STATUS_LABEL, signupId, parseSignupId, raidSummary, upcoming } from "./lib.js";
import { parseRaidButton, raidEmbed, raidButtons, contentHash, postKey, signupFromButton, specsFor, specMenu, parseSpecMenu, askButtons, askKey, askDue } from "./siteRaids.js";
import { startApi } from "./api.js";
import { CHANNEL_KINDS, channelFor, helpText, parseDay, lootLines, reserveLines, attendance, recapText, recapDue,
  savedSignups, lockoutLines, attendanceFromExport } from "./format.js";

const { DISCORD_TOKEN, SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY } = process.env;
const SITE = (process.env.SITE_URL || "").replace(/\/$/, "");
if (!DISCORD_TOKEN || !SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
  console.error("Set DISCORD_TOKEN, SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY.");
  process.exit(1);
}
const db = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false } });
const client = new Client({ intents: [GatewayIntentBits.Guilds] });
const POLL_MS = 5 * 60 * 1000;
const LIVE_MS = 60 * 1000;
const CRON_MS = 10 * 60 * 1000;
const AHEAD_DAYS = 14;

const commands = [
  new SlashCommandBuilder().setName("warcrest").setDescription("Warcrest guild tools (officers)")
    .addSubcommand((s) => s.setName("link").setDescription("Link this server to your guild on the Warcrest site")
      .addStringOption((o) => o.setName("code").setDescription("The guild's join code (site > Settings)").setRequired(true)))
    .addSubcommand((s) => s.setName("channel").setDescription("Post this kind of news in this channel")
      .addStringOption((o) => o.setName("type").setDescription("What goes here").setRequired(true)
        .addChoices(...Object.entries(CHANNEL_KINDS).map(([value, k]) => ({ name: `${k.label}: ${k.what}`, value })))))
    .addSubcommand((s) => s.setName("status").setDescription("What's linked, and where things are posted"))
    .addSubcommand((s) => s.setName("recap").setDescription("The weekly recap on Mondays")
      .addStringOption((o) => o.setName("turn").setDescription("On or off").setRequired(true)
        .addChoices({ name: "on", value: "on" }, { name: "off", value: "off" })))
    .setDefaultMemberPermissions(PermissionFlagsBits.ManageGuild),
  new SlashCommandBuilder().setName("help").setDescription("What the Warcrest bot can do"),
  new SlashCommandBuilder().setName("next").setDescription("The next raid, and whether you're signed up"),
  new SlashCommandBuilder().setName("raids").setDescription("Upcoming raids, with sign-up buttons"),
  new SlashCommandBuilder().setName("away").setDescription("Tell the officers you'll be away")
    .addStringOption((o) => o.setName("from").setDescription("First day away: dec 12, 12/12, friday, tomorrow...").setRequired(true))
    .addStringOption((o) => o.setName("to").setDescription("Last day away (leave out for one day)"))
    .addStringOption((o) => o.setName("note").setDescription("Why, if you like").setMaxLength(120)),
  new SlashCommandBuilder().setName("reserves").setDescription("Soft reserves for the next raid"),
  new SlashCommandBuilder().setName("loot").setDescription("Recent loot, or one player's")
    .addStringOption((o) => o.setName("name").setDescription("A character")),
  new SlashCommandBuilder().setName("dkp").setDescription("DKP standings, or one member's")
    .addStringOption((o) => o.setName("name").setDescription("A character")),
  new SlashCommandBuilder().setName("attendance").setDescription("Raids signed up for in the last 30 days")
    .addStringOption((o) => o.setName("name").setDescription("A character (yours if left out)")),
  new SlashCommandBuilder().setName("armory").setDescription("A character's gear on the Warcrest site")
    .addStringOption((o) => o.setName("name").setDescription("First name and surname").setRequired(true)),
  new SlashCommandBuilder().setName("remind").setDescription("How you get raid reminders")
    .addStringOption((o) => o.setName("how").setDescription("Where the reminder before a raid reaches you").setRequired(true)
      .addChoices({ name: "pinged in the raid channel", value: "channel" }, { name: "direct message", value: "dm" }, { name: "off", value: "off" })),
  new SlashCommandBuilder().setName("lockouts").setDescription("Who is saved to which raid this week")
    .addStringOption((o) => o.setName("raid").setDescription("One raid: MC, BWL, Ony...")),
  new SlashCommandBuilder().setName("pvp").setDescription("Top head hunters this week"),
];

// The latest add-on export's lockouts for a guild (who is saved to what).
async function lockoutsOf(guild) {
  if (!guild.latest_upload_id) return [];
  const { data: up } = await db.from("uploads").select("data").eq("id", guild.latest_upload_id).maybeSingle();
  return up?.data?.lockouts ?? [];
}

const quiet = (content) => ({ content, flags: MessageFlags.Ephemeral, allowedMentions: { parse: [] } });

// The site member behind a Discord user, in a guild: { profile, member } or nulls.
async function memberOf(discordId, guildId) {
  const { data: profile } = await db.from("profiles").select("id, name").eq("discord_id", discordId).maybeSingle();
  const { data: member } = profile
    ? await db.from("guild_members").select("character, role").eq("guild_id", guildId).eq("user_id", profile.id).maybeSingle()
    : { data: null };
  return { profile, member };
}

async function sendTo(guild, kind, payload) {
  const id = channelFor(guild, kind);
  const ch = id ? await client.channels.fetch(id).catch(() => null) : null;
  if (!ch?.isTextBased()) return null;
  return ch.send(typeof payload === "string" ? { content: payload, allowedMentions: { parse: [] } } : payload).catch((e) => { console.error(e.message); return null; });
}

const pageLink = (slug, path = "") => (SITE ? `${SITE}/g/${slug}${path}` : "");

// The site guild linked to a Discord server, with its latest upload.
async function linkedGuild(serverId) {
  const { data: guild } = await db.from("guilds").select("*").eq("discord_server_id", serverId).maybeSingle();
  if (!guild) return null;
  let data = null;
  if (guild.latest_upload_id) {
    const { data: up } = await db.from("uploads").select("data").eq("id", guild.latest_upload_id).maybeSingle();
    data = up?.data ?? null;
  }
  return { guild, data };
}

async function webSignups(guildId) {
  const { data } = await db.from("web_signups").select("raid_id, character, status, role").eq("guild_id", guildId);
  return data ?? [];
}

function buttons(raidId) {
  const row1 = new ActionRowBuilder().addComponents(
    ...["tank", "healer", "dps"].map((r) => new ButtonBuilder().setCustomId(signupId(raidId, "accept", r))
      .setLabel(`Coming: ${ROLE_LABEL[r]}`).setStyle(ButtonStyle.Success)));
  const row2 = new ActionRowBuilder().addComponents(
    new ButtonBuilder().setCustomId(signupId(raidId, "tentative", "dps")).setLabel("Maybe").setStyle(ButtonStyle.Secondary),
    new ButtonBuilder().setCustomId(signupId(raidId, "decline", "dps")).setLabel("Can't come").setStyle(ButtonStyle.Danger));
  return [row1, row2];
}

const notLinked = `This server isn't linked to a Warcrest guild yet. An officer can connect it on the guild's Settings page${SITE ? ` (${SITE})` : ""}, or run \`/warcrest link <join code>\` here.`;

client.on("interactionCreate", async (i) => {
  try {
    if (i.isChatInputCommand()) {
      if (i.commandName === "help") return i.reply(quiet(helpText(SITE)));
      if (i.commandName === "warcrest" && i.options.getSubcommand() === "link") {
        const code = i.options.getString("code", true).trim().toLowerCase();
        const { data: guild } = await db.from("guilds").select("id, name, slug").eq("join_code", code).maybeSingle();
        if (!guild) return i.reply(quiet("No guild has that join code."));
        // A server can only be linked to one guild: let go of any other first.
        await db.from("guilds").update({ discord_server_id: null }).eq("discord_server_id", i.guildId).neq("id", guild.id);
        await db.from("guilds").update({
          discord_server_id: i.guildId, discord_server_name: i.guild?.name || "",
          discord_channel_id: i.channelId, discord_channel_name: i.channel?.name || "",
        }).eq("id", guild.id);
        return i.reply(`Linked to **${guild.name}**. Raids will be posted in this channel with sign-up buttons. To send officer news or announcements somewhere else, run \`/warcrest channel\` in those channels. \`/help\` lists everything.${SITE ? ` ${SITE}/g/${guild.slug}` : ""}`);
      }
      const linked = await linkedGuild(i.guildId);
      if (!linked) return i.reply(quiet(notLinked));
      const { guild, data } = linked;
      if (i.commandName === "warcrest") {
        const sub = i.options.getSubcommand();
        if (sub === "channel") {
          const kind = CHANNEL_KINDS[i.options.getString("type", true)];
          await db.from("guilds").update({ [kind.column]: i.channelId, [kind.name]: i.channel?.name || "" }).eq("id", guild.id);
          return i.reply(`${kind.label} (${kind.what}) will be posted in this channel.`);
        }
        if (sub === "recap") {
          const on = i.options.getString("turn", true) === "on";
          await db.from("guilds").update({ discord_recap: on }).eq("id", guild.id);
          return i.reply(quiet(on ? "The weekly recap is on: Mondays, in the announcements channel." : "The weekly recap is off."));
        }
        const where = (kind) => {
          const id = channelFor(guild, kind);
          return id ? `<#${id}>` : "nowhere yet";
        };
        return i.reply(quiet([
          `Linked to **${guild.name}**${SITE ? ` (${SITE}/g/${guild.slug})` : ""}.`,
          ...Object.entries(CHANNEL_KINDS).map(([kind, k]) => `${k.label} (${k.what}): ${where(kind)}`),
          `Weekly recap: ${guild.discord_recap === false ? "off" : "on"}. Reminders: ${guild.remind_minutes ?? 60} minutes before a raid.`,
        ].join("\n")));
      }
      if (i.commandName === "next") {
        const [r] = await describeRaids(await siteRaidsAhead(guild.id, 1), guild);
        if (!r) return i.reply(quiet("No raids planned in the next two weeks."));
        const signups = await siteSignups([r.id]);
        const { member } = await memberOf(i.user.id, guild.id);
        const mine = member && signups.find((x) => x.character.toLowerCase() === member.character.toLowerCase());
        const you = !member ? "Sign in on the site with Discord and join the guild to sign up from here."
          : mine ? `You're ${mine.status === "signed" ? `signed up as ${mine.role}` : mine.status}.` : "You haven't signed up yet.";
        return i.reply({ content: you, embeds: [raidEmbed(r, signups, SITE, guild.slug)], components: raidButtons(r, SITE, guild.slug), flags: MessageFlags.Ephemeral });
      }
      if (i.commandName === "away") {
        const { profile, member } = await memberOf(i.user.id, guild.id);
        if (!member) return i.reply(quiet(`Sign in on the site with Discord and join the guild first${SITE ? `: ${SITE}` : ""}.`));
        const from = parseDay(i.options.getString("from", true));
        const to = i.options.getString("to") ? parseDay(i.options.getString("to")) : from;
        if (!from || !to) return i.reply(quiet("I couldn't read that date. Try `dec 12`, `12/12`, `friday` or `tomorrow`."));
        if (to < from) return i.reply(quiet("The last day is before the first."));
        const note = (i.options.getString("note") || "").slice(0, 120);
        await db.from("absences").insert({ guild_id: guild.id, user_id: profile.id, character: member.character, from_date: from, to_date: to, note });
        const span = from === to ? `<t:${Math.floor(Date.parse(from + "T12:00:00Z") / 1000)}:D>` : `<t:${Math.floor(Date.parse(from + "T12:00:00Z") / 1000)}:D> to <t:${Math.floor(Date.parse(to + "T12:00:00Z") / 1000)}:D>`;
        await sendTo(guild, "officers", `🗓️ **${member.character}** will be away ${span}${note ? `: ${note}` : ""}.`);
        return i.reply(quiet(`Noted: away ${span}. The officers can see it on the site's Absences page.`));
      }
      if (i.commandName === "reserves") {
        // The next raid, planned on the site or in the add-on (whose reserves come with the export).
        const [r] = await siteRaidsAhead(guild.id, 1);
        const game = upcoming(data?.raids).filter((x) => x.srPer)[0];
        const siteFirst = r && (!game || Date.parse(r.starts_at) / 1000 <= game.start);
        if (!r && !game) return i.reply(quiet("No raids planned in the next two weeks."));
        let head, rows, link;
        if (siteFirst) {
          ({ data: rows } = await db.from("site_reserves").select("item, character").eq("raid_id", r.id));
          head = `**Soft reserves: ${r.title}${r.split ? ` · ${r.split}` : ""}** <t:${Math.floor(Date.parse(r.starts_at) / 1000)}:R>`;
          link = pageLink(guild.slug, `/r/${r.id}`);
        } else {
          rows = (game.reserves || []).map((x) => ({ item: x.item, character: x.name }));
          head = `**Soft reserves: ${game.title}** <t:${game.start}:R> · ${game.srPer} each, from the add-on (reserve in game: the raid's Soft reserve window)`;
          link = "";
        }
        const lines = reserveLines(rows ?? []);
        return i.reply({ content: [head, ...(lines.length ? lines.slice(0, 25) : ["Nobody has reserved anything yet."]), link].filter(Boolean).join("\n").slice(0, 1900), allowedMentions: { parse: [] } });
      }
      if (i.commandName === "remind") {
        const how = i.options.getString("how", true);
        const { profile } = await memberOf(i.user.id, guild.id);
        if (!profile) return i.reply(quiet(`Sign in on the site with Discord first${SITE ? `: ${SITE}` : ""}.`));
        await db.from("profiles").update({ discord_reminders: how }).eq("id", profile.id);
        return i.reply(quiet(how === "dm" ? "Raid reminders will come by direct message." : how === "off" ? "No more raid reminders." : "Raid reminders will ping you in the raid channel."));
      }
      if (i.commandName === "lockouts") {
        const lines = lockoutLines(data?.lockouts, i.options.getString("raid"));
        if (!data?.lockouts) return i.reply(quiet("Lockouts come from the add-on: upload an export from Warcrest 5.5.2 or newer (/wc export in game)."));
        return i.reply({ content: (lines.length ? ["**Saved this week**", ...lines] : ["Nobody is saved to that this week."]).join("\n").slice(0, 1900), allowedMentions: { parse: [] } });
      }
      if (i.commandName === "loot") {
        const name = (i.options.getString("name") || "").trim();
        let q = db.from("loot_history").select("item, character, boss, awarded_at").eq("guild_id", guild.id).order("awarded_at", { ascending: false }).limit(10);
        if (name) q = q.ilike("character", `${name}%`);
        const { data: rows } = await q;
        if (!rows?.length) return i.reply(quiet(name ? `No loot for ${name} yet.` : "No loot recorded yet."));
        return i.reply({ content: [`**${name ? `Loot: ${name}` : "Recent loot"}**`, ...lootLines(rows), pageLink(guild.slug, "/loot")].filter(Boolean).join("\n").slice(0, 1900), allowedMentions: { parse: [] } });
      }
      if (i.commandName === "attendance") {
        let name = (i.options.getString("name") || "").trim();
        if (!name) name = (await memberOf(i.user.id, guild.id)).member?.character || "";
        if (!name) return i.reply(quiet("Whose? Give a name, or sign in on the site with Discord and join the guild."));
        const real = attendanceFromExport(data, name);
        if (real) {
          return i.reply({ content: `**${real.name}** came to **${real.attended}** of ${real.of} raid nights in the last 30 days${real.last ? ` (last <t:${real.last}:R>)` : ""}.`, allowedMentions: { parse: [] } });
        }
        const since = new Date(Date.now() - 30 * 86400_000).toISOString();
        const { data: raids } = await db.from("site_raids").select("id").eq("guild_id", guild.id).neq("status", "cancelled")
          .gte("starts_at", since).lte("starts_at", new Date().toISOString());
        const su = await siteSignups((raids ?? []).map((r) => r.id));
        const a = attendance(raids ?? [], su, name);
        return i.reply({ content: a.of ? `**${name}** signed up for **${a.signed}** of ${a.of} raids in the last 30 days. (Upload from Warcrest 5.5.2 or newer for who actually came.)` : "No raids in the last 30 days.", allowedMentions: { parse: [] } });
      }
      if (i.commandName === "armory") {
        const name = i.options.getString("name", true).trim().replace(/\s+/g, " ");
        const slug = name.toLowerCase().replace(/[ -]+/g, "-");
        const region = guild.region || "us";
        const { data: ch } = await db.from("characters").select("name, level, class, race, guild_name").eq("region", region).eq("slug", slug).maybeSingle();
        const link = SITE ? `${SITE}/armory/${region}/${encodeURIComponent(slug)}` : "";
        const who = ch ? `**${ch.name}**: level ${ch.level} ${ch.race} ${(ch.class || "").toLowerCase()}${ch.guild_name ? `, <${ch.guild_name}>` : ""}` : `**${name}**`;
        return i.reply({ content: [who, link].filter(Boolean).join("\n"), allowedMentions: { parse: [] } });
      }
      if (i.commandName === "raids") {
        const site = await describeRaids(await siteRaidsAhead(guild.id, 3), guild);
        if (site.length) {
          const all = await siteSignups(site.map((r) => r.id));
          const one = (r) => ({ embeds: [raidEmbed(r, all.filter((s) => s.raid_id === r.id), SITE, guild.slug)], components: raidButtons(r, SITE, guild.slug) });
          await i.reply(one(site[0]));
          for (const r of site.slice(1)) await i.followUp(one(r));
          return;
        }
      }
      if (!data) return i.reply({ content: "Nobody has uploaded from the add-on yet (/wc export in game, then the site's Upload page).", flags: MessageFlags.Ephemeral });
      if (i.commandName === "raids") {
        const raids = upcoming(data.raids).slice(0, 3);
        if (!raids.length) return i.reply("No raids planned.");
        const web = await webSignups(guild.id);
        await i.reply({ content: raidSummary(raids[0], web, SITE, guild.slug), components: buttons(raids[0].id) });
        for (const r of raids.slice(1)) await i.followUp({ content: raidSummary(r, web, SITE, guild.slug), components: buttons(r.id) });
        return;
      }
      if (i.commandName === "dkp") {
        const name = (i.options.getString("name") || "").toLowerCase();
        const mains = data.roster.filter((m) => m.main === m.name).sort((a, b) => b.dkp - a.dkp);
        if (name) {
          const m = data.roster.find((x) => x.name.toLowerCase() === name);
          const main = m && data.roster.find((x) => x.name === m.main);
          return i.reply(m ? `**${m.name}**: ${Math.round((main || m).dkp)} DKP${main && main !== m ? ` (shared with ${main.name})` : ""}` : "No one by that name.");
        }
        return i.reply(["**DKP**", ...mains.slice(0, 15).map((m, n) => `${n + 1}. ${m.name}: ${Math.round(m.dkp)}`)].join("\n"));
      }
      if (i.commandName === "pvp") {
        const since = Date.now() / 1000 - 7 * 86400;
        const counts = new Map();
        for (const k of data.kills) if (k.t >= since && k.killingBlow) counts.set(k.killingBlow, (counts.get(k.killingBlow) || 0) + 1);
        const top = [...counts.entries()].sort((a, b) => b[1] - a[1]).slice(0, 10);
        return i.reply(top.length ? ["**Top head hunters, 7 days**", ...top.map(([n, c], k) => `${k + 1}. ${n}: ${c}`)].join("\n") : "No kills this week.");
      }
    }
    if (i.isButton() && parseRaidButton(i.customId)) return siteRaidButton(i, parseRaidButton(i.customId));
    if (i.isStringSelectMenu() && parseSpecMenu(i.customId)) return pickSpec(i, parseSpecMenu(i.customId));
    if (i.isButton()) {
      const su = parseSignupId(i.customId);
      if (!su) return;
      const linked = await linkedGuild(i.guildId);
      if (!linked) return i.reply({ content: notLinked, flags: MessageFlags.Ephemeral });
      const { data: profile } = await db.from("profiles").select("id").eq("discord_id", i.user.id).maybeSingle();
      const { data: member } = profile
        ? await db.from("guild_members").select("character").eq("guild_id", linked.guild.id).eq("user_id", profile.id).maybeSingle()
        : { data: null };
      if (!member) {
        return i.reply({ content: `Sign in on the Warcrest site with Discord and join the guild first${SITE ? `: ${SITE}` : ""}. Then the buttons sign up your character.`, flags: MessageFlags.Ephemeral });
      }
      await db.from("web_signups").upsert({
        guild_id: linked.guild.id, raid_id: su.raidId, user_id: profile.id, character: member.character,
        status: su.status, role: su.role, source: "discord", updated_at: new Date().toISOString(),
      }, { onConflict: "guild_id,raid_id,character" });
      const raid = (linked.data?.raids || []).find((r) => r.id === su.raidId);
      if (raid) await i.update({ content: raidSummary(raid, await webSignups(linked.guild.id), SITE, linked.guild.slug), components: buttons(raid.id) });
      else await i.reply({ content: "Signed up.", flags: MessageFlags.Ephemeral });
      return i.followUp({ content: `${member.character}: ${STATUS_LABEL[su.status]}${su.status === "accept" ? ` as ${ROLE_LABEL[su.role]}` : ""}.`, flags: MessageFlags.Ephemeral });
    }
  } catch (err) {
    console.error(err);
    if (i.isRepliable() && !i.replied) i.reply({ content: "Something went wrong. Try again.", flags: MessageFlags.Ephemeral }).catch(() => {});
  }
});

// Post new raids in each linked channel once.
async function postNewRaids() {
  const { data: guilds } = await db.from("guilds").select("id, slug, latest_upload_id, discord_channel_id").not("discord_channel_id", "is", null);
  for (const g of guilds ?? []) {
    if (!g.latest_upload_id) continue;
    const { data: up } = await db.from("uploads").select("data").eq("id", g.latest_upload_id).maybeSingle();
    const raids = upcoming(up?.data?.raids).filter((r) => r.start > Date.now() / 1000);
    if (!raids.length) continue;
    const { data: posted } = await db.from("bot_posts").select("raid_id").eq("guild_id", g.id);
    const done = new Set((posted ?? []).map((p) => p.raid_id));
    const channel = await client.channels.fetch(g.discord_channel_id).catch(() => null);
    if (!channel?.isTextBased()) continue;
    const web = await webSignups(g.id);
    for (const r of raids) r.saved = savedSignups(r.title, (r.signups || []).filter((x) => x.status === "accept").map((x) => x.name), up?.data?.lockouts, r.start);
    for (const r of raids.filter((r) => !done.has(r.id))) {
      const msg = await channel.send({ content: raidSummary(r, web, SITE, g.slug), components: buttons(r.id) }).catch((e) => console.error(e));
      if (msg) await db.from("bot_posts").insert({ guild_id: g.id, raid_id: r.id, message_id: msg.id });
    }
  }
}

// ---- Raids planned on the site ----

async function siteRaidsAhead(guildId, limit = 50) {
  const now = Date.now();
  const { data } = await db.from("site_raids").select("*").eq("guild_id", guildId).neq("status", "cancelled")
    .gte("starts_at", new Date(now - 3 * 3600_000).toISOString()).lte("starts_at", new Date(now + AHEAD_DAYS * 86400_000).toISOString())
    .order("starts_at").limit(limit);
  return data ?? [];
}

async function siteSignups(raidIds) {
  if (!raidIds.length) return [];
  const { data } = await db.from("raid_signups").select("*").in("raid_id", raidIds);
  return data ?? [];
}

async function siteRaidButton(i, { raidId, action }) {
  const { data: raid } = await db.from("site_raids").select("*").eq("id", raidId).maybeSingle();
  if (!raid) return i.reply({ content: "That raid is gone.", flags: MessageFlags.Ephemeral });
  const { data: guild } = await db.from("guilds").select("id, slug").eq("id", raid.guild_id).maybeSingle();
  if (raid.status !== "open") return i.reply({ content: raid.status === "locked" ? "Sign-ups are closed for this raid." : "This raid is cancelled.", flags: MessageFlags.Ephemeral });
  const { data: profile } = await db.from("profiles").select("id").eq("discord_id", i.user.id).maybeSingle();
  const { data: member } = profile
    ? await db.from("guild_members").select("character").eq("guild_id", raid.guild_id).eq("user_id", profile.id).maybeSingle()
    : { data: null };
  if (!member) return i.reply({ content: `Sign in on the Warcrest site with Discord and join the guild first${SITE ? `: ${SITE}` : ""}.`, flags: MessageFlags.Ephemeral });
  const { data: prev } = await db.from("raid_signups").select("role, spec").eq("raid_id", raidId).eq("character", member.character).maybeSingle();
  const { data: ch } = await db.from("characters").select("class").eq("user_id", profile.id).ilike("name", `${member.character}%`).limit(1).maybeSingle();
  const cls = (ch?.class || "").toUpperCase();
  const guess = cls === "PRIEST" ? "healer" : cls === "WARRIOR" || cls === "ROGUE" ? "melee" : "ranged";
  const next = signupFromButton(action, prev, guess);
  // The spec: kept if it still fits the role; the only one there is otherwise (a warrior tank is Protection).
  const fits = specsFor(cls, next.role);
  const spec = prev?.spec && fits.includes(prev.spec) ? prev.spec : fits.length === 1 ? fits[0] : "";
  await db.from("raid_signups").upsert({
    raid_id: raidId, guild_id: raid.guild_id, user_id: profile.id, character: member.character, class: cls,
    role: next.role, status: next.status, spec, source: "discord", updated_at: new Date().toISOString(),
  }, { onConflict: "raid_id,character" });
  const said = `${member.character}: ${next.status === "signed" ? `signed up as ${next.role}${spec ? ` (${spec})` : ""}` : next.status === "absent" ? "can't make it" : next.status}.`;
  // A direct message (the "are you coming?" one): answer there and take the buttons away.
  if (!i.guildId) {
    await i.update({ content: `${i.message.content.split("\n")[0]}\n**${said}** Change it on the raid's post or the site.`, components: [] });
  } else {
    const signups = await siteSignups([raidId]);
    await i.update({ embeds: [raidEmbed(raid, signups, SITE, guild?.slug)], components: raidButtons(raid, SITE, guild?.slug) });
    await db.from("bot_posts").update({ content_hash: contentHash(raid, signups) }).eq("guild_id", raid.guild_id).eq("raid_id", postKey(raidId));
  }
  // Several specs fit: ask which (only after a role button, and only if none is set).
  const choose = next.status === "signed" && !spec && fits.length > 1;
  if (!i.guildId) return choose ? i.followUp({ content: "Which spec?", components: [specMenu(raidId, member.character, fits)] }) : null;
  return i.followUp({ content: choose ? `${said} Which spec?` : said, components: choose ? [specMenu(raidId, member.character, fits)] : [], flags: MessageFlags.Ephemeral });
}

// The spec picked after signing up.
async function pickSpec(i, { raidId, character }) {
  const spec = i.values?.[0] || "";
  const { data: profile } = await db.from("profiles").select("id").eq("discord_id", i.user.id).maybeSingle();
  const { data: row } = profile ? await db.from("raid_signups").select("id, user_id").eq("raid_id", raidId).eq("character", character).maybeSingle() : { data: null };
  if (!row || row.user_id !== profile.id) return i.reply({ content: "That sign-up isn't yours.", flags: MessageFlags.Ephemeral });
  await db.from("raid_signups").update({ spec: spec.slice(0, 20), updated_at: new Date().toISOString() }).eq("id", row.id);
  // The raid's post shows it at the next sync (within a minute).
  return i.update({ content: `${character}: ${spec}. Thanks!`, components: [] });
}

// "Are you coming?": a direct message to each member who hasn't answered a raid, with
// Going / Can't make it buttons. Not for those who turned reminders off (/remind off).
async function askMissing(raid, slug) {
  const [{ data: members }, signups] = await Promise.all([
    db.from("guild_members").select("user_id, character").eq("guild_id", raid.guild_id).not("user_id", "is", null),
    siteSignups([raid.id]),
  ]);
  const answered = new Set(signups.map((x) => x.character.toLowerCase()));
  const answeredUsers = new Set(signups.map((x) => x.user_id).filter(Boolean));
  const todo = (members ?? []).filter((m) => m.character && !answered.has(m.character.toLowerCase()) && !answeredUsers.has(m.user_id));
  if (!todo.length) return 0;
  const { data: people } = await db.from("profiles").select("id, discord_id, discord_reminders").in("id", todo.map((m) => m.user_id));
  const start = Math.floor(Date.parse(raid.starts_at) / 1000);
  let sent = 0;
  for (const p of (people ?? []).filter((x) => x.discord_id && x.discord_reminders !== "off")) {
    const who = todo.find((m) => m.user_id === p.id)?.character || "";
    const u = await client.users.fetch(p.discord_id).catch(() => null);
    const ok = await u?.send({
      content: `**${raid.title}${raid.split ? ` · ${raid.split}` : ""}** is <t:${start}:F> (<t:${start}:R>). Are you coming${who ? `, ${who}` : ""}?${SITE && slug ? `\n${SITE}/g/${slug}/r/${raid.id}` : ""}`,
      components: askButtons(raid.id),
    }).catch(() => null);
    if (ok) sent++;
  }
  return sent;
}

// Who leads each raid (whoever planned it) and how many soft reserves it has, for the posts.
async function describeRaids(raids, guild) {
  const ids = [...new Set(raids.map((r) => r.created_by).filter(Boolean))];
  const { data: people } = ids.length ? await db.from("profiles").select("id, name").in("id", ids) : { data: [] };
  const name = new Map((people ?? []).map((p) => [p.id, p.name]));
  const { data: res } = raids.length ? await db.from("site_reserves").select("raid_id").in("raid_id", raids.map((r) => r.id)) : { data: [] };
  const count = new Map();
  for (const x of res ?? []) count.set(x.raid_id, (count.get(x.raid_id) || 0) + 1);
  for (const r of raids) {
    r.leader = name.get(r.created_by) || "";
    r.reserves = (guild.sr_per_raid ?? 0) > 0 ? count.get(r.id) || 0 : 0;
  }
  return raids;
}

// Post new site raids, update changed posts, and send reminders.
async function syncSiteRaids() {
  const { data: guilds } = await db.from("guilds").select("id, slug, discord_channel_id, remind_minutes, sr_per_raid, latest_upload_id, timezone").not("discord_channel_id", "is", null);
  for (const g of guilds ?? []) {
    const raids = await siteRaidsAhead(g.id);
    await describeRaids(raids, g);
    const { data: cancelled } = await db.from("site_raids").select("*").eq("guild_id", g.id).eq("status", "cancelled")
      .gte("starts_at", new Date().toISOString()).lte("starts_at", new Date(Date.now() + AHEAD_DAYS * 86400_000).toISOString());
    const all = [...raids, ...(cancelled ?? [])];
    if (!all.length) continue;
    const signups = await siteSignups(all.map((r) => r.id));
    const lockouts = await lockoutsOf(g);
    for (const r of all) {
      r.saved = r.status === "open" ? savedSignups(r.title, signups.filter((x) => x.raid_id === r.id && x.status === "signed").map((x) => x.character), lockouts, Date.parse(r.starts_at) / 1000) : [];
    }
    const { data: posts } = await db.from("bot_posts").select("*").eq("guild_id", g.id).in("raid_id", all.map((r) => postKey(r.id)));
    const { data: asks } = await db.from("bot_posts").select("raid_id").eq("guild_id", g.id).in("raid_id", all.map((r) => askKey(r.id)));
    const asked = new Set((asks ?? []).map((a) => a.raid_id));
    const byKey = new Map((posts ?? []).map((p) => [p.raid_id, p]));
    const channel = await client.channels.fetch(g.discord_channel_id).catch(() => null);
    if (!channel?.isTextBased()) continue;
    for (const r of all) {
      const mine = signups.filter((s) => s.raid_id === r.id);
      const hash = contentHash(r, mine);
      const post = byKey.get(postKey(r.id));
      const body = { embeds: [raidEmbed(r, mine, SITE, g.slug)], components: raidButtons(r, SITE, g.slug) };
      if (!post) {
        if (r.status === "cancelled") continue;
        const msg = await channel.send(body).catch((e) => console.error(e.message));
        if (msg) {
          await db.from("bot_posts").insert({ guild_id: g.id, raid_id: postKey(r.id), message_id: msg.id, channel_id: channel.id, content_hash: hash });
          // A thread under the post for talk about this raid; Discord tidies it away a day after it goes quiet.
          const day = new Date(r.starts_at).toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric", timeZone: g.timezone || "America/New_York" });
          await msg.startThread({ name: `${r.title}${r.split ? ` · ${r.split}` : ""} · ${day}`.slice(0, 100), autoArchiveDuration: 1440 }).catch(() => {});
        }
        continue;
      }
      if (post.content_hash !== hash) {
        const where = post.channel_id ? await client.channels.fetch(post.channel_id).catch(() => null) : channel;
        const msg = await where?.messages?.fetch(post.message_id).catch(() => null);
        if (msg) await msg.edit(body).catch((e) => console.error(e.message));
        await db.from("bot_posts").update({ content_hash: hash }).eq("guild_id", g.id).eq("raid_id", post.raid_id);
      }
      const start = Date.parse(r.starts_at);
      // A day before: ask everyone who hasn't answered (once per raid).
      if (askDue(r, Date.now()) && !asked.has(askKey(r.id))) {
        asked.add(askKey(r.id));
        await db.from("bot_posts").insert({ guild_id: g.id, raid_id: askKey(r.id), message_id: "-", content_hash: "" });
        await askMissing(r, g.slug).catch((e) => console.error("ask", e.message));
      }
      const remind = (g.remind_minutes ?? 60) * 60_000;
      if (remind > 0 && !post.reminded && r.status === "open" && Date.now() >= start - remind && Date.now() < start) {
        const ids = mine.filter((s) => s.status === "signed" && s.user_id).map((s) => s.user_id);
        const { data: people } = ids.length ? await db.from("profiles").select("discord_id, discord_reminders").in("id", ids) : { data: [] };
        const how = (p) => p.discord_reminders || "channel";
        const inChannel = (people ?? []).filter((p) => p.discord_id && how(p) === "channel").map((p) => p.discord_id);
        const when = `**${r.title}${r.split ? ` · ${r.split}` : ""}** starts <t:${Math.floor(start / 1000)}:R>.`;
        const pings = inChannel.map((d) => `<@${d}>`).join(" ");
        await channel.send({ content: `${when} ${pings || (ids.length ? "" : "Nobody has signed up yet.")}`.trim().slice(0, 1900), allowedMentions: { users: inChannel } }).catch((e) => console.error(e.message));
        // Those who asked for a direct message (/remind dm).
        for (const p of (people ?? []).filter((x) => x.discord_id && how(x) === "dm")) {
          const u = await client.users.fetch(p.discord_id).catch(() => null);
          await u?.send(`${when}${SITE ? ` ${SITE}/g/${g.slug}/r/${r.id}` : ""}`).catch(() => {});
        }
        await db.from("bot_posts").update({ reminded: true }).eq("guild_id", g.id).eq("raid_id", post.raid_id);
      }
    }
  }
}

// New applications and guild-hosted PUG raids, posted once in the guild's channel.
async function announceCommunity() {
  const G = "slug, name, discord_channel_id, discord_officer_channel_id, discord_announce_channel_id";
  const { data: apps } = await db.from("applications").select(`id, guild_id, character, class, level, spec, guilds!inner(${G})`).eq("announced", false).not("guilds.discord_channel_id", "is", null).limit(20);
  for (const a of apps ?? []) {
    await sendTo(a.guilds, "officers", `📨 New application: **${a.character}**, level ${a.level} ${a.spec || (a.class || "").toLowerCase()}.${SITE ? ` ${SITE}/g/${a.guilds.slug}/recruit` : ""}`);
    await db.from("applications").update({ announced: true }).eq("id", a.id);
  }
  const { data: joins } = await db.from("join_requests").select(`id, character, guilds!inner(${G})`).eq("announced", false).eq("status", "pending").not("guilds.discord_channel_id", "is", null).limit(20);
  for (const j of joins ?? []) {
    await sendTo(j.guilds, "officers", `🚪 **${j.character}** asked to join the guild on the site.${SITE ? ` Approve or decline: ${SITE}/g/${j.guilds.slug}/settings` : ""}`);
    await db.from("join_requests").update({ announced: true }).eq("id", j.id);
  }
  const { data: pugs } = await db.from("pug_raids").select(`id, title, instance, starts_at, size, loot_rules, host_character, guilds!inner(${G})`).eq("announced", false).neq("status", "cancelled").not("guilds.discord_channel_id", "is", null).limit(20);
  for (const p of pugs ?? []) {
    const t = Math.floor(Date.parse(p.starts_at) / 1000);
    await sendTo(p.guilds, "announcements", `📯 PUG raid: **${p.title}**${p.instance ? ` (${p.instance})` : ""}, <t:${t}:F>, ${p.size}-man, loot: ${p.loot_rules}. Host: ${p.host_character}.${SITE ? ` Sign up: ${SITE}/pugs/${p.id}` : ""}`);
    await db.from("pug_raids").update({ announced: true }).eq("id", p.id);
  }
}

// The weekly recap: Mondays, in the announcements channel, for guilds that have it on.
async function weeklyRecaps() {
  const { data: guilds } = await db.from("guilds").select("*").not("discord_channel_id", "is", null).eq("discord_recap", true);
  const now = Date.now();
  const weekAgo = new Date(now - 7 * 86400_000).toISOString();
  for (const g of guilds ?? []) {
    if (!recapDue(g.discord_recap_at)) continue;
    const { data: raids } = await db.from("site_raids").select("title").eq("guild_id", g.id).neq("status", "cancelled")
      .gte("starts_at", weekAgo).lte("starts_at", new Date(now).toISOString());
    const { data: loot } = await db.from("loot_history").select("item, character").eq("guild_id", g.id).gte("awarded_at", weekAgo).order("awarded_at", { ascending: false });
    const { data: joined } = await db.from("guild_members").select("character").eq("guild_id", g.id).gte("joined_at", weekAgo);
    const next = (await siteRaidsAhead(g.id)).filter((r) => Date.parse(r.starts_at) < now + 7 * 86400_000);
    let hunters = [];
    if (g.latest_upload_id) {
      const { data: up } = await db.from("uploads").select("data").eq("id", g.latest_upload_id).maybeSingle();
      const counts = new Map();
      for (const k of up?.data?.kills ?? []) if (k.t >= now / 1000 - 7 * 86400 && k.killingBlow) counts.set(k.killingBlow, (counts.get(k.killingBlow) || 0) + 1);
      hunters = [...counts.entries()].sort((a, b) => b[1] - a[1]);
    }
    const text = recapText(g.name, { raids: raids ?? [], loot: loot ?? [], hunters, next,
      newMembers: (joined ?? []).map((m) => m.character).filter(Boolean) }, SITE, g.slug);
    if (text) await sendTo(g, "announcements", text.slice(0, 1900));
    await db.from("guilds").update({ discord_recap_at: new Date(now).toISOString() }).eq("id", g.id);
  }
}

// Ask the site to plan weekly raids ahead and refresh Blizzard rosters.
async function siteCron() {
  if (!SITE || !process.env.CRON_SECRET) return;
  await fetch(`${SITE}/api/cron`, { method: "POST", headers: { "x-cron-secret": process.env.CRON_SECRET }, signal: AbortSignal.timeout(60_000) })
    .catch((e) => console.error("cron", e.message));
}

client.once("clientReady", async () => {
  console.log(`Warcrest bot signed in as ${client.user.tag}`);
  client.user.setPresence({ activities: [{ name: "raid sign-ups · /help", type: ActivityType.Watching }] });
  await client.application.commands.set(commands.map((c) => c.toJSON()));
  setInterval(() => postNewRaids().catch(console.error), POLL_MS);
  postNewRaids().catch(console.error);
  setInterval(() => syncSiteRaids().then(() => announceCommunity()).catch(console.error), LIVE_MS);
  setInterval(() => siteCron().then(() => syncSiteRaids()).then(() => weeklyRecaps()).catch(console.error), CRON_MS);
  siteCron().then(() => syncSiteRaids()).catch(console.error);
});

startApi(client, { ask: async (raidId) => {
  const { data: raid } = await db.from("site_raids").select("*").eq("id", raidId).maybeSingle();
  if (!raid || raid.status !== "open") return { ok: false, reason: "That raid isn't open for sign-ups." };
  const { data: g } = await db.from("guilds").select("slug").eq("id", raid.guild_id).maybeSingle();
  return { ok: true, sent: await askMissing(raid, g?.slug) };
} });
client.login(DISCORD_TOKEN);
