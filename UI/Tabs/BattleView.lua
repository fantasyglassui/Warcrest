--[[
  Warcrest
  The Wanted tab's Battles view: world PvP fights the guild was in, newest
  first, with the report for the one picked: where and when, how long, both
  sides with their guilds, kills each way, the top killer and who won.
]]

local _, ns = ...
local UI = ns.UI

local M = {}
UI.BattleView = M

local TABLE_W = 470
local SIDE_X = TABLE_W + 14
local SIDE_W = 740 - SIDE_X
local INNER = SIDE_W - 30
local selected

local RESULT = { won = "good", lost = "bad", even = "muted" }
local RESULT_TEXT = { won = "Won", lost = "Lost", even = "Even" }

function M.Build(page)
  local f = CreateFrame("Frame", nil, page)
  M.frame = f
  f:SetPoint("TOPLEFT")
  f:SetSize(740, 450)

  local card = UI.Box(f, 0, 0, TABLE_W, 450)
  M.card = card
  local y = UI.TableHeads(card, { { "WHEN", 12 }, { "WHERE", 104 }, { "KILLS", 300 }, { "RESULT", TABLE_W - 40, right = true } })
  M.list = UI.List(card, TABLE_W - 24, 450 + y - 2, 26,
    function(row)
      UI.RowSelection(row)
      row.when = UI.Label(row, "", "MutedSmall")
      row.when:SetPoint("LEFT", 12, 0)
      row.zone = UI.Label(row, "", "Subheading")
      row.zone:SetPoint("LEFT", 104, 0)
      row.zone:SetWidth(186)
      row.zone:SetWordWrap(false)
      row.score = UI.Label(row, "", "Number")
      row.score:SetPoint("LEFT", 300, 0)
      row.result = UI.Label(row, "", "Small")
      row.result:SetPoint("RIGHT", -16, 0)
      row.result:SetJustifyH("RIGHT")
      UI.RowLine(row)
      row:SetScript("OnClick", function(self) selected = self.item.id; ns.RefreshPanel() end)
    end,
    function(row, b)
      row.when:SetText(ns.Date("%b %d %H:%M", b.from))
      row.zone:SetText(b.zone)
      row.score:SetText(b.ourKills .. " - " .. b.theirKills)
      local r = ns.BattleResult(b)
      row.result:SetText(UI.Code(RESULT[r]) .. ns.T(RESULT_TEXT[r]) .. "|r")
      UI.SetRowSelected(row, b.id == selected)
    end, true)
  M.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 1)

  local side = CreateFrame("Frame", nil, f)
  M.side = side
  side:SetPoint("TOPLEFT", SIDE_X, 0)
  side:SetSize(SIDE_W, 450)
  local d = UI.Box(side, 0, 0, SIDE_W, 450)
  M.detail = d
  d.label = UI.Label(d, "", "Label")
  d.label:SetPoint("TOPLEFT", 14, -14)
  d.name = UI.Label(d, "", "Title")
  d.name:SetPoint("TOPLEFT", 14, -30)
  d.name:SetWidth(INNER)
  d.name:SetWordWrap(false)
  d.lines = UI.Label(d, "", "Small")
  d.lines:SetPoint("TOPLEFT", 14, -62)
  d.lines:SetWidth(INNER)
  d.lines:SetSpacing(3)
  d.copy = UI.Button(d, "Copy for Discord", INNER - 98, "primary")
  d.copy:SetHeight(26)
  d.copy:SetPoint("BOTTOMLEFT", 14, 88)
  d.line = UI.Button(d, "One line", 92)
  d.line:SetHeight(26)
  d.line:SetPoint("LEFT", d.copy, "RIGHT", 6, 0)
  d.line:SetScript("OnClick", function()
    for _, b in ipairs(ns.Battles()) do
      if b.id == selected then ns.ShowRecapCopy(ns.BattleOneLine(b)) end
    end
  end)
  UI.Tooltip(d.line, "One line", "A short line about this battle to paste in guild chat.")
  d.copy:SetScript("OnClick", function()
    for _, b in ipairs(ns.Battles()) do
      if b.id == selected then ns.ShowRecapCopy(ns.BattleDiscordText(b)) end
    end
  end)
  UI.Tooltip(d.copy, "Copy for Discord", "This battle's report as text you can copy and paste in Discord.")
  -- Every kill and death of the battle, in order.
  d.timeline = UI.Button(d, "Timeline", INNER)
  d.timeline:SetHeight(26)
  d.timeline:SetPoint("BOTTOMLEFT", 14, 120)
  d.timeline:SetScript("OnClick", function()
    for _, b in ipairs(ns.Battles()) do
      if b.id == selected then ns.ShowRecapCopy(table.concat(ns.BattleTimeline(b), "\n")) end
    end
  end)
  UI.Tooltip(d.timeline, "Timeline", "Every kill and death of this battle in order, as text you can copy.")
  d.how = UI.Label(d, "Kills and guild deaths close together in one zone make a battle. Everyone who was in it gets a short report when it's over. Next to each name: kills/deaths.", "MutedSmall")
  d.how:SetPoint("BOTTOMLEFT", 14, 14)
  d.how:SetWidth(INNER)
  d.how:SetSpacing(2)
  return f
