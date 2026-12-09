--[[
  Warcrest
  Shout-outs: thank a guildmate for a carry, a craft or a hand in a fight.
  /wc thanks Name [what for], or Say thanks on their player card.

  A thanks is a shared record, TY { who, why }, made in the thanker's own
  name (so nobody can thank in someone else's name). Their player card shows
  how many thanks they've had and the latest, the thanked guildmate hears
  about it, and the weekly recap lists the week's thanks. Thanks don't give
  guild rep: rep is earned only by playing together.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local WHY_MAX = 80
local NOTIFY_WITHIN = 600 -- a thanks newer than this is announced to whoever got it

ns.OnLoad(function()
  ns.db.thanksSeen = tonumber(ns.db.thanksSeen) or 0
end)

------------------------------------------------------------------------
-- Reading
------------------------------------------------------------------------
local cache, cacheStamp
-- Thanks by who got them: key -> list of { from, who, why, t }, newest first.
local function build()
  local stamp = ns.LedgerStamp("TY")
  if cache and cacheStamp == stamp then return cache end
  cache, cacheStamp = { all = {} }, stamp
  local entries = ns.LedgerEntries("TY")
  for i = #entries, 1, -1 do
    local e = entries[i]
    if e.who ~= "" and ns.Key(e.who) ~= ns.Key(e.a) then
      local th = { from = Ambiguate(e.a, "short"), who = Ambiguate(e.who, "short"), why = e.why or "", t = e.t }
      local k = ns.Key(th.who)
      cache[k] = cache[k] or {}
      table.insert(cache[k], th)
      table.insert(cache.all, th)
    end
  end
  return cache
end

-- The thanks a guildmate has had, newest first.
function ns.ThanksFor(name)
  if not name or name == "" then return {} end
  return build()[ns.Key(Ambiguate(name, "short"))] or {}
end

-- Every thanks between two times, newest first.
function ns.ThanksBetween(fromT, toT)
  local out = {}
  for _, th in ipairs(build().all) do
    if th.t >= fromT and th.t < toT then out[#out + 1] = th end
  end
  return out
end

-- Whether you've thanked someone already today (once a day each).
function ns.ThankedToday(name)
  local today = date("%Y-%m-%d", GetServerTime())
  for _, th in ipairs(ns.ThanksFor(name)) do
    if date("%Y-%m-%d", th.t) < today then break end
    if ns.IsMe(th.from) then return true end
  end
  return false
end

------------------------------------------------------------------------
-- Thanking
------------------------------------------------------------------------
-- Thank a guildmate. why: what for (optional). True when sent.
function ns.Thank(name, why)
  name = strtrim(tostring(name or ""))
  if name == "" then
    ns.Say(ns.T("Who would you like to thank? Type /warcrest thanks Name, and what for if you like."))
    return false
  end
  local m = ns.Member(name)
  if not m then ns.Say(ns.TF("%s isn't in the guild.", Ambiguate(name, "short"))) return false end
  local who = Ambiguate(m.name, "short")
  if ns.IsMe(who) then ns.Say(ns.T("You can't thank yourself, but nice try.")) return false end
  if ns.ThankedToday(who) then ns.Say(ns.TF("You've already thanked %s today.", who)) return false end
  why = strtrim(tostring(why or "")):gsub("[\r\n|]", " "):sub(1, WHY_MAX)
  if not ns.LedgerAdd("TY", { who = who, why = why }) then return false end
  ns.Say(ns.TF("You thanked %s.", who))
  if ns.RefreshPanel then ns.RefreshPanel() end
  if ns.RefreshPlayerCard then ns.RefreshPlayerCard() end
  return true
end

-- "Bob: "carry in Strat"" or just the name, for cards and the recap.
function ns.ThanksText(th)
  return th.why ~= "" and ns.TF("%s: \"%s\"", th.from, th.why) or th.from
end

------------------------------------------------------------------------
-- Hearing about thanks you got
------------------------------------------------------------------------
local function check()
  if not ns.db then return end
  local seen, newest, fresh, older = ns.db.thanksSeen or 0, ns.db.thanksSeen or 0, {}, 0
  local now = GetServerTime()
  for _, th in ipairs(ns.ThanksFor(UnitName("player"))) do
    if th.t <= seen then break end
    newest = math.max(newest, th.t)
    if now - th.t <= NOTIFY_WITHIN then fresh[#fresh + 1] = th else older = older + 1 end
  end
  if newest == seen then return end
  ns.db.thanksSeen = newest
  if seen == 0 and #fresh == 0 then return end -- first look: nothing new to announce
  for i = #fresh, 1, -1 do
    local th = fresh[i]
    local text = th.why ~= "" and ns.TF("%s thanked you: \"%s\"", th.from, th.why) or ns.TF("%s thanked you.", th.from)
    ns.Notify(text, nil, nil, false, "rep", ns.T("Thanks"), th.from)
  end
  if older > 0 then
    ns.Say(older == 1 and ns.T("You were thanked once while you were away.")
      or ns.TF("You were thanked %d times while you were away.", older))
  end
end

ns.OnLoad(function()
  ns.OnLedgerChanged(function() C_Timer.After(1, check) end)
end)
ns.ThanksCheck = check
