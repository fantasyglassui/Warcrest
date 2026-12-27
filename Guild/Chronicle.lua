--[[
  Warcrest
  The Guild Chronicle: a chapter for every month, written from the Annals.

  Each chapter has a title taken from the month's biggest moment (a first
  kill, a war won, a month of blood), then short paragraphs about the raids,
  the fighting, the wars and the guild, and the month's heroes. Being named a
  hero earns In the Chronicle (the Chronicled). The website writes the same
  chapters in English from the uploaded Annals (web/site/lib/chronicle.ts).
]]

local _, ns = ...

local function plural(n, one, many) return ns.TP(n, one, many, n) end

-- "a", "a and b", "a, b and c".
function ns.ListWords(list)
  if #list == 0 then return "" end
  if #list == 1 then return list[1] end
  local head = {}
  for i = 1, #list - 1 do head[i] = list[i] end
  return ns.TF("%s and %s", table.concat(head, ", "), list[#list])
end

-- The month's heroes: { { name, why } }, from its Annals (top raider, killer, earner, achiever).
local HEROES = {
  { field = "n", one = "%s: the most raid nights (%d)" },
  { field = "k", one = "%s: the most killing blows (%d)" },
  { field = "r", one = "%s: the most rep earned (%s)", number = true },
  { field = "a", one = "%s: the most achievements (%d)" },
}
function ns.ChronicleHeroes(m)
  local out = {}
  for _, h in ipairs(HEROES) do
    local name, n = ns.AnnalTop(m.p or {}, h.field)
    if name and n > 0 then
      out[#out + 1] = { name = name, field = h.field, n = n,
        why = ns.TF(h.one, name, h.number and ns.Number(n) or n) }
    end
  end
  return out
end

local function chapterTitle(g)
  local firsts = g.firsts or {}
  if #firsts > 0 then return ns.TF("The Month %s Fell", firsts[#firsts]) end
  local best, margin
  for guild, r in pairs(g.rivals or {}) do
    local d = (r.k or 0) - (r.d or 0)
    if d > 0 and (not margin or d > margin) then best, margin = guild, d end
  end
  if best then return ns.TF("The War with <%s>", best) end
  if (g.kills or 0) >= 100 then return ns.T("A Month of Blood") end
  if (g.joined or 0) >= 5 then return ns.T("New Faces") end
  if (g.nights or 0) >= 4 then return ns.T("Steady Raiding") end
  if (g.events or 0) >= 3 then return ns.T("Gatherings") end
  return ns.T("A Quiet Month")
end

-- A chapter: { key, number, kicker ("Chapter 3 · January 2027"), title, paragraphs = { text }, heroes }.
function ns.ChronicleChapter(key)
  local m = ns.Annal(key)
  if not m then return nil end
  local g = m.guild
  local number = 1
  for i, k in ipairs(ns.AnnalKeys()) do if k == key then number = i end end
  local paras = {}

  -- Raids.
  if (g.nights or 0) > 0 or (g.bosses or 0) > 0 then
    local t = plural(g.nights or 0, "The guild held 1 raid night", "The guild held %d raid nights") .. " "
      .. plural(g.bosses or 0, "and killed 1 boss.", "and killed %d bosses.")
    local firsts = g.firsts or {}
    if #firsts > 0 then t = t .. " " .. ns.TF("For the first time, %s fell.", ns.ListWords(firsts)) end
    local who, n = ns.AnnalTop(m.p or {}, "n")
    if who and n > 1 then t = t .. " " .. ns.TF("%s came to the most, %d nights.", who, n) end
    paras[#paras + 1] = t
  end

  -- The fighting.
  if (g.kills or 0) + (g.deaths or 0) > 0 then
    local t = ns.TF("In the open world, guildmates killed %d enemy players and lost %d of their own.", g.kills or 0, g.deaths or 0)
    local who, n = ns.AnnalTop(m.p or {}, "k")
    if who and n > 0 then t = t .. " " .. ns.TF("%s led the hunt with %d killing blows.", who, n) end
    if (g.bwon or 0) > 0 and (g.blost or 0) > 0 then
      t = t .. " " .. ns.TF("They won %d battles and lost %d.", g.bwon, g.blost)
    elseif (g.bwon or 0) > 0 then
      t = t .. " " .. plural(g.bwon, "They won the 1 battle they fought.", "They won all %d battles they fought.")
    elseif (g.blost or 0) > 0 then
      t = t .. " " .. plural(g.blost, "They lost the 1 battle they fought.", "They lost the %d battles they fought.")
    end
    paras[#paras + 1] = t
  end

  -- The wars with rival guilds.
  local wars = {}
  for guild, r in pairs(g.rivals or {}) do wars[#wars + 1] = { guild = guild, k = r.k or 0, d = r.d or 0 } end
  table.sort(wars, function(a, b) return a.k + a.d > b.k + b.d end)
  if #wars > 0 then
    local parts = {}
    for i = 1, math.min(3, #wars) do
      local w = wars[i]
      parts[#parts + 1] = w.k > w.d and ns.TF("<%s> was beaten, %d kills to %d.", w.guild, w.k, w.d)
        or w.k < w.d and ns.TF("<%s> had the better of us, %d kills to %d.", w.guild, w.d, w.k)
        or ns.TF("<%s> fought us to a standstill, %d kills each.", w.guild, w.k)
    end
    paras[#paras + 1] = table.concat(parts, " ")
  end

  -- The guild.
  local guildBits = {}
  if (g.joined or 0) > 0 then guildBits[#guildBits + 1] = plural(g.joined, "1 new member joined.", "%d new members joined.") end
  if (g.events or 0) > 0 then guildBits[#guildBits + 1] = plural(g.events, "1 guild event was held.", "%d guild events were held.") end
  if (g.ach or 0) > 0 then guildBits[#guildBits + 1] = plural(g.ach, "1 achievement was earned.", "%d achievements were earned.") end
  if (g.rep or 0) > 0 then guildBits[#guildBits + 1] = ns.TF("Together the guild earned %s rep.", ns.Number(g.rep)) end
  if #guildBits > 0 then paras[#paras + 1] = table.concat(guildBits, " ") end

  if #paras == 0 then paras[1] = ns.T("The record for this month is quiet. Perhaps the guild was resting, or Warcrest wasn't watching yet.") end

  return { key = key, number = number, title = chapterTitle(g), paragraphs = paras, heroes = ns.ChronicleHeroes(m),
    kicker = ns.TF("Chapter %d", number) .. "  ·  " .. ns.MonthName(key), month = ns.MonthName(key) }
end

-- Every chapter's key, newest first.
function ns.ChronicleKeys()
  local keys, out = ns.AnnalKeys(), {}
  for i = #keys, 1, -1 do out[#out + 1] = keys[i] end
  return out
end

-- In the Chronicle: named a hero of a month that's over.
local cache, stamp
ns.STAT_PROVIDERS = ns.STAT_PROVIDERS or {}
ns.STAT_PROVIDERS["chronicleHero"] = function(name)
  local s = (ns.AnnalsVersion and ns.AnnalsVersion() or 0) .. "/" .. select(4, ns.MonthRange(0))
  if not cache or stamp ~= s then
    cache, stamp = {}, s
    local _, _, _, thisKey = ns.MonthRange(0)
    for _, key in ipairs(ns.AnnalKeys()) do
      local m = ns.Annal(key)
      if key < thisKey and m then
        local named = {}
        for _, h in ipairs(ns.ChronicleHeroes(m)) do
          local k = ns.Key(h.name)
          if not named[k] then -- once a month, however many ways
            named[k] = true
            cache[k] = cache[k] or {}
            table.insert(cache[k], (m.to or 1) - 1)
          end
        end
      end
    end
  end
  local main = ns.MainOf and ns.MainOf(name) or name
  return cache[ns.Key(ns.Ambiguate(main, "short"))] or {}
end
