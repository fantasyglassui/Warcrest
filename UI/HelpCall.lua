--[[
  Warcrest
  Your call for help (or escort request), while it's open: where, time
  left, and who's on the way or already there. End call closes it early.
]]

local _, ns = ...
local UI = ns.UI

local W, H = 320, 170
local win, ticker

local function build()
  win = UI.Window("WarcrestHelpCall", W, H, ns.T("Call for help"), true)
  win:ClearAllPoints()
  win:SetPoint("TOP", UIParent, "TOP", 0, -220)
  win.what = UI.Label(win, "", "Subheading")
  win.what:SetPoint("TOPLEFT", 16, -42)
  win.what:SetWidth(W - 32)
  win.left = UI.Label(win, "", "MutedSmall")
  win.left:SetPoint("TOPLEFT", 16, -64)
  win.coming = UI.Label(win, "", "Small")
  win.coming:SetPoint("TOPLEFT", 16, -88)
  win.coming:SetWidth(W - 32)
  win.coming:SetSpacing(3)
  if win.coming.SetMaxLines then win.coming:SetMaxLines(2) end
  win.done = UI.Button(win, "End call", 110, "primary")
  win.done:SetHeight(26)
  win.done:SetPoint("BOTTOMRIGHT", -14, 14)
  win.done:SetScript("OnClick", function() ns.EndHelpCall() end)
  win.close:SetScript("OnClick", function() win:Hide() end)
end

function ns.RefreshHelpWindow()
  if not win then return end
  local c = ns.MyHelpCall()
  if not c then
    win:Hide()
    if ticker then ticker:Cancel(); ticker = nil end
    return
  end
  win.title:SetText(c.escort and ns.T("Escort") or ns.T("Call for help"))
  win.what:SetText(c.escort and ns.TF("Escort asked for in %s", c.zone) or ns.TF("Help called in %s", c.zone))
  local left = math.max(0, c.ends - GetServerTime())
  win.left:SetText(ns.TF("%d:%02d left", math.floor(left / 60), left % 60))
  local coming, here = ns.HelpNames(c.coming), ns.HelpNames(c.here)
  local parts = {}
  for _, n in ipairs(coming) do
    local arrived = c.here[ns.Key(n)]
    parts[#parts + 1] = arrived and (UI.Code("good") .. n .. " (" .. ns.T("here") .. ")|r") or n
  end
  for _, n in ipairs(here) do
    if not c.coming[ns.Key(n)] then parts[#parts + 1] = UI.Code("good") .. n .. "|r" end
  end
  win.coming:SetText(#parts > 0 and ns.TF("On the way: %s", table.concat(parts, ", "))
    or (UI.Code("muted") .. ns.T("Waiting for guildmates to answer...") .. "|r"))
end

function ns.ShowHelpWindow()
  if not win then build() end
  if not ns.MyHelpCall() then return end
  ns.RefreshHelpWindow()
  win:Show()
  if not ticker then ticker = C_Timer.NewTicker(1, ns.RefreshHelpWindow) end
  return win
end
