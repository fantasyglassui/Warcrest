--[[
  Warcrest
  While you were away: after two days or more, a window at login with what
  the guild did since you last played (the same summary as the weekly recap,
  for your time away), and the raids coming up you haven't answered.
  Settings > General turns it off (back to one line in chat).
]]

local _, ns = ...
local UI = ns.UI

local W, H = 520, 420
local win

local function create()
  win = UI.Window("WarcrestAway", W, H, ns.T("While you were away"))
  win.since = UI.Label(win, "", "MutedSmall")
  win.since:SetPoint("TOPLEFT", 18, -42)
  win.since:SetWidth(W - 36)

  local sf = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 18, -66)
  sf:SetPoint("BOTTOMRIGHT", -34, 104)
  UI.SkinScrollBar(sf)
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(W - 56, 10)
  sf:SetScrollChild(content)
  win.body = UI.Label(content, "", "Body")
  win.body:SetPoint("TOPLEFT", 0, 0)
  win.body:SetWidth(W - 56)
  win.body:SetSpacing(4)
  win.content = content

  win.raids = UI.Label(win, "", "Small")
  win.raids:SetPoint("BOTTOMLEFT", 18, 64)
  win.raids:SetWidth(W - 36)

  win.ok = UI.Button(win, "Got it", 110, "primary")
  win.ok:SetPoint("BOTTOMRIGHT", -18, 16)
  win.ok:SetScript("OnClick", function() win:Hide() end)
  win.open = UI.Button(win, "Open raids", 130)
  win.open:SetPoint("RIGHT", win.ok, "LEFT", -8, 0)
  win.open:SetScript("OnClick", function()
    win:Hide()
    if ns.OpenPanel then ns.OpenPanel("raids") end
  end)
end

-- Show it for time away since `since`. False when there's nothing to tell.
function ns.ShowAwayWindow(since, now)
  now = now or GetServerTime()
  local r = ns.RecapBetween(since, now)
  local lines = ns.RecapLines(r)
  local unanswered = ns.UnansweredRaids and ns.UnansweredRaids() or {}
  if #lines == 0 and #unanswered == 0 then return false end
  if not win then create() end
  local days = math.floor((now - since) / 86400)
  win.since:SetText(ns.TF("You last played %s, %s.", ns.Date("%A %b %d", since),
    ns.TP(days, "1 day ago", "%d days ago", days)))
  local text = {}
  for _, l in ipairs(lines) do text[#text + 1] = UI.Code("accent") .. "·|r  " .. l end
  if #text == 0 then text[1] = ns.T("A quiet stretch: nothing big happened.") end
  win.body:SetText(table.concat(text, "\n"))
  win.content:SetHeight(math.max(10, win.body:GetStringHeight() + 10))
  if #unanswered > 0 then
    local names = {}
    for i = 1, math.min(3, #unanswered) do
      local e = unanswered[i]
      names[#names + 1] = e.title .. " (" .. ns.Date("%a %H:%M", e.start) .. ")"
    end
    win.raids:SetText(ns.TP(#unanswered, "Raid you haven't answered: %s", "Raids you haven't answered: %s",
      table.concat(names, ", ")))
  else
    win.raids:SetText("")
  end
  win.open:SetShown(#unanswered > 0)
  win:Show()
  return true
end
