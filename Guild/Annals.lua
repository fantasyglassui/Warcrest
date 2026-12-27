--[[
  Warcrest
  The Annals: a lasting summary of each month, for the Chronicle, Wrapped,
  Seasons and Renown.

  The kill and death logs and old raid records age out (a few thousand kills,
  DKP seasons archive old raids), so a year-in-review can't be worked out
  from them in December. Instead each Warcrest keeps one small record a
  month, WarcrestDB.annals["2027-01"], worked out from what the guild
  already shares:

    guild  kills, deaths, raid nights, boss kills, first kills, events,
           achievements, loot, new members, battles won and lost, rep earned,
           rival guilds (our kills and theirs)
    p      each main's kills, deaths, raid nights, boss kills, rep,
           achievements, items won and battleground wins

  Like rep, a month only goes up: each number keeps the highest count seen,
  so it doesn't shrink when old records age out. The current month and the
  two before it are worked out again on login and every 10 minutes; older
  months stay as they are. Nothing new is sent to anyone.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local REFRESH = 600
local RECENT = 3           -- months worked out again: this one and the two before
local KEEP_MONTHS = 60     -- five years
local GUILD_FIELDS = { "kills", "deaths", "nights", "bosses", "events", "ach", "loot", "joined", "bwon", "blost", "rep", "active" }
local PLAYER_FIELDS = { "k", "d", "n", "b", "r", "a", "l", "w" }
ns.ANNAL_PLAYER_FIELDS = PLAYER_FIELDS

local version = 0
function ns.AnnalsVersion() return version end

local function mainName(name)
  if not name or name == "" then return nil end
  local main = ns.MainOf and ns.MainOf(name) or name
  return Ambiguate(main, "short")
end

-- Work out one month from the records there are now: { guild = {...}, p = { name = {...} } }.
function ns.ComputeMonth(fromT, toT)
  local g = { firsts = {}, rivals = {} }
  for _, f in ipairs(GUILD_FIELDS) do g[f] = 0 end
  local p = {}
  local function player(name)
    local m = mainName(name)
    if not m then return nil end
    local r = p[m]
    if not r then
      r = {}
      for _, f in ipairs(PLAYER_FIELDS) do r[f] = 0 end
      p[m] = r
    end
    return r
  end
  local function add(name, field, n)
    local r = player(name)
    if r then r[field] = r[field] + (n or 1) end
  end

  -- PvP: killing blows, and guild members killed by enemy players.
  for _, k in ipairs(ns.QueryKills and ns.QueryKills("all", fromT, toT) or {}) do
    g.kills = g.kills + 1
    local kb = ns.KillingBlow(k)
    if kb then add(kb, "k") end
  end
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and d.t >= fromT and d.t < toT then
      g.deaths = g.deaths + 1
      if d.who then add(d.who, "d") end
    end
  end
  -- Rival guilds: how each war went this month.
  for _, r in ipairs(ns.GuildWar and ns.GuildWar(fromT, toT) or {}) do
    if r.rival and r.kills + r.deaths > 0 then g.rivals[r.guild] = { k = r.kills, d = r.deaths } end
  end
  for _, b in ipairs(ns.Battles and ns.Battles() or {}) do
    if b.from >= fromT and b.from < toT then
      local res = ns.BattleResult(b)
      if res == "won" then g.bwon = g.bwon + 1 elseif res == "lost" then g.blost = g.blost + 1 end
    end
  end
  for _, e in ipairs(ns.LedgerEntries("BG")) do
    if e.t >= fromT and e.t < toT and tostring(e.won) == "1" then add(e.a, "w") end
  end

  -- Raids: nights held (and who came), bosses killed, first kills, loot.
  for _, s in ipairs(ns.LedgerEntries("RS")) do
    if s.t >= fromT and s.t < toT then g.nights = g.nights + 1 end
  end
  for _, mem in ipairs(ns.GetRoster()) do
    if not ns.MainOf or ns.Key(ns.MainOf(mem.name)) == ns.Key(mem.name) then
      local n = 0
      for _, t in ipairs(ns.RaidNightsAttended and ns.RaidNightsAttended(mem.name) or {}) do
        if t >= fromT and t < toT then n = n + 1 end
      end
      if n > 0 then add(mem.name, "n", n) end
    end
  end
  for _, k in ipairs(ns.BossKills and ns.BossKills(fromT, toT) or {}) do
    g.bosses = g.bosses + 1
    if k.first then g.firsts[#g.firsts + 1] = k.name or tostring(k.boss) end
    local seen = {}
    for _, n in ipairs(k.names or {}) do
      local m = mainName(n)
      if m and not seen[m] then seen[m] = true; add(m, "b") end
    end
  end
  for _, l in ipairs(ns.LootHistory and ns.LootHistory() or {}) do
    if l.t and l.t >= fromT and l.t < toT and l.winner then
      g.loot = g.loot + 1
      add(l.winner, "l")
    end
  end

  -- The guild: events held, achievements, new members, rep.
  for _, e in ipairs(ns.GuildEvents and ns.GuildEvents() or {}) do
    if e.start and e.start >= fromT and e.start < toT then g.events = g.events + 1 end
  end
  for _, a in ipairs(ns.GuildAchievements and ns.GuildAchievements() or {}) do
    if a.t >= fromT and a.t < toT then
      g.ach = g.ach + 1
      add(a.name, "a")
    end
  end
  local joinedFrom = (ns.db.buddiesFrom or 0) + 3600
  local dayFrom, dayTo = ns.RealmDays(fromT, toT)
  for _, mem in ipairs(ns.GetRoster()) do
    local since = ns.MemberSince and ns.MemberSince(mem.name)
    if since and since >= fromT and since < toT and since >= joinedFrom then g.joined = g.joined + 1 end
    local rep = ns.RepEarned and ns.RepEarned(Ambiguate(mem.name, "short"), dayFrom, dayTo) or 0
    if rep > 0 then
      g.rep = g.rep + rep
      add(mem.name, "r", rep)
    end
  end

  -- Drop players with nothing, and count who took part.
  for name, r in pairs(p) do
    local any = false
    for _, f in ipairs(PLAYER_FIELDS) do if r[f] > 0 then any = true end end
    if any then g.active = g.active + 1 else p[name] = nil end
  end
  return { guild = g, p = p }
end

-- Keep the higher of each number (a month only goes up).
local function merge(old, new)
  if not old then return new end
  local og, ng = old.guild, new.guild
  for _, f in ipairs(GUILD_FIELDS) do og[f] = math.max(og[f] or 0, ng[f] or 0) end
  local have = {}
  og.firsts = og.firsts or {}
  for _, n in ipairs(og.firsts) do have[n] = true end
  for _, n in ipairs(ng.firsts) do if not have[n] then og.firsts[#og.firsts + 1] = n end end
  og.rivals = og.rivals or {}
  for guild, r in pairs(ng.rivals) do
    local o = og.rivals[guild]
    og.rivals[guild] = { k = math.max(o and o.k or 0, r.k), d = math.max(o and o.d or 0, r.d) }
  end
  old.p = old.p or {}
  for name, r in pairs(new.p) do
    local o = old.p[name]
    if not o then old.p[name] = r
    else for _, f in ipairs(PLAYER_FIELDS) do o[f] = math.max(o[f] or 0, r[f] or 0) end end
  end
  return old
end

local function empty(m)
  local g = m.guild
  for _, f in ipairs(GUILD_FIELDS) do if (g[f] or 0) > 0 then return false end end
  return #g.firsts == 0
end

-- Something changed the Annals: caches start over, Renown checks its level.
function ns.AnnalsChanged()
  version = version + 1
  if ns.OnHistoryChanged then ns.OnHistoryChanged() end
  if ns.OnAnnalsChanged then ns.OnAnnalsChanged() end
end

local function refreshMonth(offset)
  ns.db.annals = ns.db.annals or {}
  local store = ns.db.annals
  local fromT, toT, _, key = ns.MonthRange(offset)
  local m = ns.ComputeMonth(fromT, toT)
  if store[key] or not empty(m) then
    store[key] = merge(store[key], m)
    store[key].from, store[key].to = fromT, toT
  end
end

-- Work out the recent months again and keep what's higher.
local refreshedAt
-- Worked out in the last minute? (The website code doesn't need it again.)
function ns.AnnalsFresh() return refreshedAt ~= nil and GetTime() - refreshedAt < 60 end

function ns.RefreshAnnals()
  if not (ns.db and IsInGuild()) then return end
  refreshedAt = GetTime()
  for offset = 0, -(RECENT - 1), -1 do refreshMonth(offset) end
  local store = ns.db.annals
  -- Forget months older than five years.
  local keys = {}
  for k in pairs(store) do keys[#keys + 1] = k end
  table.sort(keys)
  for i = 1, #keys - KEEP_MONTHS do store[keys[i]] = nil end
  ns.AnnalsChanged()
end

-- One month's record ("2027-01"), or nil.
function ns.Annal(key) return ns.db and ns.db.annals and ns.db.annals[key] end

-- Every month kept, oldest first: { key, ... }.
function ns.AnnalKeys()
  local keys = {}
  for k in pairs(ns.db and ns.db.annals or {}) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

-- Each player's numbers added up over months whose key is in [fromKey, toKey]:
-- name -> { k, d, n, b, r, a, l, w, months }. And the guild's totals.
function ns.AnnalsBetween(fromKey, toKey)
  local players, guild = {}, { firsts = {} }
  for _, f in ipairs(GUILD_FIELDS) do guild[f] = 0 end
  for _, key in ipairs(ns.AnnalKeys()) do
    if key >= fromKey and key <= toKey then
      local m = ns.db.annals[key]
      for _, f in ipairs(GUILD_FIELDS) do guild[f] = guild[f] + (m.guild[f] or 0) end
      for _, n in ipairs(m.guild.firsts or {}) do guild.firsts[#guild.firsts + 1] = n end
      for name, r in pairs(m.p or {}) do
        local t = players[name]
        if not t then
          t = { months = 0 }
          for _, f in ipairs(PLAYER_FIELDS) do t[f] = 0 end
          players[name] = t
        end
        t.months = t.months + 1
        for _, f in ipairs(PLAYER_FIELDS) do t[f] = t[f] + (r[f] or 0) end
      end
    end
  end
  -- Players who took part, each once (not once a month).
  local n = 0
  for _ in pairs(players) do n = n + 1 end
  guild.active = n
  return players, guild
end

-- The month key ("2027-01") a time falls in, on the realm's calendar.
function ns.MonthKeyOf(t)
  for offset = 0, -KEEP_MONTHS, -1 do
    local fromT, toT, _, key = ns.MonthRange(offset)
    if t >= fromT and t < toT then return key end
    if t >= toT then break end
  end
  return date("%Y-%m", t)
end

-- A month's name from its key: "January 2027".
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September",
  "October", "November", "December" }
ns.MONTH_FULL = MONTHS
function ns.MonthName(key, withYear)
  local y, m = key:match("^(%d+)%-(%d+)$")
  local name = ns.T(MONTHS[tonumber(m)] or "")
  return withYear == false and name or (name .. " " .. y)
end

-- The top player of a field: name, count (or nil).
function ns.AnnalTop(players, field)
  local best, n = nil, 0
  for name, r in pairs(players) do
    local v = r[field] or 0
    if v > n or (v == n and v > 0 and best and name < best) then best, n = name, v end
  end
  return best, n
end

-- Players ranked by a field, most first: { { name, n } }, those with any.
function ns.AnnalRanking(players, field, max)
  local out = {}
  for name, r in pairs(players) do
    if (r[field] or 0) > 0 then out[#out + 1] = { name = name, n = r[field] } end
  end
  table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
  if max then for i = #out, max + 1, -1 do out[i] = nil end end
  return out
end

-- In the background: one month at a time, a few seconds apart, never in combat
-- (a big guild's month takes a moment to work out).
local busy = false
function ns.RefreshAnnalsSlowly()
  if busy or not (ns.db and IsInGuild()) then return end
  if InCombatLockdown() then C_Timer.After(30, ns.RefreshAnnalsSlowly) return end
  busy = true
  local offset = 0
  local function step()
    if InCombatLockdown() then C_Timer.After(10, step) return end
    refreshMonth(offset)
    offset = offset - 1
    if offset > -RECENT then C_Timer.After(3, step) return end
    busy = false
    local store = ns.db.annals
    local keys = {}
    for k in pairs(store) do keys[#keys + 1] = k end
    table.sort(keys)
    for i = 1, #keys - KEEP_MONTHS do store[keys[i]] = nil end
    ns.AnnalsChanged()
  end
  step()
end

table.insert(ns.OnGuildReady, function()
  C_Timer.After(20, ns.RefreshAnnalsSlowly)
  if not ns.annalsTicker then ns.annalsTicker = C_Timer.NewTicker(REFRESH, ns.RefreshAnnalsSlowly) end
end)
ns.OnEvent("PLAYER_LOGOUT", function() pcall(ns.RefreshAnnals) end)
