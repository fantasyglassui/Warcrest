--[[
  Warcrest
  Names in PvP: first names only (the default), or first name and surname
  ("Sathryus Wraithblade"), picked in Settings > General > PvP.

  On WoW: Forever the part after the dash in a full name is the character's
  surname. Guildmates' surnames come from the guild roster; enemies'
  surnames are learned when anyone in the guild sees them (target, focus,
  mouseover, name plates, and the moment of a kill or death) and shared with
  the guild (SN, "name=surname;..."), and the kill and death messages carry
  the other player's surname too. Kill and death records stay first names
  only; the surname is put on when they're shown, so older ones fill in too.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local MAX_LEARNED = 4000

local function surnames()
  ns.db.surnames = ns.db.surnames or {}
  return ns.db.surnames
end

local function clean(s)
  if type(s) ~= "string" or s == "" or (issecretvalue and issecretvalue(s)) then return nil end
  return s
end

-- Remember a player's surname.
function ns.LearnSurname(name, surname)
  name, surname = clean(name), clean(surname)
  if not name or not surname then return end
  local short = Ambiguate(name, "short")
  local book = surnames()
  local k = short:lower()
  if book[k] == surname then return end
  if not book[k] then
    local n = 0
    for _ in pairs(book) do n = n + 1 end
    if n >= MAX_LEARNED then return end
  end
  book[k] = surname
  return true
end

-- Surnames you learned yourself, shared with the guild a few at a time.
local SHARE_EVERY, SHARE_MAX, QUEUE_MAX = 10, 200, 300
local queue, queued = {}, {}
local function share(name, surname)
  local k = name:lower()
  if queued[k] or #queue >= QUEUE_MAX then return end
  if ns.Member and ns.Member(name) then return end -- guildmates' come from the roster
  queued[k] = true
  queue[#queue + 1] = name .. "=" .. surname
end

local function flush()
  if #queue == 0 or not IsInGuild() then return end
  local parts, size = {}, 0
  while #queue > 0 and size + #queue[1] + 1 <= SHARE_MAX do
    local item = table.remove(queue, 1)
    parts[#parts + 1] = item
    size = size + #item + 1
  end
  if #parts > 0 then ns.Send("SN", table.concat(parts, ";")) end
end

ns.OnLoad(function() C_Timer.NewTicker(SHARE_EVERY, flush) end)

ns.OnMessage("SN", function(p, sender)
  if ns.IsMe(sender) or ns.RankOf(sender) == nil then return end
  for name, surname in tostring(p[2] or ""):gmatch("([^=;]+)=([^=;]+)") do
    if #name <= 24 and #surname <= 24 then
      local short = Ambiguate(name, "short"):lower()
      queued[short] = true -- someone else shared it: no need to share it again
      ns.LearnSurname(name, surname)
    end
  end
  if ns.RefreshPanel then ns.RefreshPanel() end
end)

-- A player's surname, if known.
function ns.Surname(name)
  if type(name) ~= "string" or name == "" then return nil end
  local short = Ambiguate(name, "short")
  local own = name:match("^[^%-]+%-(.+)$")
  if own then return own end
  local m = ns.Member and ns.Member(short)
  local fromRoster = m and type(m.name) == "string" and m.name:match("^[^%-]+%-(.+)$")
  if fromRoster then return fromRoster end
  return surnames()[short:lower()]
end

function ns.PvPFullNames() return ns.db and ns.db.pvpFullNames == true end

-- A name as the PvP tab and alerts show it.
function ns.PvPName(name)
  if type(name) ~= "string" or name == "" then return name end
  local short = Ambiguate(name, "short")
  if not ns.PvPFullNames() then return short end
  local surname = ns.Surname(name)
  return surname and (short .. " " .. surname) or short
end

-- With their title too: "Sathryus Wraithblade the Bold".
function ns.PvPTitledName(name)
  if type(name) ~= "string" or name == "" then return name end
  local title = ns.TitleOf and ns.TitleOf(Ambiguate(name, "short"))
  return ns.PvPName(name) .. (title and (" " .. title) or "")
end

-- Learn surnames from the players you see.
local function learnUnit(unit)
  local ok, isPlayer = pcall(UnitIsPlayer, unit)
  if not ok or not ns.Usable(isPlayer) then return end
  local ok2, name, surname = pcall(UnitName, unit)
  if ok2 and ns.LearnSurname(name, surname) then share(Ambiguate(name, "short"), surname) end
end
-- Learn the surname of the player on a unit (target, focus, a name plate...).
ns.LearnSurnameFromUnit = learnUnit

ns.OnEvent("PLAYER_TARGET_CHANGED", function() learnUnit("target") end)
ns.OnEvent("UPDATE_MOUSEOVER_UNIT", function() learnUnit("mouseover") end)
ns.OnEvent("NAME_PLATE_UNIT_ADDED", function(unit) if unit then learnUnit(unit) end end)
ns.OnEvent("PLAYER_FOCUS_CHANGED", function() learnUnit("focus") end)

-- From a kill or death message: the other player's surname, as the sender saw it.
function ns.LearnSurnameFrom(name, surname)
  if type(surname) == "string" and surname ~= "" and #surname <= 24 then ns.LearnSurname(name, surname) end
end
