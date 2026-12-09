import { NextResponse } from "next/server";
import { timingSafeEqual } from "node:crypto";
import { admin } from "@/lib/supabase/admin";
import { materializeSeries } from "@/lib/schedule";
import { syncRoster } from "@/lib/characters";
import { ensureDemo } from "@/lib/demo";

// Called by the Discord bot every few minutes: plan weekly raids ahead, refresh Blizzard rosters.
export async function POST(request: Request) {
  const want = process.env.CRON_SECRET || "";
  const got = request.headers.get("x-cron-secret") || "";
  if (!want || got.length !== want.length || !timingSafeEqual(Buffer.from(got), Buffer.from(want))) {
    return NextResponse.json({ error: "no" }, { status: 401 });
  }
  const demo = await ensureDemo().catch((e) => { console.error("demo", e); return false; });
  const { data: guilds } = await admin().from("guilds").select("id, name, region, blizzard_slug, auto_join, roster_synced_at, timezone");
  let synced = 0;
  for (const g of guilds ?? []) {
    await materializeSeries(g.id, g.timezone || "America/New_York").catch((e) => console.error("series", e));
    const r = await syncRoster(g).catch(() => null);
    if (r?.reason === "synced") synced++;
  }
  return NextResponse.json({ guilds: guilds?.length ?? 0, synced, demo });
}
