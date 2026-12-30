--[[
  Warcrest
  Bidding helper, in the loot auction window:

    - what the item went for before in the guild this season
    - the strongest rival: who else has it on their wishlist, with their DKP
    - a suggested bid: enough to win, and no more than it usually goes for
    - "keep outbidding": for open auctions, bid the lowest that leads and let
      Warcrest raise it by 1 each time you're outbid, up to the number you
      typed (like an auction site's maximum bid). It never goes over it, and
      stops when the auction ends.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

-- { last, lastT, avg, count } over this season's auctions (not rolls or council).
function ns.PastPrices(item)
  local sum, n, last, lastT = 0, 0, nil, nil
  for _, l in ipairs(ns.ItemLootHistory(item)) do
    if not l.roll and not l.council and (l.amount or 0) > 0 then
      sum, n = sum + l.amount, n + 1
      if not last then last, lastT = l.amount, l.t end
    end
  end
  if n == 0 then return nil end
  return { last = last, lastT = lastT, avg = math.floor(sum / n + 0.5), count = n }
end

-- Whoever else wished for it with the most DKP (and is in your raid, if you're in one).
function ns.TopRival(a)
  local best, here
  if ns.InHomeRaid() then
    here = {}
    for _, m in ipairs(ns.CurrentRaidMembers()) do here[ns.Key(m.name)] = true end
  end
  for _, w in ipairs(ns.WishersFor and ns.WishersFor(a.link) or {}) do
    if not ns.IsMe(w.name) and (not here or here[ns.Key(w.name)]) then
      local dkp = ns.Balance(w.name)
      if not best or dkp > best.dkp then best = { name = Ambiguate(w.name, "short"), dkp = dkp, need = w.prio == "need" } end
    end
  end
  return best
end

-- The lowest bid that leads right now.
function ns.BidNeeded(a)
  if a.hidden then return a.min end
  return a.leader and (a.high + 1) or a.min
end

-- A sensible bid: enough to lead, about what it usually goes for (or enough to
-- beat the strongest rival), never more than you have. Nil if you can't bid.
function ns.SuggestedBid(a)
  if not a or a.done or a.rolling then return nil end
  local have = ns.Balance(UnitName("player"))
  local need = ns.BidNeeded(a)
  if have < need then return nil end
  local target = need
  local past = ns.PastPrices(a.link)
  if past then target = math.max(target, past.avg) end
  local rival = ns.TopRival(a)
  if rival and rival.dkp < have then target = math.max(target, math.min(rival.dkp + 1, past and past.avg * 2 or have)) end
  return math.min(have, target)
end

function ns.BidHelpText(a)
  local parts = {}
  local past = ns.PastPrices(a.link)
  if past then
    parts[#parts + 1] = past.count > 1 and ns.TF("Went for %d last (%s), %d on average", past.last, ns.Date("%b %d", past.lastT), past.avg)
      or ns.TF("Went for %d last time (%s)", past.last, ns.Date("%b %d", past.lastT))
  else
    parts[#parts + 1] = ns.T("Not auctioned before this season")
  end
  local rival = ns.TopRival(a)
  if rival then parts[#parts + 1] = ns.TF("%s wants it too (%d DKP)", rival.name, rival.dkp) end
  return table.concat(parts, " · ")
end

------------------------------------------------------------------------
-- Keep outbidding, up to a maximum
------------------------------------------------------------------------
function ns.BidUpTo(max)
  local a = ns.auction
  max = math.floor(tonumber(max) or 0)
  if not a or a.done or a.hidden or max <= 0 then return false end
  max = math.min(max, ns.Balance(UnitName("player")))
  local need = ns.BidNeeded(a)
  if max < need then return false end
  a.upTo = max
  if not (a.leader and ns.IsMe(a.leader)) then ns.PlaceBid(need) end
  return true
end

function ns.StopBidUpTo()
  if ns.auction then ns.auction.upTo = nil end
end

-- Outbid: raise by one, after a moment (so two helpers don't fire at the same instant).
function ns.OnBidUpdate(a)
  if not (a and a.upTo) or a.done then return end
  C_Timer.After(0.3 + math.random() * 0.5, function()
    if ns.auction ~= a or a.done or not a.upTo then return end
    if a.leader and ns.IsMe(a.leader) then return end
    local need = ns.BidNeeded(a)
    if need <= a.upTo then ns.PlaceBid(need) else a.upTo = nil; ns.Say(ns.TF("You've been outbid past %d DKP.", need - 1)) end
    if ns.RefreshAuctionWindow then ns.RefreshAuctionWindow() end
  end)
end
