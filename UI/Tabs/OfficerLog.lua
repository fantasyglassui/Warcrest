--[[
  Warcrest
  Officers tab: guild changes recorded while you're online. A searchable
  table with a filter at the top, and the last 7 days at a glance.
  Only shown to addon officers and ranks that can promote, demote or remove.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate
local UI = ns.UI
local C = UI.C

local P = {}
local query = ""
local TAB

local TABLE_W = 500
local SIDE_X = TABLE_W + 14
local SIDE_W = 740 - SIDE_X
local INNER = SIDE_W - 30
local WEEK = 7 * 86400

StaticPopupDialogs["IMPERIUM_CLEAR_AUDIT"] = {
  text = "Clear the officer log for the whole guild? This can't be undone.",
  button1 = YES,
  button2 = NO,
  OnAccept = function() ns.ClearAudit() end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

-- Which filter each kind of entry belongs to.
local KIND = {
  promote = "ranks", demote = "ranks",
  join = "members", leave = "members", remove = "members",
  note = "notes", onote = "notes", motd = "notes", settings = "notes",
}

-- The tiles: label, which actions count.
local TILES = {
  { "Promoted", { promote = true } },
  { "Demoted", { demote = true } },
  { "Joined", { join = true } },
  { "Left", { leave = true, remove = true } },
}

-- How the guild is doing: who logged in lately (from the game's roster), who
-- earned rep this week and last (from what guildmates share), and the rep earned.
function ns.GuildHealth()
  local h = { members = 0, loggedIn = 0 }
  for _, m in ipairs(ns.GetRoster()) do
    h.members = h.members + 1
    if m.online or (m.offlineDays or 99) < 7 then h.loggedIn = h.loggedIn + 1 end
  end
  local function week(offset)
    local fromT, toT = ns.WeekRange(offset)
    local list = ns.RepLeaders and ns.RepLeaders(fromT, toT) or {}
    local rep = 0
    for _, e in ipairs(list) do rep = rep + e.rep end
    return #list, rep
  end
  h.playing, h.rep = week(0)
  h.playingBefore, h.repBefore = week(-1)
  return h
end

local function classColorOf(name)
  local m = ns.Member(name)
  if m then return UI.ClassColor(m.classFile) end
  return C.textSoft[1], C.textSoft[2], C.textSoft[3]
end

local function Refresh()
  local inactive = P.filter.value == "inactive"
  UI.InactiveView.frame:SetShown(inactive)
  P.card:SetShown(not inactive)
  P.side:SetShown(not inactive)
  P.search:SetShown(not inactive)
  P.count:SetShown(not inactive)
  P.clear:SetShown(not inactive and ns.IsGuildMaster()) -- only the Guild Master can clear logs
  if inactive then UI.InactiveView.Refresh() return end
  local filter, q = P.filter.value, query:lower()
  local shown = {}
  for _, e in ipairs(ns.db.audit) do
    local text = ns.DescribeAction(e)
    if (filter == "all" or KIND[e.action] == filter) and (q == "" or text:lower():find(q, 1, true)) then
      shown[#shown + 1] = e
    end
  end
  P.list:SetEmptyText(#ns.db.audit == 0
    and "Nothing recorded yet. Promotions, demotions, joins, leaves and removals show here once they happen while you're online."
    or "Nothing matches.")
  P.list:SetItems(shown)
  P.count:SetText(("%d of %d entries"):format(#shown, #ns.db.audit))

  -- The last 7 days.
  local since = time() - WEEK
  for _, tile in ipairs(P.tiles) do
    local n = 0
    for _, e in ipairs(ns.db.audit) do
      if e.t >= since and tile.actions[e.action] then n = n + 1 end
    end
    tile.number:SetText(n)
    local c = n > 0 and C.text or C.faint
    tile.number:SetTextColor(c[1], c[2], c[3])
  end

  local h = ns.GuildHealth()
  local muted = UI.Code("muted")
  local values = {
    h.loggedIn .. muted .. " / " .. h.members .. "|r",
    h.playing .. muted .. "  (" .. h.playingBefore .. ")|r",
    ns.Number(h.rep) .. muted .. "  (" .. ns.Number(h.repBefore) .. ")|r",
  }
  for i, row in ipairs(P.healthRows) do row.value:SetText(values[i]) end
end

local function BuildTable(page)
  P.search = UI.SearchBox(page, 260, "Search names or changes", function(text)
    query = text
    ns.RefreshPanel()
  end)
  P.search:SetPoint("TOPLEFT", 1, -1)
  P.count = UI.Label(page, "", "MutedSmall")
  P.count:SetPoint("TOPRIGHT", page, "TOPLEFT", TABLE_W - 4, -8)
  P.count:SetJustifyH("RIGHT")

  local card = UI.Box(page, 0, -36, TABLE_W, 412)
  P.card = card
  local y = UI.TableHeads(card, { { "WHEN", 12 }, { "WHO", 112 }, { "WHAT HAPPENED", 222 } })
  P.list = UI.List(card, TABLE_W - 24, 412 + y - 2, 26,
    function(row)
      row.time = UI.Label(row, "", "MutedSmall")
      row.time:SetPoint("LEFT", 12, 0)
      row.time:SetWidth(96)
      row.time:SetWordWrap(false)
      row.who = UI.Label(row, "", "Subheading")
      row.who:SetPoint("LEFT", 112, 0)
      row.who:SetWidth(104)
      row.who:SetWordWrap(false)
      row.text = UI.Label(row, "", "Small")
      row.text:SetPoint("LEFT", 222, 0)
      row.text:SetPoint("RIGHT", -8, 0)
      row.text:SetWordWrap(false)
      UI.RowLine(row)
      UI.Tooltip(row, function() return UI.FormatTime(row.item.t) end, function() return ns.DescribeAction(row.item) end)
    end,
    function(row, e)
      row.time:SetText(ns.Date("%b %d · %H:%M", e.t))
      local who = e.actor ~= "" and e.actor or e.target
      row.who:SetText(Ambiguate(who, "short"))
      row.who:SetTextColor(classColorOf(who))
      row.text:SetText(ns.DescribeAction(e))
    end, true)
  P.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 1)
end

local function BuildSide(page)
  local side = CreateFrame("Frame", nil, page)
  P.side = side
  side:SetPoint("TOPLEFT", SIDE_X, 0)
  side:SetSize(SIDE_W, 450)

  local week = UI.Label(side, "LAST 7 DAYS", "Label")
  week:SetPoint("TOPLEFT", 2, -8)
  P.tiles = {}
  local tileW = (SIDE_W - 10) / 2
  for i, t in ipairs(TILES) do
    local col, rowN = (i - 1) % 2, math.floor((i - 1) / 2)
    local tile = UI.StatTile(side, col * (tileW + 10), -36 - rowN * 82, tileW, 72, t[1])
    tile.actions = t[2]
    P.tiles[i] = tile
  end

  local health = UI.Label(side, "GUILD HEALTH", "Label")
  health:SetPoint("TOPLEFT", 2, -198)
  P.healthRows = {}
  for i, label in ipairs({ "Logged in (7 days)", "Earned rep", "Rep earned" }) do
    local y = -215 - (i - 1) * 17
    local l = UI.Label(side, label, "Small")
    l:SetPoint("TOPLEFT", 2, y)
    l:SetWidth(SIDE_W - 96)
    l:SetWordWrap(false)
    local v = UI.Label(side, "", "Small")
    v:SetPoint("TOPRIGHT", side, "TOPRIGHT", -2, y)
    v:SetJustifyH("RIGHT")
    P.healthRows[i] = { label = l, value = v }
  end
  UI.Tooltip(health, "Guild health", "This week, with last week in brackets. Logged in comes from the game's roster, so it counts everyone. Earned rep counts guildmates with Warcrest who played together (grouping, raid nights, bosses, events). Weeks start at the Tuesday reset.")

  local about = CreateFrame("Frame", nil, side)
  P.about = about
  about:SetPoint("BOTTOMLEFT", 1, 1)
  about:SetSize(SIDE_W - 2, 178)
  UI.Card(about, 1)
  UI.Label(about, "About this log", "Heading"):SetPoint("TOPLEFT", 14, -12)
  local text = UI.Label(about, "Promotions, demotions, removals, joins and leaves come from the game, so they're logged "
    .. "however they were done, but only while you're online. Note, Message of the Day and settings changes made with "
    .. "the addon are logged too, without the text. \"Left\" counts removals as well.", "Small")
  text:SetPoint("TOPLEFT", 14, -38)
  text:SetWidth(INNER)
  text:SetSpacing(3)
end

local function Build(page)
  P.filter = UI.Segmented(page.headerBar, {
    { "all", "All" }, { "ranks", "Ranks" }, { "members", "Joins & leaves" }, { "notes", "Notes & settings" },
    { "inactive", "Inactive" },
  }, ns.RefreshPanel)
  TAB.view = P.filter
  P.filter:SetPoint("RIGHT")
  P.clear = UI.Button(page.headerBar, "Clear log", 90)
  P.clear:SetHeight(26)
  P.clear:SetPoint("RIGHT", P.filter, "LEFT", -8, 0)
  P.clear:SetScript("OnClick", function() StaticPopup_Show("IMPERIUM_CLEAR_AUDIT") end)
  UI.Tooltip(P.clear, "Clear the officer log", "Clears the officer log for the whole guild. Only the Guild Master can do this, and you'll be asked to confirm.")

  BuildTable(page)
  BuildSide(page)
  UI.InactiveView.Build(page)
  UI.Grow(page, P.card, 1, 1)
  UI.Grow(page, P.list, 1, 1)
  UI.Follow(page, P.count, 1, 0)
  UI.Follow(page, P.side, 1, 0)
  UI.Grow(page, P.side, 0, 1)
end

local function Subtitle()
  if P.filter and P.filter.value == "inactive" then return UI.InactiveView.Subtitle() end
  local n = #ns.db.audit
  if n == 0 then return "Guild changes, recorded while you're online" end
  return ("%d change%s recorded · newest %s"):format(n, n == 1 and "" or "s", ns.Date("%b %d", ns.db.audit[1].t))
end

TAB = { id = "officers", title = "Officers", build = Build, refresh = Refresh, subtitle = Subtitle,
  visible = ns.CanSeeOfficerTools }
UI.AddTab(TAB)
