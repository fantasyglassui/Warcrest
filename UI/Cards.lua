--[[
  Warcrest
  Big cards, one at a time, for Guild Wrapped and the season recap: a kicker,
  a big number or name, a line or two. Arrows (or the arrow keys) move
  between them; Escape or the cross closes.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local W, H = 560, 360
local INNER = W - 64
local MAX_DOTS = 16
local frame, cards, index

local TONES = {
  accent = C.accent, good = C.good, bad = C.bad, gold = { 0.91, 0.76, 0.35 },
  raid = { 0.24, 0.55, 1.00 }, event = { 0.18, 0.83, 0.76 },
}

local function show()
  local c = cards[index]
  local tone = TONES[c.tone] or C.accent
  frame.kicker:SetText(ns.Upper(c.kicker or ""))
  frame.kicker:SetTextColor(tone[1], tone[2], tone[3])
  frame.big:SetText(c.big or "")
  frame.text:SetText(c.text or "")
  frame.stripe:SetColorTexture(tone[1], tone[2], tone[3], 1)
  if not (CreateColor and pcall(frame.glow.SetGradient, frame.glow, "VERTICAL",
      CreateColor(tone[1], tone[2], tone[3], 0), CreateColor(tone[1], tone[2], tone[3], 0.16))) then
    frame.glow:SetColorTexture(tone[1], tone[2], tone[3], 0.06)
  end
  frame.count:SetText(("%d / %d"):format(index, #cards))
  for i, d in ipairs(frame.dots) do
    d:SetShown(i <= math.min(#cards, MAX_DOTS))
    local on = i == index
    d:SetColorTexture(on and tone[1] or C.faint[1], on and tone[2] or C.faint[2], on and tone[3] or C.faint[3], 1)
  end
  local n = math.min(#cards, MAX_DOTS)
  frame.dots[1]:ClearAllPoints()
  frame.dots[1]:SetPoint("BOTTOM", frame, "BOTTOM", -(n - 1) * 7, 26)
  UI.SetEnabled(frame.prev, index > 1)
  UI.SetEnabled(frame.next, index < #cards)
end

function ns.CardsGo(step)
  if not (frame and cards) then return end
  index = math.max(1, math.min(#cards, index + step))
  show()
end

local function create()
  frame = CreateFrame("Frame", "WarcrestCards", UIParent)
  frame:SetSize(W, H)
  frame:SetPoint("CENTER", 0, 40)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  UI.Round(frame, 12, C.window, 0.98, C.edge)
  frame.glow = frame:CreateTexture(nil, "BORDER")
  frame.glow:SetPoint("BOTTOMLEFT", 2, 2)
  frame.glow:SetPoint("BOTTOMRIGHT", -2, 2)
  frame.glow:SetHeight(H * 0.6)
  frame.stripe = frame:CreateTexture(nil, "ARTWORK")
  frame.stripe:SetPoint("TOPLEFT", 32, -26)
  frame.stripe:SetSize(28, 3)
  frame.kicker = UI.Label(frame, "", "Label")
  frame.kicker:SetPoint("TOPLEFT", 32, -40)
  frame.kicker:SetWidth(INNER)
  frame.big = UI.Label(frame, "", "Hero")
  frame.big:SetPoint("TOPLEFT", 32, -70)
  frame.big:SetWidth(INNER)
  frame.big:SetWordWrap(false)
  frame.text = UI.Label(frame, "", "Body")
  frame.text:SetPoint("TOPLEFT", frame.big, "BOTTOMLEFT", 0, -16)
  frame.text:SetWidth(INNER)
  frame.text:SetSpacing(5)
  frame.count = UI.Label(frame, "", "MutedSmall")
  frame.count:SetPoint("TOPRIGHT", -52, -26)
  frame.close = UI.CloseButton(frame)
  frame.close:SetPoint("TOPRIGHT", -14, -14)
  frame.dots = {}
  for i = 1, MAX_DOTS do
    local d = frame:CreateTexture(nil, "ARTWORK")
    d:SetSize(8, 3)
    if i > 1 then d:SetPoint("LEFT", frame.dots[i - 1], "RIGHT", 6, 0) end
    frame.dots[i] = d
  end
  frame.prev = UI.Button(frame, "Back", 90)
  frame.prev:SetHeight(28)
  frame.prev:SetPoint("BOTTOMLEFT", 28, 16)
  frame.prev:SetScript("OnClick", function() ns.CardsGo(-1) end)
  frame.next = UI.Button(frame, "Next", 90, "primary")
  frame.next:SetHeight(28)
  frame.next:SetPoint("BOTTOMRIGHT", -28, 16)
  frame.next:SetScript("OnClick", function() ns.CardsGo(1) end)
  frame:EnableKeyboard(true)
  frame:SetScript("OnKeyDown", function(self, key)
    local mine = key == "LEFT" or key == "RIGHT" or key == "ESCAPE"
    if self.SetPropagateKeyboardInput and not InCombatLockdown() then self:SetPropagateKeyboardInput(not mine) end
    if key == "LEFT" then ns.CardsGo(-1) elseif key == "RIGHT" then ns.CardsGo(1) elseif key == "ESCAPE" then self:Hide() end
  end)
end

-- Show a list of cards: { { kicker, big, text, tone } }.
function ns.ShowCards(list)
  if not list or #list == 0 then return end
  if not frame then create() end
  cards, index = list, 1
  show()
  frame:Show()
  frame:Raise()
end

function ns.CardsShown() return frame ~= nil and frame:IsShown() and cards ~= nil and index or nil end
function ns.CardsFrame() return frame end
