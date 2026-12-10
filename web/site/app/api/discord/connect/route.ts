import { NextResponse } from "next/server";
import { revalidatePath } from "next/cache";
import { currentUser } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { botVerify, readState } from "@/lib/discordBot";

// Discord sends officers back here after they add the bot to a server
// (?guild_id=&state=, or ?error= if they cancelled). Link it to their guild.
export async function GET(req: Request) {
  const url = new URL(req.url);
  const site = (process.env.SITE_URL || url.origin).replace(/\/$/, "");
  const state = readState(url.searchParams.get("state"));
  const back = (slug: string, key: "ok" | "error", msg: string) =>
    NextResponse.redirect(`${site}/g/${slug}/settings?${key}=${encodeURIComponent(msg)}#discord`, 302);
  if (!state) return NextResponse.redirect(`${site}/`, 302);
  const server = url.searchParams.get("guild_id");
  if (url.searchParams.get("error") || !server) return back(state.slug, "error", "Discord was cancelled. Nothing was changed.");
  const user = await currentUser();
  if (!user || user.id !== state.userId) return back(state.slug, "error", "Sign in again, then connect Discord.");
  const db = admin();
  const { data: guild } = await db.from("guilds").select("id, slug").eq("slug", state.slug).maybeSingle<{ id: string; slug: string }>();
  const { data: m } = guild ? await db.from("guild_members").select("role").eq("guild_id", guild.id).eq("user_id", user.id).maybeSingle<{ role: string }>() : { data: null };
  if (!guild || !m || m.role === "member") return back(state.slug, "error", "Only officers can connect Discord.");
  const { data: prof } = await db.from("profiles").select("discord_id").eq("id", user.id).maybeSingle<{ discord_id: string | null }>();
  if (!prof?.discord_id) return back(state.slug, "error", "Sign in with Discord first, so we can check it's your server.");
  // The bot may need a moment to see a server it was just added to.
  let v = await botVerify(server, prof.discord_id);
  for (let i = 0; i < 3 && !v.ok && v.reason?.includes("isn't in that server"); i++) {
    await new Promise((r) => setTimeout(r, 1500));
    v = await botVerify(server, prof.discord_id);
  }
  if (!v.ok) return back(state.slug, "error", v.reason ?? "Couldn't link that server.");
  // A server belongs to one guild: let go of any other first.
  await db.from("guilds").update({ discord_server_id: null }).eq("discord_server_id", server).neq("id", guild.id);
  await db.from("guilds").update({ discord_server_id: server, discord_server_name: v.name ?? "" }).eq("id", guild.id);
  revalidatePath(`/g/${guild.slug}`, "layout");
  return back(guild.slug, "ok", `Connected to ${v.name}. Now pick where the bot posts.`);
}
