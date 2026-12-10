import { NextResponse } from "next/server";
import { guildFor } from "@/lib/auth";
import { addBotUrl, makeState } from "@/lib/discordBot";

// "Add Warcrest to Discord" from a guild's Settings: off to Discord, and back to
// /api/discord/connect with the server picked.
export async function GET(req: Request) {
  const url = new URL(req.url);
  const slug = url.searchParams.get("slug") ?? "";
  const { user } = await guildFor(slug, "officer");
  const site = (process.env.SITE_URL || url.origin).replace(/\/$/, "");
  return NextResponse.redirect(addBotUrl(site, makeState(slug, user!.id)), 302);
}
