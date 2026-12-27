--[[
  Warcrest
  Guild Renown: one level for the whole guild, earned by everything the guild
  does together, from the Annals:

    rep earned / 10, a boss kill 50, a raid night 100, an enemy player killed 2,
    an achievement 10, a new member 25, a battle won 20, a guild event 30

  Level L to L+1 takes 1,500 + 500 x L renown; level 30 is the top. Levels
  unlock looks for everyone's window: crest frames, epithets under the
  guild's name, quick bar skins and a victory banner. Like rep it only goes
  up (each Warcrest keeps the highest it has worked out).
]]

local _, ns = ...

ns.RENOWN_MAX = 30
local WEIGHTS = { rep = 0.1, bosses = 50, nights = 100, kills = 2, ach = 10, joined = 25, bwon = 20, events = 30 }
ns.RENOWN_WEIGHTS = WEIGHTS

-- What each level unlocks. kind: frame (crest ring colour), epithet (under the
-- guild's name), bar (a quick bar skin), banner (a gold edge on big news).
ns.RENOWN_UNLOCKS = {
  { level = 3,  kind = "frame",   key = "bronze", label = "Bronze crest frame", color = { 0.80, 0.50, 0.25 } },
  { level = 6,  kind = "bar",     key = "banner", label = "Banner skin for the quick bar" },
  { level = 9,  kind = "frame",   key = "silver", label = "Silver crest frame", color = { 0.78, 0.80, 0.84 } },
  { level = 12, kind = "epithet", key = "the Steadfast", label = "Epithet: the Steadfast" },
  { level = 15, kind = "banner",  key = "banner", label = "Victory banner (gold edge on big news)" },
  { level = 18, kind = "frame",   key = "gold", label = "Gold crest frame", color = { 0.91, 0.76, 0.35 } },
  { level = 21, kind = "epithet", key = "the Renowned", label = "Epithet: the Renowned" },
  { level = 25, kind = "bar",     key = "gilded", label = "Gilded skin for the quick bar" },
  { level = 30, kind = "epithet", key = "the Storied", label = "Epithet: the Storied" },
  { level = 30, kind = "frame",   key = "glow", label = "Glowing crest frame", color = { 1.00, 0.86, 0.45 }, glow = true },
}

-- Renown needed to go from level L to L + 1.
function ns.RenownStep(level) return 1500 + 500 * level end

-- Renown from one month's guild totals.
function ns.RenownOfMonth(g)
  local n = 0
  for field, w in pairs(WEIGHTS) do n = n + (tonumber(g and g[field]) or 0) * w end
  return math.floor(n)
end

-- { points, level, into (renown into this level), need (for the next), max }
local cache, cacheStamp
function ns.Renown()
  local stamp = ns.AnnalsVersion and ns.AnnalsVersion() or 0
  if cache and cacheStamp == stamp then return cache end
  local points = 0
  for _, key in ipairs(ns.AnnalKeys and ns.AnnalKeys() or {}) do points = points + ns.RenownOfMonth(ns.Annal(key).guild) end
  if ns.db then
    ns.db.renownPeak = math.max(tonumber(ns.db.renownPeak) or 0, points)
    points = ns.db.renownPeak
  end
  local level, left = 1, points
  while level < ns.RENOWN_MAX and left >= ns.RenownStep(level) do
    left = left - ns.RenownStep(level)
    level = level + 1
  end
  cache = { points = points, level = level, into = left, need = level < ns.RENOWN_MAX and ns.RenownStep(level) or 0,
    max = level >= ns.RENOWN_MAX }
  cacheStamp = stamp
  return cache
end

-- Is this unlocked yet? kind, and optionally the key ("gold", "banner").
function ns.RenownHas(kind, key)
  local level = ns.Renown().level
  for _, u in ipairs(ns.RENOWN_UNLOCKS) do
    if u.kind == kind and (not key or u.key == key) and level >= u.level then return true end
  end
  return false
end

-- The best unlocked of a kind (the highest level), or nil.
function ns.RenownBest(kind)
  local level, best = ns.Renown().level, nil
  for _, u in ipairs(ns.RENOWN_UNLOCKS) do
    if u.kind == kind and level >= u.level then best = u end
  end
  return best
end

function ns.RenownEpithet()
  local u = ns.RenownBest("epithet")
  return u and ns.T(u.key) or nil
end

-- The next unlock still to come: unlock, or nil at the top.
function ns.RenownNext()
  local level = ns.Renown().level
  for _, u in ipairs(ns.RENOWN_UNLOCKS) do if u.level > level then return u end end
end

-- The guild levelled up: everyone hears it once (on their own screen; no chat).
local function checkLevel()
  if not ns.db then return end
  local r = ns.Renown()
  local seen = tonumber(ns.db.renownLevel)
  ns.db.renownLevel = math.max(seen or 0, r.level)
  if not seen or r.level <= seen then return end
  local text = ns.TF("The guild reached Renown level %d!", r.level)
  for _, u in ipairs(ns.RENOWN_UNLOCKS) do
    if u.level > seen and u.level <= r.level then text = text .. " " .. ns.TF("Unlocked: %s.", ns.T(u.label)) end
  end
  ns.Notify(ns.COLOR .. text .. "|r", nil, nil, nil, "renown")
  if ns.ApplyRenownLooks then ns.ApplyRenownLooks() end
end
ns.CheckRenownLevel = checkLevel

local previous = ns.OnAnnalsChanged
function ns.OnAnnalsChanged()
  if previous then previous() end
  checkLevel()
  if ns.ApplyRenownLooks then ns.ApplyRenownLooks() end
end
