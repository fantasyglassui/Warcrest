--[[
  Warcrest
  The tour (6.0): a short walk around the new window, over the real thing.
  Each step opens one place, rings its row in the menu, and says in a line
  or two what lives there. People coming from 5.x see it once, the first time
  they open Warcrest after updating; anyone can replay it from Help,
  Settings > Everyday or /wc tour. Skip ends it at any step.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local CARD_W = 340
local tour, at

-- { place, title, text }. Officers is only for officers.
local STEPS = {
  { "home", "Home", "What needs you today: the next raid (answer it right here), auctions, contests and the guild's news." },
  { "raids", "Raids", "Sign-ups, tactics, raid nights and the calendar, with Loot and the Wishlist. Everything from 5.x is still here." },
  { "guild", "Guild", "Members, profiles, crafters, the bank, groups, events, polls and contests." },
  { "pvp", "PvP", "Kills, the Wanted list, guild wars, battles, battlegrounds and bounties." },
  { "me", "My Character", "You at a glance: your characters, DKP, attendance, achievements and titles." },
  { "officers", "Officers", "Officers only: the to-do list, notes, reliability and recruiting." },
  { "search", "Search", "Looking for something? Ctrl+K (or this box) finds any page, setting, member, raid or enemy. Old page names work too." },
}

local function steps()
  local out = {}
  for _, s in ipairs(STEPS) do
    if s[1] ~= "officers" or ns.IsAddonOfficer() then out[#out + 1] = s end
  end
  return out
end

local function navButton(id)
  local panel = _G.WarcrestPanel
  for _, b in ipairs(panel and panel.navButtons or {}) do
    if b.section.id == id then return b end
  end
end

local function build(panel)
  tour = CreateFrame("Frame", "WarcrestTour", panel)
  tour:SetAllPoints()
  tour:SetFrameLevel(panel:GetFrameLevel() + 40)
  -- The ring around the row (or the search box) this step is about.
  tour.ring = CreateFrame("Frame", nil, tour)
  tour.ringEdge = UI.Round(tour.ring, 10, C.accent, 0.1, { C.accent[1], C.accent[2], C.accent[3], 1 }, "OVERLAY")
  -- The card: what this place is for.
  tour.card = CreateFrame("Frame", nil, tour)
  tour.card:SetSize(CARD_W, 150)
  tour.card:EnableMouse(true)
  UI.Round(tour.card, 12, C.card, 1, { C.accent[1], C.accent[2], C.accent[3], 0.8 })
  tour.count = UI.Label(tour.card, "", "Label")
  tour.count:SetPoint("TOPLEFT", 18, -16)
  tour.count:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
  tour.title = UI.Label(tour.card, "", "Heading")
  tour.title:SetPoint("TOPLEFT", tour.count, "BOTTOMLEFT", 0, -6)
  tour.text = UI.Label(tour.card, "", "Body")
  tour.text:SetPoint("TOPLEFT", tour.title, "BOTTOMLEFT", 0, -8)
  tour.text:SetWidth(CARD_W - 36)
  tour.text:SetSpacing(3)
  tour.next = UI.Button(tour.card, "Next", 90, "primary")
  tour.next:SetHeight(30)
  tour.next:SetPoint("BOTTOMRIGHT", -14, 14)
  tour.next:SetScript("OnClick", function() ns.TourNext() end)
  tour.back = UI.Button(tour.card, "Back", 70)
  tour.back:SetHeight(30)
  tour.back:SetPoint("RIGHT", tour.next, "LEFT", -6, 0)
  tour.back:SetScript("OnClick", function() ns.TourGo(at - 1) end)
  tour.skip = UI.Button(tour.card, "Skip tour", 90)
  tour.skip:SetHeight(30)
  tour.skip:SetPoint("BOTTOMLEFT", 14, 14)
  tour.skip:SetScript("OnClick", function() ns.EndTour() end)
  tour:Hide()
end

function ns.TourGo(n)
  local list = steps()
  if n < 1 then n = 1 end
  if n > #list then return ns.EndTour() end
  at = n
  local step = list[n]
  local panel = _G.WarcrestPanel
  if step[1] ~= "search" then ns.OpenPanel(step[1] == "me" and "me" or step[1] == "guild" and "roster"
    or step[1] == "officers" and "officers" or step[1]) end
  local target = step[1] == "search" and panel.searchButton or navButton(step[1])
  tour.ring:ClearAllPoints()
  tour.ring:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
  tour.ring:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)
  tour.card:ClearAllPoints()
  if step[1] == "search" then
    tour.card:SetPoint("TOPLEFT", target, "BOTTOMLEFT", 0, -14)
  else
    tour.card:SetPoint("LEFT", target, "RIGHT", 22, 0)
  end
  tour.count:SetText(ns.Upper(ns.TF("Step %d of %d", n, #list)))
  tour.title:SetText(ns.T(step[2]))
  tour.text:SetText(ns.T(step[3]))
  tour.card:SetHeight(math.max(176, 110 + tour.text:GetStringHeight()))
  tour.next:SetText(n == #list and ns.T("Done") or ns.T("Next"))
  tour.back:SetShown(n > 1)
  -- Buttons as wide as their words (German and French run longer).
  for _, btn in ipairs({ tour.next, tour.back, tour.skip }) do
    btn:SetWidth(math.max(70, btn:GetFontString():GetStringWidth() + 28))
  end
  tour:Show()
end

function ns.TourNext() ns.TourGo((at or 0) + 1) end

function ns.StartTour()
  if InCombatLockdown() then ns.Say(ns.T("Warcrest can't be opened during combat.")) return end
  ns.OpenPanel("home")
  local panel = _G.WarcrestPanel
  if not panel then return end
  if not tour then build(panel) end
  ns.db.tour60 = true
  ns.TourGo(1)
end

function ns.EndTour()
  if tour then tour:Hide() end
  at = nil
  ns.db.tour60 = true
  if ns.Toast then ns.Toast(ns.T("You can take the tour again from Help.")) end
end

-- For tests: the step showing (nil when the tour isn't on).
function ns.TourStepShowing() return tour and tour:IsShown() and at or nil end

-- Coming from 5.x: the tour, once, the first time the window opens. (Brand-new
-- installs get Getting started instead.)
function ns.TourDue()
  return ns.db ~= nil and not ns.db.tour60
end

ns.OnLoad(function()
  if ns.isNewInstall then ns.db.tour60 = true end
end)
