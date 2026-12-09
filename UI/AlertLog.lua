--[[
  Warcrest
  Recent alerts: the last 50 alerts with their times, newest first, so a
  banner that went by too fast can still be read. Opened from Settings >
  Alerts (Recent) or /warcrest last.
]]

local _, ns = ...
local UI = ns.UI

local W, H = 560, 420
local win

local function build()
  win = UI.Window("WarcrestAlertLog", W, H, "Recent alerts")
  win.list = UI.List(win, W - 24, H - 84, 24,
    function(row)
      row.when = UI.Label(row, "", "MutedSmall")
      row.when:SetPoint("LEFT", 12, 0)
      row.when:SetWidth(78)
      row.text = UI.Label(row, "", "Small")
      row.text:SetPoint("LEFT", 92, 0)
      row.text:SetPoint("RIGHT", -8, 0)
      row.text:SetWordWrap(false)
      UI.RowLine(row)
      UI.Tooltip(row, function() return ns.Date("%a %H:%M", row.item.t) end, function() return row.item.text end)
    end,
    function(row, a)
      local today = date("%Y-%m-%d", a.t) == date("%Y-%m-%d")
      row.when:SetText(today and ns.Date("%H:%M", a.t) or ns.Date("%b %d %H:%M", a.t))
      row.text:SetText(a.text)
    end, true)
  win.list.frame:SetPoint("TOPLEFT", 12, -38)
  win.list:SetEmptyText("No alerts yet.")
  local hint = UI.Label(win, "The last 50 alerts, newest first. They also stay in chat. /warcrest last prints the last few there.", "MutedSmall")
  hint:SetPoint("BOTTOMLEFT", 14, 14)
  hint:SetWidth(W - 28)
end

-- Newest first.
function ns.RecentAlerts()
  local log, out = ns.AlertLog(), {}
  for i = #log, 1, -1 do out[#out + 1] = log[i] end
  return out
end

function ns.ShowAlertLog()
  if not win then build() end
  win.list:SetItems(ns.RecentAlerts())
  win:Show()
end
