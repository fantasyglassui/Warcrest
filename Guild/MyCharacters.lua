--[[
  Warcrest
  Your characters: every character you play on this account, in one place.
  Each one notes its level, gold, free bag space, raid lockouts and profession
  cooldowns when you log in, as things change, and when you log out. Kept in
  your own saved data (it's shared across the account); nothing is sent.
  /warcrest chars (or /warcrest alts) opens it.
]]

local _, ns = ...

local function store()
  ns.db.myChars = type(ns.db.myChars) == "table" and ns.db.myChars or {}
  return ns.db.myChars
end

local function freeBags()
  local free, total = 0, 0
  if not (C_Container and C_Container.GetContainerNumFreeSlots) then return nil, nil end
  for bag = 0, 4 do
    local ok, n = pcall(C_Container.GetContainerNumFreeSlots, bag)
    local ok2, size = pcall(C_Container.GetContainerNumSlots, bag)
    free = free + (ok and tonumber(ns.Usable(n)) or 0)
    total = total + (ok2 and tonumber(ns.Usable(size)) or 0)
  end
  return free, total
end

-- Note this character as it is now.
function ns.NoteMyCharacter()
  if not ns.db then return end
  local name = UnitName("player")
  if not name then return end
  local realm = GetRealmName and GetRealmName() or ""
  local _, classFile = UnitClass("player")
  local c = {
    name = name, realm = realm, class = classFile, level = UnitLevel("player") or 0,
    money = GetMoney and GetMoney() or 0, guild = ns.GuildName and ns.GuildName() or nil,
    lockouts = {}, cds = {}, t = GetServerTime(),
  }
  c.free, c.slots = freeBags()
  for _, l in ipairs(ns.MyLockouts and ns.MyLockouts() or {}) do c.lockouts[l.key] = l.reset end
  for key, at in pairs(ns.MyCooldowns and ns.MyCooldowns() or {}) do c.cds[key] = at end
  store()[ns.Key(name) .. "-" .. realm] = c
end

-- Every character you've played with Warcrest: you first, then by level and name.
function ns.MyCharacters()
  local me = ns.Key(UnitName("player") or "") .. "-" .. (GetRealmName and GetRealmName() or "")
  local out = {}
  for k, c in pairs(store()) do
    if type(c) == "table" and c.name then
      c.key, c.me = k, k == me
      out[#out + 1] = c
    end
  end
  table.sort(out, function(a, b)
    if a.me ~= b.me then return a.me end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
    return a.name < b.name
  end)
  return out
end

-- Gold across them all.
function ns.MyCharactersGold()
  local total = 0
  for _, c in ipairs(ns.MyCharacters()) do total = total + (c.money or 0) end
  return total
end

-- Forget a character (deleted or moved off the account).
function ns.ForgetMyCharacter(key)
  store()[key] = nil
end

-- The raids a character is still saved to (resets in the past drop off).
function ns.CharacterLockouts(c)
  local out, now = {}, time()
  for _, r in ipairs(ns.LOCKOUT_RAIDS or {}) do
    local at = c.lockouts and c.lockouts[r.key]
    if at and at > now then out[#out + 1] = r.short end
  end
  return out
end

local soon
local function later()
  if soon then return end
  soon = true
  C_Timer.After(10, function() soon = nil; ns.NoteMyCharacter() end)
end

ns.OnLoad(function() C_Timer.After(15, ns.NoteMyCharacter) end)
ns.OnEvent("PLAYER_MONEY", later)
ns.OnEvent("BAG_UPDATE_DELAYED", later)
ns.OnEvent("PLAYER_LEVEL_UP", later)
ns.OnEvent("UPDATE_INSTANCE_INFO", later)
ns.OnEvent("PLAYER_LOGOUT", function() pcall(ns.NoteMyCharacter) end)
