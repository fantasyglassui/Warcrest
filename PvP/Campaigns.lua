--[[
  Warcrest
  Guild wars as campaigns: officers declare war on an enemy guild for a week,
  two weeks or a month. While it runs, every kill on one of theirs is a point
  for us and every guildmate they kill is a point for them, counted from the
  kill and death logs, so the other guild doesn't need Warcrest. There's a
  report each week, the top fighters, and a result when it ends. Fighting on
  the winning side earns titles.

  A war is a shared record, WC { guild, days } (officers only); WQ { ref }
  ends one early. Declaring war also marks the guild as a rival. Each
  Warcrest keeps the score it has seen (WarcrestDB.warResults, highest
  counts win), so results last after the logs age out.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

ns.WAR_LENGTHS = { 7, 14, 30 }
local WEEK = 7 * 86400
local NAME_MAX = 40
local TOP = 10

local function enemyOfKill(k) return k.vg or ns.EnemyGuild(k.victim) end
local function enemyOfDeath(d) return d.kg or ns.EnemyGuild(d.killer) end

-- Every war, newest first: { id, guild, days, from, to, by, ended (early) }.
function ns.Campaigns()
  local ended = {}
  for _, e in ipairs(ns.LedgerEntries("WQ")) do ended[e.ref] = math.min(ended[e.ref] or math.huge, e.t) end
  local out = {}
  local list = ns.LedgerEntries("WC")
  for i = #list, 1, -1 do
    local e = list[i]
    local days = math.max(1, math.min(30, tonumber(e.days) or 7))
    if e.guild and e.guild ~= "" then
      local to = e.t + days * 86400
      local early = ended[e.id] and ended[e.id] < to
      out[#out + 1] = { id = e.id, guild = e.guild, days = days, from = e.t, to = early and ended[e.id] or to,
        by = Ambiguate(e.a, "short"), ended = early or nil }
    end
  end
  return out
end

-- Wars still running.
function ns.LiveCampaigns()
  local out, now = {}, GetServerTime()
  for _, c in ipairs(ns.Campaigns()) do if now < c.to then out[#out + 1] = c end end
  return out
end

function ns.LiveCampaignWith(guild)
  for _, c in ipairs(ns.LiveCampaigns()) do if c.guild == guild then return c end end
end

function ns.DeclareWar(guild, days)
  if not ns.IsAddonOfficer() then ns.Say("Only officers can declare war.") return false end
  guild = strtrim(tostring(guild or "")):gsub("[\r\n|]", " "):sub(1, NAME_MAX)
  if guild == "" or guild == (ns.GuildName and ns.GuildName() or GetGuildInfo("player")) then return false end
  if ns.LiveCampaignWith(guild) then return false end
  days = tonumber(days) or 7
  local ok = false
  for _, d in ipairs(ns.WAR_LENGTHS) do if d == days then ok = true end end
  if not ok then days = 7 end
  if not ns.IsRival(guild) then ns.SetRival(guild, true) end
  return ns.LedgerAdd("WC", { guild = guild, days = days }) and true or false
end

function ns.EndWar(id)
  if not ns.IsAddonOfficer() then return false end
  for _, c in ipairs(ns.LiveCampaigns()) do
    if c.id == id then return ns.LedgerAdd("WQ", { ref = id }) and true or false end
  end
  return false
end

------------------------------------------------------------------------
-- The score
------------------------------------------------------------------------
-- From the logs as they are now: { us, them, ours = { main = n }, theirs = { name = n }, weeks = { { us, them } } }.
local function count(c)
  local s = { us = 0, them = 0, ours = {}, theirs = {}, weeks = {} }
  local function week(t)
    local w = math.floor((t - c.from) / WEEK) + 1
    s.weeks[w] = s.weeks[w] or { us = 0, them = 0 }
    return s.weeks[w]
  end
  for _, k in ipairs(ns.db.killLog or {}) do
    if k.t >= c.from and k.t < c.to and not ns.KillHidden(k) and enemyOfKill(k) == c.guild then
      s.us = s.us + 1
      week(k.t).us = week(k.t).us + 1
      local kb = ns.KillingBlow(k)
      if kb then
        local m = Ambiguate(ns.MainOf and ns.MainOf(kb) or kb, "short")
        s.ours[m] = (s.ours[m] or 0) + 1
      end
    end
  end
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and d.killer and d.killer ~= "" and d.t >= c.from and d.t < c.to and enemyOfDeath(d) == c.guild then
      s.them = s.them + 1
      week(d.t).them = week(d.t).them + 1
      s.theirs[d.killer] = (s.theirs[d.killer] or 0) + 1
    end
  end
  return s
end

local function maxInto(into, from)
  for k, n in pairs(from) do into[k] = math.max(into[k] or 0, n) end
end

-- The war's score, merged with what was seen before (highest counts win):
-- { us, them, ours = { name = n }, theirs = {...}, weeks = { { us, them } }, top = { { name, n } }, theirTop, result }.
-- result: "won", "lost" or "even" (or nil while it runs).
function ns.CampaignScore(c)
  ns.db.warResults = ns.db.warResults or {}
  local kept = ns.db.warResults[c.id]
  local now = count(c)
  if not kept then
    kept = { us = 0, them = 0, ours = {}, theirs = {}, weeks = {} }
    ns.db.warResults[c.id] = kept
  end
  kept.us, kept.them = math.max(kept.us, now.us), math.max(kept.them, now.them)
  maxInto(kept.ours, now.ours)
  maxInto(kept.theirs, now.theirs)
  for w, v in pairs(now.weeks) do
    kept.weeks[w] = kept.weeks[w] or { us = 0, them = 0 }
    kept.weeks[w].us, kept.weeks[w].them = math.max(kept.weeks[w].us, v.us), math.max(kept.weeks[w].them, v.them)
  end
  kept.guild, kept.from, kept.to = c.guild, c.from, c.to
  local out = { us = kept.us, them = kept.them, ours = kept.ours, theirs = kept.theirs, weeks = kept.weeks }
  local function ranked(t)
    local list = {}
    for name, n in pairs(t) do list[#list + 1] = { name = name, n = n } end
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    for i = #list, TOP + 1, -1 do list[i] = nil end
    return list
  end
  out.top, out.theirTop = ranked(kept.ours), ranked(kept.theirs)
  if GetServerTime() >= c.to then
    out.result = out.us > out.them and "won" or (out.us < out.them and "lost" or "even")
  end
  return out
end

------------------------------------------------------------------------
-- Titles: fighting on the winning side, the top fighter, three wars
------------------------------------------------------------------------
local statCache, statStamp
local function warStats()
  local s = ns.LedgerVersion() .. "/" .. (ns.HistoryVersion and ns.HistoryVersion() or 0)
  if statCache and statStamp == s then return statCache end
  local out = { warWins = {}, warTop = {}, wars = {} }
  local list = ns.Campaigns()
  for i = #list, 1, -1 do -- oldest first
    local c = list[i]
    if GetServerTime() >= c.to then
      local sc = ns.CampaignScore(c)
      for name, n in pairs(sc.ours) do
        if n > 0 then
          local k = ns.Key(name)
          out.wars[k] = out.wars[k] or {}
          table.insert(out.wars[k], c.to)
          if sc.result == "won" then
            out.warWins[k] = out.warWins[k] or {}
            table.insert(out.warWins[k], c.to)
          end
        end
      end
      local top = sc.top[1]
      if sc.result == "won" and top then
        local k = ns.Key(top.name)
        out.warTop[k] = out.warTop[k] or {}
        table.insert(out.warTop[k], c.to)
      end
    end
  end
  statCache, statStamp = out, s
  return out
end

for _, stat in ipairs({ "warWins", "warTop", "wars" }) do
  ns.STAT_PROVIDERS = ns.STAT_PROVIDERS or {}
  ns.STAT_PROVIDERS[stat] = function(name)
    local key = ns.Key(Ambiguate(ns.MainOf and ns.MainOf(name) or name, "short"))
    return warStats()[stat][key] or {}
  end
end

------------------------------------------------------------------------
-- Hearing about wars: declared, each week's report, the result
------------------------------------------------------------------------
local function say(text) ns.Notify("|cffff8c3a" .. text .. "|r", nil, nil, false, "war") end

local function check()
  if not ns.db then return end
  ns.db.warsHeard = ns.db.warsHeard or {}
  local heard, now = ns.db.warsHeard, GetServerTime()
  for _, c in ipairs(ns.Campaigns()) do
    -- (Newest declared first, but a long war can outlast a newer short one: check each.)
    if now - c.to <= 7 * 86400 then
    local sc = ns.CampaignScore(c)
    if now < c.to and not heard[c.id] then
      heard[c.id] = true
      say(ns.TF("War on <%s>! Declared by %s for %d days. Every kill on them counts. PvP > War campaigns.",
        c.guild, c.by, c.days))
    end
    -- A report for each full week, while it runs.
    local weeks = math.floor((math.min(now, c.to) - c.from) / WEEK)
    for w = 1, weeks do
      local key = c.id .. ":w" .. w
      if not heard[key] and c.from + w * WEEK < c.to then
        heard[key] = true
        local v = sc.weeks[w] or { us = 0, them = 0 }
        local top = sc.top[1]
        say(ns.TF("War on <%s>, week %d: we killed %d, they killed %d. Overall %d to %d.", c.guild, w, v.us, v.them,
          sc.us, sc.them) .. (top and (" " .. ns.TF("Top fighter: %s (%d).", top.name, top.n)) or ""))
      end
    end
    if now >= c.to and not heard[c.id .. ":end"] then
      heard[c.id .. ":end"] = true
      local verdict = sc.result == "won" and ns.TF("We won the war on <%s>, %d to %d!", c.guild, sc.us, sc.them)
        or sc.result == "lost" and ns.TF("We lost the war on <%s>, %d to %d.", c.guild, sc.us, sc.them)
        or ns.TF("The war on <%s> ended even, %d to %d.", c.guild, sc.us, sc.them)
      local top = sc.top[1]
      say(verdict .. (top and (" " .. ns.TF("Top fighter: %s (%d).", top.name, top.n)) or ""))
      if ns.OnHistoryChanged then ns.OnHistoryChanged() end
    end
    end
  end
end
ns.CheckCampaigns = check

ns.OnLoad(function()
  ns.OnLedgerChanged(function() C_Timer.After(2, check) end)
  C_Timer.NewTicker(60, check)
end)

-- For the weekly recap and the website: { guild, us, them, from, to, result }.
function ns.CampaignSummaries(max)
  local out = {}
  for _, c in ipairs(ns.Campaigns()) do
    if max and #out >= max then break end
    local sc = ns.CampaignScore(c)
    out[#out + 1] = { id = c.id, guild = c.guild, from = c.from, to = c.to, days = c.days, by = c.by,
      us = sc.us, them = sc.them, result = sc.result, top = sc.top, theirTop = sc.theirTop, weeks = sc.weeks }
  end
  return out
end
