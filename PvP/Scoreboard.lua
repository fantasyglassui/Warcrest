--[[
  Warcrest
  Battleground scoreboard (PvP > Battlegrounds): every battleground a
  guildmate plays, won or lost, with their own score from the game's
  scoreboard (killing blows, honorable kills, deaths, damage, healing). From
  these: the guild's record on each map, and who wins most.

  Each member's Warcrest records only their own row when the match ends
  (BG { map, won, kb, hk, deaths, dmg, heal }), so nothing is counted twice.
  When it ends you also get a line in chat with your score and the
  guildmates who played with you.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local recorded -- the match already recorded (until you leave)

-- One row of the scoreboard: { name, kb, hk, deaths, dmg, heal, faction }.
local function scoreRow(i)
  if C_PvP and C_PvP.GetScoreInfo then
    local ok, s = pcall(C_PvP.GetScoreInfo, i)
    if ok and type(s) == "table" then
      return { name = ns.Usable(s.name), kb = ns.Usable(s.killingBlows), hk = ns.Usable(s.honorableKills),
        deaths = ns.Usable(s.deaths), dmg = ns.Usable(s.damageDone), heal = ns.Usable(s.healingDone), faction = ns.Usable(s.faction) }
    end
  end
  if GetBattlefieldScore then
    local ok, name, kb, hk, deaths, _, faction, _, _, _, _, dmg, heal = pcall(GetBattlefieldScore, i)
    if ok and name then
      return { name = ns.Usable(name), kb = ns.Usable(kb), hk = ns.Usable(hk), deaths = ns.Usable(deaths),
        dmg = ns.Usable(dmg), heal = ns.Usable(heal), faction = ns.Usable(faction) }
    end
  end
end

local function winner()
  for _, f in ipairs({ GetBattlefieldWinner, C_PvP and C_PvP.GetActiveMatchWinner }) do
    local ok, w = pcall(f)
    w = ok and ns.Usable(w)
    if type(w) == "number" then return w end
  end
end

local function readMatch()
  local w = winner()
  if not w then return nil end
  local okN, n = pcall(GetNumBattlefieldScores)
  n = okN and tonumber(ns.Usable(n)) or 0
  local me, mine, mates = UnitName("player"), nil, {}
  for i = 1, n do
    local r = scoreRow(i)
    if r and type(r.name) == "string" then
      local short = Ambiguate(r.name, "short")
      if short == me then mine = r
      elseif ns.RankOf(short) ~= nil then mates[#mates + 1] = short end
    end
  end
  if not mine then return nil end
  local map = ns.Usable((GetInstanceInfo())) or ns.Usable(GetRealZoneText()) or "Battleground"
  table.sort(mates)
  return { map = map, won = mine.faction ~= nil and w == mine.faction, row = mine, mates = mates }
end

local function check()
  local _, kind = IsInInstance()
  if kind ~= "pvp" then recorded = nil return end
  if recorded then return end
  local m = readMatch()
  if not m then return end
  recorded = true
  local r = m.row
  local function num(v) return math.floor(tonumber(v) or 0) end
  ns.LedgerAdd("BG", { map = m.map, won = m.won and "1" or "0", kb = num(r.kb), hk = num(r.hk), deaths = num(r.deaths),
    dmg = num(r.dmg), heal = num(r.heal) })
  local line = ns.TF("%s: %s. You: %d killing blows, %d honorable kills, %d deaths.", m.map,
    m.won and ("|cff6fd08c" .. ns.T("won") .. "|r") or ("|cffff6b6b" .. ns.T("lost") .. "|r"), num(r.kb), num(r.hk), num(r.deaths))
  if #m.mates > 0 then line = line .. " " .. ns.TF("Guildmates with you: %s.", table.concat(m.mates, ", ")) end
  ns.Say(line .. " " .. ns.Link("tab", "bgboard", ns.T("Guild record")))
end

ns.OnEvent("PVP_MATCH_COMPLETE", function() C_Timer.After(1, check) end)
ns.OnEvent("UPDATE_BATTLEFIELD_SCORE", check)
ns.OnEvent("PLAYER_ENTERING_WORLD", function() recorded = nil end)

------------------------------------------------------------------------
-- The record
------------------------------------------------------------------------
local function games(fromT)
  local out = {}
  for _, e in ipairs(ns.LedgerEntries("BG")) do
    if not fromT or e.t >= fromT then out[#out + 1] = e end
  end
  return out
end

-- { maps = { { map, games, wins } }, players = { { name, games, wins, kb, hk, deaths } }, games, wins }
function ns.BattlegroundRecord(fromT)
  local maps, players, mapList, playerList = {}, {}, {}, {}
  local total, wins = 0, 0
  for _, e in ipairs(games(fromT)) do
    local won = e.won == "1"
    total, wins = total + 1, wins + (won and 1 or 0)
    local m = maps[e.map]
    if not m then m = { map = e.map, games = 0, wins = 0 }; maps[e.map] = m; mapList[#mapList + 1] = m end
    m.games, m.wins = m.games + 1, m.wins + (won and 1 or 0)
    local k = ns.Key(e.a)
    local p = players[k]
    if not p then p = { name = Ambiguate(e.a, "short"), games = 0, wins = 0, kb = 0, hk = 0, deaths = 0 }; players[k] = p; playerList[#playerList + 1] = p end
    p.games, p.wins = p.games + 1, p.wins + (won and 1 or 0)
    p.kb, p.hk, p.deaths = p.kb + (tonumber(e.kb) or 0), p.hk + (tonumber(e.hk) or 0), p.deaths + (tonumber(e.deaths) or 0)
  end
  table.sort(mapList, function(a, b) if a.games ~= b.games then return a.games > b.games end return a.map < b.map end)
  table.sort(playerList, function(a, b)
    if a.wins ~= b.wins then return a.wins > b.wins end
    if a.kb ~= b.kb then return a.kb > b.kb end
    return a.name < b.name
  end)
  return { maps = mapList, players = playerList, games = total, wins = wins }
end

-- When a member won battlegrounds (for achievements), oldest first.
function ns.BattlegroundWinTimes(name)
  local k, out = ns.Key(name), {}
  for _, e in ipairs(ns.LedgerEntries("BG")) do
    if e.won == "1" and ns.Key(e.a) == k then out[#out + 1] = e.t end
  end
  table.sort(out)
  return out
end
