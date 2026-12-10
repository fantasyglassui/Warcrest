// Pure helpers for the bot (tested without Discord).

export const ROLE_LABEL = { tank: "Tank", healer: "Healer", dps: "DPS" };
export const STATUS_LABEL = { accept: "Coming", tentative: "Maybe", decline: "Can't come" };

// Button ids: "su|<raid id>|<status>|<role>". Raid ids are "Name:time:n" (no "|").
export function signupId(raidId, status, role) {
  return `su|${raidId}|${status}|${role}`;
}
export function parseSignupId(id) {
  const [kind, raidId, status, role] = String(id).split("|");
  if (kind !== "su" || !raidId || !STATUS_LABEL[status] || !ROLE_LABEL[role]) return null;
  return { raidId, status, role };
}

// A raid's sign-ups: the game's (from the latest upload), with site and Discord ones added.
export function mergedSignups(raid, web) {
  const by = new Map();
  for (const w of web.filter((w) => w.raid_id === raid.id)) by.set(w.character.toLowerCase(), { name: w.character, status: w.status, role: w.role });
  for (const s of raid.signups || []) by.set(s.name.toLowerCase(), { name: s.name, status: s.status, role: s.role });
  return [...by.values()];
}

// The text of a raid post.
export function raidSummary(raid, web, site, slug) {
  const list = mergedSignups(raid, web);
  const coming = list.filter((s) => s.status === "accept");
  const roles = { tank: [], healer: [], dps: [] };
  for (const s of coming) roles[s.role].push(s.name);
  const maybe = list.filter((s) => s.status === "tentative").map((s) => s.name);
  const lines = [
    `**${raid.title || "Raid"}**  <t:${raid.start}:F> (<t:${raid.start}:R>)`,
    raid.notes ? raid.notes.slice(0, 500) : null,
    `**${coming.length} coming**: ${roles.tank.length} tanks, ${roles.healer.length} healers, ${roles.dps.length} DPS`,
    roles.tank.length ? `Tanks: ${roles.tank.join(", ")}` : null,
    roles.healer.length ? `Healers: ${roles.healer.join(", ")}` : null,
    roles.dps.length ? `DPS: ${roles.dps.join(", ")}` : null,
    maybe.length ? `Maybe: ${maybe.join(", ")}` : null,
    raid.srPer ? `Soft reserve: ${raid.srPer} each, ${(raid.reserves || []).length} reserved so far (\`/reserves\`, or the raid's Soft reserve window in game)` : null,
    raid.saved?.length ? `⚠️ Already saved this week: ${raid.saved.join(", ")}` : null,
    site && slug ? `More: ${site}/g/${slug}/raids` : null,
  ];
  return lines.filter(Boolean).join("\n");
}

export const upcoming = (raids, now = Date.now() / 1000) =>
  (raids || []).filter((r) => r.start >= now - 3 * 3600).sort((a, b) => a.start - b.start);
