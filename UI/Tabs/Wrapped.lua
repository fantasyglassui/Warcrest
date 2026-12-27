--[[
  Warcrest
  Legacy > Wrapped: the year at a glance (six tiles, the year's best, each
  month's chapter), with buttons to play the guild's year and your own as
  big cards. The picker at the top goes back to earlier years.
]]

local _, ns = ...
local UI = ns.UI

local P = {}
local GAP = 10
local TILE_W = math.floor((740 - GAP * 2) / 3)
local TOP_H = 64
local TILE_H = 70
local LOWER_Y = -(TOP_H + GAP + (TILE_H + GAP) * 2)
local LOWER_H = 450 + LOWER_Y
local HALF = math.floor((740 - GAP) / 2)
local year

local TILES = {
  { "kills", "Enemies killed" }, { "nights", "Raid nights" }, { "bosses", "Boss kills" },
  { "rep", "Rep earned" }, { "ach", "Achievements" }, { "joined", "New members" },
}

local function has(list, v)
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

local function years()
  local seen, out = {}, {}
  for _, key in ipairs(ns.AnnalKeys()) do
    local y = tonumber(key:sub(1, 4))
    if y and not seen[y] then seen[y] = true; out[#out + 1] = y end
  end
  table.sort(out, function(a, b) return a > b end)
  return out
end

local function Refresh()
  local list = years()
  year = year or ns.WrappedYear()
  if #list > 0 and not has(list, year) then year = list[1] end
  P.year:SetText(ns.TF("%d in review", year))
  local players, g = ns.AnnalsBetween(year .. "-01", year .. "-12")
  local any = false
  for i, t in ipairs(TILES) do
    P.tiles[i].number:SetText(ns.ShortNumber(g[t[1]] or 0))
    if (g[t[1]] or 0) > 0 then any = true end
  end
  P.sub:SetText(any and ns.TF("%d players took part. Every month Warcrest kept, added up.", g.active)
    or ns.T("Nothing kept for this year yet. Warcrest keeps a summary of every month while it's running."))
  UI.SetEnabled(P.playGuild, any)
  UI.SetEnabled(P.playMine, #ns.WrappedPlayerCards(year, UnitName("player")) > 0)
  UI.SetEnabled(P.prev, has(list, year - 1))
  UI.SetEnabled(P.next, has(list, year + 1))

  local best = {}
  for _, b in ipairs(ns.SEASON_BOARDS) do
    local top = ns.AnnalRanking(players, b.key, 3)
    if #top > 0 then
      local names = {}
      for i, r in ipairs(top) do names[i] = ("%s " .. UI.Code("muted") .. "%s|r"):format(r.name, ns.Number(r.n)) end
      best[#best + 1] = UI.Code("label") .. ns.Upper(ns.T(b.label)) .. "|r\n" .. table.concat(names, "   ")
    end
  end
  P.best:SetText(#best > 0 and table.concat(best, "\n\n") or (UI.Code("muted") .. ns.T("No one yet.") .. "|r"))

  local months = {}
  for _, key in ipairs(ns.AnnalKeys()) do
    if key:sub(1, 4) == tostring(year) then
      local c = ns.ChronicleChapter(key)
      months[#months + 1] = { key = key, title = c and c.title or "" }
    end
  end
  P.months:SetItems(months)
end

local function Build(page)
  local top = UI.Box(page, 0, 0, 740, TOP_H)
  P.top = top
  P.year = UI.Label(top, "", "Title"); P.year:SetPoint("TOPLEFT", 16, -12)
  P.sub = UI.Label(top, "", "MutedSmall"); P.sub:SetPoint("TOPLEFT", 16, -36); P.sub:SetWidth(320)
  P.playMine = UI.Button(top, "Play your year", 130); P.playMine:SetHeight(28); P.playMine:SetPoint("TOPRIGHT", -14, -18)
  P.playMine:SetScript("OnClick", function()
    local cards = ns.WrappedPlayerCards(year, UnitName("player"))
    if #cards > 0 then ns.ShowCards(cards) end
  end)
  P.playGuild = UI.Button(top, "Play the guild's year", 160, "primary"); P.playGuild:SetHeight(28)
  P.playGuild:SetPoint("RIGHT", P.playMine, "LEFT", -8, 0)
  P.playGuild:SetScript("OnClick", function() ns.ShowWrapped(year) end)
  P.next = UI.Button(top, ">", 28); P.next:SetHeight(28); P.next:SetPoint("RIGHT", P.playGuild, "LEFT", -14, 0)
  P.next:SetScript("OnClick", function() year = year + 1; ns.RefreshPanel() end)
  P.prev = UI.Button(top, "<", 28); P.prev:SetHeight(28); P.prev:SetPoint("RIGHT", P.next, "LEFT", -6, 0)
  P.prev:SetScript("OnClick", function() year = year - 1; ns.RefreshPanel() end)

  P.tiles = {}
  for i, t in ipairs(TILES) do
    local col, line = (i - 1) % 3, math.floor((i - 1) / 3)
    P.tiles[i] = UI.StatTile(page, col * (TILE_W + GAP), -(TOP_H + GAP + line * (TILE_H + GAP)), TILE_W, TILE_H, t[2])
  end

  local bestBox = UI.Box(page, 0, LOWER_Y, HALF, LOWER_H, "The year's best")
  P.bestBox = bestBox
  P.best = UI.Label(bestBox, "", "Small"); P.best:SetPoint("TOPLEFT", 14, -42); P.best:SetWidth(HALF - 28); P.best:SetSpacing(3)

  local monthsBox = UI.Box(page, HALF + GAP, LOWER_Y, HALF, LOWER_H, "Month by month")
  P.monthsBox = monthsBox
  P.months = UI.List(monthsBox, HALF - 16, LOWER_H - 52, 28,
    function(row)
      row.month = UI.Label(row, "", "Subheading"); row.month:SetPoint("LEFT", 10, 0); row.month:SetWidth(82)
      row.title = UI.Label(row, "", "Small"); row.title:SetPoint("LEFT", 96, 0); row.title:SetWidth(HALF - 116)
      row.title:SetWordWrap(false)
      UI.RowLine(row)
      row:SetScript("OnClick", function(self) ns.OpenChronicle(self.item.key) end)
    end,
    function(row, m)
      row.month:SetText(ns.MonthName(m.key, false))
      row.title:SetText(m.title)
    end, true)
  P.months:SetEmptyText("No months kept for this year.")
  P.months.frame:SetPoint("TOPLEFT", monthsBox, "TOPLEFT", 8, -44)
  UI.Tooltip(P.months.frame, "Month by month", "Click a month to read its chapter in the Chronicle.")
end

UI.AddTab({ id = "wrapped", title = "Wrapped", build = Build, refresh = Refresh,
  subtitle = function() return "The guild's year in review, and yours" end })
