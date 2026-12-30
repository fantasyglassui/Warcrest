--[[
  Warcrest
  Wanted: enemy players who keep killing guild members.

  Anyone who has killed guild members in world PvP at least a set number of
  times in the last 30 days is "wanted". When a guildmate's addon sees a
  wanted player (targeted, focused or on nameplates), the guild is alerted
  and the sighting is marked on the world map.

  With "remove when killed" on (the default), a guild member killing a wanted
  player claims the bounty: only guild deaths after that kill count toward
  them, so they drop off the list until they gank enough again.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local WINDOW = 30 * 24 * 60 * 60  -- kills counted from the last 30 days
local REPORT_EVERY = 10 * 60      -- seconds before the same player is reported again
local MAX_SIGHTINGS = 50
local SPOT_ICON = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_3:0|t"
local SPOT_COLOR = "|cffff66ff"

local LOW_LEVEL = 40 -- kills on players below this count as picking on low levels
local cache
local lastReported = {}  -- player key -> time a sighting was reported (by anyone)

-- Sightings older than 90 days are of no use: drop them from saved data.
function ns.TidySightings(now)
  local cutoff, kept = (now or time()) - 90 * 86400, {}
  for _, s in ipairs(ns.db.spotted or {}) do
    if (tonumber(s.t) or 0) >= cutoff then kept[#kept + 1] = s end
  end
  local dropped = #(ns.db.spotted or {}) - #kept
  ns.db.spotted = kept
  return dropped
end

ns.OnLoad(function()
  ns.db.spotted = ns.db.spotted or {}
  ns.TidySightings()
  ns.db.wantedHidden = ns.db.wantedHidden or {}
  ns.db.bounties = ns.db.bounties or {} -- player key -> time a guild member last killed them
  if ns.db.wantedRemoveOnKill == nil then ns.db.wantedRemoveOnKill = true end
end)

-- When a guild member last killed this player (from the kill log, which is
-- shared between guildmates, and from kills seen live).
local function lastKilledTimes()
  local times = {}
  for k, t in pairs(ns.db.bounties) do times[k] = t end
  for _, kill in ipairs(ns.db.killLog or {}) do
    local k = ns.Key(kill.victim)
    if not times[k] or kill.t > times[k] then times[k] = kill.t end
  end
  return times
end

-- A guild member killed this player.
function ns.ClaimBounty(victim, t)
  local k = ns.Key(victim)
  t = t or time()
  if not ns.db.bounties[k] or t > ns.db.bounties[k] then ns.db.bounties[k] = t end
  cache = nil
end

function ns.SetWantedRemoveOnKill(on)
  ns.db.wantedRemoveOnKill = on and true or false
  cache = nil
  if ns.RefreshPanel then ns.RefreshPanel() end
end

-- The log changed: work the list out again next time it's needed.
local previousHook = ns.OnHistoryChanged
function ns.OnHistoryChanged()
  cache = nil
  if previousHook then previousHook() end
end

------------------------------------------------------------------------
-- The list
------------------------------------------------------------------------
local function build()
  local threshold = ns.db.wantedThreshold or 3
  local cutoff = time() - WINDOW
  local killed = ns.db.wantedRemoveOnKill and lastKilledTimes() or {}
  local byKey = {}
  for _, e in ipairs(ns.db.deathLog) do
    if e.t < cutoff then break end -- newest first
    local k = e.killer and ns.Key(e.killer)
    -- Deaths before a guild member killed them don't count any more.
    local claimed = k and killed[k] and e.t <= killed[k]
    if ns.PVP_TYPES[e.kind] and e.killer and e.killer ~= "" and not claimed then
      local w = byKey[k]
      if not w then
        w = { key = k, name = Ambiguate(e.killer, "short"), count = 0, victims = {}, last = e.t,
          lastVictim = e.who, lastZone = e.zone, zones = {}, low = 0 }
        byKey[k] = w
      end
      w.count = w.count + 1
      w.victims[e.who] = (w.victims[e.who] or 0) + 1
      if e.zone and e.zone ~= "" then w.zones[e.zone] = (w.zones[e.zone] or 0) + 1 end
      local lvl = tonumber(e.level) or 0
      if lvl > 0 and lvl < LOW_LEVEL then w.low = w.low + 1 end
    end
  end
  local list = {}
  for k, w in pairs(byKey) do
    if w.count >= threshold and not ns.db.wantedHidden[k] then
      local n = 0
      for _ in pairs(w.victims) do n = n + 1 end
      w.victimCount = n
      list[#list + 1] = w
    end
  end
  table.sort(list, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return a.last > b.last
  end)
  -- latest sighting of each
  for _, w in ipairs(list) do
    for _, s in ipairs(ns.db.spotted) do
      if ns.Key(s.name) == w.key then w.seen = s break end
    end
  end
  cache = { list = list, byKey = {} }
  for _, w in ipairs(list) do cache.byKey[w.key] = w end
  return cache
end

function ns.WantedList()
  return (cache or build()).list
end

-- The list as shown: by kills (the most wanted first), or by when they were
-- last seen (the most recent sighting first, never-seen last). Your choice is kept.
function ns.WantedListSorted()
  local list = ns.WantedList()
  if ns.db.wantedSort ~= "seen" then return list end
  local out = {}
  for i, w in ipairs(list) do out[i] = w end
  table.sort(out, function(a, b)
    local sa, sb = a.seen and a.seen.t or 0, b.seen and b.seen.t or 0
    if sa ~= sb then return sa > sb end
    if a.count ~= b.count then return a.count > b.count end
    return a.key < b.key
  end)
  return out
end

function ns.SetWantedSort(by)
  ns.db.wantedSort = by == "seen" and "seen" or "kills"
  if ns.RefreshPanel then ns.RefreshPanel() end
end

-- Why someone is wanted, in words: who they killed (the most often first),
-- where, and how many of the kills were on low-level players.
-- full: "Killed Bob 3 times, Sue and Tom, mostly in the Barrens. 4 of the kills were on players under level 40."
-- short (for the list): "Bob ×3, Sue and Tom · mostly in the Barrens · 4 under level 40"
function ns.WantedReason(w, full)
  if not w then return "" end
  local names = {}
  for who, n in pairs(w.victims or {}) do names[#names + 1] = { Ambiguate(who, "short"), tonumber(n) or 1 } end
  table.sort(names, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  local shown = {}
  for i = 1, math.min(3, #names) do
    local who, n = names[i][1], names[i][2]
    shown[i] = n > 1 and (full and ns.TF("%s %d times", who, n) or (who .. " ×" .. n)) or who
  end
  local whom
  if #names > 3 then
    whom = ns.TF("%s and %d more", table.concat(shown, ", "), #names - 3)
  elseif #shown > 1 then
    whom = ns.TF("%s and %s", table.concat(shown, ", ", 1, #shown - 1), shown[#shown])
  else
    whom = shown[1] or "?"
  end
  -- The zone most of the kills were in.
  local top, topN, zones, total = nil, 0, 0, 0
  for z, n in pairs(w.zones or {}) do
    zones, total = zones + 1, total + n
    if n > topN or (n == topN and top and z < top) then top, topN = z, n end
  end
  local where
  if top and topN == total then where = ns.TF("all in %s", top)
  elseif top and topN * 2 >= total then where = ns.TF("mostly in %s", top)
  elseif zones > 1 then where = ns.TF("in %d zones", zones) end
  local low = tonumber(w.low) or 0
  if full then
    local text = ns.TF("Killed %s", whom) .. (where and (", " .. where) or "") .. "."
    if low > 0 then
      text = text .. " " .. (low == w.count and ns.TF("All on players under level %d.", LOW_LEVEL)
        or ns.TF("%d of the kills were on players under level %d.", low, LOW_LEVEL))
    end
    return text
  end
  local parts = { whom }
  if where then parts[#parts + 1] = where end
  if low > 0 then parts[#parts + 1] = ns.TF("%d under level %d", low, LOW_LEVEL) end
  return table.concat(parts, "  ·  ")
end

function ns.WantedInfo(name)
  return (cache or build()).byKey[ns.Key(name)]
end

function ns.HideWanted(name)
  ns.db.wantedHidden[ns.Key(name)] = true
  cache = nil
  if ns.RefreshPanel then ns.RefreshPanel() end
end

function ns.UnhideAllWanted()
  wipe(ns.db.wantedHidden)
  cache = nil
  if ns.RefreshPanel then ns.RefreshPanel() end
end

function ns.SetWantedThreshold(n)
  ns.db.wantedThreshold = n
  cache = nil
  if ns.RefreshPanel then ns.RefreshPanel() end
end

function ns.HiddenWantedCount()
  local n = 0
  for _ in pairs(ns.db.wantedHidden) do n = n + 1 end
  return n
end

------------------------------------------------------------------------
-- Spotting wanted players
------------------------------------------------------------------------
local function report(name)
  local k = ns.Key(name)
  if lastReported[k] and GetTime() - lastReported[k] < REPORT_EVERY then return end
  lastReported[k] = GetTime()
  local c = ns.cfg
  if not (c.enabled and c.types.wanted) then return end
  local w = ns.WantedInfo(name)
  local zone = GetRealZoneText() or GetZoneText() or "Unknown"
  local mapID, x, y = ns.PlayerPosition()
  ns.Send("S", name, zone, w and w.count or 0, mapID or "", x and ("%.4f"):format(x) or "",
    y and ("%.4f"):format(y) or "", GetServerTime())
end

local function scan()
  if not (ns.db and ns.UnitInfo) then return end
  -- Not in dungeons and raids, and not in battlegrounds or arenas: the Wanted
  -- list is about world PvP.
  if #ns.WantedList() == 0 or ns.InPvEInstance() or ns.InBattleground() then return end
  for _, unit in ipairs(ns.NearbyUnits(true)) do
    local name, isPlayer = ns.UnitInfo(unit)
    if name and isPlayer and ns.WantedInfo(name) then report(name) end
  end
end

ns.OnLoad(function() C_Timer.NewTicker(1, scan) end)

------------------------------------------------------------------------
-- Sightings from guildmates
------------------------------------------------------------------------
function ns.DescribeSighting(s)
  local times = (s.count and s.count > 0) and (" " .. ns.TF("(killed guild members %d times)", s.count)) or ""
  local text = ns.TF("Wanted: %s%s spotted in %s by %s", s.name, times, s.zone, s.by)
  -- The last enemy to kill you: say so.
  local mine = ns.MyLastKiller and ns.MyLastKiller()
  if mine and ns.Key(Ambiguate(mine.killer, "short")) == ns.Key(Ambiguate(s.name or "", "short")) then
    text = text .. ". " .. ns.TF("They killed you %s.", ns.AgoWords(mine.t))
  end
  local note = ns.EnemyNote(s.name)
  if note then text = text .. ". " .. ns.TF("Your note: %s", note) end
  return text
end

-- Your last death to an enemy player in the last week: { killer, t }.
function ns.MyLastKiller()
  local me, best = ns.Key(UnitName("player")), nil
  local since = GetServerTime() - 7 * 86400
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and d.killer and d.killer ~= "" and d.t >= since and ns.Key(d.who or "") == me
        and (not best or d.t > best.t) then
      best = d
    end
  end
  return best
end

-- "earlier today", "yesterday", "3 days ago".
function ns.AgoWords(t)
  local today = date("%Y-%m-%d", GetServerTime())
  if date("%Y-%m-%d", t) == today then return ns.T("earlier today") end
  if date("%Y-%m-%d", t + 86400) == today then return ns.T("yesterday") end
  local days = math.max(2, math.floor((GetServerTime() - t) / 86400))
  return ns.TF("%d days ago", days)
end

------------------------------------------------------------------------
-- Your own notes on enemy players ("rogue, waits at the Crossroads").
-- Kept on this computer only: never sent to anyone.
------------------------------------------------------------------------
local NOTE_MAX = 80
local function noteKey(name) return ns.Key(Ambiguate(name or "", "short")) end

function ns.EnemyNote(name)
  local notes = ns.db and ns.db.enemyNotes
  local n = type(notes) == "table" and notes[noteKey(name)]
  return n and n ~= "" and n or nil
end

-- Set or clear (empty text) your note on an enemy player.
function ns.SetEnemyNote(name, text)
  if not name or name == "" then return end
  ns.db.enemyNotes = type(ns.db.enemyNotes) == "table" and ns.db.enemyNotes or {}
  text = strtrim(tostring(text or "")):gsub("[\r\n|]", " "):sub(1, NOTE_MAX)
  ns.db.enemyNotes[noteKey(name)] = text ~= "" and text or nil
  if ns.RefreshPanel then ns.RefreshPanel() end
  if ns.RefreshPlateMarks then ns.RefreshPlateMarks() end
end

function ns.ShowSighting(s, force)
  if not force then
    local c, show = ns.cfg, ns.db.show
    if not (c.enabled and c.types.wanted and show.wanted) then return end
  end
  local text = SPOT_COLOR .. ns.DescribeSighting(s) .. "|r"
  ns.Notify(SPOT_ICON .. " " .. text, SPOT_ICON .. " " .. text .. " " .. SPOT_ICON, nil, force, "wanted")
end

-- Ganker warning: a Wanted player seen in your zone while you're still low
-- level is more than news. It always shows on screen (even with alerts set to
-- chat only, or quiet hours on), with its own heading.
local GANKER_LEVEL = 40
function ns.IsGankerWarning(s, myLevel, myZone)
  myLevel = tonumber(myLevel) or UnitLevel("player") or 0
  myZone = myZone or GetRealZoneText() or ""
  return myLevel > 0 and myLevel < GANKER_LEVEL and s.zone ~= "" and s.zone == myZone
end

function ns.ShowGankerWarning(s)
  local c, show = ns.cfg, ns.db.show
  if not (c.enabled and c.types.wanted and show.wanted) then return end
  local text = (s.count and s.count > 0)
    and ns.TF("Careful: %s, who has killed guild members %d times, is in %s with you.", s.name, s.count, s.zone)
    or ns.TF("Careful: %s, a Wanted player, is in %s with you.", s.name, s.zone)
  ns.Notify(SPOT_ICON .. " |cffff4040" .. text .. "|r", nil, nil, true, "wanted", ns.T("Ganker nearby"))
  if ns.AlertStyle() == "off" then pcall(RaidWarningUtil.AddMessage, text, ChatTypeInfo["RAID_WARNING"]) end
end

local SAME_SIGHTING = 60 -- seconds in which another report of the same enemy isn't shown again
local GAPS = { [1] = 60, [5] = 300, [15] = 900 }
function ns.WantedGap() return GAPS[tonumber(ns.db.wantedGap) or 1] or SAME_SIGHTING end

-- /wc wantedgap 1|5|15: minutes before the same Wanted player can alert you again.
function ns.SetWantedGap(minutes)
  minutes = tonumber(minutes)
  if not GAPS[minutes or 0] then ns.Say(ns.T("Pick 1, 5 or 15 minutes: /wc wantedgap 5")) return false end
  ns.db.wantedGap = minutes
  ns.Say(ns.TP(minutes, "The same Wanted player alerts you at most once a minute.",
    "The same Wanted player alerts you at most once every %d minutes.", minutes))
  return true
end
local shownAt = {}      -- enemy key -> GetTime() of the last sighting shown
ns.OnMessage("S", function(p, sender)
  local name = p[2]
  if not name or name == "" then return end
  local k = ns.Key(name)
  lastReported[k] = GetTime() -- someone reported it; don't repeat it ourselves
  local mapID, x, y = tonumber(p[5]), tonumber(p[6]), tonumber(p[7])
  local valid = mapID and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1
  if p[8] and ns.BeforeRelease(p[8]) then return end
  local s = { t = tonumber(p[8]) or time(), name = Ambiguate(name, "short"), zone = p[3] or "Unknown",
    count = tonumber(p[4]) or 0, by = Ambiguate(sender, "short"),
    mapID = valid and mapID or nil, x = valid and x or nil, y = valid and y or nil }
  table.insert(ns.db.spotted, 1, s)
  while #ns.db.spotted > MAX_SIGHTINGS do table.remove(ns.db.spotted) end
  cache = nil
  -- Two guildmates can spot the same enemy at the same moment: say it once.
  -- The same enemy again: after a minute, or the gap you picked (/wc wantedgap).
  -- A ganker warning (you're low level, in their zone) keeps the one minute.
  -- Spotted in a battleground (by an older version): not a sighting at all.
  if ns.IsBattlegroundKill({ zone = s.zone }) then
    table.remove(ns.db.spotted, 1)
    return
  end
  -- While you're in a battleground or arena, it's kept for the Wanted list
  -- but not shown: nothing from the Wanted list interrupts a battleground.
  if ns.InBattleground() then
    if ns.RefreshMapPins then ns.RefreshMapPins() end
    return
  end
  local ganker = ns.IsGankerWarning(s)
  local gap = ganker and SAME_SIGHTING or ns.WantedGap()
  if not shownAt[k] or GetTime() - shownAt[k] > gap then
    if ganker then ns.ShowGankerWarning(s) else ns.ShowSighting(s) end
  end
  shownAt[k] = GetTime()
  if ns.RefreshPanel then ns.RefreshPanel() end
  if ns.RefreshMapPins then ns.RefreshMapPins() end
end)
