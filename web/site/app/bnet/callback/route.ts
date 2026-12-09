import { NextResponse } from "next/server";
import { cookies } from "next/headers";
import { currentUser } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { supabaseServer } from "@/lib/supabase/server";
import { REGIONS, accountCharacters, exchangeCode } from "@/lib/blizzard";
import { autoJoin, refreshCharacter } from "@/lib/characters";

const MAX_LOOKUPS = 40;

// Note the characters on a Battle.net account as this person's, and fill in their guilds.
async function importCharacters(userId: string, token: string) {
  const db = admin();
  let found = 0, listed = false;
  for (const region of REGIONS) {
    const chars = await accountCharacters(region, token);
    if (!chars) continue;
    listed = true;
    const usable = chars.filter((c) => c.slug).sort((a, b) => b.level - a.level);
    for (const [i, c] of usable.entries()) {
      await db.from("characters").update({ user_id: null, verified: false }).eq("region", region).eq("slug", c.slug).neq("user_id", userId);
      const base = { name: c.name, level: c.level, class: c.class, race: c.race, user_id: userId, verified: true, blizzard_id: c.id ?? null };
      if (i < MAX_LOOKUPS && c.level >= 10) await refreshCharacter(region, c.slug, base);
      else await db.from("characters").upsert({ region, slug: c.slug, ...base, updated_at: new Date().toISOString() }, { onConflict: "region,slug" });
      found++;
    }
  }
  return { found, listed };
}

// The site account for a Battle.net account: the one it's linked to, or a new one.
async function accountFor(bnetId: number, battletag: string) {
  const db = admin();
  const { data: p } = await db.from("profiles").select("id").eq("bnet_id", bnetId).maybeSingle<{ id: string }>();
  let id = p?.id;
  let email = `bnet-${bnetId}@bnet.warcrest-addon.com`;
  if (id) {
    const { data } = await db.auth.admin.getUserById(id);
    if (data.user?.email) email = data.user.email;
    else await db.auth.admin.updateUserById(id, { email, email_confirm: true });
  } else {
    const name = battletag.split("#")[0] || "Adventurer";
    const { data, error } = await db.auth.admin.createUser({ email, email_confirm: true, user_metadata: { full_name: name, name, provider: "battlenet" } });
    if (error || !data.user) throw new Error(`create user: ${error?.message}`);
    id = data.user.id;
    await db.from("profiles").upsert({ id, name }, { onConflict: "id", ignoreDuplicates: true });
  }
  await db.from("profiles").update({ bnet_id: bnetId, bnet_battletag: battletag, bnet_linked_at: new Date().toISOString() }).eq("id", id);
  return { id: id!, email };
}

// Battle.net sends the person back here, either to sign in or to link to the account they're in.
export async function GET(request: Request) {
  const url = new URL(request.url);
  const site = process.env.SITE_URL || url.origin;
  const store = await cookies();
  const mode = store.get("bnet_mode")?.value === "login" ? "login" : "link";
  let next = store.get("bnet_next")?.value || "/my-guilds";
  if (!next.startsWith("/") || next.startsWith("//")) next = "/my-guilds";
  const finish = (path: string) => {
    const res = NextResponse.redirect(`${site}${path}`);
    for (const k of ["bnet_state", "bnet_mode", "bnet_next"]) res.cookies.delete(k);
    return res;
  };
  const back = mode === "login" ? "/signin" : "/me";
  const code = url.searchParams.get("code");
  if (!code || url.searchParams.get("state") !== store.get("bnet_state")?.value) {
    return finish(`${back}?error=${encodeURIComponent("Battle.net didn't finish. Try again.")}`);
  }
  let linked;
  try {
    linked = await exchangeCode(code, `${site}/bnet/callback`);
  } catch (e) {
    console.error("Battle.net sign-in failed:", e instanceof Error ? e.message : e);
    return finish(`${back}?error=${encodeURIComponent("Battle.net didn't accept the sign-in. Try again.")}`);
  }
  if (!linked.id) return finish(`${back}?error=${encodeURIComponent("Battle.net didn't say who you are. Try again.")}`);
  const db = admin();

  if (mode === "link") {
    const user = await currentUser();
    if (!user) return finish("/signin");
    await db.from("profiles").update({ bnet_id: null, bnet_battletag: null }).eq("bnet_id", linked.id).neq("id", user.id);
    await db.from("profiles").update({ bnet_id: linked.id, bnet_battletag: linked.battletag, bnet_linked_at: new Date().toISOString() }).eq("id", user.id);
    const { found, listed } = await importCharacters(user.id, linked.token);
    const joined = await autoJoin(user.id);
    const q = new URLSearchParams({ linked: String(found) });
    if (!listed) q.set("nolist", "1");
    if (joined.length) q.set("joined", joined.join(", "));
    return finish(`/me?${q}`);
  }

  // Sign in: find or make the account, then start a session for it.
  try {
    const acct = await accountFor(linked.id, linked.battletag);
    const { data: link, error } = await db.auth.admin.generateLink({ type: "magiclink", email: acct.email });
    if (error || !link.properties?.hashed_token) throw new Error(`link: ${error?.message}`);
    const supabase = await supabaseServer();
    const { error: vErr } = await supabase.auth.verifyOtp({ type: "magiclink", token_hash: link.properties.hashed_token });
    if (vErr) throw new Error(`verify: ${vErr.message}`);
    await importCharacters(acct.id, linked.token);
    await autoJoin(acct.id);
  } catch (e) {
    console.error("Battle.net sign-in failed:", e instanceof Error ? e.message : e);
    return finish(`/signin?error=${encodeURIComponent("Signing in with Battle.net didn't work. Try again.")}`);
  }
  return finish(next);
}
