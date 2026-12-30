--[[
  Warcrest
  Ready check summary: when a ready check ends, the raid leader, assistants
  and whoever started it get one line in chat: who wasn't ready, who didn't
  answer (away from the keyboard?) and who's offline. From the game's own
  ready check events; nothing is sent.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local check -- { by, answers = { name -> "ready" | "notready" }, members = { name -> online } }

local function short(n) return Ambiguate(n or "", "short") end

ns.OnEvent("READY_CHECK", function(initiator)
  if not ns.InHomeRaid() then check = nil return end
  check = { by = short(ns.Usable(initiator) or ""), answers = {}, members = {} }
  for i = 1, GetNumGroupMembers() or 0 do
    local ok, name, _, _, _, _, _, _, online = pcall(GetRaidRosterInfo, i)
    name = ok and ns.Usable(name)
    if name then check.members[short(name)] = ns.Usable(online) and true or false end
  end
  -- Whoever starts it is ready.
  if check.by ~= "" then check.answers[check.by] = "ready" end
end)

ns.OnEvent("READY_CHECK_CONFIRM", function(unit, isReady)
  if not check then return end
  local ok, name = pcall(UnitName, unit)
  name = ok and ns.Usable(name)
  if name then check.answers[short(name)] = ns.Usable(isReady) and "ready" or "notready" end
end)

-- The summary: { notReady = {...}, noAnswer = {...}, offline = {...} }, sorted.
function ns.ReadyCheckSummary(c)
  c = c or check
  local out = { notReady = {}, noAnswer = {}, offline = {} }
  if not c then return out end
  for name, online in pairs(c.members) do
    local a = c.answers[name]
    if not online then out.offline[#out.offline + 1] = name
    elseif a == "notready" then out.notReady[#out.notReady + 1] = name
    elseif a ~= "ready" then out.noAnswer[#out.noAnswer + 1] = name end
  end
  table.sort(out.notReady)
  table.sort(out.noAnswer)
  table.sort(out.offline)
  return out
end

ns.OnEvent("READY_CHECK_FINISHED", function()
  local c = check
  check = nil
  if not c then return end
  local ok, leader = pcall(UnitIsGroupLeader, "player")
  local ok2, assist = pcall(UnitIsGroupAssistant, "player")
  local mine = ns.IsMe(c.by) or (ok and ns.Usable(leader)) or (ok2 and ns.Usable(assist))
  if not mine then return end
  local s = ns.ReadyCheckSummary(c)
  if #s.notReady + #s.noAnswer + #s.offline == 0 then
    ns.Say(ns.T("Ready check: everyone is ready."))
    return
  end
  local parts = {}
  if #s.notReady > 0 then parts[#parts + 1] = ns.TF("not ready: %s", table.concat(s.notReady, ", ")) end
  if #s.noAnswer > 0 then parts[#parts + 1] = ns.TF("no answer (away?): %s", table.concat(s.noAnswer, ", ")) end
  if #s.offline > 0 then parts[#parts + 1] = ns.TF("offline: %s", table.concat(s.offline, ", ")) end
  ns.Say(ns.TF("Ready check: %s.", table.concat(parts, "; ")))
end)
