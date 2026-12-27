--[[
  Warcrest
  Legacy > Seasons: the season (three months, numbered from Jan 1, 2027), how
  long is left and your places, then its four boards side by side. The
  picker at the top looks back at seasons that are over, with their recap.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local P = {}
local GAP = 10
local COL_W = math.floor((740 - GAP * 3) / 4)
local TOP_H = 76
local offset = 0

local function Refresh()
  local boards, s = ns.SeasonBoards(offset)
  local now = GetServerTime()
  P.name:SetText(s.n >= 1 and s.name or ns.T("Preseason"))
  local when
  if s.n < 1 then
    local first = ns.SeasonInfo(1)
    when = ns.TF("Season 1 starts on January 1, 2027: %d days to go. Until then, these boards count the preseason.",
      math.max(1, math.ceil((first.from - now) / 86400)))
  elseif offset == 0 then
    when = ns.TF("%s  ·  %d days left", s.label, math.max(1, math.ceil((s.to - now) / 86400)))
  else
    when = ns.TF("%s  ·  over", s.label)
  end
  P.when:SetText(when)
  local mine = ns.SeasonPlaces(offset, UnitName("player"))
  local parts = {}
  for _, b in ipairs(ns.SEASON_BOARDS) do
    local m = mine[b.key]
    if m then parts[#parts + 1] = ns.TF("%s #%d", ns.T(b.label), m.place) end
  end
  P.mine:SetText(#parts > 0 and (ns.T("You:") .. " " .. table.concat(parts, "  ·  "))
    or (UI.Code("muted") .. ns.T("You're not on a board yet. Kills, raid nights, rep and achievements all count.") .. "|r"))
  for i, col in ipairs(P.cols) do
    local b = boards[i]
    for _, r in ipairs(b.rows) do r.me = ns.IsMe(r.name) end
    for j, r in ipairs(b.rows) do r.place = j end
    col.list:SetItems(b.rows)
  end
  P.recap:SetShown(ns.ShowSeasonRecap ~= nil and s.n >= 1 and offset < 0)
  UI.SetEnabled(P.prev, ns.SeasonInfo(offset - 1).n >= 1)
  UI.SetEnabled(P.next, offset < 0)
end

local function Build(page)
  local top = UI.Box(page, 0, 0, 740, TOP_H)
  P.top = top
  P.name = UI.Label(top, "", "Title"); P.name:SetPoint("TOPLEFT", 16, -14)
  P.when = UI.Label(top, "", "MutedSmall"); P.when:SetPoint("LEFT", P.name, "RIGHT", 12, -2); P.when:SetWidth(380)
  P.when:SetWordWrap(false)
  P.mine = UI.Label(top, "", "Small"); P.mine:SetPoint("TOPLEFT", 16, -46); P.mine:SetWidth(520); P.mine:SetWordWrap(false)
  P.next = UI.Button(top, ">", 30); P.next:SetHeight(26); P.next:SetPoint("TOPRIGHT", -14, -14)
  P.next:SetScript("OnClick", function() offset = math.min(0, offset + 1); ns.RefreshPanel() end)
  UI.Tooltip(P.next, "Next season")
  P.prev = UI.Button(top, "<", 30); P.prev:SetHeight(26); P.prev:SetPoint("RIGHT", P.next, "LEFT", -6, 0)
  P.prev:SetScript("OnClick", function() offset = offset - 1; ns.RefreshPanel() end)
  UI.Tooltip(P.prev, "Season before")
  P.recap = UI.Button(top, "Season recap", 130); P.recap:SetHeight(26); P.recap:SetPoint("TOPRIGHT", -14, -44)
  P.recap:SetScript("OnClick", function() if ns.ShowSeasonRecap then ns.ShowSeasonRecap(offset) end end)

  P.cols = {}
  for i, b in ipairs(ns.SEASON_BOARDS) do
    local x = (i - 1) * (COL_W + GAP)
    local col = UI.Box(page, x, -(TOP_H + GAP), COL_W, 450 - TOP_H - GAP)
    col.head = UI.Label(col, b.label, "Heading"); col.head:SetPoint("TOPLEFT", 14, -14)
    col.unit = UI.Label(col, ns.Upper(ns.T(b.unit)), "Label"); col.unit:SetPoint("TOPLEFT", 14, -34)
    col.list = UI.List(col, COL_W - 8, 450 - TOP_H - GAP - 60, 28,
      function(row)
        row.me = UI.Fill(row, C.accent, 0.10, "BACKGROUND")
        row.place = UI.Label(row, "", "Subheading"); row.place:SetPoint("LEFT", 8, 0); row.place:SetWidth(24)
        row.name = UI.Label(row, "", "Subheading"); row.name:SetPoint("LEFT", 32, 0); row.name:SetWidth(COL_W - 96)
        row.name:SetWordWrap(false)
        row.n = UI.Label(row, "", "Number"); row.n:SetPoint("RIGHT", -10, 0); row.n:SetJustifyH("RIGHT")
      end,
      function(row, r)
        local m = ns.Member(r.name)
        row.me:SetShown(r.me)
        row.place:SetText(r.place <= 3 and (UI.Code("accent") .. r.place .. "|r") or r.place)
        row.name:SetText(r.name)
        row.name:SetTextColor(UI.ClassColor(m and m.classFile))
        row.n:SetText(ns.Number and ns.Number(r.n) or r.n)
      end, true)
    col.list:SetEmptyText("Nobody yet.")
    col.list.frame:SetPoint("TOPLEFT", col, "TOPLEFT", 4, -54)
    P.cols[i] = col
  end
end

UI.AddTab({ id = "seasons", title = "Seasons", build = Build, refresh = Refresh,
  subtitle = function() return "Three months each, from January 1, 2027: fresh boards, titles for the winners" end })
