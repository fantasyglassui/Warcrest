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
  { key: "pvp", label: "PvP", match: ["pvp", "wars"], items: [{ href: "pvp", label: "Overview" }, { href: "wars", label: "Guild wars" }] },
  { key: "legacy", label: "Legacy", match: ["chronicle", "wrapped", "seasons"], items: [
    { href: "chronicle", label: "Chronicle" }, { href: "wrapped", label: "Wrapped" }, { href: "seasons", label: "Seasons" }] },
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
        const href = s.key === "home" ? base : `${base}/${first}`;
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

// The new layout's sidebar: every section with its pages listed.
export function GuildSidebar({ base, officer }: { base: string; officer: boolean }) {
  const path = usePathname();
  const rest = path.slice(base.length).replace(/^\//, "");
  const links = SECTIONS.filter((s) => !s.officer || officer).map((s) => {
    const items = s.key === "home" ? [{ href: "", label: "Home" }] : s.items.filter((i) => !i.officer || officer);
    return { s, items };
  });
  const all = links.flatMap((l) => l.items);
  const best = all.filter((i) => i.href === "" ? rest === "" : rest === i.href || rest.startsWith(i.href + "/")).sort((a, b) => b.href.length - a.href.length)[0]
    // A raid's own page belongs under Schedule; a character's under Roster.
    ?? (rest.startsWith("r/") ? all.find((i) => i.href === "schedule") : rest.startsWith("c/") ? all.find((i) => i.href === "roster") : undefined);
  return (
    <nav className="gnav" aria-label="Guild pages">
      <div>
        <Link href={base} className={best?.href === "" ? "on" : undefined}>Home</Link>
      </div>
      {links.filter((l) => l.s.key !== "home").map(({ s, items }) => (
        <div key={s.key}>
          <div className="grp">{s.label}</div>
          {items.map((i) => <Link key={i.href} href={`${base}/${i.href}`} className={best?.href === i.href ? "on" : undefined}>{i.label}</Link>)}
        </div>
      ))}
    </nav>
  );
}

// On a phone: four tabs along the bottom.
export function PhoneTabs({ base }: { base: string }) {
  const path = usePathname();
  const rest = path.slice(base.length).replace(/^\//, "");
  const first = rest.split("/")[0];
  const tabs = [
    { href: base, label: "Home", on: rest === "", icon: <path d="M4 11 12 4l8 7v9h-5v-6H9v6H4z" /> },
    { href: `${base}/schedule`, label: "Raids", on: ["schedule", "r", "absences", "split", "comps", "raids"].includes(first), icon: <><rect x="4" y="5" width="16" height="15" rx="2" /><path d="M4 10h16M9 3v4M15 3v4" /></> },
    { href: `${base}/roster`, label: "Roster", on: ["roster", "c", "dkp"].includes(first), icon: <><circle cx="9" cy="8" r="3" /><path d="M3 20c0-3 3-5 6-5s6 2 6 5" /><circle cx="17" cy="9" r="2.5" /><path d="M16 15c3 0 5 2 5 4" /></> },
    { href: `${base}/more`, label: "More", on: first === "more", icon: <><circle cx="5" cy="12" r="1.6" /><circle cx="12" cy="12" r="1.6" /><circle cx="19" cy="12" r="1.6" /></> },
  ];
  return (
    <nav className="gtabs" aria-label="Main">
      {tabs.map((t) => (
        <Link key={t.label} href={t.href} className={t.on ? "on" : undefined}>
          <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" aria-hidden="true">{t.icon}</svg>{t.label}
        </Link>
      ))}
    </nav>
  );
}
