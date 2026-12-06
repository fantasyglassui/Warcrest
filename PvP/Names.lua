--[[
  Warcrest
  Names in PvP: first names only (the default), or first name and surname
  ("Sathryus Wraithblade"), picked with the Names switch on the PvP tab.

  On WoW: Forever the part after the dash in a full name is the character's
  surname. Guildmates' surnames come from the guild roster; enemies'
  surnames are learned when you see them (target, mouseover, name plates)
  and kept on this computer. Kill and death records stay first names only,
  so nothing changes in what's sent between guildmates.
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
end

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
  if ok2 then ns.LearnSurname(name, surname) end
end

ns.OnEvent("PLAYER_TARGET_CHANGED", function() learnUnit("target") end)
ns.OnEvent("UPDATE_MOUSEOVER_UNIT", function() learnUnit("mouseover") end)
ns.OnEvent("NAME_PLATE_UNIT_ADDED", function(unit) if unit then learnUnit(unit) end end)
