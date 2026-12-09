import { NextResponse } from "next/server";
import { randomBytes } from "node:crypto";
import { currentUser } from "@/lib/auth";
import { authorizeUrl, blizzardOn } from "@/lib/blizzard";

// Start linking a Battle.net account.
export async function GET(request: Request) {
  const site = process.env.SITE_URL || new URL(request.url).origin;
  const user = await currentUser();
  if (!user) return NextResponse.redirect(`${site}/`);
  if (!blizzardOn()) return NextResponse.redirect(`${site}/me?error=${encodeURIComponent("Battle.net linking isn't set up on this site yet.")}`);
  const state = randomBytes(16).toString("hex");
  const res = NextResponse.redirect(authorizeUrl(state, `${site}/bnet/callback`));
  const opts = { httpOnly: true, secure: site.startsWith("https"), sameSite: "lax" as const, maxAge: 600, path: "/" };
  res.cookies.set("bnet_state", state, opts);
  res.cookies.set("bnet_mode", "link", opts);
  return res;
}
