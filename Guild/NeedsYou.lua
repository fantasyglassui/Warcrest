--[[
  Warcrest
  Needs you (6.0): the few things waiting for you right now, for Home and the
  Warcrest bar. A loot auction you can bid in, raids in the next week you
  haven't answered, a contest that's running, a poll you haven't voted in, and
  crafting orders waiting for your answer. Most urgent first.

  Each item: { kind, title, kicker (a few words: when, how long left), text (a sentence), button, go = function, answers = raid event
  (the raid's I'm going / Can't come), until = when it stops mattering }.
]]

local _, ns = ...

local WEEK = 7 * 86400
local MAX_RAIDS = 2

local function auctionItem()
  local a = ns.auction
  if not a or a.done or not a.ends or GetTime() >= a.ends then return end
  local mine = ns.Balance and ns.Balance(UnitName("player")) or 0
  local left = math.max(1, math.floor(a.ends - GetTime()))
  local text = a.high and a.high > 0 and ns.TF("Highest bid %d. You have %d DKP.", a.high, mine)
    or ns.TF("Minimum bid %d. You have %d DKP.", a.min or 1, mine)
  return { kind = "auction", title = a.link, kicker = ns.TF("Auction, %d s left", left), text = text,
    button = ns.T("Place a bid"), go = function() if ns.ShowAuctionWindow then ns.ShowAuctionWindow() end end }
end

local function raidItems(out)
  local now, n = time(), 0
  for _, e in ipairs(ns.UnansweredRaids and ns.UnansweredRaids() or {}) do
    if e.start - now > WEEK or n >= MAX_RAIDS then break end
    n = n + 1
    local counts = ns.SignupCounts and ns.SignupCounts(e.id) or { accept = 0 }
    out[#out + 1] = { kind = "raid", title = e.title, kicker = ns.Date("%a %H:%M", e.start), text = ns.TP(counts.accept, "1 has said yes so far.", "%d have said yes so far.", counts.accept),
      button = ns.T("I'm going"), answers = e, until_ = e.start,
      go = function() ns.SignUp(e.id, "accept", ns.MyRaidRole(e.id)) end }
  end
end

local function contestItem()
  local c = ns.LiveContest and ns.LiveContest()
  if not c then return end
  local left = math.max(1, math.floor((c.to - GetServerTime()) / 60))
  local text = ns.T("You haven't scored yet.")
  local me = ns.Key(UnitName("player"))
  for i, s in ipairs(ns.ContestStandings(c)) do
    if ns.Key(s.name) == me then
      text = ns.TF("You're %s with %d.", ns.Ordinal and ns.Ordinal(i) or ("#" .. i), s.n)
      break
    end
  end
  return { kind = "contest", title = c.title, kicker = ns.TP(left, "1 minute left", "%d minutes left", left), text = text,
    button = ns.T("See standings"), go = function() ns.OpenPanel("contests") end }
end

local function pollItem()
  for _, p in ipairs(ns.Polls and ns.Polls() or {}) do
    if p.open and not ns.MyVote(p) then
      return { kind = "poll", title = p.q, kicker = ns.T("Poll"), text = ns.T("You haven't voted yet."),
        button = ns.T("Vote"), go = function() ns.OpenPanel("events", "polls") end }
    end
  end
end

local function ordersItem()
  local n = ns.OrdersWaiting and ns.OrdersWaiting() or 0
  if n == 0 then return end
  return { kind = "orders", title = ns.T("Crafting"), kicker = ns.TP(n, "1 waiting", "%d waiting", n),
    text = ns.T("Guildmates are waiting for your answer."), button = ns.T("Open"),
    go = function() if ns.ShowCrafters then ns.ShowCrafters(nil, "orders") end end }
end

function ns.NeedsYou()
  local out = {}
  local a = auctionItem()
  if a then out[#out + 1] = a end
  raidItems(out)
  local c = contestItem()
  if c then out[#out + 1] = c end
  local p = pollItem()
  if p then out[#out + 1] = p end
  local o = ordersItem()
  if o then out[#out + 1] = o end
  local w = ns.WrappedNeedsYou and ns.WrappedNeedsYou()
  if w then out[#out + 1] = w end
  return out
end
