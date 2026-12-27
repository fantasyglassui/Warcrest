--[[
  Warcrest
  The 6.0 achievements' counting. Guild/Achievements.lua asks here for any
  stat it doesn't count itself (ns.ExtraStatTimes). Most come from the
  guild's shared history: contests, battlegrounds, pulls, raid nights,
  sign-ups, the DKP record, wishlists, tactic cards, quotes and polls, and
  the kill and death logs.

  A few can only be seen by your own game, so your Warcrest counts them for
  you (kept per character, never sent): a killing blow below 10% health, a
  kill on an enemy 5+ levels above you, being first to say hi to a new
  member, passing on free rolls, posting dungeon groups, being online with
  40+ guildmates, and the days you log in. Once one of them earns an
  achievement, it's recorded with the guild like any other, so everyone sees it.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local DAY = 86400
local LATE = 300              -- seconds after the start that count as late
local HOLIDAYS = { ["01-01"] = true, ["02-14"] = true, ["06-21"] = true, ["10-31"] = true, ["12-25"] = true, ["12-31"] = true }

------------------------------------------------------------------------
-- What your own game counts
------------------------------------------------------------------------
local LOCAL = { lastStand = true, underdog = true, greeted = true, passed = true, groupsPosted = true,
  fullHouse = true, loginDays = true }
local localVersion = 0

local function mine()
  ns.db.myStats = type(ns.db.myStats) == "table" and ns.db.myStats or {}
  local k = ns.Key(UnitName("player") or "")
  ns.db.myStats[k] = ns.db.myStats[k] or {}
  return ns.db.myStats[k]
end

-- Count one for a stat of yours, now (or at t).
function ns.NoteMyStat(stat, t)
  if not ns.db then return end
  local s = mine()
  s[stat] = s[stat] or {}
  table.insert(s[stat], t or GetServerTime())
  localVersion = localVersion + 1
  if ns.OnHistoryChanged then ns.OnHistoryChanged() end
end

local function noteOnce(stat)
  local s = mine()
  if not (s[stat] and s[stat][1]) then ns.NoteMyStat(stat) end
end

-- The days you log in (once a day).
local function noteLoginDay()
  local s = mine()
  local today = date("%Y-%m-%d")
  if s.lastLoginDay == today then return end
  s.lastLoginDay = today
  ns.NoteMyStat("loginDays")
end

ns.OnEvent("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
  if isLogin or isReload then noteLoginDay() end
end)

-- 40 or more guildmates online at once.
ns.OnEvent("GUILD_ROSTER_UPDATE", function()
  local n = 0
  for _, m in ipairs(ns.GetRoster()) do if m.online then n = n + 1 end end
  if n >= 41 then noteOnce("fullHouse") end -- 40 others, and you
end)

-- First to say hi: the first guild chat line after someone joins, if it's yours.
local joinPattern, waiting
ns.OnEvent("CHAT_MSG_SYSTEM", function(msg)
  msg = ns.Usable(msg)
  if type(msg) ~= "string" then return end
  joinPattern = joinPattern or (ERR_GUILD_JOIN_S and ns.FormatToPattern(ERR_GUILD_JOIN_S))
  local who = joinPattern and msg:match(joinPattern)
  if who and not ns.IsMe(who) then waiting = { who = ns.Key(who), t = GetTime() } end
  -- Passing on a free roll.
  local passed = LOOT_ROLL_PASSED_SELF and ns.FormatToPattern(LOOT_ROLL_PASSED_SELF)
  if passed and msg:match(passed) then ns.NoteMyStat("passed") end
end)

ns.OnEvent("CHAT_MSG_LOOT", function(msg)
  msg = ns.Usable(msg)
  if type(msg) ~= "string" then return end
  local passed = LOOT_ROLL_PASSED_SELF and ns.FormatToPattern(LOOT_ROLL_PASSED_SELF)
  if passed and msg:match(passed) then ns.NoteMyStat("passed") end
end)

ns.OnEvent("CHAT_MSG_GUILD", function(_, sender)
  sender = ns.Usable(sender)
  if not waiting or type(sender) ~= "string" then return end
  if GetTime() - waiting.t > 600 then waiting = nil return end
  if ns.Key(sender) == waiting.who then return end -- the new member themselves
  if ns.IsMe(sender) then ns.NoteMyStat("greeted") end
  waiting = nil
end)

-- Dungeon groups you post.
ns.OnLoad(function()
  local post = ns.PostGroup
  if post then
    ns.PostGroup = function(...)
      local ok = post(...)
      if ok then ns.NoteMyStat("groupsPosted") end
      return ok
    end
  end
end)

------------------------------------------------------------------------
-- From the guild's history: built once per change
------------------------------------------------------------------------
local index, stamp

local function push(t, k, v)
  t[k] = t[k] or {}
  table.insert(t[k], v)
end

local function finish(ix)
  for _, byKey in pairs(ix) do
    for _, list in pairs(byKey) do table.sort(list) end
  end
  return ix
end

local function contests(ix)
  local now = GetServerTime()
  for _, c in ipairs(ns.Contests and ns.Contests() or {}) do
    if c.to <= now then
      local standings = ns.ContestStandings(c)
      local top = standings[1]
      if top and top.n > 0 and not (standings[2] and standings[2].n == top.n) then
        push(ix[c.kind == "fish" and "derbyWin" or "killContestWin"], ns.Key(top.name), c.to)
      end
      if c.kind == "fish" then
        for _, s in ipairs(standings) do
          if s.n >= 50 then push(ix.derby50, ns.Key(s.name), c.to) end
        end
      end
    end
  end
  for _, e in ipairs(ns.LedgerEntries("CT")) do push(ix.contestsStarted, ns.Key(e.a), e.t) end
end

local function battlegrounds(ix)
  local maps = {}
  for _, e in ipairs(ns.LedgerEntries("BG")) do
    local k = ns.Key(e.a)
    push(ix.bgGames, k, e.t)
    local won = e.won == "1"
    if (tonumber(e.kb) or 0) >= 10 then push(ix.bgKb10, k, e.t) end
    if won and (tonumber(e.deaths) or 0) == 0 then push(ix.bgClean, k, e.t) end
    if (tonumber(e.heal) or 0) >= 100000 then push(ix.bgHeal, k, e.t) end
    if won and e.map then
      maps[k] = maps[k] or {}
      if not maps[k][e.map] then maps[k][e.map] = true; push(ix.bgMaps, k, e.t) end
    end
  end
end

local function pvp(ix)
  -- Deaths: each member's, by enemy, oldest first.
  local deaths, byDay = {}, {}
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and d.killer and d.killer ~= "" then
      local who, enemy = ns.Key(d.who or ""), ns.Key(d.killer)
      deaths[who] = deaths[who] or {}
      push(deaths[who], enemy, d.t)
      local day = who .. date("%Y-%m-%d", d.t)
      byDay[day] = true
      local same = day .. "\0" .. enemy
      byDay[same] = (tonumber(byDay[same]) or 0) + 1
      if byDay[same] == 5 then push(ix.sameKiller5, who, d.t) end
    end
  end
  local log, src = {}, ns.db.killLog or {}
  for i = #src, 1, -1 do log[#log + 1] = src[i] end
  table.sort(log, function(a, b) return a.t < b.t end)
  local zone, killDays, assistDays = {}, {}, {}
  for _, k in ipairs(log) do
    if not ns.KillHidden(k) then
      local kb = ns.KillingBlow(k)
      if kb then
        local me, enemy = ns.Key(kb), ns.Key(k.victim)
        -- Your killer, killed back within a minute.
        local theirs = deaths[me] and deaths[me][enemy]
        if theirs then
          for _, t in ipairs(theirs) do
            if t <= k.t and k.t - t <= 60 then push(ix.payback60, me, k.t) break end
          end
        end
        local z = (k.zone or "") ~= "" and (me .. "\0" .. k.zone) or nil
        if z then
          zone[z] = (zone[z] or 0) + 1
          if zone[z] == 100 then push(ix.zone100, me, k.t) end
        end
        local day = date("%Y-%m-%d", k.t)
        killDays[me] = killDays[me] or {}
        killDays[me][day] = killDays[me][day] or k.t
        if not byDay[me .. day] then push(ix.cleanKills, me, k.t) end
      end
      for _, a in ipairs(ns.Assists(k)) do
        local ak, day = ns.Key(a), date("%Y-%m-%d", k.t)
        local d = ak .. day
        assistDays[d] = (assistDays[d] or 0) + 1
        if assistDays[d] == 25 then push(ix.assistDay25, ak, k.t) end
      end
    end
  end
  -- Killing blows on 7 days in a row.
  for me, days in pairs(killDays) do
    local list = {}
    for day, t in pairs(days) do list[#list + 1] = { day = day, t = t } end
    table.sort(list, function(a, b) return a.t < b.t end)
    local run, prevDay = 0, nil
    for _, d in ipairs(list) do
      local y, m, dd = d.day:match("(%d+)-(%d+)-(%d+)")
      local n = math.floor(time({ year = tonumber(y), month = tonumber(m), day = tonumber(dd), hour = 12 }) / DAY)
      run = (prevDay and n == prevDay + 1) and run + 1 or 1
      prevDay = n
      if run == 7 then push(ix.killDays7, me, d.t) end
    end
  end
end

-- Raid nights: who came when, and the pulls in each.
local function raids(ix)
  local nights = ns.RaidNights and ns.RaidNights() or {}
  table.sort(nights, function(a, b) return a.from < b.from end)
  local pulls = {}
  for _, e in ipairs(ns.LedgerEntries("BP")) do pulls[#pulls + 1] = e end
  table.sort(pulls, function(a, b) return a.t < b.t end)
  local firstOfTitle, years, lateRun, standbyIn = {}, {}, {}, {}
  for _, e in ipairs(ns.LedgerEntries("AT")) do
    if e.how == "standby" then
      for name in (e.names or ""):gmatch("[^,]+") do
        push(standbyIn, e.ref, { k = ns.Key(ns.MainOf and ns.MainOf(name) or name), t = e.t })
      end
    end
  end
  for _, n in ipairs(nights) do
    local s = n.session
    -- When each member first came.
    local came = {}
    for _, e in ipairs(ns.LedgerEntries("AT")) do
      if e.ref == s.id and e.how ~= "standby" then
        for name in (e.names or ""):gmatch("[^,]+") do
          local k = ns.Key(ns.MainOf and ns.MainOf(name) or name)
          if not came[k] or e.t < came[k] then came[k] = e.t end
        end
      end
    end
    -- The night's pulls: first tries, wipes before each kill, wipes in all.
    local tries, wipesOn, firstTry, longKill, wipes = {}, {}, 0, false, 0
    local last = {}
    for _, p in ipairs(pulls) do
      if p.t >= n.from and p.t <= n.to + 60 then
        local b = p.enc or ""
        if not (last[b] and p.t - last[b] <= 60) then
          last[b] = p.t
          tries[b] = (tries[b] or 0) + 1
          if p.ok == "1" then
            if tries[b] == 1 then firstTry = firstTry + 1 end
            if (wipesOn[b] or 0) >= 10 then longKill = true end
          else
            wipesOn[b] = (wipesOn[b] or 0) + 1
            wipes = wipes + 1
          end
        end
      end
    end
    local title = n.title or ""
    local opening = not firstOfTitle[title]
    firstOfTitle[title] = true
    local hours = (n.to - n.from) / 3600
    local endHour = tonumber(date("%H", n.to))
    for k, t in pairs(came) do
      for _ = 1, firstTry do push(ix.firstPull, k, n.from) end
      if longKill then push(ix.neverGaveUp, k, n.from) end
      if wipes >= 25 then push(ix.ironStomach, k, n.from) end
      if hours >= 4 and not n.live then push(ix.marathon, k, n.from) end
      if not n.live and endHour < 6 then push(ix.nightShift, k, n.from) end
      local late = t - n.from > LATE
      push(late and ix.late or ix.onTime, k, n.from)
      lateRun[k] = late and (lateRun[k] or 0) + 1 or 0
      if lateRun[k] == 5 then push(ix.lateRun5, k, n.from) end
      if opening then push(ix.openingNight, k, n.from) end
      local y = date("%Y", n.from)
      years[k] = years[k] or {}
      if not years[k][y] then years[k][y] = true; push(ix.raidYears, k, n.from) end
    end
    -- Off the bench and into a boss kill the same night.
    for _, sb in ipairs(standbyIn[s.id] or {}) do
      for _, p in ipairs(pulls) do
        if p.ok == "1" and p.t > sb.t and p.t <= n.to + 60 and came[sb.k] then
          push(ix.benchToBoss, sb.k, p.t)
          break
        end
      end
    end
    -- Said yes, and came: 8 raids in a row.
    if s.ref and s.ref ~= "" then
      local _, byKey = ns.Signups(s.ref)
      for _, su in pairs(byKey or {}) do
        local k = ns.Key(ns.MainOf and ns.MainOf(su.name) or su.name)
        if su.status == "accept" then
          ix._kept[k] = came[k] and ((ix._kept[k] or 0) + 1) or 0
          if ix._kept[k] == 8 then push(ix.keptWord, k, n.from) end
        end
      end
    end
  end
  -- Sign-ups: answered within an hour of the raid being posted, and roles.
  local posted = {}
  for _, e in ipairs(ns.LedgerEntries("EV")) do posted[e.id] = e.t end
  local answered, roles = {}, {}
  for _, e in ipairs(ns.LedgerEntries("SU")) do
    local k = ns.Key(e.a)
    local tag = k .. "\0" .. (e.ref or "")
    if not answered[tag] then
      answered[tag] = true
      if posted[e.ref] and e.t - posted[e.ref] <= 3600 then push(ix.quickAnswer, k, e.t) end
      if e.status == "accept" and (e.role == "tank" or e.role == "healer" or e.role == "dps") then
        roles[k] = roles[k] or {}
        roles[k][e.role] = (roles[k][e.role] or 0) + 1
        local tens = 0
        for _, n in pairs(roles[k]) do if n >= 10 then tens = tens + 1 end end
        if tens == 2 and not roles[k].done then roles[k].done = true; push(ix.twoRoles, k, e.t) end
      end
    end
  end
  -- Tactic cards written (officers), and the words: cards, quotes and polls.
  local cards = {}
  for _, e in ipairs(ns.LedgerEntries("BT")) do
    local tag = ns.Key(e.a) .. "\0" .. (e.enc or ""):lower()
    if (e.text or "") ~= "" and not cards[tag] then
      cards[tag] = true
      push(ix.tactics, ns.Key(e.a), e.t)
      push(ix.words, ns.Key(e.a), e.t)
    end
  end
  for _, e in ipairs(ns.LedgerEntries("QT")) do
    if (e.ref or "") == "" and (e.text or "") ~= "" then push(ix.words, ns.Key(e.a), e.t) end
  end
  for _, e in ipairs(ns.LedgerEntries("PO")) do push(ix.words, ns.Key(e.a), e.t) end
end

local function loot(ix)
  -- Auctions won below what the item usually went for (its earlier sales' middle price).
  local history = ns.LootHistory()
  local prices = {}
  for i = #history, 1, -1 do -- oldest first
    local l = history[i]
    local id = ns.ItemID(l.item)
    if id and not l.roll and not l.council then
      local before = prices[id]
      if before and #before > 0 then
        local sorted = {}
        for j, p in ipairs(before) do sorted[j] = p end
        table.sort(sorted)
        local mid = sorted[math.ceil(#sorted / 2)]
        if (l.amount or 0) < mid then push(ix.bargain, ns.Key(l.winner), l.t) end
      end
      prices[id] = prices[id] or {}
      table.insert(prices[id], l.amount or 0)
    end
  end
  -- Wishlist items won 60 days or more after they were wished for.
  local won = {}
  for _, l in ipairs(history) do
    local id = ns.ItemID(l.item)
    if id then
      local k = ns.Key(l.winner)
      won[k] = won[k] or {}
      won[k][id] = math.min(won[k][id] or math.huge, l.t)
    end
  end
  for _, e in ipairs(ns.LedgerEntries("WL")) do
    local k = ns.Key(e.a)
    local t = won[k] and won[k][e.item]
    if t and t ~= math.huge and t - e.t >= 60 * DAY then push(ix.patience, k, t) end
  end
  -- DKP: earned over all time, and spending down to nothing.
  local entries = {}
  for _, e in ipairs(ns.LedgerEntries("DK")) do entries[#entries + 1] = e end
  table.sort(entries, function(a, b) return a.t < b.t end)
  local earned, balance = {}, {}
  for _, e in ipairs(entries) do
    local amount = tonumber(e.amount) or 0
    for name in (e.names or ""):gmatch("[^,]+") do
      local k = ns.Key(ns.MainOf and ns.MainOf(name) or name)
      local before = balance[k] or 0
      balance[k] = before + amount
      if amount > 0 then
        local was = earned[k] or 0
        earned[k] = was + amount
        if was < 10000 and earned[k] >= 10000 then push(ix.dkp10k, k, e.t) end
      elseif amount < 0 and before > 0 and balance[k] <= 0 and (e.reason or ""):find("^Won") then
        push(ix.allIn, k, e.t)
      end
    end
  end
end

local function guild(ix)
  for _, e in ipairs(ns.LedgerEntries("MG")) do
    if e.state == "on" then push(ix.generous, ns.Key(e.a), e.t) end
  end
  -- Accepting the guild rules, and a buddy's new member doing it in their first week.
  local rules = ns.GuildText and ns.GuildText("rules")
  local accepted = {}
  if rules then
    for _, e in ipairs(ns.LedgerEntries("RU")) do
      if e.ref == rules.id then
        local k = ns.Key(e.a)
        if not accepted[k] then accepted[k] = e.t; push(ix.rules, k, e.t) end
      end
    end
  end
  local taken = {}
  for _, e in ipairs(ns.LedgerEntries("BY")) do
    local newbie = ns.Key(e.who or "")
    if not taken[newbie] then
      taken[newbie] = true
      local t = accepted[newbie]
      if t and t - e.t <= 7 * DAY then push(ix.welcomeHome, ns.Key(e.a), t) end
    end
  end
  -- Guild events on holidays (each holiday once).
  local seen = {}
  for _, ev in ipairs(ns.AllGuildEvents and ns.AllGuildEvents() or {}) do
    local day = date("%m-%d", ev.start)
    if ev.start <= time() and HOLIDAYS[day] then
      for k in pairs(ns.EventAttended(ev.id) or {}) do
        seen[k] = seen[k] or {}
        if not seen[k][day] then seen[k][day] = true; push(ix.holidays, k, ev.start) end
      end
    end
  end
  -- Years in the guild: from the first time Warcrest saw you in it.
  local first = ns.db.firstSeen or {}
  local now = GetServerTime()
  for k, t in pairs(first) do
    if now - t >= 365 * DAY then push(ix.year1, k, t + 365 * DAY) end
    if now - t >= 5 * 365 * DAY then push(ix.year5, k, t + 5 * 365 * DAY) end
  end
end

-- Remember when each member was first seen in the guild (for anniversaries).
ns.OnEvent("GUILD_ROSTER_UPDATE", function()
  ns.db.firstSeen = type(ns.db.firstSeen) == "table" and ns.db.firstSeen or {}
  local now = GetServerTime()
  for _, m in ipairs(ns.GetRoster()) do
    local k = ns.Key(Ambiguate(m.name, "short"))
    if not ns.db.firstSeen[k] then ns.db.firstSeen[k] = now end
  end
end)

local BY_MAIN = { firstPull = true, neverGaveUp = true, ironStomach = true, marathon = true, nightShift = true,
  late = true, onTime = true, lateRun5 = true, openingNight = true, raidYears = true, dkp10k = true, allIn = true,
  benchToBoss = true, keptWord = true }

local STATS = { "derbyWin", "derby50", "killContestWin", "contestsStarted", "bgGames", "bgKb10", "bgClean", "bgHeal",
  "bgMaps", "sameKiller5", "payback60", "zone100", "cleanKills", "assistDay25", "killDays7", "firstPull", "neverGaveUp",
  "ironStomach", "marathon", "nightShift", "late", "onTime", "lateRun5", "openingNight", "raidYears", "benchToBoss",
  "keptWord", "quickAnswer", "twoRoles", "tactics", "words", "bargain", "patience", "dkp10k", "allIn", "generous",
  "rules", "welcomeHome", "holidays", "year1", "year5", "_kept" }

local function build()
  local ix = {}
  for _, s in ipairs(STATS) do ix[s] = {} end
  contests(ix)
  battlegrounds(ix)
  pvp(ix)
  raids(ix)
  loot(ix)
  guild(ix)
  ix._kept = nil
  return finish(ix)
end

-- A stat this file counts: the member's sorted times, or nil if it's not one of these.
-- Stats counted by other files (6.5: wars, seasons): stat -> function(name) -> sorted times.
ns.STAT_PROVIDERS = ns.STAT_PROVIDERS or {}

function ns.ExtraStatTimes(name, stat)
  local provider = ns.STAT_PROVIDERS[stat]
  if provider then return provider(name) or {} end
  if LOCAL[stat] then
    if not ns.IsMe(name) then return {} end
    local list = mine()[stat] or {}
    local copy = {}
    for i, t in ipairs(list) do copy[i] = t end
    table.sort(copy)
    return copy
  end
  local s = (ns.HistoryVersion and ns.HistoryVersion() or 0) .. "/" .. ns.LedgerVersion() .. "/" .. localVersion
  if not index or stamp ~= s then index, stamp = build(), s end
  local byKey = index[stat]
  if not byKey then return nil end
  -- Raid nights count for your main (alts share them); everything else for the character itself.
  if BY_MAIN[stat] then return byKey[ns.Key(ns.MainOf and ns.MainOf(name) or name)] or {} end
  return byKey[ns.Key(name)] or {}
end
