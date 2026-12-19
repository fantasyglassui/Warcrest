--[[
  Warcrest
  Guild contests (Events > Contests): officers start a timed contest for the
  whole guild, scored by itself, and everyone hears who won when it ends.

    kills  Most enemy players killed (killing blows), from the shared kill log.
    fish   A fishing derby: most fish caught. Each player's Warcrest counts the
           fish they loot while it runs and shares the count (CS).

  A contest is a shared record (CT { kind, mins, title }, officers only); one
  runs at a time (a new one ends the old).
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

ns.CONTEST_KINDS = {
  kills = { label = "Most kills", unit = "kills" },
  fish = { label = "Fishing derby", unit = "fish" },
}
local LENGTHS = { 15, 30, 60, 120 }
ns.CONTEST_LENGTHS = LENGTHS

-- Every contest, newest first: { id, kind, title, from, to, by }.
function ns.Contests()
  local out = {}
  local list = ns.LedgerEntries("CT")
  for i = #list, 1, -1 do
    local e = list[i]
    if ns.CONTEST_KINDS[e.kind] then
      out[#out + 1] = { id = e.id, kind = e.kind, title = e.title ~= "" and e.title or ns.T(ns.CONTEST_KINDS[e.kind].label),
        from = e.t, to = e.t + math.max(5, math.min(240, e.mins or 60)) * 60, by = Ambiguate(e.a, "short") }
    end
  end
  -- A newer contest ends the one before it.
  for i = 2, #out do out[i].to = math.min(out[i].to, out[i - 1].from) end
  return out
end

function ns.LiveContest()
  local c = ns.Contests()[1]
  if c and GetServerTime() < c.to then return c end
end

function ns.StartContest(kind, mins, title)
  if not (ns.IsAddonOfficer() and ns.CONTEST_KINDS[kind]) then return false end
  title = strtrim(tostring(title or "")):gsub("[\r\n|]", " "):sub(1, 40)
  return ns.LedgerAdd("CT", { kind = kind, mins = tonumber(mins) or 60, title = title }) and true or false
end

-- Standings: { { name, n } }, highest first.
function ns.ContestStandings(c)
  local scores = {}
  if c.kind == "kills" then
    for _, k in ipairs(ns.QueryKills("all", c.from, c.to)) do
      local kb = ns.KillingBlow(k)
      if kb then scores[Ambiguate(kb, "short")] = (scores[Ambiguate(kb, "short")] or 0) + 1 end
    end
  else
    for _, e in ipairs(ns.LedgerEntries("CS")) do
      if e.ref == c.id then scores[Ambiguate(e.a, "short")] = e.n or 0 end
    end
  end
  local out = {}
  for name, n in pairs(scores) do if n > 0 then out[#out + 1] = { name = name, n = n } end end
  table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
  return out
end

------------------------------------------------------------------------
-- Fishing: count the fish you loot while a derby runs
------------------------------------------------------------------------
local myFish = {} -- contest id -> count
local sendSoon

local function shareFish(id)
  if sendSoon then return end
  sendSoon = true
  C_Timer.After(10, function()
    sendSoon = nil
    if myFish[id] then ns.LedgerAdd("CS", { ref = id, n = myFish[id] }) end
  end)
end

ns.OnEvent("LOOT_OPENED", function()
  local c = ns.LiveContest()
  if not (c and c.kind == "fish") then return end
  local ok, fishing = pcall(IsFishingLoot)
  if not (ok and ns.Usable(fishing)) then return end
  local n = 0
  for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
    local ok2, _, _, count = pcall(GetLootSlotInfo, slot)
    n = n + (ok2 and tonumber(ns.Usable(count)) or 1)
  end
  if n <= 0 then return end
  if not myFish[c.id] then
    -- Picking up after a reload: start from what you've already shared.
    for _, s in ipairs(ns.ContestStandings(c)) do if ns.IsMe(s.name) then myFish[c.id] = s.n end end
  end
  myFish[c.id] = (myFish[c.id] or 0) + n
  shareFish(c.id)
end)

------------------------------------------------------------------------
-- Hearing about contests
------------------------------------------------------------------------
local announced = {}
local function check()
  if not ns.db then return end
  ns.db.contestsSeen = ns.db.contestsSeen or {}
  local now = GetServerTime()
  local c = ns.Contests()[1]
  if not c or now - c.from > 6 * 3600 then return end
  local seen = ns.db.contestsSeen
  if now < c.to and not seen[c.id .. ":start"] then
    seen[c.id .. ":start"] = true
    ns.Notify(ns.TF("%s has started: %d minutes. Events > Contests for the standings.", c.title, math.floor((c.to - c.from) / 60)),
      nil, nil, false, "event", ns.T("Guild contest"))
  elseif now >= c.to and not seen[c.id .. ":end"] and not announced[c.id] then
    announced[c.id] = true
    seen[c.id .. ":end"] = true
    local top = ns.ContestStandings(c)[1]
    ns.Notify(top and ns.TF("%s is over: %s wins with %d!", c.title, top.name, top.n)
      or ns.TF("%s is over. Nobody scored.", c.title), nil, nil, false, "event", ns.T("Guild contest"))
  end
end

ns.OnLoad(function()
  ns.OnLedgerChanged(function() C_Timer.After(1, check) end)
  C_Timer.NewTicker(20, check)
end)
