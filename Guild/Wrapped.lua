--[[
  Warcrest
  Guild Wrapped: the year in review, as big cards one at a time. First the
  guild's year (the totals, the busiest month, first kills, the top players,
  renown), then your own (your kills, raid nights, rep, best month, your
  place). From the Annals, so it covers the whole year even after the logs
  have aged out. The season recap uses the same cards.

  A card: { kicker, big, text, tone } (tone: a colour name for the card).
  From December 15 to January 31 it's on Home ("Needs you") until you've
  seen it; any time from Legacy > Wrapped or /wc wrapped.
]]

local _, ns = ...

-- The year Wrapped shows by default: last year in January, this year otherwise.
function ns.WrappedYear()
  local _, _, _, key = ns.MonthRange(0)
  local y, m = key:match("^(%d+)%-(%d+)$")
  y, m = tonumber(y), tonumber(m)
  return m == 1 and y - 1 or y
end

-- Is Wrapped in season (Dec 15 to Jan 31)?
function ns.WrappedTime()
  local d = date("*t", GetServerTime())
  return (d.month == 12 and d.day >= 15) or d.month == 1
end

local function monthsOf(year)
  local out = {}
  for _, key in ipairs(ns.AnnalKeys()) do
    if key:sub(1, 4) == tostring(year) then out[#out + 1] = key end
  end
  return out
end

-- The place of a name in a ranking (1-based), or nil.
local function placeOf(ranking, name)
  local k = ns.Key(name)
  for i, r in ipairs(ranking) do if ns.Key(r.name) == k then return i end end
end

local function topLine(players, field, label)
  local who, n = ns.AnnalTop(players, field)
  if who and n > 0 then return ns.TF(label, who, ns.Number(n)) end
end

-- The guild's year: a list of cards (empty if there's nothing kept for it).
function ns.WrappedGuildCards(year)
  local keys = monthsOf(year)
  if #keys == 0 then return {} end
  local players, g = ns.AnnalsBetween(year .. "-01", year .. "-12")
  local guildName = ns.GuildName and ns.GuildName() or (GetGuildInfo("player")) or ""
  local cards = {}
  cards[#cards + 1] = { kicker = ns.TF("%d in review", year), big = guildName,
    text = ns.T("The guild's year, card by card. Use the arrows (or your arrow keys)."), tone = "accent" }
  if g.kills + g.deaths > 0 then
    cards[#cards + 1] = { kicker = ns.T("The hunt"), big = ns.Number(g.kills),
      text = ns.TF("enemy players killed by the guild. They killed %s of ours.", ns.Number(g.deaths)), tone = "bad" }
  end
  if g.nights + g.bosses > 0 then
    local t = ns.TF("raid nights, and %s bosses killed.", ns.Number(g.bosses))
    if #g.firsts > 0 then t = t .. " " .. ns.TF("First kills: %s.", ns.ListWords(g.firsts)) end
    cards[#cards + 1] = { kicker = ns.T("The raids"), big = ns.Number(g.nights), text = t, tone = "raid" }
  end
  -- The busiest month, by renown.
  local bestKey, bestN = nil, -1
  for _, key in ipairs(keys) do
    local n = ns.RenownOfMonth(ns.Annal(key).guild)
    if n > bestN then bestKey, bestN = key, n end
  end
  if bestKey and bestN > 0 then
    local c = ns.ChronicleChapter(bestKey)
    cards[#cards + 1] = { kicker = ns.T("The busiest month"), big = ns.MonthName(bestKey, false),
      text = c and ns.TF("In the Chronicle: \"%s\".", c.title) or "", tone = "accent" }
  end
  local lines = {}
  for _, l in ipairs({ topLine(players, "k", "Head hunter: %s, %s killing blows"), topLine(players, "n", "Raider: %s, %s raid nights"),
      topLine(players, "r", "Most rep: %s, %s"), topLine(players, "a", "Achiever: %s, %s achievements") }) do
    lines[#lines + 1] = l
  end
  if #lines > 0 then
    cards[#cards + 1] = { kicker = ns.T("The year's best"), big = ns.AnnalTop(players, "r") or ns.AnnalTop(players, "k") or "",
      text = table.concat(lines, "\n"), tone = "good" }
  end
  if g.joined + g.events + g.ach > 0 then
    cards[#cards + 1] = { kicker = ns.T("The guild"), big = ns.Number(g.active),
      text = ns.TF("players took part. %s new members joined, %s guild events were held and %s achievements were earned.",
        ns.Number(g.joined), ns.Number(g.events), ns.Number(g.ach)), tone = "event" }
  end
  local r = ns.Renown()
  cards[#cards + 1] = { kicker = ns.T("Guild renown"), big = ns.TF("Level %d", r.level),
    text = ns.TF("Together the guild earned %s rep this year. Here's to the next one.", ns.Number(g.rep)), tone = "gold" }
  return cards
end

-- One player's year (their main's): cards, or empty if they have nothing kept.
function ns.WrappedPlayerCards(year, name)
  local players = ns.AnnalsBetween(year .. "-01", year .. "-12")
  local main = ns.Ambiguate(ns.MainOf and ns.MainOf(name) or name, "short")
  local me
  for n, p in pairs(players) do if ns.Key(n) == ns.Key(main) then me, main = p, n end end
  if not me then return {} end
  local cards = {}
  cards[#cards + 1] = { kicker = ns.TF("Your %d", year), big = main, text = ns.T("Your year with the guild."), tone = "accent" }
  local function ranked(field) return placeOf(ns.AnnalRanking(players, field), main) end
  if me.k + me.d > 0 then
    local place = ranked("k")
    cards[#cards + 1] = { kicker = ns.T("Your hunt"), big = ns.Number(me.k),
      text = ns.TF("killing blows on enemy players, and %s deaths.", ns.Number(me.d))
        .. (place and me.k > 0 and (" " .. ns.TF("#%d in the guild.", place)) or ""), tone = "bad" }
  end
  if me.n + me.b > 0 then
    local place = ranked("n")
    cards[#cards + 1] = { kicker = ns.T("Your raids"), big = ns.Number(me.n),
      text = ns.TF("raid nights, %s boss kills.", ns.Number(me.b)) .. (place and me.n > 0 and (" " .. ns.TF("#%d in the guild.", place)) or ""),
      tone = "raid" }
  end
  if me.r > 0 then
    cards[#cards + 1] = { kicker = ns.T("Your rep"), big = ns.Number(me.r),
      text = ns.TF("rep earned with the guild. #%d in the guild.", ranked("r") or 0), tone = "good" }
  end
  -- Your best month: where you did the most.
  local bestKey, bestN = nil, 0
  for _, key in ipairs(monthsOf(year)) do
    local p = (ns.Annal(key).p or {})[main]
    if p then
      local n = (p.k or 0) * 2 + (p.n or 0) * 100 + (p.b or 0) * 50 + (p.r or 0) / 10 + (p.a or 0) * 10
      if n > bestN then bestKey, bestN = key, n end
    end
  end
  if bestKey then
    cards[#cards + 1] = { kicker = ns.T("Your best month"), big = ns.MonthName(bestKey, false),
      text = ns.TF("You were there for %d of the guild's months this year.", me.months), tone = "accent" }
  end
  if me.a + me.l + me.w > 0 then
    cards[#cards + 1] = { kicker = ns.T("And more"), big = ns.Number(me.a),
      text = ns.TF("achievements. %s items won, %s battlegrounds won.", ns.Number(me.l), ns.Number(me.w)), tone = "event" }
  end
  cards[#cards + 1] = { kicker = ns.T("Thank you"), big = ns.T("See you next year"),
    text = ns.T("Every kill, raid night and hello counted. Legacy > Chronicle has the whole story."), tone = "gold" }
  return cards
end

-- The season recap: cards for a season that's over (offset -1 is the last one).
function ns.SeasonRecapCards(offset)
  local boards, s, players = ns.SeasonBoards(offset, 3)
  local cards = { { kicker = s.label, big = s.name, text = ns.T("The season is over. Here's how it went."), tone = "accent" } }
  for _, b in ipairs(boards) do
    local top = b.rows[1]
    if top then
      local rest = {}
      for i = 2, #b.rows do rest[#rest + 1] = ns.TF("#%d %s (%s)", i, b.rows[i].name, ns.Number(b.rows[i].n)) end
      cards[#cards + 1] = { kicker = ns.T(b.board.label), big = top.name,
        text = ns.TF("%s %s.", ns.Number(top.n), ns.T(b.board.unit)) .. (#rest > 0 and ("\n" .. table.concat(rest, "   ")) or ""), tone = "gold" }
    end
  end
  local mine = ns.SeasonPlaces(offset, UnitName("player"))
  local parts = {}
  for _, b in ipairs(ns.SEASON_BOARDS) do
    if mine[b.key] then parts[#parts + 1] = ns.TF("%s #%d", ns.T(b.board and b.board.label or b.label), mine[b.key].place) end
  end
  if #parts > 0 then
    cards[#cards + 1] = { kicker = ns.T("Your season"), big = ns.Ambiguate(UnitName("player") or "", "short"),
      text = table.concat(parts, "\n"), tone = "good" }
  end
  return cards, players
end

function ns.ShowWrapped(year, who)
  year = year or ns.WrappedYear()
  local cards = ns.WrappedGuildCards(year)
  for _, c in ipairs(ns.WrappedPlayerCards(year, who or UnitName("player"))) do cards[#cards + 1] = c end
  if #cards == 0 then
    ns.Say(ns.TF("Nothing kept for %d yet. Warcrest starts keeping each month once it's running.", year))
    return
  end
  ns.db.wrappedSeen = ns.db.wrappedSeen or {}
  ns.db.wrappedSeen[tostring(year)] = true
  if ns.ShowCards then ns.ShowCards(cards) end
end

function ns.ShowSeasonRecap(offset)
  local cards = ns.SeasonRecapCards(offset or -1)
  if ns.ShowCards then ns.ShowCards(cards) end
end

-- For "Needs you": Wrapped is ready and you haven't opened it.
function ns.WrappedNeedsYou()
  if not (ns.db and ns.WrappedTime()) then return nil end
  local year = ns.WrappedYear()
  if ns.db.wrappedSeen and ns.db.wrappedSeen[tostring(year)] then return nil end
  if #monthsOf(year) == 0 then return nil end
  return { kind = "wrapped", title = ns.TF("Guild Wrapped %d", year), kicker = ns.T("Your year in review"),
    text = ns.T("The guild's year and yours, card by card."), button = ns.T("Open"), go = function() ns.ShowWrapped(year) end }
end
