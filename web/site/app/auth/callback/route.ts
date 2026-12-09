import { NextResponse } from "next/server";
import { supabaseServer } from "@/lib/supabase/server";
import { admin } from "@/lib/supabase/admin";

export async function GET(request: Request) {
  const url = new URL(request.url);
  const site = process.env.SITE_URL || url.origin;
  const code = url.searchParams.get("code");
  let next = url.searchParams.get("next") || "/my-guilds";
  if (!next.startsWith("/") || next.startsWith("//")) next = "/my-guilds";
  if (code) {
    const supabase = await supabaseServer();
    const { error } = await supabase.auth.exchangeCodeForSession(code);
    if (!error) {
      // Keep the profile's Discord details in step (also when Discord was just linked to a Battle.net account).
      const { data } = await supabase.auth.getUser();
      const d = data.user?.identities?.find((i) => i.provider === "discord");
      if (data.user && d) {
        const meta = (d.identity_data ?? {}) as Record<string, string>;
        const patch: Record<string, string> = { discord_id: d.id };
        if (meta.avatar_url) patch.avatar_url = meta.avatar_url;
        await admin().from("profiles").update(patch).eq("id", data.user.id);
      }
      return NextResponse.redirect(`${site}${next}`);
    }
    console.error("Sign-in failed:", error.code, error.message);
  } else {
    console.error("Sign-in failed:", url.searchParams.get("error_description") || "no code");
  }
  return NextResponse.redirect(`${site}/?error=login`);
}
