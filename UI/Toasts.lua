--[[
  Warcrest
  Toasts (6.0): a small card near the bottom of the screen saying something
  you did worked ("You're going to Molten Core."). With an undo function it
  has an Undo button for 10 seconds, instead of an "Are you sure?" box before
  removing something. Up to three stack; the oldest goes first.

  ns.Toast(text, undo) -> the toast. undo: a function, or nil.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local W, H, GAP = 340, 40, 6
local SHOW, UNDO_SHOW = 4, 10
local MAX = 3

local shown, pool = {}, {}

local function layout()
  for i, t in ipairs(shown) do
    t:ClearAllPoints()
    t:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 200 + (i - 1) * (H + GAP))
  end
end

local function remove(t)
  for i, x in ipairs(shown) do
    if x == t then table.remove(shown, i) break end
  end
  t:Hide()
  pool[#pool + 1] = t
  layout()
end

local function make()
  local t = table.remove(pool)
  if t then return t end
  t = CreateFrame("Frame", nil, UIParent)
  t:SetSize(W, H)
  t:SetFrameStrata("DIALOG")
  t:EnableMouse(true)
  UI.Round(t, 10, C.card, 0.97, C.edge)
  t.icon = UI.Icon(t, "check", 14, C.good)
  t.icon:SetPoint("LEFT", 14, 0)
  t.text = UI.Label(t, "", "Body")
  t.text:SetPoint("LEFT", t.icon, "RIGHT", 10, 0)
  t.text:SetWordWrap(false)
  t.undo = UI.Button(t, "Undo", 70)
  t.undo:SetHeight(26)
  t.undo:SetPoint("RIGHT", -8, 0)
  t.undo:SetScript("OnClick", function(self)
    local fn = self:GetParent().undoFn
    self:GetParent().undoFn = nil
    remove(self:GetParent())
    if fn then fn() end
    if ns.RefreshPanel then ns.RefreshPanel() end
  end)
  -- Right-click: gone at once.
  t:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then remove(self) end end)
  t:SetScript("OnUpdate", function(self)
    if GetTime() >= (self.until_ or 0) then remove(self) end
  end)
  return t
end

function ns.Toast(text, undo)
  if not text or text == "" then return end
  while #shown >= MAX do remove(shown[1]) end
  local t = make()
  t.undoFn = undo
  t.text:SetText(text)
  t.undo:SetShown(undo ~= nil)
  t.text:SetWidth(W - 44 - (undo and 84 or 12))
  t.until_ = GetTime() + (undo and UNDO_SHOW or SHOW)
  local scale = ns.SizeStore and ns.db and ns.SizeStore().panelScale or 1
  t:SetScale(scale)
  shown[#shown + 1] = t
  layout()
  t:Show()
  return t
end

-- For tests: the toasts showing, oldest first.
function ns.Toasts() return shown end
