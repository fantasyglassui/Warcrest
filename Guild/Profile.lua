--[[
  Warcrest
  Player profiles: everything the guild's shared history says about one
  member, for their player card. PvP (kills, assists, deaths, streaks,
  nemesis), DKP, attendance and loot.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

-- The entry in a { key = count } table with the highest count.
local function most(counts, names)
  local bestKey, bestN
  for k, n in pairs(counts) do
    if not bestN or n > bestN or (n == bestN and names[k] < names[bestKey]) then bestKey, bestN = k, n end
  end
  if bestKey then return names[bestKey], bestN end
end

function ns.PlayerProfile(name)
  local key = ns.Key(name)
  local p = { name = name }

  -- Roster details.
  p.member = ns.Member(name)

  -- PvP: this month and all time.
  local monthFrom, monthTo = ns.MonthRange(0)
  p.kills, p.monthKills, p.assists = 0, 0, 0
  local victims, victimNames = {}, {}
  local mates, mateNames = {}, {} -- who they kill alongside most
  for _, k in ipairs(ns.db.killLog or {}) do
    if not ns.KillHidden(k) then
      local there = false
      for _, n in ipairs(k.killers) do if ns.Key(n) == key then there = true break end end
      if there then
        for _, n in ipairs(k.killers) do
          local nk = ns.Key(n)
          if nk ~= key then
            mates[nk] = (mates[nk] or 0) + 1
            mateNames[nk] = Ambiguate(n, "short")
          end
        end
      end
      if ns.Key(ns.KillingBlow(k)) == key then
        p.kills = p.kills + 1
        if not p.firstKill or k.t < p.firstKill.t then p.firstKill = k end
        if k.t >= monthFrom and k.t < monthTo then p.monthKills = p.monthKills + 1 end
        local v = ns.Key(k.victim)
        victims[v] = (victims[v] or 0) + 1
        victimNames[v] = k.victim
      else
        for _, a in ipairs(ns.Assists(k)) do
          if ns.Key(a) == key then p.assists = p.assists + 1 end
        end
      end
    end
  end
  p.favorite, p.favoriteCount = most(victims, victimNames)
  p.partner, p.partnerCount = most(mates, mateNames)

  p.deaths = 0
  local killers, killerNames = {}, {}
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and ns.Key(d.who) == key then
      p.deaths = p.deaths + 1
      if d.killer and d.killer ~= "" then
        local short = Ambiguate(d.killer, "short")
        local k = ns.Key(short)
        killers[k] = (killers[k] or 0) + 1
        killerNames[k] = short
      end
    end
  end
  p.nemesis, p.nemesisCount = most(killers, killerNames)

  p.streak = ns.CurrentStreak and ns.CurrentStreak(name) or 0
  p.bestStreak = 0
  if ns.BestStreaks then
    for _, s in ipairs(ns.BestStreaks()) do
      if ns.Key(s.name) == key then p.bestStreak = s.count break end
    end
  end

  -- DKP, attendance and loot.
  p.dkp = ns.Balance(name)
  p.attended, p.raids, p.noShows = ns.Attendance(name)
  local main = ns.MainOf(name)
  if main and ns.Key(main) ~= key then p.main = main end
  p.alts = ns.AltsOf(name)
  p.loot, p.itemsWon = {}, 0
  for _, l in ipairs(ns.LootHistory()) do
    if ns.Key(l.winner) == key then
      p.itemsWon = p.itemsWon + 1
      if #p.loot < 4 then p.loot[#p.loot + 1] = l end
    end
  end
  -- Raid bosses they were there for.
  p.bossKills = ns.BossKillTimes and #ns.BossKillTimes(name) or 0
  p.bossFirsts = ns.BossKillTimes and #ns.BossKillTimes(name, true) or 0

  -- Wishlist: what they still want.
  p.wishes, p.wishNeed = {}, 0
  for _, w in ipairs(ns.Wishes and ns.Wishes(name) or {}) do
    if not w.won then
      p.wishes[#p.wishes + 1] = w
      if w.prio == "need" then p.wishNeed = p.wishNeed + 1 end
    end
  end
  return p
end

-- /warcrest stats: your own numbers in one go, in chat.
function ns.MyStats(name)
  name = name or UnitName("player")
  local p = ns.PlayerProfile(name)
  local total, today, _, rankName = ns.Rep(name)
  local kd = p.deaths > 0 and ("%.1f"):format(p.kills / p.deaths) or tostring(p.kills)
  return {
    ns.TF("PvP kills: %d this month, %d in all. Deaths: %d. K/D %s. Best streak: %d.", p.monthKills, p.kills, p.deaths, kd, p.bestStreak),
    ns.TF("Guild rep: %s, %s (%s today).", ns.T(rankName), ns.Number(total), ns.Number(today)),
    ns.TF("Raid nights in 30 days: %d of %d. Bosses: %d. Items won: %d. DKP: %d.", p.attended or 0, p.raids or 0,
      p.bossKills, p.itemsWon, p.dkp or 0),
    ns.TF("Achievements: %d.", ns.AchievementCount and ns.AchievementCount(name) or 0),
  }
end

function ns.ShowMyStats()
  ns.Say(ns.T("Your numbers:"))
  for _, line in ipairs(ns.MyStats()) do print("   " .. line) end
end
