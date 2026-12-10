"use server";
import { redirect } from "next/navigation";
import { admin } from "@/lib/supabase/admin";
import { supabaseServer } from "@/lib/supabase/server";
import { requireUser } from "@/lib/auth";
import { characterSlug, defaultRegion, blizzardOn, type Region } from "@/lib/blizzard";
import { refreshCharacter, autoJoin, sameName, type Character } from "@/lib/characters";

const back = (q: string) => redirect(`/me?${q}`);
const err = (m: string) => back(`error=${encodeURIComponent(m)}`);

// "That's my character": look it up, and ask its guild's officers to let me in.
export async function addCharacter(form: FormData) {
  const user = await requireUser();
  const raw = String(form.get("name") ?? "").trim().slice(0, 60);
  const region: Region = form.get("region") === "eu" ? "eu" : form.get("region") === "us" ? "us" : defaultRegion();
  const slug = characterSlug(raw);
  if (!slug || !slug.includes("-")) err("Type the character's first name and surname, like Erlyn Farthing.");
  const db = admin();
  const { data: existing } = await db.from("characters").select("*").eq("region", region).eq("slug", slug).maybeSingle<Character>();
  if (existing?.verified && existing.user_id && existing.user_id !== user.id) err("That character is linked to someone else's Battle.net account.");
  const { character, found } = await refreshCharacter(region, slug, existing?.verified ? {} : { user_id: user.id, verified: false });
  if (!character) err("Saving that character didn't work. Try again.");
  if (blizzardOn() && !found && !existing) {
    await db.from("characters").delete().eq("region", region).eq("slug", slug).is("blizzard_id", null).eq("verified", false);
    err("Blizzard's armory doesn't know that character. Check the spelling; it only shows characters from level 10.");
  }
  if (!character!.guild_name) back(`added=${encodeURIComponent(character!.name)}&noguild=1`);
  const { data: guilds } = await db.from("guilds").select("id, name, region, slug").eq("region", region);
  const g = (guilds ?? []).find((x) => sameName(x.name, character!.guild_name));
  if (!g) back(`added=${encodeURIComponent(character!.name)}&notonsite=${encodeURIComponent(character!.guild_name)}`);
  const { data: m } = await db.from("guild_members").select("user_id").eq("guild_id", g!.id).eq("user_id", user.id).maybeSingle();
  if (m) back(`added=${encodeURIComponent(character!.name)}`);
  if (character!.verified && character!.user_id === user.id) {
    await autoJoin(user.id);
    back(`added=${encodeURIComponent(character!.name)}&joined=${encodeURIComponent(g!.name)}`);
  }
  await db.from("join_requests").upsert({ guild_id: g!.id, user_id: user.id, character: character!.name, status: "pending", created_at: new Date().toISOString() }, { onConflict: "guild_id,user_id" });
  back(`added=${encodeURIComponent(character!.name)}&requested=${encodeURIComponent(g!.name)}`);
}

export async function removeCharacter(form: FormData) {
  const user = await requireUser();
  const id = Number(form.get("id"));
  await admin().from("characters").update({ user_id: null, verified: false }).eq("id", id).eq("user_id", user.id);
  back("removed=1");
}

export async function refreshMine() {
  const user = await requireUser();
  const db = admin();
  const { data } = await db.from("characters").select("region, slug").eq("user_id", user.id);
  for (const c of (data ?? []).slice(0, 40)) await refreshCharacter(c.region as Region, c.slug);
  const joined = await autoJoin(user.id);
  back(joined.length ? `joined=${encodeURIComponent(joined.join(", "))}` : "refreshed=1");
}

// Delete my account: the sign-in and profile go; my characters are let go,
// and things I made for a guild (raids, posts) stay without my name on them.
export async function deleteAccount(form: FormData) {
  const user = await requireUser();
  if (String(form.get("confirm") || "").trim().toLowerCase() !== "delete") return err("Type DELETE to confirm.");
  const db = admin();
  const { data: owned } = await db.from("guilds").select("name").eq("owner", user.id);
  if (owned?.length) return err(`You own ${owned.map((g) => g.name).join(", ")}. Ask us on Discord to hand it to another officer first.`);
  await db.from("characters").update({ user_id: null, verified: false }).eq("user_id", user.id);
  const { error } = await db.auth.admin.deleteUser(user.id);
  if (error) return err("Couldn't delete your account. Ask us on Discord and we'll do it.");
  await (await supabaseServer()).auth.signOut().catch(() => {});
  redirect("/?ok=" + encodeURIComponent("Your account is deleted."));
}
