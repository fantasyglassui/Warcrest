--[[
  Warcrest
  PvP death recap: when an enemy player kills you out in the world, a small
  window says what happened, as far as the game lets an add-on see it (WoW:
  Forever has no combat log for add-ons): who killed you (level, class,
  guild), who else was on you, how long the fight lasted and how fast your
  health went, how many times they've killed you before, and your note on
  them. From there you can call for help or write a note on them, which
  then shows on their name plate.

  Turn it off in Settings (ns.db.deathRecap = false).
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local FORGET = 30           -- seconds out of combat before the attackers are forgotten
local seen = {}             -- short name -> { name, level, class, classFile, guild, first, last }
local health = {}           -- { t, pct } samples while you're in a fight
local fightStart, lastCombat = nil, 0

function ns.NoteAttacker(unit, name)
  local short = Ambiguate(name, "short")
  local now = GetTime()
  local s = seen[short]
  if not s then
    s = { name = short, first = now }
    seen[short] = s
    local okL, level = pcall(UnitLevel, unit)
    s.level = okL and tonumber(ns.Usable(level)) or nil
    local okC, class, classFile = pcall(UnitClass, unit)
    if okC then s.class, s.classFile = ns.Usable(class), ns.Usable(classFile) end
    local okG, guild = pcall(GetGuildInfo, unit)
    s.guild = okG and ns.Usable(guild) or nil
  end
  s.last = now
end

local function sampleHealth()
  if ns.InPvEInstance() then return end
  local okH, hp = pcall(UnitHealth, "player")
  local okM, max = pcall(UnitHealthMax, "player")
  hp, max = okH and tonumber(ns.Usable(hp)), okM and tonumber(ns.Usable(max))
  if not (hp and max and max > 0) then return end
  health[#health + 1] = { t = GetTime(), pct = hp / max }
  if #health > 60 then table.remove(health, 1) end
end
ns.OnEvent("UNIT_HEALTH", function(unit) if unit == "player" then sampleHealth() end end)

ns.OnEvent("PLAYER_REGEN_DISABLED", function()
  local now = GetTime()
  if now - lastCombat > FORGET then wipe(seen); wipe(health); fightStart = now end
  fightStart = fightStart or now
  sampleHealth()
end)
ns.OnEvent("PLAYER_REGEN_ENABLED", function() lastCombat = GetTime() end)

local function describe(s)
  local bits = {}
  if s.level and s.level > 0 then bits[#bits + 1] = tostring(s.level) end
  if s.class then bits[#bits + 1] = s.class end
  local text = s.name
  if #bits > 0 then text = text .. " (" .. table.concat(bits, " ") .. ")" end
  if s.guild and s.guild ~= "" then text = text .. " <" .. s.guild .. ">" end
  return text
end

-- How many times this enemy has killed you before (your own deaths log).
local function timesKilledBy(killer)
  local me, k, n = ns.Key(UnitName("player")), ns.Key(Ambiguate(killer, "short")), 0
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and ns.Key(d.who or "") == me and ns.Key(Ambiguate(d.killer or "", "short")) == k then n = n + 1 end
  end
  return n
end

-- The recap: { killer, lines = { ... } }.
function ns.BuildDeathRecap(killer, now)
  now = now or GetTime()
  local short = Ambiguate(killer, "short")
  local s = seen[short] or { name = short }
  if not s.guild and ns.EnemyGuild then s.guild = ns.EnemyGuild(killer) end
  local lines = { ns.TF("Killed by %s", describe(s)) }
  local others = {}
  for name, o in pairs(seen) do
    if name ~= short and o.last and now - o.last <= 15 then others[#others + 1] = describe(o) end
  end
  table.sort(others)
  if #others > 0 then lines[#lines + 1] = ns.TF("Also on you: %s", table.concat(others, ", ")) end
  if fightStart then
    local fight = math.max(1, math.floor(now - fightStart + 0.5))
    local text = ns.TP(fight, "The fight lasted %d second.", "The fight lasted %d seconds.", fight)
    -- From the last time you were above 80% health to dead.
    local from
    for i = #health, 1, -1 do if health[i].pct >= 0.8 then from = health[i].t break end end
    if from and now - from < fight then
      local secs = math.max(1, math.floor(now - from + 0.5))
      text = text .. " " .. ns.TP(secs, "You went from full health to dead in %d second.", "You went from full health to dead in %d seconds.", secs)
    end
    lines[#lines + 1] = text
  end
  local before = timesKilledBy(killer)
  if before > 0 then lines[#lines + 1] = ns.TP(before, "%s has killed you once before.", "%s has killed you %d times before.", short, before) end
  if ns.WantedInfo and ns.WantedInfo(short) then lines[#lines + 1] = "|cffb56cff" .. ns.T("On the guild's Wanted list.") .. "|r" end
  local note = ns.EnemyNote and ns.EnemyNote(short)
  if note then lines[#lines + 1] = ns.TF("Your note: %s", note) end
  return { killer = short, lines = lines }
end

function ns.OnPvPDeath(killer)
  if ns.db.deathRecap == false then return end
  local r = ns.BuildDeathRecap(killer)
  if ns.ShowDeathRecap then ns.ShowDeathRecap(r) end
end
