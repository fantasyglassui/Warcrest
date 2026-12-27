--[[
  Warcrest
  The Warcrest bar (6.0): a small bar on screen with your next raid, who's
  online, and how many things need you, so you can see them without opening
  the window. Off until you turn it on (Settings > Everyday, or the offer on
  Home). Drag it where you like; it hides in combat unless you say not to.

  Click the crest: open Warcrest. Click the raid: Raids. Click online: the
  Guild. Click "Needs you": what's waiting, each one a click away.
  Right-click: hide the bar, or its settings.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local W, H = 340, 36
local MAX_W = 500 -- the bar grows to fit longer names (German, French), up to this
local TICK = 5 -- seconds between updates
local bar

function ns.BarOn() return ns.db and ns.db.bar == true end
local function hideInCombat() return ns.db.barCombat ~= false end

-- A part of the bar you can click: text, with a highlight under the mouse.
local function Part(parent, font, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(H - 8)
  UI.Round(b, 6, { 1, 1, 1 }, 0.06, nil, "HIGHLIGHT")
  b.text = UI.Label(b, "", font)
  b.text:SetPoint("LEFT", 8, 0)
  b.text:SetWordWrap(false)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(self, button)
    if button == "RightButton" then return parent:GetScript("OnMouseUp")(parent, "RightButton") end
    onClick(self)
  end)
  return b
end

local function fit(b, max)
  local w = math.min(max, b.text:GetStringWidth() + 16)
  b.text:SetWidth(w - 16)
  b:SetWidth(w)
  return w
end

local function savePosition()
  local point, _, relPoint, x, y = bar:GetPoint(1)
  ns.db.barPos = { point = point, relPoint = relPoint, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
end

local function place()
  bar:ClearAllPoints()
  local p = ns.db.barPos
  if type(p) == "table" and p.point then
    bar:SetPoint(p.point, UIParent, p.relPoint or p.point, tonumber(p.x) or 0, tonumber(p.y) or 0)
  else
    bar:SetPoint("TOP", UIParent, "TOP", 0, -12)
  end
end

local function create()
  bar = CreateFrame("Frame", "WarcrestBar", UIParent)
  bar:SetSize(W, H)
  bar:SetFrameStrata("MEDIUM")
  bar:SetClampedToScreen(true)
  bar:SetMovable(true)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", bar.StartMoving)
  bar:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePosition() end)
  bar.bg = UI.Round(bar, 10, C.window, 0.94, C.edge)

  bar.crest = CreateFrame("Button", nil, bar)
  bar.crest:SetSize(26, 26)
  bar.crest:SetPoint("LEFT", 6, 0)
  local emblem = bar.crest:CreateTexture(nil, "ARTWORK")
  ns.Emblem(emblem, "PORTRAIT")
  emblem:SetAllPoints()
  bar.crest:SetScript("OnClick", function() ns.TogglePanel() end)
  UI.Tooltip(bar.crest, "Warcrest", "Click to open Warcrest. Drag the bar to move it; right-click for its settings.")

  bar.raid = Part(bar, "Subheading", function() ns.OpenPanel("raids") end)
  bar.raid:SetPoint("LEFT", bar.crest, "RIGHT", 4, 0)
  UI.Tooltip(bar.raid, function() return bar.raidTitle or ns.T("Raids") end, function() return bar.raidTip end)
  bar.online = Part(bar, "Small", function() ns.OpenPanel("roster") end)
  bar.online:SetPoint("LEFT", bar.raid, "RIGHT", 2, 0)
  UI.Tooltip(bar.online, "Online now", function() return bar.onlineTip end)

  bar.needs = CreateFrame("Button", nil, bar)
  bar.needs:SetHeight(H - 10)
  bar.needs:SetPoint("RIGHT", -6, 0)
  bar.needs.bg = UI.Round(bar.needs, 6, C.accent, 1)
  bar.needs.text = UI.Label(bar.needs, "", "ButtonAccent")
  bar.needs.text:SetPoint("CENTER")
  bar.needs:SetScript("OnClick", function(self)
    local items = ns.NeedsYou()
    if #items == 0 then ns.OpenPanel("home") return end
    UI.PickMenu(self, items, function(it) return it.title .. UI.Code("muted") .. "  " .. it.kicker .. "|r" end, function(it)
      it.go()
      if it.kind == "raid" and ns.Toast then ns.Toast(ns.TF("You're going to %s.", it.answers.title)) end
      ns.RefreshBar()
    end)
  end)
  UI.Tooltip(bar.needs, "Needs you", "Things waiting for you: an auction, raids you haven't answered, a contest, a poll. Click for the list.")

  -- Right-click anywhere on the bar: hide it, or its settings.
  bar:SetScript("OnMouseUp", function(self, button)
    if button ~= "RightButton" then return end
    UI.PickMenu(self, { "settings", "hide" }, function(v)
      return v == "hide" and ns.T("Hide the bar") or ns.T("Bar settings")
    end, function(v)
      if v == "hide" then
        ns.SetBarShown(false)
        if ns.Toast then ns.Toast(ns.T("The bar is hidden."), function() ns.SetBarShown(true) end) end
      else
        ns.OpenPanel("settings", "everyday")
      end
    end)
  end)

  local elapsed = 0
  bar:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed >= TICK then elapsed = 0; ns.RefreshBar() end
  end)
  place()
  if ns.ApplyRenownLooks then ns.ApplyRenownLooks() end
end

function ns.RefreshBar()
  if not bar or not bar:IsShown() then return end
  -- The next raid: when, and your answer.
  local active = ns.ActiveSession and ns.ActiveSession()
  local e = ns.NextRaid and ns.NextRaid()
  bar.raidTitle, bar.raidTip = nil, nil
  if active then
    bar.raid.text:SetText(UI.Code("good") .. ns.T("Raid night") .. "|r  " .. (active.title or ""))
    bar.raidTitle = active.title
  elseif e then
    local mine = ns.MySignup(e.id)
    local mark = not mine and (UI.Code("accent") .. "  •|r") or ""
    bar.raid.text:SetText(e.title .. UI.Code("muted") .. "  " .. ns.Date("%a %H:%M", e.start) .. "|r" .. mark)
    bar.raidTitle = e.title
    local counts = ns.SignupCounts(e.id)
    bar.raidTip = ns.TF("Tanks %d  ·  Healers %d  ·  DPS %d", counts.tank, counts.healer, counts.dps) .. "\n"
      .. (mine and ns.T(mine.status == "accept" and "You're going." or mine.status == "tentative" and "You might come." or "You can't come.")
        or ns.T("You haven't answered yet."))
  else
    bar.raid.text:SetText(UI.Code("muted") .. ns.T("No raids planned") .. "|r")
  end
  -- Who's online.
  local n, names = 0, {}
  for _, m in ipairs(ns.GetRoster()) do
    if m.online then
      n = n + 1
      if #names < 12 then names[#names + 1] = ns.Ambiguate(m.name, "short") end
    end
  end
  bar.online.text:SetText(ns.TF("%d online", n))
  table.sort(names)
  bar.onlineTip = #names > 0 and table.concat(names, ", ") or ns.T("Nobody else is online.")
  -- Needs you: a count, gold when there's something.
  local items = ns.NeedsYou()
  bar.needs.text:SetText(#items > 0 and ns.TF("Needs you: %d", #items) or ns.T("All done"))
  bar.needs.bg:SetColor(#items > 0 and C.accent[1] or C.control[1], #items > 0 and C.accent[2] or C.control[2],
    #items > 0 and C.accent[3] or C.control[3], 1)
  local nc = #items > 0 and C.onAccent or C.muted
  bar.needs.text:SetTextColor(nc[1], nc[2], nc[3])
  bar.needs:SetWidth(bar.needs.text:GetStringWidth() + 18)
  -- Fit the parts: the bar grows (up to MAX_W) so the raid and its time show whole.
  local onlineW = fit(bar.online, 110)
  local raidW = bar.raid.text:GetStringWidth() + 16
  local width = math.max(W, math.min(MAX_W, 6 + 26 + 4 + raidW + 2 + onlineW + bar.needs:GetWidth() + 18))
  bar:SetWidth(width)
  fit(bar.raid, math.max(60, width - 6 - 26 - 4 - 2 - onlineW - bar.needs:GetWidth() - 18))
end

function ns.SetBarShown(on)
  ns.db.bar = on and true or nil
  ns.db.barOffered = true -- once you've chosen, Home stops offering it
  if on and not bar then create() end
  if bar then
    bar:SetShown(on and not (InCombatLockdown() and hideInCombat()))
    ns.RefreshBar()
  end
  if ns.RefreshPanel then ns.RefreshPanel() end
end

function ns.ResetBarPosition()
  ns.db.barPos = nil
  if bar then place() end
end

-- For tests.
function ns.BarFrame() return bar end

ns.OnLoad(function()
  if ns.BarOn() then
    create()
    bar:Show()
    ns.RefreshBar()
  end
end)

ns.OnEvent("PLAYER_REGEN_DISABLED", function()
  if bar and bar:IsShown() and hideInCombat() then bar:Hide() end
end)

ns.OnEvent("PLAYER_REGEN_ENABLED", function()
  if bar and ns.BarOn() then bar:Show(); ns.RefreshBar() end
end)
