import { NextResponse } from "next/server";
import { supabaseServer } from "@/lib/supabase/server";

// Add Discord to an account that signed in with Battle.net.
export async function GET(request: Request) {
  const site = process.env.SITE_URL || new URL(request.url).origin;
  const supabase = await supabaseServer();
  const { data: u } = await supabase.auth.getUser();
  if (!u.user) return NextResponse.redirect(`${site}/signin`);
  const { data, error } = await supabase.auth.linkIdentity({ provider: "discord", options: { redirectTo: `${site}/auth/callback?next=${encodeURIComponent("/me?discord=1")}` } });
  if (error || !data?.url) {
    console.error("Discord link failed:", error?.message);
    return NextResponse.redirect(`${site}/me?error=${encodeURIComponent("Linking Discord didn't work. Try again later.")}`);
  }
  return NextResponse.redirect(data.url);
}
