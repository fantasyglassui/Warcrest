--[[
  Warcrest
  Resistances in the raid check: the game only tells you your own resistance,
  so each raid member's Warcrest shares theirs with the raid (RZ: fire,
  nature, frost, shadow, arcane) when they join a raid, change gear, or
  someone opens the raid check (RZQ asks everyone). Kept in memory only.
  Raids > Raid check shows the school the raid needs, against a target the
  checker picks.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

-- The game's numbers for each school (UnitResistance).
ns.RESIST_SCHOOLS = { { "fire", 2 }, { "nature", 3 }, { "frost", 4 }, { "shadow", 5 }, { "arcane", 6 } }
local INDEX = {}
for i, s in ipairs(ns.RESIST_SCHOOLS) do INDEX[s[1]] = i end

local known = {}     -- key -> { v = { fire, nature, frost, shadow, arcane }, t }
local lastSent, sentAt = "", -1000
local MIN_GAP = 20   -- share at most this often, unless asked

-- Your own resistances, school by school.
function ns.MyResistances()
  local out = {}
  for i, s in ipairs(ns.RESIST_SCHOOLS) do
    local ok, _, total = pcall(UnitResistance, "player", s[2])
    out[i] = ok and tonumber(ns.Usable(total)) or 0
  end
  return out
end

local function encode(v) return table.concat(v, ".") end
local function decode(text)
  local v = {}
  for n in tostring(text or ""):gmatch("[^.]+") do v[#v + 1] = math.max(0, math.min(999, tonumber(n) or 0)) end
  for i = #v + 1, #ns.RESIST_SCHOOLS do v[i] = 0 end
  return v
end

-- Share yours with the raid. force: someone asked.
local function share(force)
  if not ns.InHomeRaid() then return end
  local text = encode(ns.MyResistances())
  local now = GetTime()
  if not force and (text == lastSent or now - sentAt < MIN_GAP) then return end
  lastSent, sentAt = text, now
  known[ns.Key(UnitName("player"))] = { v = decode(text), t = GetServerTime() }
  ns.SendRaid("RZ", text)
end
ns.ShareResistances = share

-- A raid member's resistance in one school, or nil when their Warcrest hasn't said.
function ns.ResistanceOf(name, school)
  if not name then return nil end
  local k = ns.Key(Ambiguate(name, "short"))
  if ns.IsMe(name) then return ns.MyResistances()[INDEX[school] or 1] end
  local e = known[k]
  return e and e.v[INDEX[school] or 1] or nil
end

-- Ask everyone in the raid for theirs (opening the raid check).
function ns.AskResistances()
  if not ns.InHomeRaid() then return end
  ns.SendRaid("RZQ")
end

-- The school a raid asks for, from its title or the zone you're in.
local NEED = {
  { "molten core", "fire" }, { "onyxia", "fire" }, { "blackwing", "fire" },
  { "temple of ahn", "nature" }, { "ruins of ahn", "nature" }, { "naxxramas", "frost" },
}
function ns.RaidResistSchool(title)
  title = (title or ""):lower()
  if title == "" then
    local ok, zone = pcall(GetInstanceInfo)
    title = ok and type(ns.Usable(zone)) == "string" and zone:lower() or ""
  end
  for _, n in ipairs(NEED) do
    if title:find(n[1], 1, true) then return n[2] end
  end
end

ns.OnMessage("RZ", function(p, sender)
  if ns.IsMe(sender) then return end
  known[ns.Key(Ambiguate(sender, "short"))] = { v = decode(p[2]), t = GetServerTime() }
  if ns.RaidCheckWindow and ns.RaidCheckWindow() and ns.RaidCheckWindow():IsShown() and ns.RefreshRaidCheck then
    ns.RefreshRaidCheck()
  end
end)

ns.OnMessage("RZQ", function(_, sender)
  if ns.IsMe(sender) then return end
  -- Spread the answers out a little, so a 40-man raid doesn't answer at once.
  C_Timer.After(math.random() * 3, function() share(true) end)
end)

local pending
local function soon()
  if pending then return end
  pending = true
  C_Timer.After(5, function() pending = nil; share(false) end)
end
ns.OnEvent("GROUP_ROSTER_UPDATE", soon)
ns.OnEvent("PLAYER_EQUIPMENT_CHANGED", function() if ns.InHomeRaid() then soon() end end)
