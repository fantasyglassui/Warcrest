import { NextResponse } from "next/server";
import { randomBytes } from "node:crypto";
import { authorizeUrl, blizzardOn } from "@/lib/blizzard";

// Sign in with Battle.net (no Discord needed).
export async function GET(request: Request) {
  const url = new URL(request.url);
  const site = process.env.SITE_URL || url.origin;
  if (!blizzardOn()) return NextResponse.redirect(`${site}/signin?error=${encodeURIComponent("Battle.net sign-in isn't set up on this site yet.")}`);
  let next = url.searchParams.get("next") || "/my-guilds";
  if (!next.startsWith("/") || next.startsWith("//")) next = "/my-guilds";
  const state = randomBytes(16).toString("hex");
  const res = NextResponse.redirect(authorizeUrl(state, `${site}/bnet/callback`));
  const opts = { httpOnly: true, secure: site.startsWith("https"), sameSite: "lax" as const, maxAge: 600, path: "/" };
  res.cookies.set("bnet_state", state, opts);
  res.cookies.set("bnet_mode", "login", opts);
  res.cookies.set("bnet_next", next, opts);
  return res;
}
