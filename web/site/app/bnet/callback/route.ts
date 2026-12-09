import { NextResponse } from "next/server";
import { cookies } from "next/headers";
import { currentUser } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { REGIONS, accountCharacters, exchangeCode } from "@/lib/blizzard";
import { autoJoin, refreshCharacter } from "@/lib/characters";

const MAX_LOOKUPS = 40;

// Battle.net sends the player back here: note their characters, find their guilds, auto-join.
export async function GET(request: Request) {
  const url = new URL(request.url);
  const site = process.env.SITE_URL || url.origin;
  const go = (q: string) => {
    const res = NextResponse.redirect(`${site}/me?${q}`);
    res.cookies.delete("bnet_state");
    return res;
  };
  const user = await currentUser();
  if (!user) return NextResponse.redirect(`${site}/`);
  const store = await cookies();
  const code = url.searchParams.get("code");
  if (!code || url.searchParams.get("state") !== store.get("bnet_state")?.value) {
    return go(`error=${encodeURIComponent("Linking Battle.net didn't finish. Try again.")}`);
  }
  let linked;
  try {
    linked = await exchangeCode(code, `${site}/bnet/callback`);
  } catch (e) {
    console.error("Battle.net link failed:", e instanceof Error ? e.message : e);
    return go(`error=${encodeURIComponent("Battle.net didn't accept the sign-in. Try again.")}`);
  }
  const db = admin();
  if (linked.id) {
    // One Battle.net account per site account: free it from anyone else first.
    await db.from("profiles").update({ bnet_id: null, bnet_battletag: null }).eq("bnet_id", linked.id).neq("id", user.id);
  }
  await db.from("profiles").update({ bnet_id: linked.id, bnet_battletag: linked.battletag, bnet_linked_at: new Date().toISOString() }).eq("id", user.id);

  let found = 0;
  let listed = false;
  for (const region of REGIONS) {
    const chars = await accountCharacters(region, linked.token);
    if (!chars) continue;
    listed = true;
    // Highest level first; Blizzard only shows characters from level 10.
    const usable = chars.filter((c) => c.slug).sort((a, b) => b.level - a.level);
    for (const [i, c] of usable.entries()) {
      // These are theirs: Battle.net said so.
      await db.from("characters").update({ user_id: null, verified: false }).eq("region", region).eq("slug", c.slug).neq("user_id", user.id);
      const base = { name: c.name, level: c.level, class: c.class, race: c.race, user_id: user.id, verified: true, blizzard_id: c.id ?? null };
      if (i < MAX_LOOKUPS && c.level >= 10) await refreshCharacter(region, c.slug, base);
      else await db.from("characters").upsert({ region, slug: c.slug, ...base, updated_at: new Date().toISOString() }, { onConflict: "region,slug" });
      found++;
    }
  }
  const joined = await autoJoin(user.id);
  const q = new URLSearchParams({ linked: String(found) });
  if (!listed) q.set("nolist", "1");
  if (joined.length) q.set("joined", joined.join(", "));
  return go(q.toString());
}
