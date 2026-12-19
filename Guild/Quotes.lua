--[[
  Warcrest
  The guild quotes wall: officers pin memorable guild chat lines, and Home
  shows one each day (on the poll card, when no poll is open).

  /wc quote lists the last few guild chat lines; /wc quote 2 pins the second
  one; /wc quote Name: text pins a line typed in; /wc unquote 1 takes the
  first pinned quote down. Guild chat is only read from the game's chat
  events: Warcrest doesn't touch the chat window for this.

  A quote is a shared officer record, QT { who, text, ref }: ref empty pins a
  quote, ref set to a quote's id takes it down. Versions before 5.5 ignore it.

  The same record carries the guild's own texts, with who set to "#welcome"
  or "#rules" (the latest one counts): a welcome message new members see once
  on Home (/wc welcome set ...), and the guild rules (/wc rules set ...),
  shown in the help window and with /wc rules.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local TEXT_MAX = 120
local RECENT_KEPT = 10
local recent = {} -- { who, text, t }, newest first (this session)

-- Plain text: no colours, links or textures, and no line breaks.
local function plain(text)
  text = tostring(text or "")
  text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h%[?(.-)%]?|h", "%1"):gsub("|T.-|t", "")
  text = text:gsub("[\r\n|]", " "):gsub("%s+", " ")
  return strtrim(text):sub(1, TEXT_MAX)
end
ns.QuotePlain = plain

ns.OnEvent("CHAT_MSG_GUILD", function(text, sender)
  if not (ns.Usable(text) and ns.Usable(sender)) then return end
  local line = plain(text)
  if line == "" then return end
  table.insert(recent, 1, { who = Ambiguate(sender, "short"), text = line, t = GetServerTime() })
  while #recent > RECENT_KEPT do table.remove(recent) end
end)

function ns.RecentGuildLines() return recent end

------------------------------------------------------------------------
-- Reading
------------------------------------------------------------------------
local cache, cacheStamp
-- Pinned quotes, newest first: { { id, who, text, t, by } }.
function ns.Quotes()
  local stamp = ns.LedgerStamp("QT")
  if cache and cacheStamp == stamp then return cache end
  local byId, down = {}, {}
  for _, e in ipairs(ns.LedgerEntries("QT")) do
    if e.ref ~= "" then
      down[e.ref] = true
    elseif e.text ~= "" and e.who ~= "" and e.who:sub(1, 1) ~= "#" then
      byId[e.id] = { id = e.id, who = Ambiguate(e.who, "short"), text = e.text, t = e.t, by = Ambiguate(e.a, "short") }
    end
  end
  local out = {}
  for id, q in pairs(byId) do if not down[id] then out[#out + 1] = q end end
  table.sort(out, function(a, b)
    if a.t ~= b.t then return a.t > b.t end
    return a.id < b.id
  end)
  cache, cacheStamp = out, stamp
  return out
end

-- Today's quote: a different pinned quote each day, the same for everyone.
function ns.QuoteOfTheDay(now)
  local list = ns.Quotes()
  if #list == 0 then return nil end
  local day = math.floor((now or GetServerTime()) / 86400)
  return list[day % #list + 1]
end

-- "“text” — Bob"
function ns.QuoteText(q)
  return ns.TF("\"%s\" - %s", q.text, q.who)
end

------------------------------------------------------------------------
-- Pinning
------------------------------------------------------------------------
function ns.PinQuote(who, text)
  if not ns.IsAddonOfficer() then ns.Say(ns.T("Only officers can pin quotes.")) return false end
  who, text = Ambiguate(strtrim(tostring(who or "")), "short"), plain(text)
  if who == "" or text == "" then
    ns.Say(ns.T("Type /wc quote Name: what they said, or /wc quote and a number from the list."))
    return false
  end
  for _, q in ipairs(ns.Quotes()) do
    if q.text == text and ns.Key(q.who) == ns.Key(who) then ns.Say(ns.T("That quote is already pinned.")) return false end
  end
  if not ns.LedgerAdd("QT", { who = who, text = text, ref = "" }) then return false end
  ns.Say(ns.TF("Pinned to the guild quotes: %s", ns.QuoteText({ who = who, text = text })))
  return true
end

function ns.UnpinQuote(id)
  if not ns.IsAddonOfficer() then ns.Say(ns.T("Only officers can pin quotes.")) return false end
  if not id or id == "" then return false end
  return ns.LedgerAdd("QT", { who = "", text = "", ref = id }) and true or false
end

-- /wc quote [number | Name: text]
function ns.QuoteCommand(arg)
  arg = strtrim(arg or "")
  local n = tonumber(arg)
  if n then
    local line = recent[n]
    if not line then ns.Say(ns.T("There's no guild chat line with that number. Type /wc quote to see them.")) return false end
    return ns.PinQuote(line.who, line.text)
  end
  local who, text = arg:match("^([^:]+):%s*(.+)$")
  if who then return ns.PinQuote(who, text) end
  -- No argument: the pinned quotes, and (for officers) guild chat lines to pin.
  local list = ns.Quotes()
  if #list == 0 then
    ns.Say(ns.T("No guild quotes pinned yet."))
  else
    ns.Say(ns.TP(#list, "1 guild quote:", "%d guild quotes:", #list))
    for i, q in ipairs(list) do print(("  %d. %s"):format(i, ns.QuoteText(q))) end
  end
  if ns.IsAddonOfficer() then
    if #recent == 0 then
      ns.Say(ns.T("Guild chat lines you can pin show here as they're said."))
    else
      ns.Say(ns.T("Pin one of these with /wc quote and its number:"))
      for i, l in ipairs(recent) do print(("  %d. %s: %s"):format(i, l.who, l.text)) end
    end
  end
  return true
end

-- /wc unquote N: take down the Nth pinned quote (as /wc quote lists them).
function ns.UnquoteCommand(arg)
  local q = ns.Quotes()[tonumber(arg or "") or 0]
  if not q then ns.Say(ns.T("There's no pinned quote with that number. Type /wc quote to see them.")) return false end
  if ns.UnpinQuote(q.id) then ns.Say(ns.TF("Taken down: %s", ns.QuoteText(q))) return true end
  return false
end

------------------------------------------------------------------------
-- The guild's own texts: the welcome message and the rules
------------------------------------------------------------------------
local TEXTS = { welcome = true, rules = true, discord = true }
local TEXT_LONG = 240

-- The latest text of a kind ("welcome", "rules" or "discord", the guild's
-- Discord invite): { text, t, by, id }, or nil.
function ns.GuildText(which)
  local found
  for _, e in ipairs(ns.LedgerEntries("QT")) do
    if e.who == "#" .. which and e.ref == "" then found = e end -- oldest first: the latest wins
  end
  if not found or found.text == "-" or found.text == "" then return nil end
  return { text = found.text, t = found.t, by = Ambiguate(found.a, "short"), id = found.id }
end

-- Officers set one ("-" or "" clears it).
function ns.SetGuildText(which, text)
  if not TEXTS[which] then return false end
  if not ns.IsAddonOfficer() then ns.Say(ns.T("Only officers can change this.")) return false end
  text = tostring(text or ""):gsub("[\r\n|]", " "):gsub("%s+", " ")
  text = strtrim(text):sub(1, TEXT_LONG)
  if not ns.LedgerAdd("QT", { who = "#" .. which, text = text ~= "" and text or "-", ref = "" }) then return false end
  ns.Say(text ~= "" and ns.T("Saved. Guildmates with Warcrest see it.") or ns.T("Cleared."))
  return true
end

-- /wc welcome [set text], /wc rules [set text]
function ns.GuildTextCommand(which, arg)
  arg = strtrim(arg or "")
  local text = arg:match("^[Ss][Ee][Tt]%s*(.*)$")
  if text then return ns.SetGuildText(which, text) end
  local g = ns.GuildText(which)
  if not g then
    ns.Say(which == "welcome" and ns.T("The guild has no welcome message yet. Officers: /wc welcome set your text.")
      or which == "discord" and ns.T("The guild hasn't set its Discord invite yet. Officers: /wc guilddiscord set the invite link.")
      or ns.T("The guild has no rules written yet. Officers: /wc rules set your text."))
    return false
  end
  ns.Say((which == "welcome" and ns.T("Welcome message:") or which == "discord" and ns.T("The guild's Discord:")
    or ns.T("Guild rules:")) .. " |cffffffff" .. g.text .. "|r")
  if which == "welcome" then ns.db.welcomeSeen = g.id end
  return true
end

-- The welcome message, for a new member who hasn't read it yet (joined in
-- the last two weeks, by the guild's record).
function ns.UnreadWelcome()
  local g = ns.GuildText("welcome")
  if not g or ns.db.welcomeSeen == g.id or ns.IsAddonOfficer() then return nil end
  local since = ns.MemberSince and ns.MemberSince(UnitName("player"))
  if since and GetServerTime() - since > 14 * 86400 then return nil end
  return g
end

function ns.MarkWelcomeRead()
  local g = ns.GuildText("welcome")
  if g then ns.db.welcomeSeen = g.id end
end
