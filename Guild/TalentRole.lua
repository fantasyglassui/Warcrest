--[[
  Warcrest
  Your spec and role from your talents: the tree you've put the most points
  in names your spec (Protection, Holy, Fury...) and the role that goes with
  it. Warcrest fills them in on your profile, so sign-ups and the roster
  show them without anyone typing them, and keeps them up to date when you
  respec. A spec or role you typed in yourself is left alone.

  Switch it off in Settings (ns.db.specFromTalents = false).
]]

local _, ns = ...

-- Each class's trees in the game's order, and the role each one plays.
-- A Feral druid could be either: dps, unless your profile says tank.
local TREES = {
  WARRIOR = { { "Arms", "dps" }, { "Fury", "dps" }, { "Protection", "tank" } },
  PALADIN = { { "Holy", "healer" }, { "Protection", "tank" }, { "Retribution", "dps" } },
  PRIEST = { { "Discipline", "healer" }, { "Holy", "healer" }, { "Shadow", "dps" } },
  SHAMAN = { { "Elemental", "dps" }, { "Enhancement", "dps" }, { "Restoration", "healer" } },
  DRUID = { { "Balance", "dps" }, { "Feral Combat", "dps", "tank" }, { "Restoration", "healer" } },
  HUNTER = { { "Beast Mastery", "dps" }, { "Marksmanship", "dps" }, { "Survival", "dps" } },
  ROGUE = { { "Assassination", "dps" }, { "Combat", "dps" }, { "Subtlety", "dps" } },
  MAGE = { { "Arcane", "dps" }, { "Fire", "dps" }, { "Frost", "dps" } },
  WARLOCK = { { "Affliction", "dps" }, { "Demonology", "dps" }, { "Destruction", "dps" } },
}

-- spec name, role (or nil with no points spent).
function ns.TalentSpec(class, trees, split, wasRole)
  local spec, most = nil, 0
  for i, n in ipairs(split or {}) do if n > most then spec, most = i, n end end
  if not spec then return nil end
  local known = TREES[class] or {}
  local name = trees and trees[spec] or ""
  -- By name first (the game's order could differ), then by place.
  local entry
  for _, t in ipairs(known) do if t[1] == name then entry = t end end
  entry = entry or known[spec]
  if name == "" then name = entry and entry[1] or "" end
  local role = entry and entry[2] or "dps"
  if entry and entry[3] and wasRole == entry[3] then role = entry[3] end
  return ns.T(name), role
end

function ns.MemberTalentSpec(name)
  local b = ns.db.talents and ns.db.talents[ns.Key(name)]
  if not b then return nil end
  local p = ns.MemberProfile and ns.MemberProfile(name)
  return ns.TalentSpec(b.class, b.trees, b.split, p and p.role)
end

function ns.OnMyTalents(b)
  if ns.db.specFromTalents == false or not IsInGuild() then return end
  local mine = ns.MemberProfile(UnitName("player"))
  if not mine then return end -- no profile yet: it's filled in when you make one
  local spec, role = ns.TalentSpec(b.class, b.trees, b.split, mine.role)
  if not spec then return end
  local last = ns.db.autoSpec or {}
  -- Only what you didn't type yourself: empty, or what Warcrest put there last time.
  local newSpec = (mine.spec == "" or mine.spec == last.spec) and spec or mine.spec
  local newRole = (mine.role == "" or mine.role == last.role) and role or mine.role
  if newSpec == mine.spec and newRole == mine.role then return end
  ns.db.autoSpec = { spec = newSpec == spec and spec or last.spec, role = newRole == role and role or last.role }
  local days = {}
  for i = 1, 7 do days[i] = mine.days[i] and "1" or "0" end
  ns.LedgerAdd("PF", { spec = newSpec, role = newRole, days = table.concat(days), hours = mine.hours,
    bday = mine.bday, ilvl = mine.ilvl, note = mine.note })
  ns.Say(ns.TF("Your profile now says %s (%s), from your talents.", newSpec, ns.T(newRole)))
end
