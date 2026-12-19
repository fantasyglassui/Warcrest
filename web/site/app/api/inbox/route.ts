import { createHash } from "node:crypto";
import { NextResponse } from "next/server";
import { admin } from "@/lib/supabase/admin";

// The companion app: GET with "Authorization: Bearer <upload key>". What the
// guild did on the website and in Discord, for the add-on to show in game:
// sign-ups to the add-on's raids, absences, and raids planned on the site.
// The companion writes it to the add-on's Inbox.lua; the game reads it at login.
export const dynamic = "force-dynamic";

const secs = (iso: string) => Math.floor(Date.parse(iso) / 1000);
const clip = (s: unknown, n = 80) => String(s ?? "").replace(/[|\r\n]/g, " ").slice(0, n);

export async function GET(request: Request) {
  const key = (request.headers.get("authorization") || "").replace(/^Bearer\s+/i, "").trim();
  if (!key.startsWith("wck_")) return NextResponse.json({ error: "Missing upload key." }, { status: 401 });
  const db = admin();
  const hash = createHash("sha256").update(key).digest("hex");
  const { data: guild } = await db.from("guilds").select("id, name").eq("upload_token_hash", hash).maybeSingle<{ id: string; name: string }>();
  if (!guild) return NextResponse.json({ error: "That upload key isn't valid. Get a new one on the site's Upload page." }, { status: 401 });

  const now = Date.now();
  const since = new Date(now - 30 * 86400_000).toISOString();
  const from = new Date(now - 6 * 3600_000).toISOString();
  const until = new Date(now + 21 * 86400_000).toISOString();
  const today = new Date(now).toISOString().slice(0, 10);

  const [signups, absences, raids] = await Promise.all([
    db.from("web_signups").select("raid_id, character, status, role, note, source, updated_at")
      .eq("guild_id", guild.id).gte("updated_at", since).limit(2000),
    db.from("absences").select("character, from_date, to_date, note").eq("guild_id", guild.id).gte("to_date", today).limit(500),
    db.from("site_raids").select("id, title, starts_at, status").eq("guild_id", guild.id).neq("status", "cancelled")
      .gte("starts_at", from).lte("starts_at", until).order("starts_at").limit(30),
  ]);
  const raidIds = (raids.data || []).map((r) => r.id);
  const { data: raidSignups } = raidIds.length
    ? await db.from("raid_signups").select("raid_id, character, class, role, status").in("raid_id", raidIds).limit(2000)
    : { data: [] as { raid_id: string; character: string; class: string; role: string; status: string }[] };

  return NextResponse.json({
    v: 1,
    t: Math.floor(now / 1000),
    guild: guild.name,
    signups: (signups.data || []).map((s) => ({
      raid: clip(s.raid_id, 60), name: clip(s.character, 40), status: s.status, role: s.role,
      note: clip(s.note, 120), source: s.source, t: secs(s.updated_at),
    })),
    absences: (absences.data || []).map((a) => ({ name: clip(a.character, 40), from: a.from_date, to: a.to_date, note: clip(a.note, 120) })),
    siteRaids: (raids.data || []).map((r) => ({
      id: r.id, title: clip(r.title, 60), start: secs(r.starts_at), status: r.status,
      signups: (raidSignups || []).filter((s) => s.raid_id === r.id)
        .map((s) => ({ name: clip(s.character, 40), role: s.role, status: s.status, class: clip(s.class, 20) })),
    })),
  });
}
