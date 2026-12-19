--[[
  Warcrest
  Dungeon partners while levelling (Guild > Levelling): with guildmates near
  your level online, a dungeon that suits all of you, and one click to post
  it in Guild > Groups.

  Level ranges are WoW: Forever's: the nine new dungeons where they sit, and
  the original twenty with their usual ranges.
]]

local _, ns = ...

ns.FOREVER_DUNGEONS = {
  { "Ragefire Chasm", 13, 18 }, { "Hall of Thanes", 13, 20 }, { "Ruins of Lordaeron", 15, 22 },
  { "Wailing Caverns", 17, 24 }, { "The Deadmines", 17, 26 }, { "Shadowfang Keep", 22, 30 },
  { "Blackfathom Deeps", 24, 32 }, { "The Stockade", 24, 32 }, { "Excavation Site", 26, 32 },
  { "City of Dalaran", 28, 35 }, { "Gnomeregan", 29, 38 }, { "Razorfen Kraul", 29, 38 },
  { "Scarlet Monastery: Graveyard", 30, 38 }, { "Scarlet Monastery: Library", 33, 41 },
  { "The Drowned City", 35, 40 }, { "Scarlet Monastery: Armory", 36, 44 }, { "Razorfen Downs", 37, 46 },
  { "Scarlet Monastery: Cathedral", 38, 46 }, { "Uldaman", 42, 52 }, { "Zul'Farrak", 44, 54 },
  { "Maraudon", 46, 55 }, { "Alcaz Island Prison", 48, 53 }, { "Sunken Temple", 50, 56 },
  { "Blackrock Depths", 52, 60 }, { "Lower Blackrock Spire", 55, 60 }, { "Dire Maul", 55, 60 },
  { "Blackmaw Hold", 55, 60 }, { "Scholomance", 58, 60 }, { "Stratholme", 58, 60 },
  { "Upper Blackrock Spire", 58, 60 }, { "Shaper's Terrace", 58, 60 },
}

-- The dungeons that suit everyone at these levels (each within a couple of
-- levels under the range, none above it), best fit first.
function ns.DungeonsFor(levels)
  if #levels == 0 then return {} end
  local low, high, sum = 99, 0, 0
  for _, l in ipairs(levels) do low = math.min(low, l); high = math.max(high, l); sum = sum + l end
  local mean = sum / #levels
  local out = {}
  for _, d in ipairs(ns.FOREVER_DUNGEONS) do
    local name, min, max = d[1], d[2], d[3]
    if low >= min - 2 and high <= max then
      out[#out + 1] = { name = name, min = min, max = max, fit = math.abs(mean - (min + max) / 2) }
    end
  end
  table.sort(out, function(a, b) if a.fit ~= b.fit then return a.fit < b.fit end return a.name < b.name end)
  return out
end

-- With who's online near your level: { dungeon, names = { up to 4 }, need }, or nil.
-- Only for those still levelling, and when at least one guildmate is near.
function ns.DungeonSuggestion()
  local me = UnitLevel("player") or 0
  if me <= 0 or me >= (ns.MaxLevel and ns.MaxLevel() or 60) then return nil end
  local partners = ns.LevellingPartners and ns.LevellingPartners(me) or {}
  local close = {}
  for _, p in ipairs(partners) do
    if math.abs(p.level - me) <= 3 and #close < 4 then close[#close + 1] = p end
  end
  if #close == 0 then return nil end
  local levels = { me }
  for _, p in ipairs(close) do levels[#levels + 1] = p.level end
  local fits = ns.DungeonsFor(levels)
  -- Fewer people, if nobody fits all of them.
  while #fits == 0 and #levels > 2 do
    table.remove(levels)
    table.remove(close)
    fits = ns.DungeonsFor(levels)
  end
  if #fits == 0 then return nil end
  local names = {}
  for _, p in ipairs(close) do names[#names + 1] = p.name end
  return { dungeon = fits[1].name, names = names, need = 4 }
end

-- Post it in Guild > Groups.
function ns.PostDungeonSuggestion()
  local s = ns.DungeonSuggestion()
  if not s then return false end
  return ns.PostGroup(s.dungeon, s.need, "")
end
