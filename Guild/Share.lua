--[[
  Warcrest
  Sharing in guild chat: a raid, a kill or an achievement goes into your chat
  box as a line of plain text, ready to send (you press Enter; Warcrest never
  posts it for you). When you do send it, guildmates with Warcrest also get a
  clickable line under it that opens the raid, kill or achievement.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local pending -- { text, kind, id, at }: the last line put in your chat box

local function plain(text)
  return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|H.-|h(.-)|h", "%1"))
end

local function toChatBox(text, kind, id)
  if not text then return false end
  text = plain(text):sub(1, 250)
  pending = { text = text, kind = kind, id = tostring(id or ""), at = GetTime() }
  -- Forever has the newer ChatFrameUtil; older clients the globals.
  local util = ChatFrameUtil or {}
  local insert = util.InsertLink or ChatEdit_InsertLink
  if insert and insert(text) then return true end
  local open = util.OpenChat or ChatFrame_OpenChat
  if open then open(text) return true end
  return false
end
ns.ShareToChatBox = toChatBox

function ns.RaidShareText(id)
  local e = ns.RaidEvent(id)
  if not e then return nil end
  local mk = ns.RaidMakeup and ns.RaidMakeup(id)
  local text = ns.TF("[%s] %s, %s", ns.BRAND or "Warcrest", e.title, ns.Date("%a %b %d %H:%M", e.start))
  if mk then text = text .. " - " .. ns.TP(mk.accept, "%d signed up", "%d signed up", mk.accept) end
  return text .. ". " .. ns.T("Sign up in Warcrest!")
end

function ns.ShareRaid(id)
  return toChatBox(ns.RaidShareText(id), "raid", id)
end

function ns.ShareKill(k)
  if not k then return false end
  return toChatBox(("[%s] %s"):format(ns.BRAND or "Warcrest", ns.DescribeKill(k)), "kill", k.t)
end

-- When you send the line you were given, tell the others with Warcrest.
ns.OnEvent("CHAT_MSG_GUILD", function(msg, sender)
  local p = pending
  if not p or GetTime() - p.at > 300 then return end
  msg, sender = ns.Usable(msg), ns.Usable(sender)
  if type(msg) ~= "string" or type(sender) ~= "string" or not ns.IsMe(sender) then return end
  if msg ~= p.text then return end
  pending = nil
  ns.Send("SH", p.kind, p.id)
end)

local LABELS = {
  raid = "Open the raid",
  kill = "Open the kill log",
  ach = "Open their achievements",
}

ns.OnMessage("SH", function(parts, sender)
  local kind, id = parts[2], parts[3]
  if not LABELS[kind] or ns.IsMe(sender) then return end
  local who = Ambiguate(sender, "short")
  local text = ns.T(LABELS[kind])
  if kind == "raid" then
    local e = ns.RaidEvent(id)
    if not e then return end
    text = e.title
  elseif kind == "ach" then
    id = who
  end
  ns.Say(ns.TF("%s shared: %s", ns.Link("player", who, who, "ffffff"), ns.Link(kind, id, text)))
end)
