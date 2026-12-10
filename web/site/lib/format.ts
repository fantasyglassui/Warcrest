// Class colours (the game's), and small formatting helpers.
export const CLASS_COLORS: Record<string, string> = {
  WARRIOR: "#C69B6D", PALADIN: "#F48CBA", HUNTER: "#AAD372", ROGUE: "#FFF468", PRIEST: "#FFFFFF",
  SHAMAN: "#0070DD", MAGE: "#3FC7EB", WARLOCK: "#8788EE", DRUID: "#FF7C0A", DEATHKNIGHT: "#C41E3A",
};
export const classColor = (c?: string) => CLASS_COLORS[(c || "").toUpperCase()] ?? "#c9cfda";
export const className = (c?: string) => (c ? c.charAt(0) + c.slice(1).toLowerCase() : "");

export function when(t: number) {
  return new Date(t * 1000).toLocaleString("en-US", { month: "short", day: "numeric", hour: "2-digit", minute: "2-digit", timeZone: "America/New_York" });
}
export function day(t: number) {
  return new Date(t * 1000).toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric", timeZone: "America/New_York" });
}
export function ago(iso: string | number) {
  const ms = typeof iso === "number" ? iso * 1000 : Date.parse(iso);
  const mins = Math.round((Date.now() - ms) / 60000);
  if (mins < 1) return "just now";
  if (mins < 60) return `${mins} min ago`;
  const h = Math.round(mins / 60);
  if (h < 48) return `${h} h ago`;
  return `${Math.round(h / 24)} days ago`;
}
export const num = (n: number) => Math.round(n).toLocaleString("en-US");
export const slugify = (s: string) => s.toLowerCase().normalize("NFKD").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 40) || "guild";

// An item's page on Wowhead's WoW: Forever database.
export const itemUrl = (id: number) => `https://www.wowhead.com/forever/item=${id}`;

// Copper as "123g 45s" (silver and copper left out when there is gold).
export function gold(copper: number) {
  const g = Math.floor(copper / 10000), s = Math.floor(copper / 100) % 100, c = copper % 100;
  if (g > 0) return `${g.toLocaleString("en-US")}g${s ? ` ${s}s` : ""}`;
  if (s > 0) return `${s}s${c ? ` ${c}c` : ""}`;
  return `${c}c`;
}
