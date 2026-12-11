import { NextResponse } from "next/server";

// "Classic layout" / "New layout": remembered in a cookie for this browser.
export async function GET(request: Request) {
  const url = new URL(request.url);
  const to = url.searchParams.get("to") === "classic" ? "classic" : "new";
  const back = url.searchParams.get("back") || "/";
  const safe = back.startsWith("/") && !back.startsWith("//") ? back : "/";
  const site = (process.env.SITE_URL || url.origin).replace(/\/$/, "");
  const res = NextResponse.redirect(`${site}${safe}`, 302);
  res.cookies.set("wc_layout", to, { path: "/", maxAge: 60 * 60 * 24 * 365, sameSite: "lax" });
  return res;
}
