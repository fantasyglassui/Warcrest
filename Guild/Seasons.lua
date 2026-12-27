--[[
  Warcrest
  Seasons: three months each, numbered from January 1, 2027 (Season 1 is
  January to March 2027). Before that it's the preseason.

  Each season has four boards, from the Annals: Head Hunter (killing blows),
  Raider (raid nights), Loyal (rep earned) and Achiever (achievements). At
  the first login of a new season you hear who won the last one, and the
  Seasons page has its recap. Topping a board, the podium and playing in four
  seasons earn achievements and titles.
]]

local _, ns = ...

local FIRST_YEAR = 2027
ns.SEASON_BOARDS = {
  { key = "k", label = "Head Hunter", unit = "killing blows" },
  { key = "n", label = "Raider",      unit = "raid nights" },
  { key = "r", label = "Loyal",       unit = "rep earned" },
  { key = "a", label = "Achiever",    unit = "achievements" },
}

local function monthKey(y, m) return ("%d-%02d"):format(y, m) end

-- A season: { n (0 for the preseason), name, label ("Jan-Mar 2027"), from, to,
-- firstKey, lastKey (month keys) }. offset 0 is this season, -1 the one before.
function ns.SeasonInfo(offset)
  local fromT, toT, label = ns.SeasonRange(offset)
  local key = ns.MonthKeyOf(fromT + 15 * 86400)
  local y, m = key:match("^(%d+)%-(%d+)$")
  y, m = tonumber(y), tonumber(m)
  if not y then
    local d = date("*t", fromT + 15 * 86400)
    y, m = d.year, d.month
  end
  local n = math.floor(((y - FIRST_YEAR) * 12 + (m - 1)) / 3) + 1
  if n < 1 then n = 0 end
  local lastM, lastY = m + 2, y
  if lastM > 12 then lastM, lastY = lastM - 12, y + 1 end
  return { n = n, name = n >= 1 and ns.TF("Season %d", n) or ns.T("Preseason"), label = label, from = fromT, to = toT,
    firstKey = monthKey(y, m), lastKey = monthKey(lastY, lastM) }
end

-- A season's boards: { { board, rows = { { name, n } } } } (the top 10 of each).
function ns.SeasonBoards(offset, max)
  local s = ns.SeasonInfo(offset)
  local players = ns.AnnalsBetween(s.firstKey, s.lastKey)
  local out = {}
  for _, b in ipairs(ns.SEASON_BOARDS) do
    out[#out + 1] = { board = b, rows = ns.AnnalRanking(players, b.key, max or 10) }
  end
  return out, s, players
end

-- Your place on each board: board key -> place (or nil).
function ns.SeasonPlaces(offset, name)
  local boards = ns.SeasonBoards(offset, 1000)
  local out, key = {}, ns.Key(name or UnitName("player") or "")
  for _, b in ipairs(boards) do
    for i, r in ipairs(b.rows) do if ns.Key(r.name) == key then out[b.board.key] = { place = i, n = r.n } end end
  end
  return out
end

------------------------------------------------------------------------
-- Achievements: topping a board, the podium, four seasons played
------------------------------------------------------------------------
local statCache, statStamp
local function seasonStats()
  local stamp = (ns.AnnalsVersion and ns.AnnalsVersion() or 0) .. "/" .. select(3, ns.SeasonRange(0))
  if statCache and statStamp == stamp then return statCache end
  local out = { seasonWins = {}, seasonPodium = {}, seasonsPlayed = {} }
  local function note(stat, name, t)
    local k = ns.Key(name)
    out[stat][k] = out[stat][k] or {}
    table.insert(out[stat][k], t)
  end
  local keys = ns.AnnalKeys and ns.AnnalKeys() or {}
  local oldest = keys[1]
  for offset = 0, -40, -1 do
    local s = ns.SeasonInfo(offset)
    if s.n < 1 or not oldest or s.lastKey < oldest then break end
    local boards, _, players = ns.SeasonBoards(offset, 3)
    for name in pairs(players) do note("seasonsPlayed", name, s.from) end
    if offset < 0 then -- only seasons that are over
      for _, b in ipairs(boards) do
        for i, r in ipairs(b.rows) do
          if i == 1 then note("seasonWins", r.name, s.to - 1) end
          note("seasonPodium", r.name, s.to - 1)
        end
      end
    end
  end
  for _, stat in pairs(out) do for _, list in pairs(stat) do table.sort(list) end end
  statCache, statStamp = out, stamp
  return out
end

ns.STAT_PROVIDERS = ns.STAT_PROVIDERS or {}
for _, stat in ipairs({ "seasonWins", "seasonPodium", "seasonsPlayed" }) do
  ns.STAT_PROVIDERS[stat] = function(name)
    local main = ns.MainOf and ns.MainOf(name) or name
    return seasonStats()[stat][ns.Key(ns.Ambiguate(main, "short"))] or {}
  end
end

------------------------------------------------------------------------
-- A new season: who won the last one
------------------------------------------------------------------------
function ns.CheckNewSeason()
  if not ns.db then return end
  local s = ns.SeasonInfo(0)
  if s.n < 1 then return end
  local seen = ns.db.seasonSeen
  ns.db.seasonSeen = s.n
  if seen == s.n then return end
  if GetServerTime() - s.from > 14 * 86400 then return end -- old news
  local winners = {}
  if s.n > 1 then
    for _, b in ipairs(ns.SeasonBoards(-1, 1)) do
      if b.rows[1] then winners[#winners + 1] = ns.TF("%s: %s", ns.T(b.board.label), b.rows[1].name) end
    end
  end
  local text = ns.TF("%s has begun: new boards, new titles. Legacy > Seasons.", s.name)
  if #winners > 0 then text = text .. " " .. ns.TF("Last season's champions: %s.", table.concat(winners, ", ")) end
  ns.Notify(ns.COLOR .. text .. "|r", nil, nil, nil, "achievement", ns.T("New season"))
end

table.insert(ns.OnGuildReady, function() C_Timer.After(30, ns.CheckNewSeason) end)
