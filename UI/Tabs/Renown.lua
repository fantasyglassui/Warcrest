--[[
  Warcrest
  Legacy > Renown: the guild's level and how far to the next, what this month
  added and where it came from, and every unlock (with the quick bar skin to
  pick once one is unlocked).
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local P = {}
local LEFT_W = 360
local SIDE_X = LEFT_W + 14
local SIDE_W = 740 - SIDE_X
local INNER = LEFT_W - 32
local GOLD = { 0.91, 0.76, 0.35 }

local SOURCES = {
  { "rep", "Guild rep earned" }, { "nights", "Raid nights" }, { "bosses", "Boss kills" }, { "kills", "Enemy players killed" },
  { "ach", "Achievements" }, { "joined", "New members" }, { "bwon", "Battles won" }, { "events", "Guild events" },
}

local SKINS = { { "plain", "Plain" }, { "banner", "Banner" }, { "gilded", "Gilded" } }

local function Refresh()
  local r = ns.Renown()
  P.level:SetText(ns.TF("Level %d", r.level))
  local epithet = ns.RenownEpithet()
  P.epithet:SetText(epithet and (UI.Code("accent") .. (ns.GuildName and ns.GuildName() or "") .. " " .. epithet .. "|r") or "")
  if r.max then
    P.progress:SetText(ns.TF("%s renown. The top level: every unlock is yours.", ns.Number(r.points)))
    P.fill:SetWidth(INNER)
  else
    P.progress:SetText(ns.TF("%s of %s to level %d", ns.Number(r.into), ns.Number(r.need), r.level + 1))
    P.fill:SetWidth(math.max(1, INNER * r.into / r.need))
  end
  local nextU = ns.RenownNext()
  P.next:SetText(nextU and ns.TF("Next unlock at level %d: %s", nextU.level, ns.T(nextU.label)) or "")

  -- This month, by where it came from.
  local _, _, _, key = ns.MonthRange(0)
  local g = ns.Annal(key) and ns.Annal(key).guild or {}
  local lines = {}
  for _, s in ipairs(SOURCES) do
    local n = (tonumber(g[s[1]]) or 0) * ns.RENOWN_WEIGHTS[s[1]]
    if n >= 1 then lines[#lines + 1] = ("%s  " .. UI.Code("text") .. "+%s|r"):format(ns.T(s[2]), ns.Number(math.floor(n))) end
  end
  P.month:SetText(#lines > 0 and table.concat(lines, "\n")
    or (UI.Code("muted") .. ns.T("Nothing yet this month. Raids, PvP, events and playing together all add renown.") .. "|r"))
  P.monthHead:SetText(ns.TF("This month: +%s", ns.Number(ns.RenownOfMonth(g))))

  local items = {}
  for _, u in ipairs(ns.RENOWN_UNLOCKS) do items[#items + 1] = { u = u, on = r.level >= u.level } end
  P.unlocks:SetItems(items)

  local canBanner, canGilded = ns.RenownHas("bar", "banner"), ns.RenownHas("bar", "gilded")
  P.skin:SetShown(canBanner)
  P.skinNote:SetShown(not canBanner)
  if canBanner then
    local cur = ns.db.barSkin or "plain"
    if cur == "gilded" and not canGilded then cur = "banner" end
    P.skin:SetOptionShown("gilded", canGilded)
    P.skin:SetValue(cur)
  end
end

local function Build(page)
  local card = UI.Box(page, 0, 0, LEFT_W, 450)
  P.card = card
  P.kicker = UI.Label(card, ns.Upper(ns.T("Guild renown")), "Label"); P.kicker:SetPoint("TOPLEFT", 16, -16)
  P.kicker:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
  P.level = UI.Label(card, "", "Display"); P.level:SetPoint("TOPLEFT", 16, -34)
  P.epithet = UI.Label(card, "", "Subheading"); P.epithet:SetPoint("TOPLEFT", 16, -82); P.epithet:SetWidth(INNER)
  P.bar = CreateFrame("Frame", nil, card)
  P.bar:SetPoint("TOPLEFT", 16, -110)
  P.bar:SetSize(INNER, 8)
  UI.Fill(P.bar, C.sidebar)
  P.fill = P.bar:CreateTexture(nil, "ARTWORK")
  P.fill:SetPoint("TOPLEFT"); P.fill:SetPoint("BOTTOMLEFT")
  P.fill:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
  P.progress = UI.Label(card, "", "Small"); P.progress:SetPoint("TOPLEFT", 16, -126); P.progress:SetWidth(INNER)
  P.next = UI.Label(card, "", "MutedSmall"); P.next:SetPoint("TOPLEFT", 16, -148); P.next:SetWidth(INNER)
  P.monthHead = UI.Label(card, "", "Heading"); P.monthHead:SetPoint("TOPLEFT", 16, -190)
  P.month = UI.Label(card, "", "Small"); P.month:SetPoint("TOPLEFT", 16, -214); P.month:SetWidth(INNER); P.month:SetSpacing(4)
  P.how = UI.Label(card, "Everyone's Warcrest works this out the same way from what the guild shares. It only goes up.", "MutedSmall")
  P.how:SetPoint("BOTTOMLEFT", 16, 16); P.how:SetWidth(INNER)

  local side = UI.Box(page, SIDE_X, 0, SIDE_W, 450, "Unlocks")
  P.side = side
  P.unlocks = UI.List(side, SIDE_W - 16, 300, 30,
    function(row)
      row.lvl = UI.Label(row, "", "Number"); row.lvl:SetPoint("LEFT", 10, 0); row.lvl:SetWidth(34)
      row.label = UI.Label(row, "", "Small"); row.label:SetPoint("LEFT", 48, 0); row.label:SetWidth(SIDE_W - 150)
      row.label:SetWordWrap(false)
      row.state = UI.Label(row, "", "MutedSmall"); row.state:SetPoint("RIGHT", -10, 0); row.state:SetJustifyH("RIGHT")
      UI.RowLine(row)
    end,
    function(row, it)
      row.lvl:SetText((it.on and UI.Code("accent") or UI.Code("faint")) .. it.u.level .. "|r")
      row.label:SetText(ns.T(it.u.label))
      row.label:SetTextColor(it.on and C.text[1] or C.muted[1], it.on and C.text[2] or C.muted[2], it.on and C.text[3] or C.muted[3])
      row.state:SetText(it.on and (UI.Code("good") .. ns.T("Unlocked") .. "|r") or ns.TF("Level %d", it.u.level))
    end, true)
  P.unlocks.frame:SetPoint("TOPLEFT", side, "TOPLEFT", 8, -44)

  UI.FieldLabel(side, "Quick bar skin", 14, -360)
  P.skin = UI.Segmented(side, SKINS, function(v)
    ns.db.barSkin = v
    if ns.ApplyRenownLooks then ns.ApplyRenownLooks() end
  end)
  P.skin:SetPoint("TOPLEFT", 14, -384)
  P.skinNote = UI.Label(side, "Unlocked at Renown level 6.", "MutedSmall")
  P.skinNote:SetPoint("TOPLEFT", 14, -388)

  UI.Grow(page, P.card, 0, 1)
  UI.Grow(page, P.side, 1, 1)
end

UI.AddTab({ id = "renown", title = "Renown", build = Build, refresh = Refresh,
  subtitle = function() return "One level for the whole guild, earned by everything you do together" end })
