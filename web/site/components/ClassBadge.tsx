import { classColor } from "@/lib/format";

const LETTER: Record<string, string> = { WARRIOR: "Wa", PALADIN: "Pa", HUNTER: "Hu", ROGUE: "Ro", PRIEST: "Pr", SHAMAN: "Sh", MAGE: "Ma", WARLOCK: "Wl", DRUID: "Dr", DEATHKNIGHT: "DK" };

// A small class marker in the class colour (Blizzard's icons can replace it later).
export default function ClassBadge({ cls }: { cls?: string }) {
  const c = (cls || "").toUpperCase();
  if (!LETTER[c]) return null;
  return <span className="cls" style={{ background: classColor(c) }} title={c.charAt(0) + c.slice(1).toLowerCase()} aria-hidden="true">{LETTER[c]}</span>;
}
