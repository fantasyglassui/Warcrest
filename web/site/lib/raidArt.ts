// Each raid's own colour, so Molten Core and Blackwing Lair can be told apart at a
// glance: on cards, the schedule and the Discord post. Known raids get a fixed colour;
// anything else gets one from its name, the same every time.
const KNOWN: [RegExp, number][] = [
  [/molten|\bmc\b|ragnaros/i, 16],
  [/blackwing|\bbwl\b|nefarian/i, 350],
  [/zul.?gurub|\bzg\b|hakkar/i, 150],
  [/onyxia|\bony\b/i, 285],
  [/ahn.?qiraj|\baq ?(20|40)?\b|ruins|temple of/i, 42],
  [/naxx|kel.?thuzad/i, 190],
  [/karazhan|\bkara\b/i, 265],
  [/gruul|magtheridon/i, 25],
  [/serpentshrine|\bssc\b/i, 200],
  [/tempest|\btk\b|kael/i, 220],
  [/hyjal|black temple|\bbt\b|illidan/i, 120],
  [/sunwell|kil.?jaeden/i, 50],
];

export function raidHue(title: string) {
  for (const [re, hue] of KNOWN) if (re.test(title)) return hue;
  let h = 0;
  for (const c of title.toLowerCase()) h = (h * 31 + c.charCodeAt(0)) % 360;
  return h;
}

// The card background: a deep glow of the raid's colour fading into the card.
export function raidArt(title: string) {
  const h = raidHue(title);
  return `radial-gradient(120% 150% at 85% 10%, hsl(${h} 55% 30%) 0%, hsl(${h} 50% 14%) 45%, #131316 88%)`;
}

// A small square for lists.
export function raidSquare(title: string) {
  const h = raidHue(title);
  return `linear-gradient(135deg, hsl(${h} 55% 34%), hsl(${h} 50% 14%))`;
}

// For Discord embeds: the raid's colour as a number.
export function raidColorInt(title: string) {
  const h = raidHue(title) / 360, s = 0.6, l = 0.5;
  const k = (n: number) => (n + h * 12) % 12;
  const a = s * Math.min(l, 1 - l);
  const f = (n: number) => Math.round(255 * (l - a * Math.max(-1, Math.min(k(n) - 3, Math.min(9 - k(n), 1)))));
  return (f(0) << 16) | (f(8) << 8) | f(4);
}
