--[[
  Warcrest
  Wishlists on item tooltips: hover an item anywhere in the game (bags, loot
  window, chat links, the dungeon journal) and, if guildmates have it on
  their wishlist, the tooltip gets a line saying who: Need first. On a soft
  reserve raid night, another line says who reserved it. Only a line
  is added to the game's tooltip. /wc wishtips turns it off or on.
]]

local _, ns = ...

local GOLD = "|cffe0b94c"
local MAX_NAMES = 5

-- The tooltip's extra line for an item link, or nil.
function ns.WishTooltipLine(link)
  if ns.db and ns.db.wishTooltips == false then return nil end
  if type(link) ~= "string" or not ns.WishersFor then return nil end
  local wishers = ns.WishersFor(link)
  if #wishers == 0 then return nil end
  local names = {}
  for i, w in ipairs(wishers) do
    if i > MAX_NAMES then names[#names + 1] = ns.TF("and %d more", #wishers - MAX_NAMES) break end
    names[#names + 1] = w.name .. (w.prio == "need" and (" (" .. ns.T("Need") .. ")") or "")
  end
  return GOLD .. ns.TF("Guild wishlist: %s", table.concat(names, ", ")) .. "|r"
end

local function addWishes(tooltip)
  if not tooltip or not tooltip.GetItem then return end
  local ok, _, link = pcall(tooltip.GetItem, tooltip)
  if not ok or not link or (issecretvalue and issecretvalue(link)) then return end
  -- Tonight's soft reserves (always shown: the raid needs them), then wishlists.
  local ok3, who = pcall(ns.ReservedBy, link)
  if ok3 and who then tooltip:AddLine("|cff4fc1ff" .. ns.ReserveText(who) .. "|r", 1, 1, 1, true) end
  local ok2, line = pcall(ns.WishTooltipLine, link)
  if ok2 and line then tooltip:AddLine(line, 1, 1, 1, true) end
  -- The bank wants it, a guildmate asked for it, who in the guild makes it.
  local ok4, more = pcall(ns.ItemAskLines, link)
  if ok4 and type(more) == "table" then
    for _, l in ipairs(more) do tooltip:AddLine(l, 1, 1, 1, true) end
  end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, addWishes)
elseif GameTooltip and GameTooltip.HookScript then
  pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", addWishes)
end

function ns.ToggleWishTooltips()
  ns.db.wishTooltips = ns.db.wishTooltips == false and true or false
  ns.Say(ns.db.wishTooltips and ns.T("Guild wishlists on item tooltips: on.") or ns.T("Guild wishlists on item tooltips: off."))
end
