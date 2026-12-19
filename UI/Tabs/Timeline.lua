--[[
  Warcrest
  Raids > Raid nights: pick a night on the left, its timeline on the right.
]]

local _, ns = ...
local UI = ns.UI

local P = {}
local LEFT_W = 240
local RIGHT_X = LEFT_W + 14
local RIGHT_W = 740 - RIGHT_X

local COLORS = { start = "accent", ["end"] = "accent", kill = "good", wipe = "bad", loot = "warn", late = "muted", ["break"] = "faint" }

local function Refresh()
  local nights = ns.RaidNights()
  P.nights:SetItems(nights)
  local pick
  for _, n in ipairs(nights) do if P.pick and n.session.id == P.pick then pick = n end end
  pick = pick or nights[1]
  P.pick = pick and pick.session.id
  P.events:SetItems(pick and ns.RaidNightTimeline(pick) or {})
  P.events:SetEmptyText(pick and "" or ns.T("No raid nights yet. Officers start one with Start raid on the Raids page."))
end

local function Build(page)
  P.nights = UI.List(page, LEFT_W, 410, 40,
    function(row)
      row.title = UI.Label(row, "", "Subheading"); row.title:SetPoint("TOPLEFT", 10, -5); row.title:SetWidth(LEFT_W - 30)
      row.sub = UI.Label(row, "", "MutedSmall"); row.sub:SetPoint("TOPLEFT", 10, -22); row.sub:SetWidth(LEFT_W - 30)
      row:SetScript("OnClick", function(self) P.pick = self.item.session.id; Refresh() end)
      UI.RowLine(row)
    end,
    function(row, n)
      row.item = n
      row.title:SetText((n.session.id == P.pick and UI.Code("accent") or "") .. n.title .. "|r")
      row.sub:SetText(ns.Date("%a %b %d, %H:%M", n.from) .. "  ·  " .. (n.live and ns.T("now") or ns.HoursText(n.to - n.from)))
    end)
  P.nights.frame:SetPoint("TOPLEFT", 0, 0)
  P.events = UI.List(page, RIGHT_W, 410, 26,
    function(row)
      row.time = UI.Label(row, "", "MutedSmall"); row.time:SetPoint("LEFT", 10, 0); row.time:SetWidth(44)
      row.dot = row:CreateTexture(nil, "ARTWORK"); row.dot:SetSize(6, 6); row.dot:SetPoint("LEFT", 58, 0)
      row.text = UI.Label(row, "", "GameFontHighlightSmall"); row.text:SetPoint("LEFT", 72, 0); row.text:SetWidth(RIGHT_W - 90)
      row.text:SetWordWrap(false)
    end,
    function(row, e)
      row.time:SetText(ns.Date("%H:%M", e.t))
      local code = UI.Code(COLORS[e.kind] or "text")
      row.text:SetText(code .. e.text .. "|r")
      local r, g, b = 0.6, 0.6, 0.6
      local hex = code:match("|cff(%x%x%x%x%x%x)")
      if hex then r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 end
      row.dot:SetColorTexture(r, g, b, 1)
    end)
  P.events.frame:SetPoint("TOPLEFT", RIGHT_X, 0)
  UI.Grow(page, P.nights, 0, 1)
  UI.Grow(page, P.events, 1, 1)
  UI.Follow(page, P.events.frame, 0, 0)
end

UI.AddTab({ id = "timeline", title = "Raid nights", build = Build, refresh = Refresh,
  subtitle = function() return "Each raid night as it happened: pulls, wipes, kills, loot and breaks" end })
