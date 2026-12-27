--[[
  Warcrest
  What Guild Renown unlocks, on screen: the crest frame around the window's
  crest, the epithet under the guild's name, and the quick bar's skin.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local SKINS = {
  plain  = { fill = C.window, edge = C.edge, alpha = 0.94 },
  banner = { fill = { 0.17, 0.07, 0.07 }, edge = { 0.62, 0.20, 0.16 }, alpha = 0.96 },
  gilded = { fill = { 0.13, 0.11, 0.06 }, edge = { 0.91, 0.76, 0.35 }, alpha = 0.96 },
}

-- The quick bar's skin: the one picked, if it's unlocked.
function ns.BarSkin()
  local pick = ns.db and ns.db.barSkin or "plain"
  if pick ~= "plain" and not (ns.RenownHas and ns.RenownHas("bar", pick)) then pick = "plain" end
  return pick
end

function ns.ApplyRenownLooks()
  if not (ns.db and ns.Renown) then return end
  local frame = ns.RenownBest("frame")
  local panel = _G.WarcrestPanel
  if panel and panel.crestRing then
    panel.crestRing:SetShown(frame ~= nil)
    if frame then panel.crestRing:SetEdgeColor(frame.color[1], frame.color[2], frame.color[3], 1) end
    panel.crestGlow:SetShown(frame ~= nil and frame.glow == true)
    local epithet = ns.RenownEpithet()
    if epithet and panel.brandSub then panel.brandSub:SetText(epithet) end
  end
  local bar = ns.BarFrame and ns.BarFrame()
  if bar and bar.bg then
    local s = SKINS[ns.BarSkin()]
    bar.bg:SetColor(s.fill[1], s.fill[2], s.fill[3], s.alpha)
    bar.bg:SetEdgeColor(s.edge[1], s.edge[2], s.edge[3], 1)
  end
end
