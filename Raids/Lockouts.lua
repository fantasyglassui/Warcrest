--[[
  Warcrest
  Raid lockouts: who is saved to which raid this week (Raids > Lockouts).

  Each guildmate's addon reads their own saved raids from the game (the same
  list as the game's Raid Info) and tells the guild: the raid, its lockout ID,
  when it resets and how many bosses are down. Plain messages (SV), not the
  shared record: a lockout means nothing after its reset. Warcrest keeps what
  it heard until then, so guildmates who are offline still show. At login and
  when the page opens it asks (SVQ), and guildmates online answer with their own.

  Raids are told apart by the game's instance ID, so it works whatever language
  each guildmate plays in. Raids Warcrest doesn't know by ID show by name.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local ASK_GAP = 60 -- ask the guild at most once a minute

-- The raids, in the order they show. map: the game's instance ID.
ns.LOCKOUT_RAIDS = {
  { key = "mc", map = 409, name = "Molten Core", short = "MC" },
  { key = "ony", map = 249, name = "Onyxia's Lair", short = "Ony" },
  { key = "bwl", map = 469, name = "Blackwing Lair", short = "BWL" },
  { key = "zg", map = 309, name = "Zul'Gurub", short = "ZG" },
  { key = "aq20", map = 509, name = "Ruins of Ahn'Qiraj", short = "AQ20" },
  { key = "aq40", map = 531, name = "Temple of Ahn'Qiraj", short = "AQ40" },
  { key = "naxx", map = 533, name = "Naxxramas", short = "Naxx" },
  { key = "barrow", name = "Barrow Deeps", short = "Barrow" },
  { key = "hyjal", name = "Hyjal Summit", short = "Hyjal" },
}
local BY_KEY, BY_MAP, BY_NAME = {}, {}, {}
for _, r in ipairs(ns.LOCKOUT_RAIDS) do
  BY_KEY[r.key] = r
  if r.map then BY_MAP[r.map] = r end
  BY_NAME[r.name:lower()] = r
end

-- A saved raid's key: from its instance ID, else its (English) name, else
-- "n:" and the name as the game gave it.
local function keyOf(map, name)
  local r = BY_MAP[tonumber(map) or 0] or (name and BY_NAME[name:lower()])
  if r then return r.key end
  return "n:" .. (name or "?")
end

-- The raid a scheduled raid is for, from its title ("MC Thursday", "Molten Core"), or nil.
function ns.LockoutRaidForTitle(title)
  if type(title) ~= "string" then return nil end
  local lower = title:lower()
  for _, r in ipairs(ns.LOCKOUT_RAIDS) do
    if lower:find(r.name:lower(), 1, true) or lower:find("%f[%w]" .. r.short:lower() .. "%f[%W]") then return r end
  end
end

function ns.LockoutRaid(key) return BY_KEY[key] end

-- A raid's name to show: ours when we know it, else as the guildmate's game gave it.
function ns.LockoutRaidName(key)
  local r = BY_KEY[key]
  if r then return ns.T(r.name), r.short end
  local name = tostring(key):gsub("^n:", "")
  return name, name
end

------------------------------------------------------------------------
-- Stored: name key -> { name, t (when heard), list = { { key, id, reset, done, total } } }
------------------------------------------------------------------------
local function store()
  if type(ns.db.lockouts) ~= "table" then ns.db.lockouts = {} end
  return ns.db.lockouts
end

local function prune()
  local now = time()
  local s = store()
  for k, rec in pairs(s) do
    local keep = {}
    for _, l in ipairs(rec.list or {}) do
      if (tonumber(l.reset) or 0) > now then keep[#keep + 1] = l end
    end
    if #keep == 0 then s[k] = nil else rec.list = keep end
  end
end

-- "key,id,reset,done,total;..." (a name key can't hold ";" or ",": they're taken out).
local function encode(list)
  local parts = {}
  for _, l in ipairs(list) do
    parts[#parts + 1] = table.concat({ (l.key:gsub("[;,]", " ")), l.id or 0, l.reset or 0, l.done or 0, l.total or 0 }, ",")
  end
  return table.concat(parts, ";")
end

local function decode(text)
  local list = {}
  for part in tostring(text or ""):gmatch("[^;]+") do
    local key, id, reset, done, total = part:match("^([^,]+),([^,]*),([^,]*),([^,]*),([^,]*)$")
    if key then
      list[#list + 1] = { key = key, id = tonumber(id) or 0, reset = tonumber(reset) or 0,
        done = tonumber(done) or 0, total = tonumber(total) or 0 }
    end
  end
  return list
end

local function note(name, list, t)
  local s = store()
  local k = ns.Key(name)
  if #list == 0 then s[k] = nil else s[k] = { name = Ambiguate(name, "short"), t = t or time(), list = list } end
  ns.RefreshPanel()
end

------------------------------------------------------------------------
-- Your own, from the game
------------------------------------------------------------------------
function ns.MyLockouts()
  local list = {}
  if not GetNumSavedInstances or not GetSavedInstanceInfo then return list end
  local now = time()
  for i = 1, GetNumSavedInstances() or 0 do
    local name, id, reset, _, locked, extended, _, isRaid, _, _, total, done, _, map = GetSavedInstanceInfo(i)
    if name and isRaid and (locked or extended) and (tonumber(reset) or 0) > 0 then
      list[#list + 1] = { key = keyOf(map, name), id = tonumber(id) or 0, reset = now + math.floor(reset),
        done = tonumber(done) or 0, total = tonumber(total) or 0 }
    end
  end
  table.sort(list, function(a, b) return a.key < b.key end)
  return list
end

local lastSent
local function shareMine(force)
  local list = ns.MyLockouts()
  local text = encode(list)
  note(UnitName("player"), list)
  -- Only when something changed (a boss down, a reset), unless asked.
  -- (Reset times are left out: they drift by a second or two between reads.)
  local parts = {}
  for _, l in ipairs(list) do parts[#parts + 1] = l.key .. "." .. l.id .. "." .. l.done end
  local same = table.concat(parts, ";")
  if force or same ~= lastSent then
    lastSent = same
    ns.Send("SV", text)
  end
end

ns.OnEvent("UPDATE_INSTANCE_INFO", function() shareMine(false) end)
ns.OnEvent("BOSS_KILL", function()
  if RequestRaidInfo then C_Timer.After(3, RequestRaidInfo) end
end)

ns.OnMessage("SV", function(p, sender)
  if ns.IsMe(sender) then return end
  note(sender, decode(p[2]))
end)

ns.OnMessage("SVQ", function(_, sender)
  if ns.IsMe(sender) then return end
  local list = ns.MyLockouts()
  if #list == 0 then return end
  -- A little later, so a guild doesn't all answer at once.
  C_Timer.After(1 + math.random() * 8, function() ns.QueueTo(sender, "SV", encode(list)) end)
end)

local lastAsk = 0
-- Ask online guildmates for their lockouts (at most once a minute).
function ns.AskLockouts()
  if time() - lastAsk < ASK_GAP then return end
  lastAsk = time()
  ns.Send("SVQ")
end

ns.OnLoad(function()
  prune()
  C_Timer.After(12, function()
    if RequestRaidInfo then RequestRaidInfo() end
    C_Timer.After(5, function() shareMine(true) end)
  end)
  C_Timer.After(25, ns.AskLockouts)
end)

------------------------------------------------------------------------
-- Reading them
------------------------------------------------------------------------
-- A guildmate's lockout for a raid ({ key, id, reset, done, total }), or nil.
function ns.LockoutOf(name, key)
  local rec = name and store()[ns.Key(name)]
  if not rec then return nil end
  for _, l in ipairs(rec.list or {}) do
    if l.key == key and l.reset > time() then return l end
  end
end

-- Everyone Warcrest knows a lockout for: { name, classFile, online, t, by = { key -> lockout } },
-- online first, then by name. raids: the keys that appear, in display order.
function ns.GuildLockouts()
  prune()
  local roster = {}
  for _, m in ipairs(ns.GetRoster()) do roster[ns.Key(m.name)] = m end
  local rows, seen = {}, {}
  for k, rec in pairs(store()) do
    local m = roster[k]
    if m then
      local by = {}
      for _, l in ipairs(rec.list) do
        by[l.key] = l
        seen[l.key] = true
      end
      rows[#rows + 1] = { name = Ambiguate(m.name, "short"), classFile = m.classFile, online = m.online, t = rec.t, by = by }
    end
  end
  table.sort(rows, function(a, b)
    if a.online ~= b.online then return a.online end
    return a.name < b.name
  end)
  local raids = {}
  for _, r in ipairs(ns.LOCKOUT_RAIDS) do if seen[r.key] then raids[#raids + 1] = r.key end end
  local other = {}
  for key in pairs(seen) do if not BY_KEY[key] then other[#other + 1] = key end end
  table.sort(other)
  for _, key in ipairs(other) do raids[#raids + 1] = key end
  return rows, raids
end

-- Guildmates on the same lockout (same raid, same ID) as someone.
function ns.SameLockout(key, id)
  local out = {}
  for _, rec in pairs(store()) do
    for _, l in ipairs(rec.list or {}) do
      if l.key == key and l.id == id and l.reset > time() then out[#out + 1] = rec.name end
    end
  end
  table.sort(out)
  return out
end

-- For a scheduled raid: accepted or tentative sign-ups already saved to its raid.
-- { { name, done, total, id } }, and the raid; nil when the raid isn't known.
function ns.SavedSignups(eventId)
  local e = ns.RaidEvent(eventId)
  local r = e and ns.LockoutRaidForTitle(e.title)
  if not r then return nil end
  local out = {}
  for _, su in ipairs((ns.Signups(eventId))) do
    if su.status ~= "decline" then
      local l = ns.LockoutOf(su.name, r.key)
      if l and l.reset > e.start then
        out[#out + 1] = { name = Ambiguate(su.name, "short"), done = l.done, total = l.total, id = l.id }
      end
    end
  end
  return out, r
end
