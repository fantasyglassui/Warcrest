--[[
  Warcrest
  Titles on tooltips: hover over a guildmate (in the world, on raid or party
  frames, on the map) and their tooltip gets a gold line with the title they
  wear. Only a line is added to the game's tooltip; nothing else is touched.
  Off with "Show titles on tooltips" in the title chooser.
]]

local _, ns = ...

local GOLD = "|cffe0b94c"

local function readable(v)
  return v ~= nil and not (issecretvalue and issecretvalue(v))
end

-- The tooltip's extra line for a unit, or nil.
function ns.TitleTooltipLine(unit)
  if ns.db and ns.db.titleTooltips == false then return nil end
  if not readable(unit) or not UnitIsPlayer(unit) then return nil end
  local name = UnitName(unit)
  if not readable(name) or type(name) ~= "string" then return nil end
  if not ns.Member(name) then return nil end
  local title = ns.TitleOf(name)
  return title and (GOLD .. ns.T(title) .. "|r") or nil
end

local function addTitle(tooltip)
  if not tooltip or not tooltip.GetUnit then return end
  local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
  if not ok then return end
  local ok2, line = pcall(ns.TitleTooltipLine, unit)
  if ok2 and line then tooltip:AddLine(line) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, addTitle)
elseif GameTooltip and GameTooltip.HookScript then
  pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", addTitle)
end
