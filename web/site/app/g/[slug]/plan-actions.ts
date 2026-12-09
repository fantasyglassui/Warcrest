"use server";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { admin } from "@/lib/supabase/admin";
import { guildFor, requireUser, type Role } from "@/lib/auth";
import { parseRows } from "@/lib/plans";

const text = (f: FormData, k: string, max = 60) => String(f.get(k) ?? "").trim().slice(0, max);
const go = (path: string, msg?: string, ok = false) => redirect(`${path}${msg ? `?${ok ? "ok" : "error"}=${encodeURIComponent(msg)}` : ""}`);
const int = (v: unknown, lo: number, hi: number, d = 0) => { const n = Math.round(Number(v)); return Number.isFinite(n) ? Math.min(hi, Math.max(lo, n)) : d; };

async function officer(slug: string, need: Role = "officer") {
  await requireUser();
  const ctx = await guildFor(slug, need);
  return ctx;
}
async function raidOf(guildId: string, id: string) {
  const { data } = await admin().from("site_raids").select("id").eq("id", id).eq("guild_id", guildId).maybeSingle();
  return Boolean(data);
}

// ---- Parties ----
export async function saveGroups(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await officer(slug);
  const id = text(form, "id", 40);
  if (!(await raidOf(guild.id, id))) go(`/g/${slug}/schedule`);
  let layout: { groups: string[][]; bench: string[] };
  try {
    const raw = JSON.parse(String(form.get("layout") ?? "{}"));
    layout = {
      groups: (Array.isArray(raw.groups) ? raw.groups : []).slice(0, 8).map((g: unknown) => (Array.isArray(g) ? g : []).slice(0, 5).map((n) => String(n).slice(0, 40))),
      bench: (Array.isArray(raw.bench) ? raw.bench : []).slice(0, 80).map((n: unknown) => String(n).slice(0, 40)),
    };
  } catch { go(`/g/${slug}/r/${id}/groups`, "Those parties couldn't be read. Try again."); }
  await admin().from("raid_groups").upsert({ raid_id: id, layout: layout!, updated_at: new Date().toISOString() });
  revalidatePath(`/g/${slug}/r/${id}/groups`);
  go(`/g/${slug}/r/${id}/groups`, "Parties saved.", true);
}

// ---- Comp templates ----
export async function saveComp(form: FormData) {
  const slug = text(form, "slug");
  const { guild, user } = await officer(slug);
  const id = text(form, "id", 40);
  const size = int(form.get("size"), 5, 40, 40);
  const targets = { tank: int(form.get("tank"), 0, 40), healer: int(form.get("healer"), 0, 40), melee: int(form.get("melee"), 0, 40), ranged: int(form.get("ranged"), 0, 40) };
  const classes: Record<string, number> = {};
  for (const c of ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"]) {
    const n = int(form.get(`c_${c}`), 0, 40);
    if (n > 0) classes[c] = n;
  }
  const row = { guild_id: guild.id, name: text(form, "name", 60) || `${size}-man`, size, targets, classes };
  const db = admin();
  if (id) await db.from("comp_templates").update(row).eq("id", id).eq("guild_id", guild.id);
  else await db.from("comp_templates").insert({ ...row, created_by: user!.id });
  go(`/g/${slug}/comps`, "Template saved.", true);
}

export async function deleteComp(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await officer(slug);
  await admin().from("comp_templates").delete().eq("id", text(form, "id", 40)).eq("guild_id", guild.id);
  go(`/g/${slug}/comps`, "Template deleted.", true);
}

export async function setRaidTemplate(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await officer(slug);
  const id = text(form, "id", 40);
  const t = text(form, "template", 40) || null;
  await admin().from("site_raids").update({ template_id: t }).eq("id", id).eq("guild_id", guild.id);
  revalidatePath(`/g/${slug}`, "layout");
  go(`/g/${slug}/r/${id}/groups`, "Template set.", true);
}

