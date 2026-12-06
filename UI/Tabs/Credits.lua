--[[
  Warcrest
  Credits: the people who made Warcrest what it is. Opened from the Credits
  button above Settings.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

-- { name, what they did }
ns.CREDITS = {
  { "Fantasy Glass UI", "Made Warcrest" },
  { "Sathryus Wraithblade", "Main tester and helper" },
}

local rows = {}

local function Build(page)
  local f = CreateFrame("Frame", nil, page)
  f:SetAllPoints()
  local box = UI.Box(f, 0, 0, 740, 450, "Thank you")
  UI.Grow(page, f, 1, 1)
  UI.Grow(page, box, 1, 1)
  local intro = UI.Label(box, "Warcrest is built with and for the guild. These people made it what it is.", "Small")
  intro:SetPoint("TOPLEFT", 16, -40)
  intro:SetWidth(700)
  for i, c in ipairs(ns.CREDITS) do
    local row = CreateFrame("Frame", nil, box)
    row:SetPoint("TOPLEFT", 14, -72 - (i - 1) * 64)
    row:SetSize(712, 56)
    UI.Fill(row, C.card)
    UI.Border(row, C.cardEdge[1], C.cardEdge[2], C.cardEdge[3], 1)
    row.icon = UI.Icon(row, "trophy", 18, C.accent)
    row.icon:SetPoint("LEFT", 16, 0)
    row.name = UI.Label(row, c[1], "Heading")
    row.name:SetPoint("TOPLEFT", 48, -10)
    row.who = c[1]
    row.what = UI.Label(row, c[2], "MutedSmall")
    row.what:SetPoint("TOPLEFT", 48, -32)
    rows[i] = row
  end
  local thanks = UI.Label(box, "And thanks to everyone in the guild who tried new versions, reported bugs and asked for features.", "MutedSmall")
  thanks:SetPoint("TOPLEFT", 16, -84 - #ns.CREDITS * 64)
  thanks:SetWidth(700)
end

-- Guildmates' names in their class colour, when they're in the guild.
local function Refresh()
  for _, row in ipairs(rows) do
    local m = ns.Member(row.who:match("^(%S+)"))
    if m and m.classFile then row.name:SetTextColor(UI.ClassColor(m.classFile)) end
  end
end

UI.AddTab({ id = "credits", title = "Credits", build = Build, refresh = Refresh,
  subtitle = function() return "The people behind Warcrest" end })
