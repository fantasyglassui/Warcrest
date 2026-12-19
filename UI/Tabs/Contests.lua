--[[
  Warcrest
  Events > Contests: the contest running now (or the last one) with its
  standings on the left; officers start one on the right, under the past ones.
]]

local _, ns = ...
local UI = ns.UI

local P = {}
local LEFT_W = 430
local SIDE_X = LEFT_W + 14
local SIDE_W = 740 - SIDE_X
local INNER = SIDE_W - 28

local function Refresh()
  local all = ns.Contests()
  local c = all[1]
  if c then
    local now = GetServerTime()
    local left = c.to - now
    P.head:SetText(c.title)
    P.when:SetText(left > 0 and ns.TF("%d min left · started by %s", math.ceil(left / 60), c.by)
      or ns.TF("Ended %s", ns.AgoWords(c.to)))
    local rows = ns.ContestStandings(c)
    for i, r in ipairs(rows) do r.place = i end
    P.standings:SetItems(rows)
    P.standings:SetEmptyText(c.kind == "fish" and "Nobody has caught a fish yet." or "No kills yet.")
  else
    P.head:SetText(ns.T("No contest yet"))
    P.when:SetText(ns.T("Officers start one on the right: most kills, or a fishing derby."))
    P.standings:SetItems({})
    P.standings:SetEmptyText("")
  end
  local past = {}
  for i = 2, #all do
    local top = ns.ContestStandings(all[i])[1]
    past[#past + 1] = { title = all[i].title, t = all[i].from, winner = top }
  end
  P.past:SetItems(past)
  P.form:SetShown(ns.IsAddonOfficer())
end

local function Build(page)
  local card = UI.Box(page, 0, 0, LEFT_W, 410)
  P.card = card
  P.head = UI.Label(card, "", "Title")
  P.head:SetPoint("TOPLEFT", 14, -14)
  P.head:SetWidth(LEFT_W - 28)
  P.when = UI.Label(card, "", "MutedSmall")
  P.when:SetPoint("TOPLEFT", 14, -42)
  P.when:SetWidth(LEFT_W - 28)
  P.standings = UI.List(card, LEFT_W - 16, 410 - 80, 28,
    function(row)
      row.place = UI.Label(row, "", "Subheading"); row.place:SetPoint("LEFT", 10, 0); row.place:SetWidth(24)
      row.name = UI.Label(row, "", "Subheading"); row.name:SetPoint("LEFT", 38, 0); row.name:SetWidth(240)
      row.n = UI.Label(row, "", "Subheading"); row.n:SetPoint("RIGHT", -12, 0)
      UI.RowLine(row)
    end,
    function(row, s)
      local m = ns.Member(s.name)
      row.place:SetText(s.place or "")
      row.name:SetText(s.name)
      row.name:SetTextColor(UI.ClassColor(m and m.classFile))
      row.n:SetText(s.n)
    end, true)
  P.standings.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -70)

  local side = UI.Box(page, SIDE_X, 0, SIDE_W, 410, "Start a contest")
  P.side = side
  P.form = CreateFrame("Frame", nil, side)
  P.form:SetPoint("TOPLEFT", 0, -36)
  P.form:SetSize(SIDE_W, 150)
  local kinds = {}
  for k, v in pairs(ns.CONTEST_KINDS) do kinds[#kinds + 1] = { k, v.label } end
  table.sort(kinds, function(a, b) return a[1] < b[1] end)
  P.kind = UI.Cycle(P.form, INNER, kinds, function() end)
  P.kind:SetHeight(24)
  P.kind:SetPoint("TOPLEFT", 14, -4)
  local lengths = {}
  for _, m in ipairs(ns.CONTEST_LENGTHS) do lengths[#lengths + 1] = { m, ns.TF("%d minutes", m) } end
  P.mins = UI.Cycle(P.form, INNER, lengths, function() end)
  P.mins:SetHeight(24)
  P.mins:SetPoint("TOPLEFT", 14, -34)
  P.title = UI.EditBox(P.form, INNER, 40)
  P.title:SetHeight(24)
  P.title:SetPoint("TOPLEFT", 14, -64)
  P.title.hint = UI.Label(P.title, "Name (optional)", "MutedSmall")
  P.title.hint:SetPoint("LEFT", 8, 0)
  P.title:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  P.start = UI.Button(P.form, "Start now", INNER, "primary")
  P.start:SetHeight(26)
  P.start:SetPoint("TOPLEFT", 14, -96)
  P.start:SetScript("OnClick", function()
    if ns.StartContest(P.kind.value or kinds[1][1], P.mins.value or 60, P.title:GetText()) then P.title:SetText("") end
  end)
  UI.Tooltip(P.start, "Start now", "Everyone with Warcrest hears it's on, and who won when it ends. Fishing: each player's Warcrest counts the fish they catch.")

  UI.FieldLabel(side, "Past contests", 14, -196)
  P.past = UI.List(side, SIDE_W - 16, 410 - 220, 40,
    function(row)
      row.title = UI.Label(row, "", "Subheading"); row.title:SetPoint("TOPLEFT", 10, -5); row.title:SetWidth(SIDE_W - 40)
      row.win = UI.Label(row, "", "MutedSmall"); row.win:SetPoint("TOPLEFT", 10, -22); row.win:SetWidth(SIDE_W - 40)
      UI.RowLine(row)
    end,
    function(row, p)
      row.title:SetText(p.title)
      row.win:SetText((p.winner and ns.TF("Won by %s (%d)", p.winner.name, p.winner.n) or ns.T("Nobody scored")) .. "  ·  " .. ns.Date("%b %d", p.t))
    end, true)
  P.past:SetEmptyText("None yet.")
  P.past.frame:SetPoint("TOPLEFT", side, "TOPLEFT", 8, -212)

  UI.Grow(page, P.card, 1, 1)
  UI.Grow(page, P.standings, 1, 1)
  UI.Follow(page, P.side, 1, 0)
end

UI.AddTab({ id = "contests", title = "Contests", build = Build, refresh = Refresh,
  subtitle = function() return "Timed contests for the whole guild, scored by themselves" end })