end

local function sideList(side, ours)
  local list = {}
  for _, e in pairs(side) do list[#list + 1] = e end
  table.sort(list, function(a, b)
    local x, y = ours and a.kills or a.kills + a.deaths, ours and b.kills or b.kills + b.deaths
    if x ~= y then return x > y end
    return a.name < b.name
  end)
  local parts = {}
  for i, e in ipairs(list) do
    if i > 6 then parts[#parts + 1] = ns.TF("and %d more", #list - 6) break end
    -- "Bob 2/1": kills, then deaths.
    local bit = e.name .. " " .. UI.Code("good") .. e.kills .. "|r/" .. UI.Code("bad") .. e.deaths .. "|r"
    if not ours and e.guild then bit = bit .. UI.Code("muted") .. " <" .. e.guild .. ">|r" end
    parts[#parts + 1] = bit
  end
  return table.concat(parts, ", ")
end

function M.Refresh()
  local list = ns.Battles()
  local found
  for _, b in ipairs(list) do if b.id == selected then found = b end end
  if not found then found = list[1]; selected = found and found.id or nil end
  M.list:SetEmptyText(ns.EmptyHint("No battles yet. A few kills and deaths close together in one zone make one."))
  M.list:SetItems(list)
  local d = M.detail
  d.copy:SetShown(found ~= nil)
  d.line:SetShown(found ~= nil)
  d.timeline:SetShown(found ~= nil)
  if not found then
    d.label:SetText("")
    d.name:SetText(ns.T("No battle selected"))
    d.lines:SetText("")
    return
  end
  local r = ns.BattleResult(found)
  d.label:SetText(ns.Upper(ns.T("Battle report")))
  d.name:SetText(found.zone)
  local report = ns.BattleReportLines(found)
  local lines = {
    report[1], report[3],
    UI.Code(RESULT[r]) .. report[4] .. "|r",
    "",
    UI.Code("text") .. ns.TF("Us (%d)", ns.BattleSideSize(found.ours)) .. "|r",
    sideList(found.ours, true),
    "",
    UI.Code("text") .. ns.TF("Them (%d)", ns.BattleSideSize(found.theirs)) .. "|r",
    sideList(found.theirs, false),
  }
  d.lines:SetText(table.concat(lines, "\n"))
end

-- This week's battles: won, lost and even.
function ns.BattlesThisWeek()
  local fromT, toT = ns.WeekRange(0)
  local out = { won = 0, lost = 0, even = 0, total = 0 }
  for _, b in ipairs(ns.Battles()) do
    if b.from >= fromT and b.from < toT then
      local r = ns.BattleResult(b)
      out[r] = (out[r] or 0) + 1
      out.total = out.total + 1
    end
  end
  return out
end

function M.Subtitle()
  local n = #ns.Battles()
  if n == 0 then return ns.T("World PvP battles") end
  local text = ns.TP(n, "1 battle in the last 30 days", "%d battles in the last 30 days", n)
  local w = ns.BattlesThisWeek()
  if w.total > 0 then
    text = text .. "  ·  " .. ns.TF("this week: %s won, %s lost", UI.Code("good") .. w.won .. "|r", UI.Code("bad") .. w.lost .. "|r")
    if w.even > 0 then text = text .. ", " .. ns.TF("%d even", w.even) end
  end
  return text
end
