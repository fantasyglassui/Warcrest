// Talent trees as the game reported them, kept for the calculator.
import { admin } from "./supabase/admin";
import type { Export, TalentLayout } from "./exportCode";
import { newerBuild } from "./talentRules";

export const CLASSES = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"];

// After an upload: keep its class's tree if it's from the same or a newer game build.
export async function keepLayout(data: Export) {
  const l = data.talents?.layout;
  if (!l) return;
  const db = admin();
  const { data: have } = await db.from("talent_layouts").select("build").eq("class", l.class).maybeSingle<{ build: string }>();
  if (have && have.build !== l.build && !newerBuild(l.build, have.build)) return;
  await db.from("talent_layouts").upsert({ class: l.class, build: l.build, data: l, updated_at: new Date().toISOString() });
}

export async function layoutFor(cls: string): Promise<{ layout: TalentLayout; updated: string } | null> {
  const { data } = await admin().from("talent_layouts").select("data, updated_at").eq("class", cls).maybeSingle<{ data: TalentLayout; updated_at: string }>();
  return data ? { layout: data.data, updated: data.updated_at } : null;
}

export async function layoutsKnown(): Promise<Map<string, { build: string; updated: string }>> {
  const { data } = await admin().from("talent_layouts").select("class, build, updated_at");
  return new Map((data ?? []).map((r: any) => [r.class, { build: r.build, updated: r.updated_at }]));
}
