"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";

type Item = { href: string; label: string; officer?: boolean };
type Section = { key: string; label: string; officer?: boolean; match: string[]; items: Item[] };

export const SECTIONS: Section[] = [
  { key: "home", label: "Home", match: [""], items: [] },
  { key: "raids", label: "Raids", match: ["schedule", "split", "comps", "raids", "absences", "r"], items: [
    { href: "schedule", label: "Schedule" }, { href: "absences", label: "Absences" }, { href: "split", label: "Auto split", officer: true },
    { href: "comps", label: "Templates", officer: true }, { href: "raids", label: "In-game raids" }] },
  { key: "loot", label: "Loot", match: ["loot", "bis", "gear", "dkp"], items: [
    { href: "loot", label: "History" }, { href: "loot/council", label: "Council", officer: true }, { href: "bis", label: "BiS lists" },
    { href: "gear", label: "Gear planner" }, { href: "dkp", label: "DKP" }] },
  { key: "guild", label: "Guild", match: ["roster", "c", "talents", "events", "bank", "achievements", "upload"], items: [
    { href: "roster", label: "Roster" }, { href: "talents", label: "Talents" }, { href: "events", label: "Events" }, { href: "achievements", label: "Rep and titles" },
    { href: "bank", label: "Guild bank" }, { href: "upload", label: "Upload" }] },
  { key: "pvp", label: "PvP", match: ["pvp"], items: [] },
  { key: "officers", label: "Officers", officer: true, match: ["settings", "recruit"], items: [
    { href: "settings", label: "Settings" }, { href: "recruit", label: "Recruiting" }] },
];

function current(path: string, base: string) {
  const rest = path.slice(base.length).replace(/^\//, "");
  const first = rest.split("/")[0] ?? "";
  return { rest, section: SECTIONS.find((s) => s.match.includes(first)) ?? SECTIONS[0] };
}

// The six sections across the top.
export function GuildTabs({ base, officer }: { base: string; officer: boolean }) {
  const { section } = current(usePathname(), base);
  return (
    <nav className="topnav" aria-label="Guild sections">
      {SECTIONS.filter((s) => !s.officer || officer).map((s) => {
        const first = s.items.find((i) => !i.officer || officer)?.href;
        const href = s.key === "home" ? base : s.key === "pvp" ? `${base}/pvp` : `${base}/${first}`;
        return <Link key={s.key} href={href} className={s.key === section.key ? "on" : undefined}>{s.label}</Link>;
      })}
    </nav>
  );
}

// The pages inside the open section.
export function GuildSubnav({ base, officer }: { base: string; officer: boolean }) {
  const { rest, section } = current(usePathname(), base);
  const items = section.items.filter((i) => !i.officer || officer);
  if (items.length < 2) return null;
  const best = items.filter((i) => rest === i.href || rest.startsWith(i.href + "/")).sort((a, b) => b.href.length - a.href.length)[0];
  return (
    <nav className="subnav" aria-label={`${section.label} pages`}>
      {items.map((i) => <Link key={i.href} href={`${base}/${i.href}`} className={best?.href === i.href ? "on" : undefined}>{i.label}</Link>)}
    </nav>
  );
}
