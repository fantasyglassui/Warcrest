--[[
  Warcrest
  Guild trivia: fun facts from the guild's own history, one a day on Home's
  poll card when there's no poll or quote to show. Worked out from the kill
  log, raid nights and loot everyone already has; nothing is shared.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local cache, cacheStamp

-- Every fact we can tell right now, as lines.
function ns.GuildTrivia()
  local stamp = ns.LedgerVersion() .. "/" .. (ns.HistoryVersion and ns.HistoryVersion() or 0)
    .. "/" .. #(ns.db.killLog or {})
  if cache and cacheStamp == stamp then return cache end
  local facts = {}

  -- Most killing blows by one guildmate in one day, and the most killed enemy.
  local perDay, dayOf, victims, victimNames = {}, {}, {}, {}
  for _, k in ipairs(ns.db.killLog or {}) do
    if not ns.KillHidden(k) then
      local kb = ns.KillingBlow(k)
      if kb then
        local key = ns.Key(kb) .. "@" .. date("%Y-%m-%d", k.t)
        perDay[key] = (perDay[key] or 0) + 1
        dayOf[key] = { name = Ambiguate(kb, "short"), t = k.t }
      end
      local v = ns.Key(Ambiguate(k.victim or "", "short"))
      victims[v] = (victims[v] or 0) + 1
      victimNames[v] = Ambiguate(k.victim or "", "short")
    end
  end
  local bestKey, best = nil, 0
  for key, n in pairs(perDay) do
    if n > best or (n == best and bestKey and key < bestKey) then bestKey, best = key, n end
  end
  if best >= 3 then
    local d = dayOf[bestKey]
    facts[#facts + 1] = ns.TF("Most kills in one day: %s, %d on %s.", d.name, best, ns.Date("%b %d, %Y", d.t))
  end
  local topV, topN = nil, 0
  for v, n in pairs(victims) do
    if n > topN or (n == topN and topV and v < topV) then topV, topN = v, n end
  end
  if topV and topN >= 3 then
    facts[#facts + 1] = ns.TF("The enemy we've killed most: %s, %d times.", victimNames[topV], topN)
  end

  -- The longest raid night.
  local ends = {}
  for _, e in ipairs(ns.LedgerEntries("RE")) do ends[e.ref] = e.t end
  local longest, longestS
  for _, s in ipairs(ns.LedgerEntries("RS")) do
    local to = ends[s.id]
    if to and to > s.t and to - s.t < 12 * 3600 and (not longest or to - s.t > longest) then longest, longestS = to - s.t, s end
  end
  if longest and longest >= 3600 then
    facts[#facts + 1] = ns.TF("Longest raid night: %s, %s on %s.", longestS.title ~= "" and longestS.title or ns.T("a raid"),
      ns.DurationText(longest), ns.Date("%b %d, %Y", longestS.t))
  end

  -- The item won most often.
  local items = {}
  for _, l in ipairs(ns.LootHistory and ns.LootHistory() or {}) do
    items[l.item] = (items[l.item] or 0) + 1
  end
  local topI, topIn = nil, 0
  for item, n in pairs(items) do
    if n > topIn or (n == topIn and topI and item < topI) then topI, topIn = item, n end
  end
  if topI and topIn >= 2 then facts[#facts + 1] = ns.TF("Most won item: %s, %d times.", topI, topIn) end

  cache, cacheStamp = facts, stamp
  return facts
end

-- Today's fact (a different one each day, the same for everyone with the same history).
function ns.TriviaOfTheDay(now)
  local facts = ns.GuildTrivia()
  if #facts == 0 then return nil end
  return facts[math.floor((now or GetServerTime()) / 86400) % #facts + 1]
end