// ---- Boss plans ----
export async function addBossPlan(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await officer(slug);
  const raidId = text(form, "raid", 40);
  if (!(await raidOf(guild.id, raidId))) go(`/g/${slug}/schedule`);
  const db = admin();
  const from = text(form, "template", 40);
  let base: { boss: string; map_url: string; rows: unknown; notes: string } = { boss: text(form, "boss", 60) || "Boss", map_url: "", rows: [], notes: "" };
  if (from) {
    const { data: t } = await db.from("boss_plans").select("boss, map_url, rows, notes").eq("id", from).eq("guild_id", guild.id).eq("is_template", true).maybeSingle();
    if (t) base = t;
  }
  const { count } = await db.from("boss_plans").select("id", { count: "exact", head: true }).eq("raid_id", raidId);
  await db.from("boss_plans").insert({ ...base, guild_id: guild.id, raid_id: raidId, position: count ?? 0 });
  go(`/g/${slug}/r/${raidId}/plan`, `${base.boss} added.`, true);
}

export async function saveBossPlan(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await officer(slug);
  const id = text(form, "id", 40);
  const raidId = text(form, "raid", 40);
  const map = text(form, "map_url", 400);
  const patch = {
    boss: text(form, "boss", 60) || "Boss", map_url: /^https:\/\//.test(map) ? map : "",
    rows: parseRows(String(form.get("rows") ?? "").slice(0, 6000)), notes: text(form, "notes", 2000), updated_at: new Date().toISOString(),
  };
  const db = admin();
  if (form.get("as") === "template") {
    await db.from("boss_plans").insert({ ...patch, guild_id: guild.id, is_template: true, name: text(form, "template_name", 60) || patch.boss });
    await db.from("boss_plans").update(patch).eq("id", id).eq("guild_id", guild.id);
    go(`/g/${slug}/r/${raidId}/plan`, `Saved, and kept as a template.`, true);
  }
  await db.from("boss_plans").update(patch).eq("id", id).eq("guild_id", guild.id);
  go(`/g/${slug}/r/${raidId}/plan`, "Saved.", true);
}

export async function deleteBossPlan(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await officer(slug);
  await admin().from("boss_plans").delete().eq("id", text(form, "id", 40)).eq("guild_id", guild.id);
  const raidId = text(form, "raid", 40);
  go(raidId ? `/g/${slug}/r/${raidId}/plan` : `/g/${slug}/comps`, "Removed.", true);
}

// ---- Auto split: move sign-ups between the night's raids ----
export async function applySplit(form: FormData) {
  const slug = text(form, "slug");
  const { guild } = await officer(slug);
  const db = admin();
  await db.from("guilds").update({ split_priority: text(form, "priority", 2000) }).eq("id", guild.id);
  let plan: Record<string, string[]>;
  let bench: string[];
  try { const p = JSON.parse(String(form.get("plan") ?? "{}")); plan = p.raids ?? {}; bench = p.bench ?? []; } catch { go(`/g/${slug}/split`, "That split couldn't be read."); }
  const ids = Object.keys(plan!);
  const { data: raids } = await db.from("site_raids").select("id").eq("guild_id", guild.id).in("id", ids);
  if ((raids ?? []).length !== ids.length || !ids.length) go(`/g/${slug}/split`, "Those raids aren't this guild's.");
  const { data: rows } = await db.from("raid_signups").select("*").in("raid_id", ids).eq("status", "signed");
  const byName = new Map((rows ?? []).map((r) => [r.character.toLowerCase(), r]));
  let moved = 0;
  for (const [raidId, names] of Object.entries(plan!)) {
    for (const n of names) {
      const r = byName.get(String(n).toLowerCase());
      if (!r || r.raid_id === raidId) continue;
      await db.from("raid_signups").delete().eq("id", r.id);
      await db.from("raid_signups").upsert({ ...r, id: undefined, raid_id: raidId, updated_at: new Date().toISOString() }, { onConflict: "raid_id,character" });
      moved++;
    }
  }
  for (const n of bench!) {
    const r = byName.get(String(n).toLowerCase());
    if (r) { await db.from("raid_signups").update({ status: "bench" }).eq("id", r.id); moved++; }
  }
  revalidatePath(`/g/${slug}`, "layout");
  go(`/g/${slug}/split`, `Split saved: ${moved} sign-up${moved === 1 ? "" : "s"} changed.`, true);
}
