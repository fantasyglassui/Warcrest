--[[
  Warcrest
  Boss tactic cards: officers write a short card for each boss, a line for
  everyone and one per role. When you target the boss (out of combat, in a
  raid or dungeon), the card pops up with the line for everyone and the one
  for your role. Raids > Tactics lists them all.

  Written by the guild's officers, so they match how your guild does it (and
  Forever's own bosses), not someone else's guide.
  Shared record: BT { enc (the boss), role, text } (officers; the newest counts).
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

ns.TACTIC_ROLES = { "all", "tank", "healer", "dps" }
local ROLE_OK = { all = true, tank = true, healer = true, dps = true }
local TEXT_MAX = 150

local cache, stamp
local function all()
  local s = ns.LedgerStamp("BT")
  if cache and stamp == s then return cache end
  cache, stamp = {}, s
  for _, e in ipairs(ns.LedgerEntries("BT")) do
    if ROLE_OK[e.role] and (e.enc or "") ~= "" and ns.IsOfficerName(e.a) then
      local key = e.enc:lower()
      local c = cache[key] or { boss = e.enc, lines = {} }
      cache[key] = c
      c.lines[e.role] = (e.text or "") ~= "" and e.text or nil
      c.by, c.t = Ambiguate(e.a, "short"), e.t
    end
  end
  for key, c in pairs(cache) do if not next(c.lines) then cache[key] = nil end end
  return cache
end

function ns.TacticCard(boss)
  return boss and all()[tostring(boss):lower()]
end

function ns.TacticCards()
  local out = {}
  for _, c in pairs(all()) do out[#out + 1] = c end
  table.sort(out, function(a, b) return a.boss < b.boss end)
  return out
end

function ns.SetTactic(boss, role, text)
  if not ns.IsAddonOfficer() or not ROLE_OK[role] then return false end
  boss = strtrim(tostring(boss or "")):gsub("[|\r\n]", ""):sub(1, 40)
  if boss == "" then return false end
  text = strtrim(tostring(text or "")):gsub("[|\r\n]", " "):sub(1, TEXT_MAX)
  return ns.LedgerAdd("BT", { enc = boss, role = role, text = text }) and true or false
end

-- The lines to show you: everyone's, then your role's.
function ns.TacticLinesFor(boss, role)
  local c = ns.TacticCard(boss)
  if not c then return nil end
  local out = {}
  if c.lines.all then out[#out + 1] = { role = "all", text = c.lines.all } end
  role = role or ns.MyRaidRole()
  if c.lines[role] then out[#out + 1] = { role = role, text = c.lines[role] } end
  return out
end

------------------------------------------------------------------------
-- Popping up when you target the boss
------------------------------------------------------------------------
local function onTarget()
  if ns.db.tacticCards == false or InCombatLockdown() or not ns.InPvEInstance() then return end
  local name = ns.Usable(UnitName("target"))
  if type(name) ~= "string" or UnitIsPlayer("target") then return end
  local c = ns.TacticCard(name)
  if not c then return end
  ns.db.tacticsSeen = ns.db.tacticsSeen or {}
  local day = date("%Y-%m-%d")
  if ns.db.tacticsSeen[c.boss:lower()] == day then return end
  ns.db.tacticsSeen[c.boss:lower()] = day
  if ns.ShowTacticCard then ns.ShowTacticCard(c.boss) end
end
ns.OnEvent("PLAYER_TARGET_CHANGED", function() pcall(onTarget) end)
