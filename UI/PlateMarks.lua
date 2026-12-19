--[[
  Warcrest
  Marks on enemy players' name plates: a purple skull over anyone on the
  guild's Wanted list, and a note icon over anyone you've written a note on.
  Their tooltip gets a line saying why. Out in the world and in
  battlegrounds; never in dungeons and raids.

  The mark is a small frame of Warcrest's own sitting over the name plate;
  the game's name plates themselves are left alone (and ones the game keeps
  to itself are skipped). Off in Settings (ns.db.plateMarks = false).
]]

local _, ns = ...

local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local NOTE = "Interface\\Icons\\INV_Misc_Note_01"
local marks = setmetatable({}, { __mode = "k" }) -- name plate -> our mark
local shown = {} -- unit token -> mark

-- What to mark a player with: "wanted", "note", or nil.
function ns.PlateMarkFor(name)
  if type(name) ~= "string" or name == "" then return nil end
  local short = ns.Ambiguate(name, "short")
  if ns.WantedInfo and ns.WantedInfo(short) then return "wanted" end
  if ns.EnemyNote and ns.EnemyNote(short) then return "note" end
end

local function markOn(plate)
  local m = marks[plate]
  if m then return m end
  m = CreateFrame("Frame", nil, plate)
  m:SetSize(20, 20)
  m:SetPoint("BOTTOM", plate, "TOP", 0, -4)
  m:SetFrameStrata("HIGH")
  m.icon = m:CreateTexture(nil, "OVERLAY")
  m.icon:SetAllPoints()
  marks[plate] = m
  return m
end

local function hide(unit)
  local m = shown[unit]
  if m then m:Hide(); shown[unit] = nil end
end

local function update(unit)
  hide(unit)
  if ns.db.plateMarks == false or ns.InPvEInstance() then return end
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
  local okP, isPlayer = pcall(UnitIsPlayer, unit)
  if not (okP and ns.Usable(isPlayer)) then return end
  local name = ns.UnitInfo and ns.UnitInfo(unit) -- hostile players only
  local kind = ns.PlateMarkFor(name)
  if not kind then return end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
  if not ok or not plate or (plate.IsForbidden and plate:IsForbidden()) then return end
  local okM, m = pcall(markOn, plate)
  if not okM then return end
  m.icon:SetTexture(kind == "wanted" and SKULL or NOTE)
  if kind == "wanted" then m.icon:SetVertexColor(0.85, 0.55, 1) else m.icon:SetVertexColor(1, 1, 1) end
  m:Show()
  shown[unit] = m
end

ns.OnEvent("NAME_PLATE_UNIT_ADDED", function(unit) update(unit) end)
ns.OnEvent("NAME_PLATE_UNIT_REMOVED", function(unit) hide(unit) end)

-- A note written or the Wanted list changed: mark the plates already showing again.
function ns.RefreshPlateMarks()
  for _, unit in ipairs(ns.NameplateUnits and ns.NameplateUnits() or {}) do update(unit) end
end

------------------------------------------------------------------------
-- The tooltip line
------------------------------------------------------------------------
function ns.EnemyTooltipLine(unit)
  if ns.db and ns.db.plateMarks == false then return nil end
  if unit == nil or (issecretvalue and issecretvalue(unit)) then return nil end
  local name = ns.UnitInfo and ns.UnitInfo(unit)
  if type(name) ~= "string" then return nil end
  local short = ns.Ambiguate(name, "short")
  local w = ns.WantedInfo and ns.WantedInfo(short)
  local note = ns.EnemyNote and ns.EnemyNote(short)
  local lines = {}
  if w then lines[#lines + 1] = "|cffb56cff" .. ns.T("Wanted by the guild") .. "|r" .. (ns.WantedReason and ("  " .. ns.WantedReason(w)) or "") end
  if note then lines[#lines + 1] = "|cffe0b94c" .. ns.TF("Your note: %s", note) .. "|r" end
  return #lines > 0 and table.concat(lines, "\n") or nil
end

local function addLine(tooltip)
  if not tooltip or not tooltip.GetUnit then return end
  local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
  if not ok then return end
  local ok2, line = pcall(ns.EnemyTooltipLine, unit)
  if ok2 and line then tooltip:AddLine(line, 1, 1, 1, true) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, addLine)
elseif GameTooltip and GameTooltip.HookScript then
  pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", addLine)
end
