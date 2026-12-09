// Warcrest Discord bot: raid posts with sign-up buttons, /raids, /dkp, /pvp,
// and /warcrest link to connect a Discord server to its guild on the site.
import {
  Client, GatewayIntentBits, ActionRowBuilder, ButtonBuilder, ButtonStyle,
  SlashCommandBuilder, PermissionFlagsBits, MessageFlags,
} from "discord.js";
import { createClient } from "@supabase/supabase-js";
import { ROLE_LABEL, STATUS_LABEL, signupId, parseSignupId, raidSummary, upcoming } from "./lib.js";

const { DISCORD_TOKEN, SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY } = process.env;
const SITE = (process.env.SITE_URL || "").replace(/\/$/, "");
if (!DISCORD_TOKEN || !SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
  console.error("Set DISCORD_TOKEN, SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY.");
  process.exit(1);
}
const db = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false } });
const client = new Client({ intents: [GatewayIntentBits.Guilds] });
const POLL_MS = 5 * 60 * 1000;

const commands = [
  new SlashCommandBuilder().setName("warcrest").setDescription("Warcrest guild tools")
    .addSubcommand((s) => s.setName("link").setDescription("Link this server to your guild on the Warcrest site")
      .addStringOption((o) => o.setName("code").setDescription("The guild's join code (site > Settings)").setRequired(true)))
    .setDefaultMemberPermissions(PermissionFlagsBits.ManageGuild),
  new SlashCommandBuilder().setName("raids").setDescription("Upcoming raids, with sign-up buttons"),
  new SlashCommandBuilder().setName("dkp").setDescription("DKP standings, or one member's")
    .addStringOption((o) => o.setName("name").setDescription("A character")),
  new SlashCommandBuilder().setName("pvp").setDescription("Top head hunters this week"),
];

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

const notLinked = "This server isn't linked to a Warcrest guild yet. An officer can run `/warcrest link <join code>` (the code is on the site's Settings page).";

client.on("interactionCreate", async (i) => {
  try {
    if (i.isChatInputCommand()) {
      if (i.commandName === "warcrest" && i.options.getSubcommand() === "link") {
        const code = i.options.getString("code", true).trim().toLowerCase();
        const { data: guild } = await db.from("guilds").select("id, name, slug").eq("join_code", code).maybeSingle();
        if (!guild) return i.reply({ content: "No guild has that join code.", flags: MessageFlags.Ephemeral });
        await db.from("guilds").update({ discord_server_id: i.guildId, discord_channel_id: i.channelId }).eq("id", guild.id);
        return i.reply(`Linked to **${guild.name}**. New raids will be posted in this channel with sign-up buttons.${SITE ? ` ${SITE}/g/${guild.slug}` : ""}`);
      }
      const linked = await linkedGuild(i.guildId);
      if (!linked) return i.reply({ content: notLinked, flags: MessageFlags.Ephemeral });
      const { guild, data } = linked;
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
    for (const r of raids.filter((r) => !done.has(r.id))) {
      const msg = await channel.send({ content: raidSummary(r, web, SITE, g.slug), components: buttons(r.id) }).catch((e) => console.error(e));
      if (msg) await db.from("bot_posts").insert({ guild_id: g.id, raid_id: r.id, message_id: msg.id });
    }
  }
}

client.once("clientReady", async () => {
  console.log(`Warcrest bot signed in as ${client.user.tag}`);
  await client.application.commands.set(commands.map((c) => c.toJSON()));
  setInterval(() => postNewRaids().catch(console.error), POLL_MS);
  postNewRaids().catch(console.error);
});

client.login(DISCORD_TOKEN);
