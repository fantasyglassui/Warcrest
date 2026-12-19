--[[
  Warcrest
  Clickable links in Warcrest's own chat lines: a raid opens on the Raids
  page, a name opens the player card, and so on.

  These are the game's own "addon" links (|Haddon:Warcrest:kind:id|h[text]|h),
  which it hands to add-ons when clicked: nothing of the game's is replaced
  or hooked, so nothing can taint. They only ever appear in lines Warcrest
  prints itself; other players' chat is never changed.
]]

local _, ns = ...

local handlers = {}
local COLOR = "66ccff"

-- A link for one of Warcrest's chat lines. kind: raid, player, kill, ach, tab.
function ns.Link(kind, id, text, color)
  text = tostring(text or "")
  if text == "" then return "" end
  -- (Raid ids have colons in them, which a link can't: they travel as ~.)
  id = tostring(id or ""):gsub("[|%[%]~]", ""):gsub(":", "~")
  return ("|cff%s|Haddon:Warcrest:%s:%s|h[%s]|h|r"):format(color or COLOR, kind, id, (text:gsub("[%[%]|]", "")))
end

-- Links as plain text (for banners, which can't be clicked).
function ns.Unlink(text)
  if type(text) ~= "string" then return text end
  return (text:gsub("|cff%x%x%x%x%x%x|Haddon:.-|h%[(.-)%]|h|r", "%1"):gsub("|Haddon:.-|h%[?(.-)%]?|h", "%1"))
end

function ns.OnLinkClick(kind, fn) handlers[kind] = fn end

local lastClick, lastAt
function ns.ClickLink(link)
  if type(link) ~= "string" then return false end
  local kind, id = link:match("^addon:Warcrest:([^:]+):?(.*)$")
  local fn = kind and handlers[kind]
  if not fn then return false end
  id = id:gsub("~", ":")
  -- The same click can arrive twice (two ways of hearing about it): once is enough.
  local now = GetTime()
  if lastClick == link and lastAt and now - lastAt < 0.3 then return true end
  lastClick, lastAt = link, now
  local ok, err = pcall(fn, id)
  if not ok and ns.Debug then ns.Debug("link: " .. tostring(err)) end
  return true
end

ns.OnLinkClick("raid", function(id)
  if ns.RaidEvent(id) then ns.SelectRaid(id) else ns.OpenPanel("raids") end
end)
ns.OnLinkClick("player", function(name) if name ~= "" then ns.ShowPlayerCard(name) end end)
ns.OnLinkClick("ach", function(name) ns.ShowAchievements(name ~= "" and name or nil) end)
ns.OnLinkClick("kill", function() ns.OpenPanel("kills") end)
ns.OnLinkClick("tab", function(tab) ns.OpenPanel(tab ~= "" and tab or nil) end)

ns.OnLoad(function()
  if EventRegistry and EventRegistry.RegisterCallback then
    pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", function(_, link) ns.ClickLink(link) end, ns)
  end
end)
