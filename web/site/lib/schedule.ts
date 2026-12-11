import { admin } from "./supabase/admin";

export type Series = {
  id: string; guild_id: string; title: string; instance: string; weekday: number; start_time: string;
  duration_min: number; split: string; size: number; notes: string; weeks_ahead: number; active: boolean;
};
export type SiteRaid = {
  id: string; guild_id: string; series_id: string | null; title: string; instance: string; starts_at: string;
  duration_min: number; split: string; size: number; notes: string; status: "open" | "locked" | "cancelled"; updated_at: string;
};
export type RaidRole = "tank" | "healer" | "melee" | "ranged";
export type RaidStatus = "signed" | "bench" | "tentative" | "absent";
export type RaidSignup = {
  id: number; raid_id: string; user_id: string | null; character: string; class: string; role: RaidRole; status: RaidStatus;
  note: string; source: string; updated_at: string; spec?: string;
};
export type Absence = { id: number; user_id: string | null; character: string; from_date: string; to_date: string; note: string };

export const ROLES: RaidRole[] = ["tank", "healer", "melee", "ranged"];
export const ROLE_NAME: Record<RaidRole, string> = { tank: "Tanks", healer: "Healers", melee: "Melee", ranged: "Ranged" };
export const STATUS_NAME: Record<RaidStatus, string> = { signed: "Signed up", bench: "Bench", tentative: "Tentative", absent: "Absent" };
export const WEEKDAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

// ---- Time zones without a library ----

// The UTC offset of a time zone at an instant, in minutes (New York in winter: -300).
export function tzOffset(tz: string, at: Date) {
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-US", {
    timeZone: tz, hourCycle: "h23", year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", second: "2-digit",
  }).formatToParts(at).map((p) => [p.type, p.value]));
  const asUtc = Date.UTC(+parts.year, +parts.month - 1, +parts.day, +parts.hour, +parts.minute, +parts.second);
  return Math.round((asUtc - at.getTime()) / 60000);
}

// "2026-12-10" + "20:00" in a time zone -> the instant.
export function zonedToUtc(date: string, time: string, tz: string) {
  const [y, mo, d] = date.split("-").map(Number);
  const [h, mi] = time.split(":").map(Number);
  const guess = Date.UTC(y, mo - 1, d, h, mi);
  let t = guess - tzOffset(tz, new Date(guess)) * 60000;
  t = guess - tzOffset(tz, new Date(t)) * 60000; // once more across a clock change
  return new Date(t);
}

// The calendar date ("2026-12-10") and weekday of an instant in a time zone.
export function zonedDate(at: Date, tz: string) {
  const s = new Intl.DateTimeFormat("en-CA", { timeZone: tz, year: "numeric", month: "2-digit", day: "2-digit" }).format(at);
  const weekday = new Date(`${s}T12:00:00Z`).getUTCDay();
  return { date: s, weekday };
}
export const addDays = (date: string, n: number) => new Date(Date.parse(`${date}T12:00:00Z`) + n * 86400000).toISOString().slice(0, 10);

export function timeIn(iso: string, tz: string) {
  return new Date(iso).toLocaleTimeString("en-US", { hour: "numeric", minute: "2-digit", timeZone: tz });
}
export function dateIn(iso: string, tz: string) {
  return new Date(iso).toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric", timeZone: tz });
}

// ---- Series ----

// Make the raids each active series owes over the next few weeks (no duplicates).
export async function materializeSeries(guildId: string, tz: string) {
  const db = admin();
  const { data } = await db.from("raid_series").select("*").eq("guild_id", guildId).eq("active", true);
  const today = zonedDate(new Date(), tz);
  const rows = [];
  for (const s of (data ?? []) as Series[]) {
    for (let i = 0; i < s.weeks_ahead * 7 + 1; i++) {
      const date = addDays(today.date, i);
      if ((today.weekday + i) % 7 !== s.weekday) continue;
      const at = zonedToUtc(date, s.start_time, tz);
      if (at.getTime() < Date.now()) continue;
      rows.push({ guild_id: guildId, series_id: s.id, title: s.title, instance: s.instance, starts_at: at.toISOString(),
        duration_min: s.duration_min, split: s.split, size: s.size, notes: s.notes });
    }
  }
  if (rows.length) await db.from("site_raids").upsert(rows, { onConflict: "series_id,starts_at", ignoreDuplicates: true });
}

export async function raidsBetween(guildId: string, from: Date, to: Date) {
  const { data } = await admin().from("site_raids").select("*").eq("guild_id", guildId)
    .gte("starts_at", from.toISOString()).lt("starts_at", to.toISOString()).order("starts_at");
  return (data ?? []) as SiteRaid[];
}

export async function signupsFor(raidIds: string[]) {
  if (!raidIds.length) return [] as RaidSignup[];
  const { data } = await admin().from("raid_signups").select("*").in("raid_id", raidIds);
  return (data ?? []) as RaidSignup[];
}

export async function absencesBetween(guildId: string, from: string, to: string) {
  const { data } = await admin().from("absences").select("*").eq("guild_id", guildId).lte("from_date", to).gte("to_date", from).order("from_date");
  return (data ?? []) as Absence[];
}

export const awayOn = (abs: Absence[], date: string) => abs.filter((a) => a.from_date <= date && a.to_date >= date);

// Counts by role of those signed up (not bench, tentative or absent).
export function roleCounts(list: RaidSignup[]) {
  const c: Record<RaidRole, number> = { tank: 0, healer: 0, melee: 0, ranged: 0 };
  for (const s of list) if (s.status === "signed") c[s.role]++;
  return c;
}

// The role a class usually brings, for a first guess.
export function defaultRole(cls: string): RaidRole {
  const c = cls.toUpperCase();
  if (c === "PRIEST") return "healer";
  if (c === "WARRIOR" || c === "ROGUE") return "melee";
  return "ranged";
}
