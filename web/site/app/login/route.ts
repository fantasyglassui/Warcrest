import { NextResponse } from "next/server";
import { supabaseServer } from "@/lib/supabase/server";

// Sign in with Discord.
export async function GET(request: Request) {
  const supabase = await supabaseServer();
  const site = process.env.SITE_URL || new URL(request.url).origin;
  const next = new URL(request.url).searchParams.get("next") || "/guilds";
  const { data, error } = await supabase.auth.signInWithOAuth({
    provider: "discord",
    options: { redirectTo: `${site}/auth/callback?next=${encodeURIComponent(next)}`, scopes: "identify" },
  });
  if (error || !data.url) return NextResponse.redirect(`${site}/?error=login`);
  return NextResponse.redirect(data.url);
}
