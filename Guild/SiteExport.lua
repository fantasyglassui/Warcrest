--[[
  Warcrest
  The Warcrest website: an export code with the guild's roster, DKP, rep,
  titles, raid attendance, raids with their sign-ups and soft reserves, who is
  saved to which raid, loot won, the guild bank, events, PvP kills and deaths, battles and recent
  achievements, and (6.5) the monthly Annals, guild wars, renown and the season, for the site. /wc export shows it to copy and paste
  on the site's Upload page.

  The same code is kept in Warcrest's saved data when you log out
  (WarcrestDB.siteExport), so the Warcrest companion app can upload it for
  you after you've left the game. Warcrest itself never goes online: the
  game doesn't let add-ons, and the code only leaves your computer when you
  paste it or the companion app (if you run it) uploads it.

  Format: "WCX1:" then base64 of a JSON object. Lists are kept short (the
  newest first) so the code stays a size the game's text box can hold.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

ns.EXPORT_PREFIX = "WCX1:"
local DAYS_PVP, MAX_KILLS, MAX_DEATHS = 30, 300, 200
local DAYS_ACH, MAX_ACH = 90, 300
local MAX_LOOT, MAX_BANK_ITEMS = 300, 300

------------------------------------------------------------------------
-- JSON
------------------------------------------------------------------------
local function isArray(t)
  local n = 0
  for k in pairs(t) do
    if type(k) ~= "number" then return false end
    n = n + 1
  end
  return n == #t
end

local ESC = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local function str(s)
  s = s:gsub('[%c"\\]', function(c) return ESC[c] or ("\\u%04x"):format(c:byte()) end)
  return '"' .. s .. '"'
end

local function encode(v, out)
  local t = type(v)
  if t == "table" then
    if next(v) == nil then out[#out + 1] = isArray(v) and "[]" or "{}" return end
    if isArray(v) then
      out[#out + 1] = "["
      for i, x in ipairs(v) do
        if i > 1 then out[#out + 1] = "," end
        encode(x, out)
      end
      out[#out + 1] = "]"
    else
      out[#out + 1] = "{"
      local keys = {}
      for k in pairs(v) do keys[#keys + 1] = tostring(k) end
      table.sort(keys)
      for i, k in ipairs(keys) do
        if i > 1 then out[#out + 1] = "," end
        out[#out + 1] = str(k) .. ":"
        local x = v[k]
        if x == nil then x = v[tonumber(k)] end
        encode(x, out)
      end
      out[#out + 1] = "}"
    end
  elseif t == "string" then out[#out + 1] = str(v)
  elseif t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = "0"
    elseif v == math.floor(v) then out[#out + 1] = ("%d"):format(v)
    else out[#out + 1] = ("%.3f"):format(v) end
  elseif t == "boolean" then out[#out + 1] = v and "true" or "false"
  else out[#out + 1] = "null" end
end

function ns.ToJSON(v)
  local out = {}
  encode(v, out)
  return table.concat(out)
end

------------------------------------------------------------------------
-- base64 (no bit library needed)
------------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
function ns.Base64(s)
  local out, n = {}, #s
  for i = 1, n, 3 do
    local a, b, c = s:byte(i, i + 2)
    local x = a * 65536 + (b or 0) * 256 + (c or 0)
    local c1 = math.floor(x / 262144) % 64
    local c2 = math.floor(x / 4096) % 64
    local c3 = math.floor(x / 64) % 64
    local c4 = x % 64
    out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1)
      .. (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "=")
  end
  return table.concat(out)
end

------------------------------------------------------------------------
-- What goes in
------------------------------------------------------------------------
local function short(n) return n and Ambiguate(n, "short") or "" end

local DAYS_ATT = 30

-- Raid nights held in the last 30 days (sessions started), and when.
local function nightsSince(since)
  local n = 0
  for _, st in ipairs(ns.LedgerEntries and ns.LedgerEntries("RS") or {}) do
    if st.t >= since then n = n + 1 end
  end
  return n
end

local function roster(now)
  local out = {}
  local balances = ns.DKPBalances and ns.DKPBalances() or {}
  for _, m in ipairs(ns.GetRoster()) do
    local s = short(m.name)
    local rep, _, rank = 0, nil, nil
    if ns.Rep then rep, _, rank = ns.Rep(s) end
    local title = ns.TitleOf and ns.TitleOf(s)
    local b = balances[ns.Key(m.name)]
    out[#out + 1] = {
      name = s, surname = ns.Surname and ns.Surname(m.name) or nil,
      class = m.classFile or "", level = m.level or 0, rank = m.rankName or "", rankIndex = m.rankIndex or 0,
      online = m.online and true or false, offlineDays = math.floor((m.offlineDays or 0) * 10) / 10,
      main = ns.MainOf and short(ns.MainOf(m.name)) or s,
      dkp = b and b.dkp or 0, rep = rep or 0, repRank = rank and ns.REP_RANKS[rank] and ns.REP_RANKS[rank].name or "",
      title = title or nil, since = ns.MemberSince and ns.MemberSince(m.name) or nil,
    }
    -- Raid nights they (or their main) were at in the last 30 days, and the last one.
    if ns.RaidNightsAttended then
      local n, last = 0, nil
      for _, t in ipairs(ns.RaidNightsAttended(m.name)) do
        if t >= now - DAYS_ATT * 86400 then n = n + 1 end
        if not last or t > last then last = t end
      end
      out[#out].nights30, out[#out].lastRaid = n, last
    end
  end
  return out
end

local function kills(since)
  local out = {}
  local log = ns.db.killLog or {}
  for i = #log, 1, -1 do
    local k = log[i]
    if #out >= MAX_KILLS or k.t < since then break end
    if not ns.KillHidden(k) then
      local killers = {}
      for j, n in ipairs(k.killers or {}) do killers[j] = short(n) end
      out[#out + 1] = { t = k.t, victim = k.victim, killers = killers, killingBlow = short(ns.KillingBlow(k)),
        zone = k.zone or "", kind = k.kind, level = k.level, guild = k.vg }
    end
  end
  return out
end

local function deaths(since)
  local out = {}
  local log = ns.db.deathLog or {}
  for i = #log, 1, -1 do
    local d = log[i]
    if #out >= MAX_DEATHS or d.t < since then break end
    out[#out + 1] = { t = d.t, who = short(d.who), kind = d.kind, sub = d.sub, killer = d.killer, zone = d.zone or "" }
  end
  return out
end

local function raids()
  local out = {}
  for _, e in ipairs(ns.RaidEvents and ns.RaidEvents() or {}) do
    local signups = {}
    for _, s in ipairs((ns.Signups(e.id))) do
      -- (Ones that came from the website are the website's already.)
      if not s.web then signups[#signups + 1] = { name = short(s.name), status = s.status, role = s.role } end
    end
    -- The raid's soft reserves, when an officer turned it on.
    local per, reserves = ns.SoftReserveLimit and ns.SoftReserveLimit(e.id) or 0, {}
    if per > 0 then
      for _, it in ipairs(ns.SoftReserves(e.id).items) do
        for _, who in ipairs(it.who) do reserves[#reserves + 1] = { name = who, item = it.name, id = it.id } end
      end
    end
    out[#out + 1] = { id = e.id, title = e.title or "", start = e.start, notes = e.notes or "", by = short(e.a),
      signups = signups, srPer = per > 0 and per or nil, reserves = per > 0 and reserves or nil }
  end
  return out
end

-- Who is saved to which raid this week, from what guildmates' Warcrest shared.
local function lockouts()
  local out = {}
  if not ns.GuildLockouts then return out end
  local rows = ns.GuildLockouts()
  for _, r in ipairs(rows) do
    for key, l in pairs(r.by) do
      local name = ns.LockoutRaidName(key)
      out[#out + 1] = { name = r.name, raid = key, raidName = name, id = l.id, done = l.done, total = l.total, reset = l.reset }
    end
  end
  table.sort(out, function(a, b) if a.raid ~= b.raid then return a.raid < b.raid end return a.name < b.name end)
  return out
end

local function events()
  local out = {}
  for _, e in ipairs(ns.GuildEvents and ns.GuildEvents() or {}) do
    local going = {}
    for _, s in ipairs(ns.EventSignups and ns.EventSignups(e.id) or {}) do
      going[#going + 1] = { name = short(s.name), status = s.status }
    end
    out[#out + 1] = { id = e.id, title = e.title or "", start = e.start, type = e.etype or "other",
      mins = tonumber(e.mins) or 120, notes = e.notes or "", by = short(e.a), going = going }
  end
  return out
end

local function achievements(since)
  local out = {}
  for _, a in ipairs(ns.GuildAchievements and ns.GuildAchievements() or {}) do
    if #out >= MAX_ACH or a.t < since then break end
    local def = ns.Achievement(a.id)
    out[#out + 1] = { t = a.t, name = short(a.name), id = a.id, achievement = def and def.name or a.id,
      title = def and def.title or nil }
  end
  return out
end

local function battles(since)
  local out = {}
  for _, b in ipairs(ns.Battles and ns.Battles() or {}) do
    if b.from < since then break end
    out[#out + 1] = { from = b.from, to = b.to, zone = b.zone, ourKills = b.ourKills, theirKills = b.theirKills,
      result = ns.BattleResult(b), top = b.top and b.top.name or nil, guilds = ns.BattleGuilds(b) }
  end
  return out
end

-- Items won this DKP season, newest first: for each character's page on the site.
local function loot()
  local out = {}
  for _, l in ipairs(ns.LootHistory and ns.LootHistory() or {}) do
    if #out >= MAX_LOOT then break end
    local id = tonumber((ns.ItemID(l.item)))
    local name = l.item:match("|h%[(.-)%]|h") or l.item:match("%[(.-)%]") or l.item
    out[#out + 1] = { t = l.t, name = short(l.winner), item = name, id = id, dkp = l.amount, raid = l.raid,
      how = l.council and "council" or l.roll and "roll" or "dkp" }
  end
  return out
end

-- What's in the guild bank (the tabs everyone can see), the gold and open requests.
local function bank()
  if not ns.BankForExport then return nil end
  local b = ns.BankForExport()
  if not b.money and #b.tabs == 0 then return nil end
  local left = MAX_BANK_ITEMS
  for _, tab in ipairs(b.tabs) do
    local keep = {}
    for _, it in ipairs(tab.items) do
      if left <= 0 then break end
      keep[#keep + 1] = it
      left = left - 1
    end
    tab.items = keep
  end
  return b
end

-- 6.5: the last 13 months of the Annals (numbers of 0 left out), for Wrapped,
-- the Chronicle, Seasons and Renown on the site.
local MAX_MONTHS = 13
local function annals()
  local keys = ns.AnnalKeys and ns.AnnalKeys() or {}
  local out = {}
  for i = math.max(1, #keys - MAX_MONTHS + 1), #keys do
    local m = ns.Annal(keys[i])
    local g = {}
    for k, v in pairs(m.guild) do
      if type(v) == "number" and v > 0 then g[k] = v end
    end
    if #(m.guild.firsts or {}) > 0 then g.firsts = m.guild.firsts end
    local rivals = {}
    for guild, r in pairs(m.guild.rivals or {}) do rivals[#rivals + 1] = { guild = guild, k = r.k or 0, d = r.d or 0 } end
    if #rivals > 0 then g.rivals = rivals end
    local p = {}
    for name, r in pairs(m.p or {}) do
      local row = {}
      for _, f in ipairs(ns.ANNAL_PLAYER_FIELDS) do if (r[f] or 0) > 0 then row[f] = r[f] end end
      if next(row) then p[name] = row end
    end
    out[#out + 1] = { key = keys[i], guild = g, p = next(p) and p or nil }
  end
  return out
end

local function wars()
  local out = {}
  for _, w in ipairs(ns.CampaignSummaries and ns.CampaignSummaries(10) or {}) do
    local function top(list)
      local t = {}
      for i = 1, math.min(5, #list) do t[i] = { name = list[i].name, n = list[i].n } end
      return t
    end
    out[#out + 1] = { guild = w.guild, from = w.from, to = w.to, days = w.days, by = w.by, us = w.us, them = w.them,
      result = w.result, top = top(w.top), theirTop = top(w.theirTop) }
  end
  return out
end

local function renown()
  if not ns.Renown then return nil end
  local r = ns.Renown()
  return { points = r.points, level = r.level, into = r.into, need = r.need, epithet = ns.RenownEpithet() }
end

local function season()
  if not ns.SeasonInfo then return nil end
  local s = ns.SeasonInfo(0)
  return { n = s.n, label = s.label, from = s.from, to = s.to }
end

-- Everything the site shows, as a table.
function ns.SiteExportData()
  local now = GetServerTime()
  if ns.RefreshAnnals and not ns.AnnalsFresh() then pcall(ns.RefreshAnnals) end -- this month as it is now
  return {
    v = 1, addon = ns.version or "", t = now,
    guild = ns.GuildName and ns.GuildName() or (GetGuildInfo("player")) or "",
    realm = GetNormalizedRealmName and GetNormalizedRealmName() or "",
    by = short(UnitName("player")),
    roster = roster(now),
    nights30 = nightsSince(now - DAYS_ATT * 86400),
    lockouts = lockouts(),
    kills = kills(now - DAYS_PVP * 86400),
    deaths = deaths(now - DAYS_PVP * 86400),
    battles = battles(now - DAYS_PVP * 86400),
    raids = raids(),
    events = events(),
    achievements = achievements(now - DAYS_ACH * 86400),
    loot = loot(),
    bank = bank(),
    talents = ns.TalentsForExport and ns.TalentsForExport() or nil,
    annals = annals(), wars = wars(), renown = renown(), season = season(), -- 6.5
  }
end

function ns.SiteExportCode()
  return ns.EXPORT_PREFIX .. ns.Base64(ns.ToJSON(ns.SiteExportData()))
end

-- /wc export: the code in a box to copy.
function ns.ShowSiteExport()
  if not IsInGuild() then ns.Say(ns.T("You need to be in a guild to export for the website.")) return end
  local code = ns.SiteExportCode()
  if ns.ShowRecapCopy then
    ns.ShowRecapCopy(code, "Export for the website", "Click the box, press Ctrl+C, then paste it on the Warcrest site's Upload page.")
  end
  ns.Say(ns.TF("Website export ready (%d KB). Paste it on the Warcrest site's Upload page.", math.ceil(#code / 1024)))
  return code
end

-- Kept in saved data at logout, for the companion app (unless turned off).
ns.OnEvent("PLAYER_LOGOUT", function()
  if not ns.db or ns.db.siteExportOnLogout == false or not IsInGuild() then return end
  local ok, code = pcall(ns.SiteExportCode)
  if ok then ns.db.siteExport, ns.db.siteExportAt = code, GetServerTime() end
end)
