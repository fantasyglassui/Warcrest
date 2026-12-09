--[[
  Warcrest
  Call for help: when you're jumped, /wc sos (or the Call for help button on
  the Kills tab, or a key you bind) tells every guildmate online with
  Warcrest where you are and how many enemies are around you. They get a
  banner and a mark on the world map; clicking the banner (or /wc coming)
  says they're on the way. You see who's coming and who's arrived; the call
  ends after 5 minutes or when you close it. Those who came earn guild rep.

  Nothing goes in guild chat, it can't be called from a dungeon, raid or
  battleground, and a call never shows or sounds for someone who's in one.

  Messages (guild channel):
    HC id zone mapID x y enemies   a call
    HA id                          on the way
    HH id                          arrived (within a short distance of the call)
    HX id                          the call ended
    EC id zone mapID x y level     an escort asked for (see below)
  When a call ends the caller adds HL { ref, zone, names }: who came, for rep.

  Escorts: a guildmate still levelling asks for an escort through a
  dangerous zone (/wc escort, or the button on Guild > Levelling). It works
  like a call for help (the same on the way, arrived and ended messages, and
  rep for whoever came) but lasts 10 minutes, and only guildmates at max
  level get a banner for it. Versions before 5.5 ignore EC.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local LASTS = 5 * 60   -- a call lasts this long
local ESCORT_LASTS = 10 * 60 -- an escort request lasts this long
local COOLDOWN = 60    -- seconds between your own calls
local NEAR = 0.035     -- how close (in map units) counts as arrived
local CHECK = 3        -- seconds between arrival checks
local INSTANCE_TYPES = { party = true, raid = true, pvp = true, arena = true, scenario = true }

local calls = {}   -- id -> { id, who, zone, mapID, x, y, enemies, t, ends, coming = {key=name}, here = {key=name} }
local mine         -- the id of your own open call
local answering    -- the id of the call you're on the way to
local lastCall = 0

local function now() return GetServerTime() end

local function inInstance()
  local ok, inside, kind = pcall(IsInInstance)
  return ok and inside and INSTANCE_TYPES[kind] or false
end

-- Enemy players you can see, from their name plates.
function ns.EnemiesNearby()
  local n = 0
  for i = 1, 40 do
    local unit = "nameplate" .. i
    local ok, exists = pcall(UnitExists, unit)
    if ok and ns.Usable(exists) then
      local ok2, isPlayer = pcall(UnitIsPlayer, unit)
      local ok3, enemy = pcall(UnitCanAttack, "player", unit)
      if ok2 and ok3 and ns.Usable(isPlayer) and ns.Usable(enemy) then n = n + 1 end
    end
  end
  return n
end

local function where()
  local zone = (GetSubZoneText and GetSubZoneText()) or ""
  if zone == "" then zone = (GetZoneText and GetZoneText()) or "" end
  return zone
end

-- Open calls, newest first (for the map and the Kills tab).
function ns.HelpCalls()
  local out, t = {}, now()
  for id, c in pairs(calls) do
    if c.ends > t then out[#out + 1] = c else calls[id] = nil end
  end
  table.sort(out, function(a, b) return a.t > b.t end)
  return out
end

function ns.HelpCall(id) return calls[id] end
function ns.MyHelpCall() return mine and calls[mine] end

local function names(set)
  local list = {}
  for _, n in pairs(set) do list[#list + 1] = n end
  table.sort(list)
  return list
end
ns.HelpNames = names

-- "Bob needs help in Tarren Mill, 4 enemies"
function ns.DescribeHelpCall(c)
  local who = Ambiguate(c.who, "short")
  if c.escort then
    if (c.level or 0) > 0 then return ns.TF("%s (level %d) asks for an escort in %s", who, c.level, c.zone) end
    return ns.TF("%s asks for an escort in %s", who, c.zone)
  end
  if (c.enemies or 0) > 0 then
    return ns.TP(c.enemies, "%s needs help in %s, %d enemy", "%s needs help in %s, %d enemies", who, c.zone, c.enemies)
  end
  return ns.TF("%s needs help in %s", who, c.zone)
end

-- Roughly how far you are from a call, in yards, when you're near (the same
-- continent, under 2,000 yards). nil when the game can't tell.
local function worldPos(mapID, x, y)
  if not (mapID and x and y and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
  local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
  if not (ok and continent and pos) then return end
  local ok2, wx, wy = pcall(pos.GetXY, pos)
  if ok2 and ns.Finite(wx) and ns.Finite(wy) then return continent, wx, wy end
end

function ns.HelpCallYards(c)
  local myMap, myX, myY = ns.PlayerPosition()
  local c1, x1, y1 = worldPos(myMap, myX, myY)
  local c2, x2, y2 = worldPos(c.mapID, c.x, c.y)
  if not (c1 and c2) or c1 ~= c2 then return end
  local yards = math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
  if yards >= 2000 then return end
  return math.max(50, math.floor(yards / 50 + 0.5) * 50)
end

local function refresh()
  if ns.RefreshHelpWindow then ns.RefreshHelpWindow() end
  if ns.RefreshMapPins then ns.RefreshMapPins() end
  if ns.RefreshPanel then ns.RefreshPanel() end
end

------------------------------------------------------------------------
-- Calling
------------------------------------------------------------------------
local function myLevel()
  local ok, level = pcall(UnitLevel, "player")
  return ok and tonumber(ns.Usable(level)) or 0
end

local function maxLevel() return ns.MaxLevel and ns.MaxLevel() or 60 end

-- Open a call: escort false for a call for help, true for an escort.
local function openCall(escort)
  if not IsInGuild() then
    ns.Say(escort and ns.T("You need to be in a guild to ask for an escort.") or ns.T("You need to be in a guild to call for help."))
    return false
  end
  if inInstance() then
    ns.Say(escort and ns.T("Escorts are for the open world, not dungeons, raids or battlegrounds.")
      or ns.T("Calls for help are for the open world, not dungeons, raids or battlegrounds."))
    return false
  end
  if mine and calls[mine] then ns.ShowHelpWindow() return false end
  local level = myLevel()
  if escort and level >= maxLevel() then
    ns.Say(ns.T("Escorts are for guildmates still levelling. At max level, call for help instead (/wc sos)."))
    return false
  end
  if GetTime() - lastCall < COOLDOWN and lastCall > 0 then
    ns.Say(ns.T("You called for help a moment ago. Wait a little before calling again."))
    return false
  end
  local mapID, x, y = ns.PlayerPosition()
  local zone = where()
  if zone == "" then zone = ns.T("an unknown place") end
  local enemies = escort and 0 or ns.EnemiesNearby()
  local lasts = escort and ESCORT_LASTS or LASTS
  local id = ("%s:%d"):format(Ambiguate(UnitName("player"), "short"), now())
  local c = { id = id, who = Ambiguate(UnitName("player"), "short"), zone = zone, mapID = mapID, x = x, y = y,
    enemies = enemies, t = now(), ends = now() + lasts, coming = {}, here = {},
    escort = escort or nil, level = escort and level or nil }
  calls[id], mine, lastCall = c, id, GetTime()
  local px, py = x and ("%.4f"):format(x) or "", y and ("%.4f"):format(y) or ""
  if escort then
    ns.Send("EC", id, zone, mapID or 0, px, py, level)
    ns.Say(ns.TF("Escort asked for in %s. Guildmates at max level with Warcrest can see it.", zone))
  else
    ns.Send("HC", id, zone, mapID or 0, px, py, enemies)
    ns.Say(ns.TF("Help called: %s. Guildmates with Warcrest can see it.", ns.DescribeHelpCall(c)))
  end
  C_Timer.After(lasts + 1, function() if mine == id then ns.EndHelpCall() end end)
  ns.ShowHelpWindow()
  refresh()
  return c
end

function ns.CallForHelp() return openCall(false) end

-- Ask guildmates at max level to escort you (while you're levelling).
function ns.AskForEscort() return openCall(true) end

-- End your call (or it ends on its own after 5 minutes). Those who came earn rep.
function ns.EndHelpCall()
  local c = mine and calls[mine]
  if not c then return false end
  mine = nil
  calls[c.id] = nil
  ns.Send("HX", c.id)
  local came = names(c.here)
  if #came > 0 then
    local list = table.concat(came, ",")
    if #list > 180 then list = list:sub(1, 180):gsub(",[^,]*$", "") end
    ns.LedgerAdd("HL", { ref = c.id, zone = c.zone:sub(1, 60), names = list })
    ns.Say(ns.TF("Call ended. Thanks to %s for coming: they earn guild rep.", table.concat(came, ", ")))
    if c.escort and ns.Thank then ns.Say(ns.T("Say thanks for the escort with /wc thanks Name.")) end
  else
    ns.Say(ns.T("Call ended."))
  end
  refresh()
  return true
end

------------------------------------------------------------------------
-- Answering
------------------------------------------------------------------------
local arrivalTicker

local function stopChecking()
  if arrivalTicker then arrivalTicker:Cancel(); arrivalTicker = nil end
end

local function checkArrived()
  local c = answering and calls[answering]
  if not c or c.ends <= now() then answering = nil; stopChecking() return end
  if not c.mapID or not c.x then return end
  local mapID, x, y = ns.PlayerPosition()
  if mapID ~= c.mapID then return end
  if math.sqrt((x - c.x) ^ 2 + (y - c.y) ^ 2) <= NEAR then
    ns.Send("HH", c.id)
    c.here[ns.Key(UnitName("player"))] = Ambiguate(UnitName("player"), "short")
    ns.Say(ns.TF("You've reached %s. Thanks for coming!", Ambiguate(c.who, "short")))
    answering = nil
    stopChecking()
    refresh()
  end
end

-- Say you're on the way to a call (the newest one if no id is given).
function ns.AnswerHelpCall(id)
  local c = id and calls[id] or ns.HelpCalls()[1]
  if not c or ns.IsMe(c.who) then ns.Say(ns.T("There's no call for help to answer right now.")) return false end
  answering = c.id
  local me = Ambiguate(UnitName("player"), "short")
  c.coming[ns.Key(me)] = me
  ns.Send("HA", c.id)
  ns.Say(ns.TF("You're on the way to %s in %s.", Ambiguate(c.who, "short"), c.zone))
  stopChecking()
  arrivalTicker = C_Timer.NewTicker(CHECK, checkArrived)
  if c.mapID and c.x and TomTom and TomTom.AddWaypoint then
    pcall(TomTom.AddWaypoint, TomTom, c.mapID, c.x, c.y, { title = ns.DescribeHelpCall(c), persistent = false })
  end
  refresh()
  return true
end

------------------------------------------------------------------------
-- Messages
------------------------------------------------------------------------
local function wanted()
  local cfg, show = ns.cfg, ns.db.show
  return cfg and cfg.enabled and cfg.types.help ~= false and show.help ~= false
end

local function received(p, sender, escort)
  if ns.IsMe(sender) or not ns.Member(sender) then return end
  local id, zone = p[2], p[3]
  local author = id and id:match("^(.+):%d+$")
  if not author or ns.Key(author) ~= ns.Key(sender) or calls[id] then return end
  local mapID, x, y = tonumber(p[4]), tonumber(p[5]), tonumber(p[6])
  if not (ns.Finite(x) and ns.Finite(y)) or mapID == 0 then mapID, x, y = nil, nil, nil end
  local num = math.max(0, math.min(99, math.floor(tonumber(p[7]) or 0)))
  local c = { id = id, who = Ambiguate(sender, "short"), zone = (zone or ""):sub(1, 60), mapID = mapID, x = x, y = y,
    enemies = escort and 0 or num, t = now(), ends = now() + (escort and ESCORT_LASTS or LASTS), coming = {}, here = {},
    escort = escort or nil, level = escort and num or nil }
  calls[id] = c
  refresh()
  -- Never in a dungeon, raid or battleground: no banner, no sound.
  if inInstance() or not wanted() then return end
  if escort then
    -- Escorts are asked of guildmates at max level.
    if myLevel() < maxLevel() then return end
  else
    -- Only calls from guildmates below a level (Settings > General).
    local below = tonumber(ns.db.helpBelowLevel)
    local m = ns.Member(sender)
    if below and m and (m.level or 0) >= below then return end
  end
  local text = ns.DescribeHelpCall(c) .. ". "
  local yards = ns.HelpCallYards(c)
  if yards then text = text .. ns.TF("About %d yards from you.", yards) .. " " end
  text = text .. ns.T("Click to go, or type /wc coming.")
  ns.Notify("|cffff5a50" .. text .. "|r", nil, nil, nil, "help", escort and ns.T("Escort") or nil, sender)
  local b = ns.ShownBanners and ns.ShownBanners()[1]
  if b and b.kindKey == "help" then b.onClick = function() ns.AnswerHelpCall(id) end end
end

ns.OnMessage("HC", function(p, sender) received(p, sender, false) end)
ns.OnMessage("EC", function(p, sender) received(p, sender, true) end)

ns.OnMessage("HA", function(p, sender)
  local c = calls[p[2] or ""]
  if not c or ns.IsMe(sender) then return end
  local short = Ambiguate(sender, "short")
  c.coming[ns.Key(short)] = short
  if mine == c.id then ns.Say(ns.TF("%s is on the way.", short)) end
  refresh()
end)

ns.OnMessage("HH", function(p, sender)
  local c = calls[p[2] or ""]
  if not c or ns.IsMe(sender) then return end
  local short = Ambiguate(sender, "short")
  if not c.coming[ns.Key(short)] then return end -- only those who said they were coming
  c.here[ns.Key(short)] = short
  if mine == c.id then ns.Say(ns.TF("%s is here.", short)) end
  refresh()
end)

ns.OnMessage("HX", function(p, sender)
  local id = p[2] or ""
  local c = calls[id]
  if not c or ns.Key(c.who) ~= ns.Key(Ambiguate(sender, "short")) then return end
  calls[id] = nil
  if answering == id then answering = nil; stopChecking() end
  refresh()
end)

------------------------------------------------------------------------
-- Rep: each call you answered and came to (from the shared HL records)
------------------------------------------------------------------------
function ns.HelpAnsweredTimes(name)
  local key, out = ns.Key(Ambiguate(name, "short")), {}
  for _, e in ipairs(ns.LedgerEntries("HL")) do
    if ns.Key(e.a) ~= key then
      for n in (e.names or ""):gmatch("[^,]+") do
        if ns.Key(n) == key then out[#out + 1] = e.t break end
      end
    end
  end
  return out
end
