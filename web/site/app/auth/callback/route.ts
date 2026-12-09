import { NextResponse } from "next/server";
import { supabaseServer } from "@/lib/supabase/server";

export async function GET(request: Request) {
  const url = new URL(request.url);
  const site = process.env.SITE_URL || url.origin;
  const code = url.searchParams.get("code");
  let next = url.searchParams.get("next") || "/guilds";
  if (!next.startsWith("/") || next.startsWith("//")) next = "/guilds";
  if (code) {
    const supabase = await supabaseServer();
    const { error } = await supabase.auth.exchangeCodeForSession(code);
    if (!error) return NextResponse.redirect(`${site}${next}`);
    console.error("Sign-in failed:", error.code, error.message);
  } else {
    console.error("Sign-in failed:", url.searchParams.get("error_description") || "no code");
  }
  return NextResponse.redirect(`${site}/?error=login`);
}
