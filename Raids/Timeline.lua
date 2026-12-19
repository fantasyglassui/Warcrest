--[[
  Warcrest
  Raid night timeline (Raids > Raid nights): each raid night hour by hour,
  from the shared record: when it started, who came late, every pull (wipes
  and kills, with how long they took), the loot, breaks, and when it ended.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local SAME_PULL = 60
local BREAK = 15 * 60
local LONGEST = 12 * 3600

-- Raid nights, newest first: { session, from, to, live }.
function ns.RaidNights()
  local ends = {}
  for _, e in ipairs(ns.LedgerEntries("RE")) do ends[e.ref] = e.t end
  local starts = ns.LedgerEntries("RS")
  local out, now = {}, GetServerTime()
  for i = #starts, 1, -1 do
    local s = starts[i]
    local to = ends[s.id]
    local live = not to and now - s.t < LONGEST
    out[#out + 1] = { session = s, from = s.t, to = to or math.min(now, s.t + LONGEST), live = live,
      title = s.title ~= "" and s.title or ns.T("Raid night") }
  end
  return out
end

-- The night's events, oldest first: { t, kind, text }.
-- kind: start, late, wipe, kill, loot, break, end.
function ns.RaidNightTimeline(n)
  local s, from, to = n.session, n.from, n.to + 60
  local ev = {}
  local function add(t, kind, text) ev[#ev + 1] = { t = t, kind = kind, text = text } end
  add(from, "start", ns.TF("%s started", n.title))

  -- Late arrivals, per attendance record.
  local seen = {}
  for _, e in ipairs(ns.LedgerEntries("AT")) do
    if e.ref == s.id and e.how ~= "standby" then
      local late = {}
      for name in (e.names or ""):gmatch("[^,]+") do
        local k = ns.Key(name)
        if not seen[k] then
          seen[k] = true
          if e.t - from > 300 then late[#late + 1] = Ambiguate(name, "short") end
        end
      end
      if #late > 0 then add(e.t, "late", ns.TF("Joined late: %s", table.concat(late, ", "))) end
    end
  end

  -- Pulls (several guildmates record each one: once each).
  local pulls = {}
  for _, e in ipairs(ns.LedgerEntries("BP")) do
    if e.t >= from and e.t <= to then pulls[#pulls + 1] = e end
  end
  table.sort(pulls, function(a, b) return a.t < b.t end)
  local last, count, killed = {}, {}, {}
  for _, e in ipairs(pulls) do
    local key = (e.raid or "") .. "\0" .. (e.enc or "")
    if not (last[key] and e.t - last[key] <= SAME_PULL) then
      last[key] = e.t
      count[key] = (count[key] or 0) + 1
      local secs = tonumber(e.secs) or 0
      if e.ok == "1" then
        killed[e.enc or ""] = true
        add(e.t, "kill", ns.TF("%s killed in %s (pull %d)", e.enc, ns.FightTime(secs), count[key]))
      else
        add(e.t, "wipe", ns.TF("Wipe on %s after %s (pull %d)", e.enc, ns.FightTime(secs), count[key]))
      end
    end
  end
  -- Kills without a pull record (a fight Warcrest didn't time).
  for _, k in ipairs(ns.BossKills(from, to)) do
    if not killed[k.name] then
      killed[k.name] = true
      add(k.t, "kill", ns.TF("%s killed", k.name))
    end
  end

  for _, l in ipairs(ns.LootHistory()) do
    if l.t >= from and l.t <= to then
      local how = l.council and ns.T("council") or (l.roll and ns.T("roll")) or ((l.amount or 0) > 0 and ns.TF("%d DKP", l.amount)) or nil
      add(l.t, "loot", ns.TF("%s to %s", l.item, l.winner) .. (how and (" (" .. how .. ")") or ""))
    end
  end

  table.sort(ev, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.kind == "start" end)
  -- Breaks: long quiet gaps between pulls.
  local out, prev = {}, nil
  for _, e in ipairs(ev) do
    if prev and (e.kind == "kill" or e.kind == "wipe") and e.t - prev >= BREAK then
      out[#out + 1] = { t = prev + 60, kind = "break", text = ns.TF("Break: %d min", math.floor((e.t - prev) / 60)) }
    end
    out[#out + 1] = e
    if e.kind ~= "loot" and e.kind ~= "late" then prev = e.t end
  end
  if not n.live then out[#out + 1] = { t = n.to, kind = "end", text = ns.TF("Ended after %s", ns.HoursText((n.to - from))) } end
  return out
end

function ns.HoursText(secs)
  local m = math.floor(secs / 60 + 0.5)
  if m < 60 then return ns.TF("%d min", m) end
  return ns.TF("%dh %02dm", math.floor(m / 60), m % 60)
end
