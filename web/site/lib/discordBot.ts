// Asking the Warcrest bot about Discord (its private address on Railway). The
// site never holds the bot's token. BOT_API_URL: e.g. http://overflowing-solace.railway.internal:8080
import { createHmac, timingSafeEqual } from "node:crypto";

export const DISCORD_CLIENT_ID = "1580244388586455264";
// View channels, send messages, embed links, read message history, create public threads, send in threads.
export const BOT_PERMISSIONS = "309237730304";

export type BotChannel = { id: string; name: string; category: string; position: number; missing: string[]; threads?: boolean };
export type BotStatus =
  | { online: false }
  | { online: true; inServer: false }
  | { online: true; inServer: true; name: string; joinedAt: string | null; channels: BotChannel[] };

async function call<T>(path: string, body: unknown): Promise<T | null> {
  const base = process.env.BOT_API_URL, key = process.env.CRON_SECRET;
  if (!base || !key) return null;
  try {
    const res = await fetch(`${base.replace(/\/$/, "")}${path}`, {
      method: "POST", headers: { "content-type": "application/json", "x-warcrest-key": key },
      body: JSON.stringify(body), signal: AbortSignal.timeout(8000), cache: "no-store",
    });
    if (res.status === 503) return { online: false } as T;
    if (!res.ok) return null;
    return (await res.json()) as T;
  } catch {
    return null;
  }
}

export async function botStatus(server: string): Promise<BotStatus> {
  return (await call<BotStatus>("/status", { server })) ?? { online: false };
}

export async function botVerify(server: string, user: string) {
  return (await call<{ ok: boolean; name?: string; reason?: string }>("/verify", { server, user }))
    ?? { ok: false, reason: "Couldn't reach the bot. Try again in a minute." };
}

export async function botTest(server: string, channel: string, text: string) {
  return (await call<{ ok: boolean; reason?: string }>("/test", { server, channel, text }))
    ?? { ok: false, reason: "Couldn't reach the bot. Try again in a minute." };
}

// Direct-message everyone who hasn't answered a raid, with Going / Can't make it buttons.
export async function botAsk(raid: string) {
  return (await call<{ ok: boolean; sent?: number; reason?: string }>("/ask", { raid }))
    ?? { ok: false, reason: "Couldn't reach the bot. Try again in a minute." };
}

// The state passed through Discord's "Add to server" page: which guild and person
// started it, for 15 minutes, signed so it can't be made up.
const sign = (v: string) => createHmac("sha256", process.env.CRON_SECRET || "warcrest").update(v).digest("base64url");
export function makeState(slug: string, userId: string) {
  const v = `${slug}.${userId}.${Math.floor(Date.now() / 1000) + 900}`;
  return `${v}.${sign(v)}`;
}
export function readState(state: string | null): { slug: string; userId: string } | null {
  const parts = (state ?? "").split(".");
  if (parts.length !== 4) return null;
  const [slug, userId, exp, sig] = parts;
  const want = sign(`${slug}.${userId}.${exp}`);
  if (sig.length !== want.length || !timingSafeEqual(Buffer.from(sig), Buffer.from(want))) return null;
  if (Number(exp) < Date.now() / 1000) return null;
  return { slug, userId };
}

export function addBotUrl(site: string, state: string) {
  const q = new URLSearchParams({
    client_id: DISCORD_CLIENT_ID, permissions: BOT_PERMISSIONS, scope: "bot applications.commands",
    response_type: "code", redirect_uri: `${site}/api/discord/connect`, state,
  });
  return `https://discord.com/oauth2/authorize?${q.toString()}`;
}

// Channels with the ones the bot can't post in last.
export const usable = (c: BotChannel) => c.missing.length === 0;
