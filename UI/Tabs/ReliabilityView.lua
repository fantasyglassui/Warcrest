--[[
  Warcrest
  Officers > Reliability: for each member who answered a raid in the last 30
  days, how often they said yes and came, no-shows, raids they came to
  without signing up, and answers left to the last day. Least reliable first.
]]

local _, ns = ...
local UI = ns.UI

local P = {}
local HEADS = { { "MEMBER", 12 }, { "SAID YES", 220 }, { "CAME", 310 }, { "NO-SHOWS", 380 }, { "LAST DAY", 470 },
  { "UNSIGNED", 560 }, { "RELIABLE", 640 } }

local function Refresh()
  P.list:SetItems(ns.Reliability())
end

local function Build(page)
  local card = UI.Box(page, 0, 0, 740, 410)
  P.card = card
  local y = UI.TableHeads(card, HEADS)
  P.list = UI.List(card, 724, 410 + y - 2, 26,
    function(row)
      row.cols = {}
      for i, h in ipairs(HEADS) do
        local fs = UI.Label(row, "", i == 1 and "Subheading" or "Small")
        fs:SetPoint("LEFT", h[2], 0)
        fs:SetWidth(i == 1 and 200 or 76)
        fs:SetWordWrap(false)
        row.cols[i] = fs
      end
      row:SetScript("OnClick", function(self) if ns.ShowPlayerCard then ns.ShowPlayerCard(self.item.name) end end)
      UI.RowLine(row)
    end,
    function(row, r)
      local m = ns.Member(r.name)
      row.cols[1]:SetText(r.name)
      row.cols[1]:SetTextColor(UI.ClassColor(m and m.classFile))
      row.cols[2]:SetText(r.yes)
      row.cols[3]:SetText(r.came)
      row.cols[4]:SetText(r.noShows > 0 and (UI.Code("bad") .. r.noShows .. "|r") or "0")
      row.cols[5]:SetText(r.lastMinute > 0 and (UI.Code("warn") .. r.lastMinute .. "|r") or "0")
      row.cols[6]:SetText(r.unasked)
      local rate = r.rate
      row.cols[7]:SetText(rate and ((rate < 75 and UI.Code("bad") or rate < 90 and UI.Code("warn") or UI.Code("good")) .. rate .. "%|r")
        or (UI.Code("faint") .. "-|r"))
    end, true)
  P.list:SetEmptyText("No raids with sign-ups in the last 30 days yet.")
  P.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 1)
  UI.Grow(page, P.card, 1, 1)
  UI.Grow(page, P.list, 1, 1)
end

UI.AddTab({ id = "reliability", title = "Reliability", build = Build, refresh = Refresh, visible = ns.IsAddonOfficer,
  subtitle = function() return "Who signs up and comes, over the last 30 days. Click a name for their card." end })
