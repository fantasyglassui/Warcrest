--[[
  Warcrest
  A buddy for new members: members who want to help tick "I'll be a buddy"
  (Settings > General). When someone new joins, the volunteers who play at
  the most similar times (from their profiles) are asked on Home whether
  they'll be the new member's buddy; the first to say yes is. For the next
  two weeks both see each other on Home, grouped time together earns twice
  the guild rep, and if they haven't grouped after a few days, Home nudges
  them to say hello.

  Shared records: BU { state } (volunteering, "on" or "off"; the latest
  counts) and BY { who } (the author becomes who's buddy; the first one
  for a new member counts).
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local WINDOW = 14 * 86400   -- how long a buddy lasts, and how new a new member is
local NUDGE_AFTER = 3 * 86400
local ASK = 3               -- how many volunteers are asked

ns.BUDDY_WINDOW = WINDOW

ns.OnLoad(function()
  -- Members already in the guild when this version first ran aren't new.
  ns.db.buddiesFrom = ns.db.buddiesFrom or GetServerTime()
end)

local function key(n) return ns.Key(Ambiguate(n, "short")) end

------------------------------------------------------------------------
-- Volunteers
------------------------------------------------------------------------
function ns.IsBuddyVolunteer(name)
  local k, on = key(name), false
  for _, e in ipairs(ns.LedgerEntries("BU")) do -- oldest first: the latest counts
    if ns.Key(e.a) == k then on = e.state == "on" end
  end
  return on
end

function ns.SetBuddyVolunteer(on)
  if ns.IsBuddyVolunteer(UnitName("player")) == (on and true or false) then return false end
  ns.LedgerAdd("BU", { state = on and "on" or "off" })
  return true
end

function ns.BuddyVolunteers()
  local latest = {}
  for _, e in ipairs(ns.LedgerEntries("BU")) do latest[ns.Key(e.a)] = e.state == "on" and Ambiguate(e.a, "short") or nil end
  local out = {}
  for _, n in pairs(latest) do if ns.Member(n) then out[#out + 1] = n end end
  table.sort(out)
  return out
end

------------------------------------------------------------------------
-- Pairs
------------------------------------------------------------------------
-- A member's buddy while it lasts: { partner, from, new = true if they're the new member }.
function ns.BuddyOf(name)
  local k, now = key(name), GetServerTime()
  local taken = {}
  for _, e in ipairs(ns.LedgerEntries("BY")) do
    local newbie = key(e.who or "")
    if not taken[newbie] then
      taken[newbie] = true
      if now - e.t < WINDOW then
        if newbie == k then return { partner = Ambiguate(e.a, "short"), from = e.t, new = true } end
        if ns.Key(e.a) == k then return { partner = Ambiguate(e.who, "short"), from = e.t, new = false } end
      end
    end
  end
end

-- The new members a buddy saw through their first two weeks (and who are
-- still in the guild): { names }, for the mentor badge on their card.
function ns.MentoredBy(name)
  local k, now, out = key(name), GetServerTime(), {}
  local taken = {}
  for _, e in ipairs(ns.LedgerEntries("BY")) do
    local newbie = key(e.who or "")
    if not taken[newbie] then
      taken[newbie] = true
      if ns.Key(e.a) == k and now - e.t >= WINDOW and ns.Member(e.who) then out[#out + 1] = Ambiguate(e.who, "short") end
    end
  end
  return out
end

-- When each of those two weeks ended, sorted: for the mentor achievements.
function ns.MentoredTimes(name)
  local k, now, out = key(name), GetServerTime(), {}
  local taken = {}
  for _, e in ipairs(ns.LedgerEntries("BY")) do
    local newbie = key(e.who or "")
    if not taken[newbie] then
      taken[newbie] = true
      if ns.Key(e.a) == k and now - e.t >= WINDOW then out[#out + 1] = e.t + WINDOW end
    end
  end
  table.sort(out)
  return out
end

-- New members: joined in the last two weeks (after this version first ran), without a buddy yet.
function ns.NewMembersWithoutBuddy()
  local out, now = {}, GetServerTime()
  local from = (ns.db.buddiesFrom or now) + 3600
  for _, m in ipairs(ns.GetRoster()) do
    local since = ns.MemberSince and ns.MemberSince(m.name)
    if since and since >= from and now - since < WINDOW and not ns.IsMe(m.name) and not ns.BuddyOf(m.name) then
      out[#out + 1] = { name = Ambiguate(m.name, "short"), since = since, online = m.online }
    end
  end
  table.sort(out, function(a, b) return a.since > b.since end)
  return out
end

-- How alike two members' playing days are (from their profiles): 0 to 7.
local function overlap(a, b)
  local pa, pb = ns.MemberProfile(a), ns.MemberProfile(b)
  if not (pa and pb) then return 0 end
  local n = 0
  for i = 1, 7 do if pa.days[i] and pb.days[i] then n = n + 1 end end
  return n
end

-- The volunteers asked to be a new member's buddy: the closest playing times first, then who's online.
function ns.SuggestedBuddies(newbie)
  local list = {}
  for _, v in ipairs(ns.BuddyVolunteers()) do
    if key(v) ~= key(newbie) and not ns.BuddyOf(v) then
      local m = ns.Member(v)
      list[#list + 1] = { name = v, score = overlap(v, newbie) * 2 + (m and m.online and 1 or 0) }
    end
  end
  table.sort(list, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.name < b.name end)
  local out = {}
  for i = 1, math.min(ASK, #list) do out[i] = list[i].name end
  return out
end

-- A new member you're asked to be the buddy of, if any.
function ns.BuddyRequestForMe()
  local me = UnitName("player")
  if not ns.IsBuddyVolunteer(me) or ns.BuddyOf(me) then return end
  for _, n in ipairs(ns.NewMembersWithoutBuddy()) do
    for _, s in ipairs(ns.SuggestedBuddies(n.name)) do
      if key(s) == key(me) then return n end
    end
  end
end

function ns.BecomeBuddy(newbie)
  if not newbie or ns.BuddyOf(newbie) or ns.BuddyOf(UnitName("player")) then return false end
  ns.LedgerAdd("BY", { who = Ambiguate(newbie, "short") })
  ns.Say(ns.TF("You're %s's buddy for the next two weeks. Say hello!", Ambiguate(newbie, "short")))
  if ns.RefreshPanel then ns.RefreshPanel() end
  return true
end

-- Your buddy now: { partner, from, new, minutes grouped together, nudge = true when you haven't met yet }.
function ns.MyBuddy()
  local me = UnitName("player")
  local pair = ns.BuddyOf(me)
  if not pair then return end
  local secs = ns.GroupedTogether and ns.GroupedTogether(me, pair.partner, pair.from) or 0
  pair.minutes = math.floor(secs / 60)
  pair.nudge = secs == 0 and GetServerTime() - pair.from >= NUDGE_AFTER
  pair.daysLeft = math.max(1, math.ceil((pair.from + WINDOW - GetServerTime()) / 86400))
  return pair
end
