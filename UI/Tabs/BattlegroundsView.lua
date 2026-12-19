--[[
  Warcrest
  PvP > Battlegrounds: the guild's record on each map, and who wins most.
]]

local _, ns = ...
local UI = ns.UI

local P = {}
local LEFT_W = 300
local RIGHT_X = LEFT_W + 14
local RIGHT_W = 740 - RIGHT_X
local PERIODS = { { "week", "This week" }, { "month", "This month" }, { "all", "All time" } }

local function since()
  local now = GetServerTime()
  local p = ns.db.bgPeriod or "month"
  if p == "week" then return now - 7 * 86400 end
  if p == "month" then return now - 30 * 86400 end
end

local function pct(w, g) return g > 0 and math.floor(w / g * 100 + 0.5) or 0 end

local function Refresh()
  local r = ns.BattlegroundRecord(since())
  P.total:SetText(r.games > 0 and ns.TF("%d games, %d won (%d%%)", r.games, r.wins, pct(r.wins, r.games))
    or ns.T("No battlegrounds yet"))
  P.maps:SetItems(r.maps)
  P.players:SetItems(r.players)
end

local function Build(page)
  local box = UI.Box(page, 0, 0, LEFT_W, 410, "The guild")
  P.box = box
  P.total = UI.Label(box, "", "Subheading")
  P.total:SetPoint("TOPLEFT", 14, -36)
  P.maps = UI.List(box, LEFT_W - 16, 410 - 70, 30,
    function(row)
      row.map = UI.Label(row, "", "Subheading"); row.map:SetPoint("LEFT", 10, 0); row.map:SetWidth(150)
      row.rec = UI.Label(row, "", "MutedSmall"); row.rec:SetPoint("RIGHT", -10, 0)
      UI.RowLine(row)
    end,
    function(row, m)
      row.map:SetText(m.map)
      row.rec:SetText(ns.TF("%d of %d won (%d%%)", m.wins, m.games, pct(m.wins, m.games)))
    end, true)
  P.maps:SetEmptyText(ns.T("When a guildmate with Warcrest finishes a battleground, it shows here."))
  P.maps.frame:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -60)

  local bar = page.headerBar or page
  P.period = UI.Cycle(bar, 130, PERIODS, function(v) ns.db.bgPeriod = v; Refresh() end)
  P.period:SetHeight(26)
  local want = ns.db.bgPeriod or "month"
  for i, o in ipairs(PERIODS) do
    if o[1] == want then P.period.index, P.period.value = i, o[1]; P.period:SetText(o[2]) end
  end
  P.period:SetPoint("RIGHT")

  local card = UI.Box(page, RIGHT_X, 0, RIGHT_W, 410)
  P.card = card
  UI.TableHeads(card, { { "Player", 18 }, { "Won", 178 }, { "Games", 228 }, { "Killing blows", 288 }, { "Deaths", 372 } })
  P.players = UI.List(card, RIGHT_W - 16, 410 - 36, 26,
    function(row)
      row.name = UI.Label(row, "", "Subheading"); row.name:SetPoint("LEFT", 10, 0); row.name:SetWidth(150)
      row.won = UI.Label(row, "", "Subheading"); row.won:SetPoint("LEFT", 170, 0)
      row.games = UI.Label(row, "", "MutedSmall"); row.games:SetPoint("LEFT", 220, 0)
      row.kb = UI.Label(row, "", "Subheading"); row.kb:SetPoint("LEFT", 280, 0)
      row.deaths = UI.Label(row, "", "MutedSmall"); row.deaths:SetPoint("LEFT", 364, 0)
      row:SetScript("OnClick", function(self) if self.item then ns.ShowPlayerCard(self.item.name) end end)
    end,
    function(row, p)
      row.item = p
      local m = ns.Member(p.name)
      row.name:SetText(p.name)
      row.name:SetTextColor(UI.ClassColor(m and m.classFile))
      row.won:SetText(p.wins)
      row.games:SetText(p.games)
      row.kb:SetText(p.kb)
      row.deaths:SetText(p.deaths)
    end, true)
  P.players.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -30)
  UI.Grow(page, card, 1, 1)
  UI.Grow(page, P.box, 0, 1)
  UI.Grow(page, P.maps, 0, 1)
  UI.Grow(page, P.players, 1, 1)
end

UI.AddTab({ id = "bgboard", title = "Battlegrounds", build = Build, refresh = Refresh,
  subtitle = function() return "Every battleground guildmates play, and who wins most" end })
