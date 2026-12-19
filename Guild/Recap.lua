--[[
  Warcrest
  Weekly recap: after the Tuesday reset, a short summary of the guild's
  last week in chat. PvP kills and the top hunters, guild members killed by
  enemy players, raid nights, bosses and loot.

  Everyone builds it from their own copy of the shared history, so it waits
  a couple of minutes after login for that to catch up with guildmates.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local HEADER = "|cffd4af37"
local CATCH_UP = 120 -- seconds after login before the recap shows

ns.OnLoad(function()
  if ns.db.weeklyRecap == nil then ns.db.weeklyRecap = true end
  -- Someone who just installed has no week to look back on yet.
  if ns.isNewInstall and ns.db.recapWeek == nil then ns.db.recapWeek = select(3, ns.WeekRange(-1)) end
end)

local function inRange(t, fromT, toT) return t and t >= fromT and t < toT end

local function unique(list, value)
  for _, v in ipairs(list) do if v == value then return end end
  list[#list + 1] = value
end

-- The kill of the week: the one that ended the longest run of guildmate kills
-- by one enemy (2 or more), else the kill on the highest-level enemy.
-- { kill = k, by = killing blow, ended = guildmates they'd killed, level }
-- When we killed each enemy, and when each enemy killed a guildmate:
-- key -> { times }. Built once per change to the logs.
local runIndex, runStamp
local function runs()
  local stamp = (ns.HistoryVersion and ns.HistoryVersion() or 0) .. ":" .. #(ns.db.killLog or {}) .. ":" .. #(ns.db.deathLog or {})
  if runIndex and runStamp == stamp then return runIndex end
  local function key(name) return ns.Key(Ambiguate(name or "", "short")) end
  local killedAt, killsBy = {}, {}
  for _, k in ipairs(ns.db.killLog or {}) do
    local v = key(k.victim)
    killedAt[v] = killedAt[v] or {}
    table.insert(killedAt[v], k.t)
  end
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and d.killer and d.killer ~= "" then
      local v = key(d.killer)
      killsBy[v] = killsBy[v] or {}
      table.insert(killsBy[v], d.t)
    end
  end
  runIndex, runStamp = { killedAt = killedAt, killsBy = killsBy }, stamp
  return runIndex
end

-- How many guildmates the victim of a kill had killed since we last killed
-- them: the enemy streak this kill ended.
function ns.EnemyRunEnded(k)
  local idx = runs()
  local v = ns.Key(Ambiguate(k.victim or "", "short"))
  local since = 0
  for _, t in ipairs(idx.killedAt[v] or {}) do if t < k.t and t > since then since = t end end
  local ended = 0
  for _, t in ipairs(idx.killsBy[v] or {}) do if t > since and t < k.t then ended = ended + 1 end end
  return ended
end

function ns.KillOfTheWeek(fromT, toT, kills)
  kills = kills or ns.QueryKills("all", fromT, toT)
  local best
  for _, k in ipairs(kills) do
    local c = { kill = k, by = ns.KillingBlow(k), ended = ns.EnemyRunEnded(k), level = tonumber(k.level) or 0 }
    c.score = c.ended >= 2 and (1000 + c.ended) or c.level
    if c.score > 0 and c.by and (not best or c.score > best.score or (c.score == best.score and k.t > best.kill.t)) then
      best = c
    end
  end
  return best
end

-- Streak enders: who ended the most enemy streaks (an enemy who had killed 2
-- or more guildmates in a row) between two times: { { name, count } }, most first.
function ns.StreakEnders(fromT, toT, n)
  local by, names = {}, {}
  for _, k in ipairs(ns.QueryKills("all", fromT, toT)) do
    local who = ns.KillingBlow(k)
    if who and ns.EnemyRunEnded(k) >= 2 then
      local key = ns.Key(who)
      by[key] = (by[key] or 0) + 1
      names[key] = Ambiguate(who, "short")
    end
  end
  local out = {}
  for key, c in pairs(by) do out[#out + 1] = { name = names[key], count = c } end
  table.sort(out, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.name < b.name end)
  while n and #out > n do table.remove(out) end
  return out
end

-- How often a guildmate at max level killed an enemy who had just (within 30
-- minutes) killed a guildmate under level 40. Levels are today's, from the roster.
function ns.LowbiesAvenged(fromT, toT, kills)
  kills = kills or ns.QueryKills("all", fromT, toT)
  local maxLevel = ns.MaxLevel and ns.MaxLevel() or 60
  local lowDeaths = {} -- enemy key -> { times they killed a low-level guildmate }
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and d.killer and d.killer ~= "" and d.t >= fromT - 1800 and d.t < toT then
      local m = ns.Member(d.who)
      if m and (m.level or 0) > 0 and m.level < 40 then
        local k = ns.Key(Ambiguate(d.killer, "short"))
        lowDeaths[k] = lowDeaths[k] or {}
        table.insert(lowDeaths[k], d.t)
      end
    end
  end
  local n = 0
  for _, k in ipairs(kills) do
    local kb = ns.KillingBlow(k)
    local m = kb and ns.Member(kb)
    if m and (m.level or 0) >= maxLevel then
      for _, t in ipairs(lowDeaths[ns.Key(Ambiguate(k.victim or "", "short"))] or {}) do
        if t <= k.t and k.t - t <= 1800 then n = n + 1 break end
      end
    end
  end
  return n
end

-- Everything the recap says about one week. offset -1 = last week, 0 = this week so far.
function ns.WeeklyRecap(offset)
  local fromT, toT, week = ns.WeekRange(offset or -1)
  local r = ns.RecapBetween(fromT, toT)
  r.week = week
  return r
end

-- The same summary for any stretch of time (the weekly recap, or while you were away).
function ns.RecapBetween(fromT, toT)
  local r = { from = fromT, to = toT, raids = {}, bosses = {}, hunters = {} }

  -- PvP kills
  local kills = ns.QueryKills("all", fromT, toT)
  r.kills = #kills
  r.hunters = ns.KillStats(kills, 3)
  r.killOfWeek = ns.KillOfTheWeek(fromT, toT, kills)

  -- Guild members killed by enemy players, and who did it most
  r.deaths = 0
  local byKiller, names = {}, {}
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and inRange(d.t, fromT, toT) then
      r.deaths = r.deaths + 1
      if d.killer and d.killer ~= "" then
        local k = ns.Key(d.killer)
        byKiller[k] = (byKiller[k] or 0) + 1
        names[k] = Ambiguate(d.killer, "short")
      end
    end
  end
  for k, n in pairs(byKiller) do
    if n >= 2 and (not r.nemesis or n > r.nemesis.count or (n == r.nemesis.count and names[k] < r.nemesis.name)) then
      r.nemesis = { name = names[k], count = n }
    end
  end

  -- Raid nights and bosses
  r.raidNights = 0
  for _, s in ipairs(ns.LedgerEntries("RS")) do
    if inRange(s.t, fromT, toT) then
      r.raidNights = r.raidNights + 1
      unique(r.raids, s.title)
    end
  end
  for _, k in ipairs(ns.BossKills(fromT, toT)) do unique(r.bosses, k.name) end
  -- Before boss kills were recorded (3.0 and earlier), boss DKP shows them.
  for _, c in ipairs(ns.DKPChanges()) do
    local boss = c.entry.reason and c.entry.reason:match("^Boss: (.+)$")
    if boss and not c.undone and inRange(c.entry.t, fromT, toT) then unique(r.bosses, boss) end
  end

  -- Loot
  r.items = 0
  for _, l in ipairs(ns.LootHistory()) do
    if inRange(l.t, fromT, toT) then
      r.items = r.items + 1
      if not l.roll and l.amount > 0 and (not r.biggest or l.amount > r.biggest.amount) then r.biggest = l end
    end
  end

  -- Rep earned, and titles earned
  r.rep, r.repTop = 0, {}
  if ns.RepLeaders then
    r.repTop = ns.RepLeaders(fromT, toT)
    for _, e in ipairs(r.repTop) do r.rep = r.rep + e.rep end
    for i = #r.repTop, 4, -1 do r.repTop[i] = nil end
  end
  r.titles = {}
  for _, a in ipairs(ns.GuildAchievements and ns.GuildAchievements() or {}) do
    if a.t < fromT then break end
    local def = ns.Achievement(a.id)
    if a.t < toT and def and def.title then r.titles[#r.titles + 1] = { name = a.name, title = def.title } end
  end

  -- World PvP battles
  r.battles, r.battlesWon = 0, 0
  for _, b in ipairs(ns.Battles and ns.Battles() or {}) do
    if inRange(b.from, fromT, toT) then
      r.battles = r.battles + 1
      if ns.BattleResult(b) == "won" then r.battlesWon = r.battlesWon + 1 end
    end
  end

  r.wars = ns.WarRecapLines and ns.WarRecapLines(fromT, toT) or {}
  -- The enemy guild we fought most (if it isn't a rival, which has its own line).
  for _, g in ipairs(ns.GuildWar and ns.GuildWar(fromT, toT) or {}) do
    local n = g.kills + g.deaths
    if not g.rival and n >= 3 and (not r.rivalOfWeek or n > r.rivalOfWeek.kills + r.rivalOfWeek.deaths) then
      r.rivalOfWeek = g
    end
  end
  -- Calls for help answered (only calls someone came to are recorded).
  r.helpCalls, r.helpers = 0, 0
  local helpers = {}
  for _, e in ipairs(ns.LedgerEntries("HL")) do
    if inRange(e.t, fromT, toT) then
      r.helpCalls = r.helpCalls + 1
      for n in (e.names or ""):gmatch("[^,]+") do
        if not helpers[ns.Key(n)] then helpers[ns.Key(n)] = true; r.helpers = r.helpers + 1 end
      end
    end
  end
  -- Lowbies protected: level 60s killing an enemy within 30 minutes of that
  -- enemy killing a guildmate under level 40.
  r.lowbies = ns.LowbiesAvenged(fromT, toT, kills)
  -- Shout-outs: who was thanked, most first.
  r.thanks, r.thanked = 0, {}
  local byWho = {}
  for _, th in ipairs(ns.ThanksBetween and ns.ThanksBetween(fromT, toT) or {}) do
    r.thanks = r.thanks + 1
    local k = ns.Key(th.who)
    if not byWho[k] then byWho[k] = { name = th.who, count = 0 }; r.thanked[#r.thanked + 1] = byWho[k] end
    byWho[k].count = byWho[k].count + 1
  end
  table.sort(r.thanked, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.name < b.name end)
  r.empty = r.kills == 0 and r.deaths == 0 and r.raidNights == 0 and r.items == 0 and r.rep == 0 and #r.titles == 0
    and r.thanks == 0
  return r
end

-- The recap as chat lines.
function ns.RecapLines(r)
  local lines = {}
  if r.kills > 0 then
    local line = ns.TP(r.kills, "PvP: %d enemy player killed.", "PvP: %d enemy players killed.", r.kills)
    local places = {}
    for i, e in ipairs(r.hunters) do
      if e.count > 0 then places[#places + 1] = ("%d. %s (%d)"):format(i, ns.TitledName and ns.TitledName(e.name) or e.name, e.count) end
    end
    if #places > 0 then line = line .. "  " .. ns.TF("Top Head Hunters: %s", table.concat(places, "  ")) end
    lines[#lines + 1] = line
  end
  local kw = r.killOfWeek
  if kw then
    local by, victim = Ambiguate(kw.by, "short"), Ambiguate(kw.kill.victim, "short")
    if kw.ended >= 2 then
      lines[#lines + 1] = ns.TF("Kill of the week: %s killed %s, ending a run of %d guildmates killed.", by, victim, kw.ended)
    else
      lines[#lines + 1] = ns.TF("Kill of the week: %s killed %s (level %d).", by, victim, kw.level)
    end
  end
  if r.deaths > 0 then
    local line = ns.TF("Guild members killed by enemy players: %d.", r.deaths)
    if r.nemesis then line = line .. "  " .. ns.TF("Most kills on us: %s (%d).", r.nemesis.name, r.nemesis.count) end
    lines[#lines + 1] = line
  end
  if r.kills + r.deaths > 0 then
    lines[#lines + 1] = ns.TF("Guild K/D: %s.", r.deaths > 0 and ("%.2f"):format(r.kills / r.deaths) or tostring(r.kills))
  end
  if r.rivalOfWeek then
    local g = r.rivalOfWeek
    lines[#lines + 1] = ns.TF("Most fought: <%s>, we killed %d, they killed %d.", g.guild, g.kills, g.deaths)
  end
  if (r.lowbies or 0) > 0 then
    lines[#lines + 1] = ns.TP(r.lowbies, "Lowbies avenged: once, a max-level guildmate got the enemy who had just killed someone under level 40.",
      "Lowbies avenged: %d times, max-level guildmates got the enemy who had just killed someone under level 40.", r.lowbies)
  end
  if (r.helpCalls or 0) > 0 then
    lines[#lines + 1] = ns.TP(r.helpers, "Calls for help answered: %d, by %d guildmate.",
      "Calls for help answered: %d, by %d guildmates.", r.helpCalls, r.helpers)
  end
  if (r.battles or 0) > 0 then
    lines[#lines + 1] = ns.TF("Battles: %d, won %d.", r.battles, r.battlesWon)
  end
  for _, w in ipairs(r.wars or {}) do lines[#lines + 1] = w end
  if r.raidNights > 0 then
    local line = ns.TP(r.raidNights, "Raids: %d raid night (%s)", "Raids: %d raid nights (%s)", r.raidNights,
      table.concat(r.raids, ", "))
    if #r.bosses > 0 then
      line = line .. ", " .. ns.TP(#r.bosses, "%d boss killed", "%d bosses killed", #r.bosses)
    end
    lines[#lines + 1] = line .. "."
  end
  if r.items > 0 then
    local line = ns.TP(r.items, "Loot: %d item handed out.", "Loot: %d items handed out.", r.items)
    if r.biggest then
      line = line .. "  " .. ns.TF("Biggest buy: %s, %s for %d DKP.", r.biggest.winner, r.biggest.item, r.biggest.amount)
    end
    lines[#lines + 1] = line
  end
  if (r.rep or 0) > 0 then
    local line = ns.TF("Guild rep: %s earned.", ns.Number(r.rep))
    local top = {}
    for _, e in ipairs(r.repTop or {}) do top[#top + 1] = ("%s (%s)"):format(e.name, ns.Number(e.rep)) end
    if #top > 0 then line = line .. "  " .. ns.TF("Most: %s", table.concat(top, ", ")) end
    lines[#lines + 1] = line
  end
  if r.titles and #r.titles > 0 then
    local names = {}
    for i, t in ipairs(r.titles) do
      if i > 3 then names[#names + 1] = ns.TF("and %d more", #r.titles - 3) break end
      names[#names + 1] = t.name .. " " .. t.title
    end
    lines[#lines + 1] = ns.TF("New titles: %s.", table.concat(names, ", "))
  end
  if (r.thanks or 0) > 0 then
    local names = {}
    for i, t in ipairs(r.thanked) do
      if i > 4 then names[#names + 1] = ns.TF("and %d more", #r.thanked - 4) break end
      names[#names + 1] = t.count > 1 and ("%s (%d)"):format(t.name, t.count) or t.name
    end
    lines[#lines + 1] = ns.TP(r.thanks, "Shout-outs: %d thank-you, to %s.", "Shout-outs: %d thank-yous, to %s.", r.thanks,
      table.concat(names, ", "))
  end
  return lines
end

-- The week's dates: "Nov 24 - Nov 30" (this week: up to today).
function ns.RecapSpan(r, offset)
  return ns.Date("%b %d", r.from) .. " - " .. ns.Date("%b %d", (offset or -1) == 0 and GetServerTime() or (r.to - 1))
end

-- The recap as plain text to paste in Discord.
function ns.RecapDiscordText(offset)
  local r = ns.WeeklyRecap(offset)
  local out = { ("**%s** - %s (%s)"):format(ns.GuildName() or "Warcrest",
    ns.T((offset or -1) == 0 and "This week so far" or "Last week in the guild"), ns.RecapSpan(r, offset)) }
  local lines = ns.RecapLines(r)
  if #lines == 0 then lines = { ns.T("A quiet week: no kills, raids or loot.") } end
  for _, l in ipairs(lines) do out[#out + 1] = "- " .. l end
  return (table.concat(out, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""))
end

-- Show a week's recap in chat. offset -1 = last week, 0 = this week so far.
-- Your own week, for you only (not in the text for Discord): "Your week: 340 rep, 2 kills."
function ns.RecapMine(r)
  local me = UnitName("player")
  local rep = ns.RepEarned and ns.RepEarned(me, r.from, r.to) or 0
  local kills = 0
  for _, k in ipairs(ns.QueryKills("all", r.from, r.to)) do
    if ns.IsMe(ns.KillingBlow(k) or "") then kills = kills + 1 end
  end
  local nights = 0
  for _, t in ipairs(ns.RaidNightsAttended and ns.RaidNightsAttended(me) or {}) do
    if t >= r.from and t < r.to then nights = nights + 1 end
  end
  if rep == 0 and kills == 0 and nights == 0 then return nil end
  local parts = { ns.TF("%s rep", ns.Number(rep)) }
  if kills > 0 then parts[#parts + 1] = ns.TP(kills, "1 kill", "%d kills", kills) end
  if nights > 0 then parts[#parts + 1] = ns.TP(nights, "1 raid night", "%d raid nights", nights) end
  return ns.TF("Your week: %s.", table.concat(parts, ", "))
end

function ns.ShowRecap(offset, quietIfEmpty)
  local r = ns.WeeklyRecap(offset)
  if r.empty and quietIfEmpty then return false end
  local span = ns.RecapSpan(r, offset)
  ns.Say(HEADER .. ((offset or -1) == 0 and "This week so far" or "Last week in the guild") .. "|r  (" .. span .. ")")
  local lines = ns.RecapLines(r)
  if #lines == 0 then
    print("  " .. ns.T("A quiet week: no kills, raids or loot."))
  else
    for _, line in ipairs(lines) do print("  " .. line) end
  end
  local mine = ns.RecapMine(r)
  if mine then print("  " .. mine) end
  return true
end

-- Once per week, after the reset. Anyone offline then sees it at their next login.
local function weeklyCheck()
  if not ns.db or not ns.db.weeklyRecap then return end
  local _, _, week = ns.WeekRange(-1)
  if ns.db.recapWeek == week then return end
  ns.db.recapWeek = week
  ns.ShowRecap(-1, true)
end
ns.WeeklyRecapCheck = weeklyCheck

table.insert(ns.OnGuildReady, function()
  C_Timer.After(CATCH_UP, weeklyCheck)
  C_Timer.NewTicker(5 * 60, weeklyCheck) -- online when the week turns over
end)

------------------------------------------------------------------------
-- While you were away: one line at login about what happened since you
-- last played (after the guild's history has had a minute to catch up).
------------------------------------------------------------------------
local AWAY_MIN = 3600 -- shorter breaks aren't worth a summary

function ns.AwaySummary(since, now)
  now = now or GetServerTime()
  if not since or now - since < AWAY_MIN then return nil end
  local parts = {}
  local kills = #ns.QueryKills("all", since, now + 1)
  if kills > 0 then parts[#parts + 1] = ns.TP(kills, "1 kill", "%d kills", kills) end
  local deaths = 0
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and d.t >= since then deaths = deaths + 1 end
  end
  if deaths > 0 then parts[#parts + 1] = ns.TP(deaths, "1 guildmate killed", "%d guildmates killed", deaths) end
  local earned = 0
  for _, a in ipairs(ns.GuildAchievements and ns.GuildAchievements() or {}) do
    if a.t < since then break end
    earned = earned + 1
  end
  if earned > 0 then parts[#parts + 1] = ns.TP(earned, "1 achievement earned", "%d achievements earned", earned) end
  local new = 0
  for _, n in ipairs(ns.NewMembers and ns.NewMembers(30) or {}) do
    if n.since >= since then new = new + 1 end
  end
  if new > 0 then parts[#parts + 1] = ns.TP(new, "1 new member", "%d new members", new) end
  if #parts == 0 then return nil end
  return ns.TF("While you were away: %s.", table.concat(parts, ", "))
end

local awayFrom
ns.OnLoad(function() awayFrom = tonumber(ns.db.lastPlayed) end)
ns.OnEvent("PLAYER_LOGOUT", function() if ns.db then ns.db.lastPlayed = GetServerTime() end end)
-- Two days or more away: a window with the whole story (raids, bosses, loot,
-- PvP, titles, thanks) and raids you haven't answered. Shorter: one line in chat.
local AWAY_WINDOW = 2 * 86400
ns.AWAY_WINDOW = AWAY_WINDOW
table.insert(ns.OnGuildReady, function()
  C_Timer.After(75, function()
    local from = awayFrom
    awayFrom = nil
    if from and GetServerTime() - from >= AWAY_WINDOW and ns.db.awayWindow ~= false and ns.ShowAwayWindow then
      if ns.ShowAwayWindow(from) then return end
    end
    local line = ns.AwaySummary(from)
    if line then ns.Say(line) end
  end)
end)
