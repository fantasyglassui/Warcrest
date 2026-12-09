--[[
  Warcrest
  The weekly recap as a page: last week at a glance (kills and deaths, the
  top hunters, bosses down, rep earned, new titles), older weeks one click
  away, and the recap as text to paste in Discord. Opened from the Last week
  card on Home, or /wc recap.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local W, H = 560, 430
local MAX_BACK = 26 -- how many weeks back you can page
local page

local function stat(parent, x, label)
  local box = CreateFrame("Frame", nil, parent)
  box:SetPoint("TOPLEFT", x, -78)
  box:SetSize(120, 58)
  UI.Fill(box, C.card)
  UI.Border(box, C.cardEdge[1], C.cardEdge[2], C.cardEdge[3], 1)
  box.n = UI.Label(box, "0", "Display")
  box.n:SetPoint("TOPLEFT", 10, -8)
  box.label = UI.Label(box, label, "Label")
  box.label:SetPoint("BOTTOMLEFT", 10, 8)
  return box
end

-- Copy for Discord: the text in a box of several lines, selected when clicked.
local copyWin
local function showCopy(text, title, hint)
  if not copyWin then
    copyWin = UI.Window("WarcrestRecapCopy", 480, 260, ns.T("Copy for Discord"))
    copyWin.hint = UI.Label(copyWin, "", "MutedSmall")
    copyWin.hint:SetPoint("TOPLEFT", 16, -42)
    local box = UI.EditBox(copyWin, 448)
    box:SetMultiLine(true)
    box:SetHeight(186)
    box:SetPoint("TOPLEFT", 16, -62)
    box:SetFontObject(UI.Fonts.Small)
    box:SetScript("OnTextChanged", function(self, userInput)
      if userInput then self:SetText(self.copyText); self:HighlightText() end
    end)
    box:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
    copyWin.box = box
  end
  copyWin.title:SetText(ns.T(title or "Copy for Discord"))
  copyWin.hint:SetText(ns.T(hint or "Click the box, press Ctrl+C, then paste it in Discord."))
  copyWin.box.copyText = text
  copyWin.box:SetText(text)
  copyWin:Show()
  if copyWin.box.SetFocus then copyWin.box:SetFocus() end
  return copyWin
end
ns.ShowRecapCopy = showCopy

local function build()
  page = UI.Window("WarcrestRecap", W, H, ns.T("Weekly recap"))
  page.offset = -1
  page.span = UI.Label(page, "", "Heading")
  page.span:SetPoint("TOPLEFT", 16, -44)
  page.prev = UI.Button(page, "Older", 80)
  page.prev:SetHeight(24)
  page.prev:SetPoint("TOPRIGHT", -102, -40)
  page.prev:SetScript("OnClick", function() ns.ShowRecapPage(page.offset - 1) end)
  page.next = UI.Button(page, "Newer", 80)
  page.next:SetHeight(24)
  page.next:SetPoint("TOPRIGHT", -16, -40)
  page.next:SetScript("OnClick", function() ns.ShowRecapPage(page.offset + 1) end)
  page.stats = {
    stat(page, 16, "Kills"), stat(page, 148, "Deaths"), stat(page, 280, "Bosses down"), stat(page, 412, "Rep earned"),
  }
  page.lines = {}
  for i = 1, 9 do
    local l = UI.Label(page, "", "Small")
    l:SetPoint("TOPLEFT", 16, -152 - (i - 1) * 22)
    l:SetWidth(W - 32)
    l:SetWordWrap(false)
    page.lines[i] = l
  end
  page.copy = UI.Button(page, "Copy for Discord", 150, "primary")
  page.copy:SetHeight(26)
  page.copy:SetPoint("BOTTOMRIGHT", -16, 14)
  page.copy:SetScript("OnClick", function()
    showCopy(ns.RecapDiscordText(page.offset))
  end)
  UI.Tooltip(page.copy, "Copy for Discord", "The recap as text you can copy and paste in Discord.")
end

-- Show a week: -1 = last week, 0 = this week so far, -2 the week before...
function ns.ShowRecapPage(offset)
  if not page then build() end
  offset = math.max(-MAX_BACK, math.min(0, offset or -1))
  page.offset = offset
  local r = ns.WeeklyRecap(offset)
  page.span:SetText(ns.T(offset == 0 and "This week so far" or (offset == -1 and "Last week" or "Week of"))
    .. "  " .. UI.Code("muted") .. ns.RecapSpan(r, offset) .. "|r")
  local numbers = { r.kills, r.deaths, #r.bosses, r.rep or 0 }
  for i, box in ipairs(page.stats) do box.n:SetText(ns.Number(numbers[i])) end
  local lines = ns.RecapLines(r)
  if #lines == 0 then lines = { UI.Code("muted") .. ns.T("A quiet week: no kills, raids or loot.") .. "|r" } end
  -- Your own week first, in gold (it isn't in the text for Discord).
  local mine = ns.RecapMine(r)
  if mine then table.insert(lines, 1, UI.Code("accent") .. mine .. "|r") end
  for i, l in ipairs(page.lines) do l:SetText(lines[i] or "") end
  UI.SetEnabled(page.prev, offset > -MAX_BACK)
  UI.SetEnabled(page.next, offset < 0)
  page:Show()
  return page
end
