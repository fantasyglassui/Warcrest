--[[
  Warcrest
  Battle reports: world PvP kills and guild deaths close together in one
  zone make one battle. Battles are worked out from the shared kill and death
  history, so every guildmate's addon sees the same ones and nothing new is
  sent. Once a battle is over (no kill or death for a few minutes), everyone
  who was in it gets a short report, and every battle is kept on the Wanted
  tab's Battles view.

  A battle needs at least MIN_EVENTS kills and deaths together, with two or
  more guild members in it: one gank isn't a battle.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local GAP = 180        -- seconds between kills or deaths that are still the same battle
local OVER = 240       -- seconds after the last kill or death before a battle is over
local MIN_EVENTS = 4
local MAX_AGE = 30 * 86400
local MAX_BATTLES = 100

local function key(n) return ns.Key(Ambiguate(n, "short")) end

local function addTo(side, name, guild)
  local k = key(name)
  local e = side[k]
  if not e then
    e = { name = Ambiguate(name, "short"), kills = 0, deaths = 0, assists = 0 }
    side[k] = e
  end
  if guild and guild ~= "" then e.guild = guild end
  return e
end

-- Every battle in the history, newest first:
-- { id, zone, from, to, ours = { key = { name, kills, deaths } }, theirs = { ... },
--   ourKills, theirKills, top = { name, kills }, helper = { name, assists } (2 or more), events }
local cache, cacheStamp
function ns.Battles()
  local stamp = (ns.HistoryVersion and ns.HistoryVersion() or 0) .. "/" .. #(ns.db.killLog or {}) .. "/"
    .. #(ns.db.deathLog or {})
  if cache and cacheStamp == stamp then return cache end
  local since = GetServerTime() - MAX_AGE
  local events = {}
  for _, k in ipairs(ns.db.killLog or {}) do
    if k.t >= since and k.kind == "kill_world" and k.zone and not ns.KillHidden(k) then
      events[#events + 1] = { t = k.t, zone = k.zone, kill = k }
    end
  end
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.t >= since and d.kind == "pvp" and d.zone then events[#events + 1] = { t = d.t, zone = d.zone, death = d } end
  end
  table.sort(events, function(a, b) return a.t < b.t end)

  -- Group by zone, then by time.
  local open, out = {}, {}
  local function close(b)
    local members = 0
    for _ in pairs(b.ours) do members = members + 1 end
    if b.events >= MIN_EVENTS and members >= 2 then out[#out + 1] = b end
  end
  for _, e in ipairs(events) do
    local b = open[e.zone]
    if b and e.t - b.to > GAP then close(b); b = nil end
    if not b then
      b = { zone = e.zone, from = e.t, to = e.t, ours = {}, theirs = {}, ourKills = 0, theirKills = 0, events = 0, log = {} }
      open[e.zone] = b
    end
    b.to, b.events = e.t, b.events + 1
    b.log[#b.log + 1] = e
    if e.kill then
      local k = e.kill
      local kb = ns.KillingBlow(k)
      for _, n in ipairs(k.killers or {}) do
        local m = addTo(b.ours, n)
        if n == kb then m.kills = m.kills + 1 else m.assists = m.assists + 1 end
      end
      local v = addTo(b.theirs, k.victim, k.vg or (ns.EnemyGuild and ns.EnemyGuild(k.victim)))
      v.deaths = v.deaths + 1
      b.ourKills = b.ourKills + 1
    else
      local d = e.death
      local m = addTo(b.ours, d.who)
      m.deaths = m.deaths + 1
      if d.killer and d.killer ~= "" then
        local t = addTo(b.theirs, d.killer, d.kg or (ns.EnemyGuild and ns.EnemyGuild(d.killer)))
        t.kills = t.kills + 1
      end
      b.theirKills = b.theirKills + 1
    end
  end
  for _, b in pairs(open) do close(b) end

  for _, b in ipairs(out) do
    b.id = ("%s@%d"):format(b.zone, b.from)
    for _, m in pairs(b.ours) do
      if m.kills > 0 and (not b.top or m.kills > b.top.kills or (m.kills == b.top.kills and m.name < b.top.name)) then
        b.top = m
      end
      -- The battle's helper: the most assists (2 or more).
      if m.assists >= 2 and (not b.helper or m.assists > b.helper.assists
          or (m.assists == b.helper.assists and m.name < b.helper.name)) then
        b.helper = m
      end
    end
  end
  table.sort(out, function(a, b) return a.from > b.from end)
  for i = #out, MAX_BATTLES + 1, -1 do out[i] = nil end
  cache, cacheStamp = out, stamp
  return out
end

-- Whether a battle is over: nothing for a few minutes.
function ns.BattleOver(b) return GetServerTime() - b.to >= OVER end

-- "won", "lost" or "even", by kills each way.
function ns.BattleResult(b)
  if b.ourKills > b.theirKills then return "won" elseif b.ourKills < b.theirKills then return "lost" end
  return "even"
end

-- The enemy guilds in a battle: "Horde Raiders (3), Night Owls (1)".
function ns.BattleGuilds(b)
  local counts, order = {}, {}
  for _, e in pairs(b.theirs) do
    local g = e.guild or ns.T("no guild")
    if not counts[g] then order[#order + 1] = g end
    counts[g] = (counts[g] or 0) + 1
  end
  table.sort(order, function(x, y) if counts[x] ~= counts[y] then return counts[x] > counts[y] end return x < y end)
  local parts = {}
  for _, g in ipairs(order) do parts[#parts + 1] = ("%s (%d)"):format(g, counts[g]) end
  return table.concat(parts, ", ")
end

local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
ns.BattleSideSize = count

-- The report: a short block of lines.
function ns.BattleReportLines(b)
  local mins = math.max(1, math.floor((b.to - b.from) / 60 + 0.5))
  local result = ns.BattleResult(b)
  local lines = {
    ns.TF("Battle in %s, %s, %d min.", b.zone, ns.Date("%b %d %H:%M", b.from), mins),
    ns.TF("Us: %d guild members. Them: %d (%s).", count(b.ours), count(b.theirs), ns.BattleGuilds(b)),
    ns.TF("Kills: we got %d, they got %d.", b.ourKills, b.theirKills)
      .. (b.top and ("  " .. ns.TF("Top killer: %s (%d).", b.top.name, b.top.kills)) or "")
      .. (b.helper and ("  " .. ns.TF("Most assists: %s (%d).", b.helper.name, b.helper.assists)) or ""),
    ns.T(result == "won" and "We won." or (result == "lost" and "They won." or "Dead even.")),
  }
  return lines
end

-- The battle as a timeline, oldest first: "20:01  Bob killed Grak".
function ns.BattleTimeline(b)
  local out = {}
  for _, e in ipairs(b.log or {}) do
    local when = ns.Date("%H:%M", e.t)
    if e.kill then
      local kb = ns.KillingBlow(e.kill) or "?"
      local line = ns.TF("%s killed %s", Ambiguate(kb, "short"), e.kill.victim or "?")
      local helpers = {}
      for _, n in ipairs(e.kill.killers or {}) do if n ~= kb then helpers[#helpers + 1] = Ambiguate(n, "short") end end
      if #helpers > 0 then line = line .. " " .. ns.TF("(with %s)", table.concat(helpers, ", ")) end
      out[#out + 1] = when .. "  " .. line
    else
      local d = e.death
      out[#out + 1] = when .. "  " .. (d.killer and d.killer ~= ""
        and ns.TF("%s killed %s", Ambiguate(d.killer, "short"), Ambiguate(d.who, "short"))
        or ns.TF("%s died", Ambiguate(d.who, "short")))
    end
  end
  return out
end

-- The report as plain text to paste in Discord.
-- One short line for guild chat: "Battle in Hillsbrad: 8 to 3, we won. Top: Bob (4)."
function ns.BattleOneLine(b)
  local result = ns.BattleResult(b)
  local verdict = ns.T(result == "won" and "we won" or (result == "lost" and "they won" or "dead even"))
  local line = ns.TF("Battle in %s: %d to %d, %s.", b.zone, b.ourKills, b.theirKills, verdict)
  if b.top then line = line .. " " .. ns.TF("Top: %s (%d).", b.top.name, b.top.kills) end
  return line
end

function ns.BattleDiscordText(b)
  local out = { ("**%s** - %s"):format(ns.GuildName() or "Warcrest", ns.T("Battle report")) }
  for _, l in ipairs(ns.BattleReportLines(b)) do out[#out + 1] = "- " .. l end
  return (table.concat(out, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Once a battle is over, a report for each guild member who was in it.
local function check()
  if not ns.db then return end
  ns.db.battlesSeen = ns.db.battlesSeen or {}
  local me = key(UnitName("player"))
  local now = GetServerTime()
  for id, t in pairs(ns.db.battlesSeen) do
    if now - t > MAX_AGE then ns.db.battlesSeen[id] = nil end
  end
  for _, b in ipairs(ns.Battles()) do
    if ns.BattleOver(b) and now - b.to < 3600 and b.ours[me] and not ns.db.battlesSeen[b.id] then
      ns.db.battlesSeen[b.id] = now
      local lines = ns.BattleReportLines(b)
      local result = ns.BattleResult(b)
      local headline = ns.TF("Battle in %s: we got %d, they got %d. %s", b.zone, b.ourKills, b.theirKills,
        ns.T(result == "won" and "We won." or (result == "lost" and "They won." or "Dead even.")))
      ns.Notify(headline, headline, nil, nil, "battle")
      for i = 2, #lines - 1 do print("   " .. lines[i]) end
    end
  end
end
ns.CheckBattles = check

table.insert(ns.OnGuildReady, function()
  -- Battles that ended before this login were already seen (or missed): only new ones get a report.
  ns.db.battlesSeen = ns.db.battlesSeen or {}
  for _, b in ipairs(ns.Battles()) do
    if ns.BattleOver(b) and not ns.db.battlesSeen[b.id] then ns.db.battlesSeen[b.id] = GetServerTime() end
  end
  if not ns.battleTicker then ns.battleTicker = C_Timer.NewTicker(30, check) end
end)
