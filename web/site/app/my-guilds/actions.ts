"use server";
import { redirect } from "next/navigation";
import { admin } from "@/lib/supabase/admin";
import { requireUser } from "@/lib/auth";
import { slugify } from "@/lib/format";
import { syncRoster } from "@/lib/characters";

const clean = (v: FormDataEntryValue | null, max = 60) => String(v ?? "").trim().slice(0, max);

export async function createGuild(form: FormData) {
  const user = await requireUser();
  const name = clean(form.get("name"));
  const region = form.get("region") === "eu" ? "eu" : "us";
  const character = clean(form.get("character"), 40);
  if (!name || !character) redirect("/my-guilds?error=" + encodeURIComponent("Give the guild's name and your character."));
  const db = admin();
  let slug = slugify(name);
  for (let i = 2; ; i++) {
    const { data } = await db.from("guilds").select("id").eq("slug", slug).maybeSingle();
    if (!data) break;
    slug = `${slugify(name)}-${i}`;
  }
  const { data: guild, error } = await db.from("guilds").insert({ slug, name, region, owner: user.id }).select("id, slug, name, region, blizzard_slug, auto_join, roster_synced_at").single();
  if (error || !guild) redirect("/my-guilds?error=" + encodeURIComponent("Couldn't create the guild. Try again."));
  await db.from("guild_members").insert({ guild_id: guild.id, user_id: user.id, role: "owner", character });
  // Pull the roster from Blizzard now: linked players in the guild join on their own.
  await syncRoster(guild, true);
  redirect(`/g/${guild.slug}/upload?new=1`);
}

export async function joinGuild(form: FormData) {
  const user = await requireUser();
  const code = clean(form.get("code"), 40).toLowerCase();
  const character = clean(form.get("character"), 40);
  if (!code || !character) redirect("/my-guilds?error=" + encodeURIComponent("Enter the join code and your character."));
  const db = admin();
  const { data: guild } = await db.from("guilds").select("id, slug").eq("join_code", code).maybeSingle();
  if (!guild) redirect("/my-guilds?error=" + encodeURIComponent("No guild has that join code. Ask an officer for it."));
  await db.from("guild_members").upsert({ guild_id: guild.id, user_id: user.id, character }, { onConflict: "guild_id,user_id", ignoreDuplicates: true });
  redirect(`/g/${guild.slug}`);
}
