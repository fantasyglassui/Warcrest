import { createHash } from "node:crypto";
import { NextResponse } from "next/server";
import { admin } from "@/lib/supabase/admin";
import { decodeExport, sameGuild, ExportError } from "@/lib/exportCode";
import { keepLayout } from "@/lib/talents";

// The companion app: POST the export code, with "Authorization: Bearer <upload key>".
export async function POST(request: Request) {
  const key = (request.headers.get("authorization") || "").replace(/^Bearer\s+/i, "").trim();
  if (!key.startsWith("wck_")) return NextResponse.json({ error: "Missing upload key." }, { status: 401 });
  const db = admin();
  const hash = createHash("sha256").update(key).digest("hex");
  const { data: guild } = await db.from("guilds").select("id, name").eq("upload_token_hash", hash).maybeSingle<{ id: string; name: string }>();
  if (!guild) return NextResponse.json({ error: "That upload key isn't valid. Get a new one on the site's Upload page." }, { status: 401 });
  const body = await request.text();
  if (body.length > 3_000_000) return NextResponse.json({ error: "Too big." }, { status: 413 });
  let data;
  try {
    data = decodeExport(body);
  } catch (e) {
    return NextResponse.json({ error: e instanceof ExportError ? e.message : "Couldn't read the export." }, { status: 400 });
  }
  if (!sameGuild(data.guild, guild.name)) {
    return NextResponse.json({ error: `This export is from <${data.guild}>, not <${guild.name}>.` }, { status: 409 });
  }
  const { data: up, error } = await db.from("uploads").insert({
    guild_id: guild.id, character: data.by, source: "app", addon_version: data.addon,
    exported_at: new Date((data.t || Date.now() / 1000) * 1000).toISOString(), data,
  }).select("id").single<{ id: number }>();
  if (error || !up) return NextResponse.json({ error: "Saving failed. Try again later." }, { status: 500 });
  await db.from("guilds").update({ latest_upload_id: up.id }).eq("id", guild.id);
  await keepLayout(data).catch(() => {});
  return NextResponse.json({ ok: true, members: data.roster.length, kills: data.kills.length, raids: data.raids.length });
}
