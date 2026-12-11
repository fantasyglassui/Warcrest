// The bot's private web address, for the Warcrest site only (Railway's private
// network, plus the shared CRON_SECRET). The site never holds the bot's token:
// it asks here instead.
//   POST /status  { server }                    what the bot sees in a server
//   POST /verify  { server, user }              did this person just add the bot, and can they manage the server?
//   POST /test    { server, channel, text }     post a test message
//   POST /ask     { raid }                      DM everyone who hasn't answered a raid
import http from "node:http";
import { PermissionFlagsBits, ChannelType } from "discord.js";

const NEED = [
  [PermissionFlagsBits.ViewChannel, "see the channel"],
  [PermissionFlagsBits.SendMessages, "send messages"],
  [PermissionFlagsBits.EmbedLinks, "embed links"],
  [PermissionFlagsBits.ReadMessageHistory, "read message history"],
];

// A channel the bot could post in, and what it's missing there.
export function channelInfo(ch, me) {
  const perms = ch.permissionsFor(me);
  const missing = NEED.filter(([flag]) => !perms?.has(flag)).map(([, what]) => what);
  // Not needed to post, but raid posts get a thread for talk when it can.
  const threads = Boolean(perms?.has(PermissionFlagsBits.CreatePublicThreads) && perms?.has(PermissionFlagsBits.SendMessagesInThreads));
  return { id: ch.id, name: ch.name, category: ch.parent?.name || "", position: ch.rawPosition ?? 0, missing, threads };
}

export function serverStatus(client, serverId) {
  const g = client.guilds.cache.get(String(serverId || ""));
  if (!g) return { online: true, inServer: false };
  const me = g.members.me;
  const channels = g.channels.cache
    .filter((c) => c.type === ChannelType.GuildText || c.type === ChannelType.GuildAnnouncement)
    .map((c) => channelInfo(c, me))
    .sort((a, b) => a.category.localeCompare(b.category) || a.position - b.position);
  return { online: true, inServer: true, name: g.name, joinedAt: me?.joinedAt?.toISOString() ?? null, channels };
}

async function verify(client, serverId, userId) {
  const g = client.guilds.cache.get(String(serverId || ""));
  if (!g) return { ok: false, reason: "The bot isn't in that server." };
  let member = null;
  try { member = await g.members.fetch(String(userId)); } catch { /* not in the server */ }
  if (!member) return { ok: false, reason: "Your Discord account isn't in that server." };
  if (!member.permissions.has(PermissionFlagsBits.ManageGuild)) return { ok: false, reason: "You need Manage Server in that Discord server to link it." };
  return { ok: true, name: g.name };
}

async function test(client, serverId, channelId, text) {
  const g = client.guilds.cache.get(String(serverId || ""));
  const ch = g?.channels.cache.get(String(channelId || ""));
  if (!ch || !ch.isTextBased()) return { ok: false, reason: "That channel isn't there any more." };
  const info = channelInfo(ch, g.members.me);
  if (info.missing.length) return { ok: false, reason: `The bot can't ${info.missing.join(", ")} in #${ch.name}.` };
  await ch.send({ content: String(text || "").slice(0, 300) || "Warcrest test message." });
  return { ok: true };
}

function readBody(req) {
  return new Promise((resolve) => {
    let data = "";
    req.on("data", (c) => { data += c; if (data.length > 10_000) req.destroy(); });
    req.on("end", () => { try { resolve(JSON.parse(data || "{}")); } catch { resolve({}); } });
  });
}

export function startApi(client, { port = Number(process.env.PORT) || 8080, secret = process.env.CRON_SECRET, ask = null } = {}) {
  if (!secret) { console.log("Bot API off: no CRON_SECRET"); return null; }
  const server = http.createServer(async (req, res) => {
    const send = (code, body) => { res.writeHead(code, { "content-type": "application/json" }); res.end(JSON.stringify(body)); };
    if (req.method === "GET" && req.url === "/health") return send(200, { ok: true, ready: client.isReady() });
    if (req.method !== "POST" || req.headers["x-warcrest-key"] !== secret) return send(404, { error: "not found" });
    const body = await readBody(req);
    try {
      if (!client.isReady()) return send(503, { online: false });
      if (req.url === "/status") return send(200, serverStatus(client, body.server));
      if (req.url === "/verify") return send(200, await verify(client, body.server, body.user));
      if (req.url === "/test") return send(200, await test(client, body.server, body.channel, body.text));
      if (req.url === "/ask" && ask) return send(200, await ask(String(body.raid || "").slice(0, 40)));
      return send(404, { error: "not found" });
    } catch (e) {
      console.error("api", req.url, e.message);
      return send(500, { ok: false, reason: "Discord didn't accept that. Try again in a minute." });
    }
  });
  server.listen(port, "::", () => console.log(`Bot API listening on ${port}`));
  return server;
}
