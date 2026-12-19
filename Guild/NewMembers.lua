--[[
  Warcrest
  The new-member welcome: someone who joined in the last two weeks gets a
  window, once, with the guild's welcome message, its rules (with "I accept
  the rules"), the raids coming up and the guild's Discord invite, if officers
  set them (/wc welcome set, /wc rules set, /wc guilddiscord set).

  Accepting is a shared record (RU { ref = the rules' id }), so officers see
  who has: on the player card and Officers > To-do. When officers change the
  rules, accepting starts over for the new ones.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local NEW_FOR = 14 * 86400

-- When a member accepted the rules as they are now (time), or nil.
function ns.AcceptedRules(name)
  local rules = ns.GuildText("rules")
  if not rules or not name then return nil end
  local k, when = ns.Key(Ambiguate(name, "short")), nil
  for _, e in ipairs(ns.LedgerEntries("RU")) do
    if e.ref == rules.id and ns.Key(e.a) == k then when = e.t end
  end
  return when
end

function ns.AcceptRules()
  local rules = ns.GuildText("rules")
  if not rules then return false end
  if ns.AcceptedRules(UnitName("player")) then return true end
  return ns.LedgerAdd("RU", { ref = rules.id }) and true or false
end

-- New members (last 30 days) who haven't accepted the rules as they are now.
function ns.NewMembersWithoutRules()
  if not ns.GuildText("rules") then return {} end
  local out = {}
  for _, n in ipairs(ns.NewMembers and ns.NewMembers(30) or {}) do
    if not ns.AcceptedRules(n.name) then out[#out + 1] = Ambiguate(n.name, "short") end
  end
  return out
end

-- Whether you're new (joined in the last two weeks) and haven't had the welcome.
function ns.NeedsNewMemberWelcome()
  if ns.IsAddonOfficer() or ns.db.newMemberWelcomed then return false end
  local since = ns.MemberSince and ns.MemberSince(UnitName("player"))
  if not since or GetServerTime() - since > NEW_FOR then return false end
  -- Only when there's something to show.
  return ns.GuildText("welcome") ~= nil or ns.GuildText("rules") ~= nil or ns.GuildText("discord") ~= nil
end

table.insert(ns.OnGuildReady, function()
  -- After the guild's record has caught up (it holds the texts).
  C_Timer.After(90, function()
    if ns.NeedsNewMemberWelcome() and not InCombatLockdown() and ns.ShowNewMemberWelcome then
      ns.ShowNewMemberWelcome()
    end
  end)
end)
