--[[
  Warcrest
  Panel: the guild tools window and its Options entry.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C
local panel

local WIDTH, HEIGHT = 970, 614           -- the smallest the window can be
local MAX_WIDTH, MAX_HEIGHT = 1700, 1100
local SIDEBAR = 200   -- width of the side menu (160 with Compact menu, set when the window is built)
local TOPBAR = 48     -- the bar along the top: back and forward, search, alerts, Settings, Help, close
local PAGEHEAD = 62   -- the page's name and what it's for, under the top bar
local HEADER = TOPBAR + PAGEHEAD
local SWITCH_H = 38   -- the row of views under it, in places that have them
local NAV_ROW = 42    -- height of a row in the side menu (34 with Compact menu)
local MIN_SCALE, MAX_SCALE = 0.7, 1.5

-- What a tab is about, by its id (the header's second line when the tab has none of its own).
local TAB_INFO = {
  home = "Here's what needs you today.",
  me = "Your characters, progress and loot in one place.",
  roster = "Members, notes and ranks",
  profiles = "Specs, roles, item levels and when people play",
  raids = "Sign-ups, raid nights and invites",
  events = "PvP nights, world bosses, meetings and more",
  calendar = "The month's raids, raid nights and events",
  recruit = "Recruits, trials and the recruiting message",
  dkp = "Standings, loot and auctions",
  wishlist = "The loot the guild wants",
  kills = "PvP kills by guild members",
  achievements = "Achievements and titles",
  wanted = "Enemy players who keep killing guild members",
  settings = "Alerts for the whole guild, and just for you",
  officers = "Guild changes seen while you're online",
  addon = "Who has Warcrest installed",
}

------------------------------------------------------------------------
-- Sections: the side menu. Each shows one tab, or several as views along
-- the top. An item: { tab = id, view = one of that tab's own views (its own
-- switch is then hidden), label = its name in the switch, visible = fn }.
------------------------------------------------------------------------
local function onlineBadge()
  local n = 0
  for _, m in ipairs(ns.GetRoster()) do if m.online then n = n + 1 end end
  if n > 0 then return ns.TF("%d on", n) end
end

-- Hovering Guild: who's online, at max level and levelling.
function ns.OnlineByLevel()
  local maxLevel = ns.MaxLevel and ns.MaxLevel() or 60
  local top, levelling = 0, 0
  for _, m in ipairs(ns.GetRoster()) do
    if m.online then
      if (m.level or 0) >= maxLevel then top = top + 1 else levelling = levelling + 1 end
    end
  end
  return top, levelling
end

local function onlineTip()
  local top, levelling = ns.OnlineByLevel()
  if top + levelling == 0 then return nil end
  return ns.TF("Online: %d at max level, %d levelling.", top, levelling)
end

local function pollBadge()
  local n = 0
  for _, p in ipairs(ns.Polls and ns.Polls() or {}) do
    if p.open and not ns.MyVote(p) then n = n + 1 end
  end
  if n == 1 then return ns.T("1 poll"), "accent" end
  if n > 1 then return ns.TF("%d polls", n), "accent" end
end

local function raidBadge()
  if ns.ActiveSession and ns.ActiveSession() then return ns.T("live"), "good" end
  local today = date("%Y-%m-%d")
  for _, e in ipairs(ns.RaidEvents and ns.RaidEvents() or {}) do
    if e.start >= time() - 3 * 3600 and date("%Y-%m-%d", e.start) == today then return ns.T("tonight"), "good" end
  end
end

-- Loot won since you last looked at the Loot history.
function ns.NewLootCount()
  local seen = tonumber(ns.db.lootSeen) or 0
  local n = 0
  for _, l in ipairs(ns.LootHistory and ns.LootHistory() or {}) do if l.t > seen then n = n + 1 end end
  return n
end

local function lootBadge()
  if not ns.db.lootSeen then return end -- the first look sets where "new" starts
  local n = ns.NewLootCount()
  if n > 0 then return ns.TF("%d new", n), "accent" end
end

-- A Wanted player spotted in the last 10 minutes.
local function wantedBadge()
  local now = GetServerTime()
  for _, s in ipairs(ns.db and ns.db.spotted or {}) do
    if s.t and now - s.t <= 600 then return ns.T("spotted"), "bad" end
  end
end

-- 6.0: six places instead of ten. Every page of 5.x is still here; old page
-- names (OpenPanel("dkp"), "events", ...) find their new place by tab id.
local function raidsBadge()
  local text, color = raidBadge()
  if text then return text, color end
  return lootBadge()
end

local function guildTip()
  local tip = onlineTip()
  local polls = pollBadge()
  if polls then tip = (tip and tip .. "\n" or "") .. ns.TF("Open polls: %s", polls) end
  return tip
end

local SECTIONS = {
  { id = "home", title = "Home", icon = "home", items = { { tab = "home" } } },
  { id = "raids", title = "Raids", icon = "raids", badge = raidsBadge, items = {
    { tab = "raids", label = "Raids" }, { tab = "tactics", label = "Tactics" }, { tab = "timeline", label = "Raid nights" },
    { tab = "calendar", label = "Calendar" }, { tab = "dkp", label = "Loot" }, { tab = "wishlist", label = "Wishlist" } } },
  { id = "guild", title = "Guild", icon = "roster", badge = onlineBadge, badgeTip = guildTip, items = {
    { tab = "roster", label = "Members" }, { tab = "profiles", label = "Profiles" }, { tab = "talents", label = "Talents" },
    { tab = "crafters", label = "Crafters" }, { tab = "bank", label = "Bank" }, { tab = "groups", label = "Groups" },
    { tab = "partners", label = "Levelling" }, { tab = "events", label = "Events" }, { tab = "contests", label = "Contests" },
    { tab = "worldbuffs", label = "World buffs" }, { tab = "addon", label = "Who has Warcrest" } } },
  { id = "pvp", title = "PvP", icon = "kills", badge = wantedBadge, items = {
    { tab = "kills", label = "Kills" }, { tab = "wanted", view = "wanted", label = "Wanted" },
    { tab = "wanted", view = "guilds", label = "Guild wars" }, { tab = "campaigns", label = "War campaigns" },
    { tab = "wanted", view = "battles", label = "Battles" }, { tab = "bgboard", label = "Battlegrounds" },
    { tab = "wanted", view = "bounties", label = "Bounties", visible = function() return ns.BountiesOn() end } } },
  { id = "legacy", title = "Legacy", icon = "trophy", items = {
    { tab = "chronicle", label = "Chronicle" }, { tab = "wrapped", label = "Wrapped" }, { tab = "seasons", label = "Seasons" },
    { tab = "renown", label = "Renown" } } },
  { id = "me", title = "My Character", icon = "person", items = {
    { tab = "me", label = "Overview" }, { tab = "achievements", label = "Achievements" } } },
  { divider = true },
  { id = "officers", title = "Officers", icon = "officers", items = {
    { tab = "officers", label = "Officer log" }, { tab = "officerdesk", label = "To-do" },
    { tab = "reliability", label = "Reliability" }, { tab = "recruit", label = "Recruit" } } },
}
local SETTINGS = { id = "settings", title = "Settings", items = { { tab = "settings" } } }
local CREDITS = { id = "credits", title = "Credits", items = { { tab = "credits" } } }
UI.SECTIONS = SECTIONS

local section, item = SECTIONS[1], 1 -- what's showing

local function tabIndex(id)
  for i, t in ipairs(UI.tabs) do if t.id == id then return i end end
end

local function tabVisible(id)
  local t = UI.tabs[tabIndex(id) or 0]
  return t ~= nil and (not t.visible or t.visible())
end

local function itemVisible(it)
  return tabVisible(it.tab) and (not it.visible or it.visible())
end

local function sectionVisible(s)
  for _, it in ipairs(s.items) do if itemVisible(it) then return true end end
  return false
end

-- For Search: every page you can open now, { section, index, item, title, path }.
function UI.OpenablePages()
  local out = {}
  for _, s in ipairs({ unpack(SECTIONS) }) do
    if s.items then
      for i, it in ipairs(s.items) do
        if itemVisible(it) then
          local title = ns.T(it.label or s.title)
          out[#out + 1] = { section = s, index = i, item = it, title = title,
            path = (it.label and it.label ~= s.title) and (ns.T(s.title) .. " > " .. title) or title }
        end
      end
    end
  end
  return out
end

-- The help topic for each page (the "?" after its name opens it).
local HELP_TOPIC = {
  raids = "Raids", tactics = "Raids", timeline = "Raids", calendar = "Raids", dkp = "DKP", wishlist = "Wishlists",
  kills = "PvP", wanted = "PvP", bgboard = "PvP", campaigns = "PvP", achievements = "Achievements", me = "Achievements",
  events = "Polls", contests = "Polls", crafters = "Polls", settings = "Alerts",
  chronicle = "Legacy", wrapped = "Legacy", seasons = "Legacy", renown = "Legacy",
}

-- The section an item's tab (and view) is in.
local function find(tab, view)
  for _, s in ipairs({ SETTINGS, CREDITS, unpack(SECTIONS) }) do
    for i, it in ipairs(s.items or {}) do
      if it.tab == tab and (not view or not it.view or it.view == view) then return s, i end
    end
  end
end

-- Highlight the current place in the menu, and Settings in the top bar when it's open.
local function paintNav()
  for _, b in ipairs(panel.navButtons) do
    local active = b.section == section
    b.active:SetShown(active)
    b.bar:SetShown(active)
    local compact = NAV_ROW < 42
    b.text:SetFontObject(active and (compact and UI.Fonts.NavSmallActive or UI.Fonts.NavActive)
      or (compact and UI.Fonts.NavSmall or UI.Fonts.Nav))
    local c = active and C.accent or C.navText
    b.icon:SetVertexColor(c[1], c[2], c[3])
  end
  for tb, s in pairs({ [panel.settingsButton] = SETTINGS }) do
    local c = section == s and C.accent or C.muted
    tb.icon:SetVertexColor(c[1], c[2], c[3])
  end
end

local function currentTab()
  local it = section.items[item]
  return UI.tabs[tabIndex(it.tab)], it
end

local function setHeader()
  local t = currentTab()
  panel.heading:SetText(t.heading and t.heading() or ns.T(section.title))
  panel.subheading:SetText((t.subtitle and t.subtitle()) or ns.T(TAB_INFO[t.id] or ""))
  -- The star after the name: pin this page (Search lists pinned pages first).
  local pinnable = section ~= SETTINGS and section ~= CREDITS and ns.IsPinned ~= nil
  panel.pin:SetShown(pinnable)
  if pinnable then
    local on = ns.IsPinned(section.id, item)
    panel.pin.icon:SetTexture(UI.IconPath(on and "star-full" or "star"))
    local c = on and C.accent or C.faint
    panel.pin.icon:SetVertexColor(c[1], c[2], c[3])
  end
end

-- The row of a place's pages, under its name. Pages that don't fit (a narrow
-- window, longer names in German) go under "More" at the end of the row.
local function layoutSwitch()
  local room = (panel and panel:GetWidth() or WIDTH) - SIDEBAR - 28
  for _, s in ipairs(SECTIONS) do
    if s.switch then
      local shown, overflow = 0, {}
      for i, it in ipairs(s.items) do
        local on = itemVisible(it)
        s.switch:SetOptionShown(i, on)
        if on then shown = shown + 1 end
      end
      -- Fold pages into More from the end until the row fits (the current page always stays).
      if s == section and s.switch:GetWidth() > room then
        for i = #s.items, 1, -1 do
          if s.switch:GetWidth() + 90 <= room then break end
          if i ~= item and itemVisible(s.items[i]) then
            s.switch:SetOptionShown(i, false)
            table.insert(overflow, 1, i)
          end
        end
      end
      s.switch:SetShown(s == section and shown > 1)
      if s == section then
        s.switch:SetValue(item)
      end
      if s.more then
        s.more.items = overflow
        s.more:SetShown(s == section and #overflow > 0)
        s.more:ClearAllPoints()
        s.more:SetPoint("LEFT", s.switch, "RIGHT", 6, 0)
      end
    end
  end
end

-- Build a tab's page if it hasn't been yet.
function UI.BuildPage(t)
  if not t or t.built or not t.page then return end
  t.built = true
  local page = t.page
  t.build(page)
  -- A bigger window: the tab's lists stretch and what's below them moves down.
  page:SetScript("OnSizeChanged", function(self, w, h) UI.ApplyGrowth(self, w, h) end)
  UI.ApplyGrowth(page, panel:GetWidth() - SIDEBAR - 24, panel:GetHeight() - HEADER - 16 - (page.below or 0))
end

-- Every page, built (for tests, and anything that needs them all).
function UI.BuildAllPages()
  for _, t in ipairs(UI.tabs) do UI.BuildPage(t) end
end

-- Show item i of section s (the first one shown, if that one isn't).
local function ShowSection(s, i)
  if not sectionVisible(s) then s, i = SECTIONS[1], 1 end
  i = i or 1
  if not s.items[i] or not itemVisible(s.items[i]) then
    for n, it in ipairs(s.items) do if itemVisible(it) then i = n break end end
  end
  section, item = s, i
  if UI.RememberPage then UI.RememberPage() end
  local t, it = currentTab()
  UI.BuildPage(t)
  -- Looking at the loot history: everything won so far is seen.
  if (t.id == "dkp" and (it.view == "loot" or (t.view and t.view.value == "loot"))) or not ns.db.lootSeen then
    ns.db.lootSeen = GetServerTime()
  end
  ns.db.lastTab, ns.db.lastSection, ns.db.lastItem = t.id, s.id, i -- reopen here next time
  for _, x in ipairs(UI.tabs) do x.page:SetShown(x == t) end
  if it.view and t.view then t.view:Pick(it.view) end
  paintNav()
  layoutSwitch()
  ns.RefreshPanel()
end
UI.ShowSection = ShowSection
UI.SettingsSection, UI.CreditsSection = SETTINGS, CREDITS

-- Officer-only places come and go with your rank: lay out the menu again.
local NAV_TOP = -76
local function UpdateTabVisibility()
  local y = NAV_TOP
  local pendingDivider
  for _, b in ipairs(panel.navItems) do
    if b.divider then
      b:Hide()
      pendingDivider = b
    else
      local shown = sectionVisible(b.section)
      b:SetShown(shown)
      if shown then
        if pendingDivider then
          pendingDivider:Show()
          pendingDivider:ClearAllPoints()
          pendingDivider:SetPoint("TOPLEFT", 22, y - 8)
          y = y - 17
          pendingDivider = nil
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 12, y)
        y = y - NAV_ROW - 2
        local text, color = nil, nil
        if b.section.badge then text, color = b.section.badge() end
        b.badge:SetText(text or "")
        local c = C[color or "faint"]
        b.badge:SetTextColor(c[1], c[2], c[3])
        -- No room for the note next to a long name (in some languages): a dot instead.
        local fits = b.text:GetStringWidth() + b.badge:GetStringWidth() + 44 + 16 <= SIDEBAR - 24
        b.badge:SetShown(fits)
        b.dot:SetShown(text ~= nil and not fits)
        b.dot:SetColorTexture(c[1], c[2], c[3], 1)
      end
    end
  end
  if not sectionVisible(section) or not itemVisible(section.items[item]) then ShowSection(section, item) end
end

-- A row of the side menu: an icon, the place's name, and a note on the right (6 online, live, ...).
local function MakeNavButton(parent, s)
  local b = CreateFrame("Button", nil, parent)
  b.section = s
  b:SetSize(SIDEBAR - 24, NAV_ROW)
  b.active = UI.Round(b, 8, C.accent, 0.13)
  b.active:Hide()
  b.bar = b:CreateTexture(nil, "BORDER")
  b.bar:SetPoint("LEFT", 0, 0)
  b.bar:SetSize(3, NAV_ROW - 18)
  b.bar:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
  UI.Round(b, 8, { 1, 1, 1 }, 0.04, nil, "HIGHLIGHT")
  local compact = NAV_ROW < 42
  b.icon = UI.Icon(b, s.icon or "addon", compact and 16 or 18, C.navText)
  b.icon:SetPoint("LEFT", compact and 10 or 14, 0)
  b.text = UI.Label(b, s.title, compact and "NavSmall" or "Nav")
  b.text:SetPoint("LEFT", b.icon, "RIGHT", compact and 9 or 12, 0)
  b.badge = UI.Label(b, "", "MutedSmall")
  b.badge:SetPoint("RIGHT", -10, 0)
  b.dot = b:CreateTexture(nil, "OVERLAY")
  b.dot:SetSize(7, 7)
  b.dot:SetPoint("RIGHT", -12, 0)
  b.dot:Hide()
  b:SetScript("OnClick", function()
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
    ShowSection(s, s == section and item or 1)
  end)
  b:SetScript("OnEnter", function(self)
    local tip = s.badgeTip and s.badgeTip()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.T(s.title))
    local names = {}
    for _, it in ipairs(s.items) do if it.label and itemVisible(it) then names[#names + 1] = ns.T(it.label) end end
    if #names > 1 then GameTooltip:AddLine(table.concat(names, ", "), C.muted[1], C.muted[2], C.muted[3], true) end
    if tip then GameTooltip:AddLine(tip, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- Getting started, at the bottom of the menu, until it's done or hidden.
local function MakeStartCard(side)
  local card = CreateFrame("Button", nil, side)
  card:SetSize(SIDEBAR - 24, 52)
  card:SetPoint("BOTTOMLEFT", 12, 40)
  UI.Round(card, 10, C.accent, 0.08, { C.accent[1], C.accent[2], C.accent[3], 0.45 })
  UI.Round(card, 10, { 1, 1, 1 }, 0.04, nil, "HIGHLIGHT")
  card.title = UI.Label(card, "Getting started", "Subheading")
  card.title:SetPoint("TOPLEFT", 12, -10)
  card.title:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
  card.count = UI.Label(card, "", "MutedSmall")
  card.count:SetPoint("BOTTOMRIGHT", -10, 9)
  card.track = card:CreateTexture(nil, "ARTWORK")
  card.track:SetPoint("BOTTOMLEFT", 12, 13)
  card.track:SetSize(SIDEBAR - 100, 4)
  card.track:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.18)
  card.fill = card:CreateTexture(nil, "OVERLAY")
  card.fill:SetPoint("LEFT", card.track, "LEFT")
  card.fill:SetHeight(4)
  card.fill:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
  card:SetScript("OnClick", function() if ns.ShowGettingStarted then ns.ShowGettingStarted() end end)
  UI.Tooltip(card, "Getting started", "Five quick things so the guild sees you, and you see the guild. Each ticks itself off.")
  function card:Update()
    local _, n, total = ns.StartedSteps()
    local show = n < total and not ns.db.started.dismissed
    self:SetShown(show)
    if not show then return end
    self.count:SetText(ns.TF("%d of %d", n, total))
    self.fill:SetShown(n > 0)
    self.fill:SetWidth(math.max(1, (SIDEBAR - 100) * n / total))
  end
  return card
end

-- A square icon button for the top bar, with a name on hover.
local function TopButton(parent, icon, title, text, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(32, 32)
  UI.Round(b, 8, { 1, 1, 1 }, 0.06, nil, "HIGHLIGHT")
  b.icon = UI.Icon(b, icon, 18, C.muted)
  b.icon:SetPoint("CENTER")
  b:SetScript("OnClick", onClick)
  UI.Tooltip(b, title, text)
  return b
end

-- Back and forward through the pages you opened (like a web browser).
local history, historyAt, walking = {}, 0, false
local HISTORY_MAX = 20

local function remember()
  if walking then return end
  local here = { section = section, item = item }
  local last = history[historyAt]
  if last and last.section == here.section and last.item == here.item then return end
  for i = #history, historyAt + 1, -1 do history[i] = nil end
  history[#history + 1] = here
  while #history > HISTORY_MAX do table.remove(history, 1) end
  historyAt = #history
end
UI.RememberPage = remember

local function walk(d)
  local to = history[historyAt + d]
  if not to then return false end
  historyAt = historyAt + d
  walking = true
  ShowSection(to.section, to.item)
  walking = false
  return true
end

function ns.PanelBack() return walk(-1) end
function ns.PanelForward() return walk(1) end
function ns.PanelCanGo(d) return history[historyAt + d] ~= nil end

local function CreatePanel()
  -- Compact menu: a narrower side menu with shorter rows; the window can be as much narrower.
  if ns.db.compact then SIDEBAR, NAV_ROW, WIDTH = 160, 34, WIDTH - 40 end
  panel = CreateFrame("Frame", "WarcrestPanel", UIParent)
  panel:SetSize(WIDTH, HEIGHT)
  panel:SetPoint("CENTER")
  panel:SetFrameStrata("HIGH")
  panel:SetToplevel(true)
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:SetClampedToScreen(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  -- Mouse buttons 4 and 5: back and forward.
  panel:SetScript("OnMouseUp", function(_, button)
    if button == "Button4" then ns.PanelBack() elseif button == "Button5" then ns.PanelForward() end
  end)
  -- Resizable from the corner, back to the size it was left at.
  panel:SetResizable(true)
  panel:SetResizeBounds(WIDTH, HEIGHT, MAX_WIDTH, MAX_HEIGHT)
  local st = ns.SizeStore()
  panel:SetSize(math.max(WIDTH, math.min(MAX_WIDTH, st.panelWidth or WIDTH)),
    math.max(HEIGHT, math.min(MAX_HEIGHT, st.panelHeight or HEIGHT)))
  panel:SetScale(st.panelScale or 1)
  panel:Hide()
  tinsert(UISpecialFrames, "WarcrestPanel") -- Escape closes it
  UI.Round(panel, 12, C.window, 1, C.edge)

  -- Side menu: the crest and name, the places, Getting started, and the version.
  local side = CreateFrame("Frame", nil, panel)
  side:SetPoint("TOPLEFT")
  side:SetPoint("BOTTOMLEFT")
  side:SetWidth(SIDEBAR)
  -- Rounded on the window's left corners only: a rounded fill, with its right half squared off.
  UI.Round(side, 12, C.sidebar)
  local square = side:CreateTexture(nil, "BACKGROUND")
  square:SetPoint("TOPRIGHT")
  square:SetPoint("BOTTOMRIGHT")
  square:SetWidth(16)
  square:SetColorTexture(C.sidebar[1], C.sidebar[2], C.sidebar[3], 1)
  local divider = side:CreateTexture(nil, "BORDER")
  divider:SetPoint("TOPRIGHT")
  divider:SetPoint("BOTTOMRIGHT")
  divider:SetWidth(1)
  divider:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)

  local emblem = side:CreateTexture(nil, "ARTWORK")
  ns.Emblem(emblem, "PORTRAIT")
  emblem:SetSize(34, 34)
  emblem:SetPoint("TOPLEFT", 16, -16)
  -- Guild Renown's crest frame (UI/RenownLooks.lua), hidden until unlocked.
  local ring = CreateFrame("Frame", nil, side)
  ring:SetPoint("TOPLEFT", emblem, "TOPLEFT", -3, 3)
  ring:SetPoint("BOTTOMRIGHT", emblem, "BOTTOMRIGHT", 3, -3)
  panel.crestRing = UI.Round(ring, 8, C.accent, 0, C.accent)
  panel.crestRing:Hide()
  panel.crestGlow = ring:CreateTexture(nil, "BACKGROUND")
  panel.crestGlow:SetPoint("TOPLEFT", -6, 6)
  panel.crestGlow:SetPoint("BOTTOMRIGHT", 6, -6)
  panel.crestGlow:SetColorTexture(1, 0.86, 0.45, 0.10)
  panel.crestGlow:Hide()
  local brand = UI.Label(side, "", "Brand")
  brand:SetPoint("TOPLEFT", emblem, "TOPRIGHT", 10, -2)
  brand:SetWidth(SIDEBAR - 76)
  brand:SetWordWrap(false)
  local sub = UI.Label(side, "", "MutedSmall")
  sub:SetPoint("TOPLEFT", brand, "BOTTOMLEFT", 0, -4)
  sub:SetWidth(SIDEBAR - 76)
  sub:SetWordWrap(false)
  panel.brand, panel.brandSub = brand, sub
  -- The Imperium: its own name, as before. Other guilds: Warcrest, with the guild's name under it.
  ns.OnLook(function()
    brand:SetText(ns.BRAND)
    sub:SetText(ns.look == "imperium" and "Guild Tools" or (ns.GuildName() or "Guild tools"))
    if ns.ApplyRenownLooks then ns.ApplyRenownLooks() end
  end)

  -- The places, with a line above Officers.
  panel.navButtons, panel.navItems = {}, {}
  for _, s in ipairs(SECTIONS) do
    if s.divider then
      local g = side:CreateTexture(nil, "ARTWORK")
      g:SetSize(SIDEBAR - 44, 1)
      g:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
      g.divider = true
      panel.navItems[#panel.navItems + 1] = g
    else
      local b = MakeNavButton(side, s)
      panel.navButtons[#panel.navButtons + 1] = b
      panel.navItems[#panel.navItems + 1] = b
    end
  end

  -- At the bottom: Getting started, then the version (click for the credits).
  panel.startCard = MakeStartCard(side)
  local version = CreateFrame("Button", nil, side)
  version:SetSize(SIDEBAR - 24, 20)
  version:SetPoint("BOTTOMLEFT", 16, 12)
  version.text = UI.Label(version, "", "MutedSmall")
  version.text:SetPoint("LEFT")
  version.text:SetText("v" .. (ns.version or "?") .. "  ·  " .. ns.T("Credits"))
  version:SetScript("OnClick", function() ShowSection(CREDITS, 1) end)
  version:SetScript("OnEnter", function() version.text:SetTextColor(C.accent[1], C.accent[2], C.accent[3]) end)
  version:SetScript("OnLeave", function() version.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end)
  panel.creditsButton = version

  -- The top bar: back, forward, search; on the right, alerts, Settings, Help and close.
  local top = CreateFrame("Frame", nil, panel)
  top:SetPoint("TOPLEFT", SIDEBAR, 0)
  top:SetPoint("TOPRIGHT")
  top:SetHeight(TOPBAR)
  panel.topBar = top
  local topRule = top:CreateTexture(nil, "BORDER")
  topRule:SetPoint("BOTTOMLEFT")
  topRule:SetPoint("BOTTOMRIGHT")
  topRule:SetHeight(1)
  topRule:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
  panel.back = TopButton(top, "back", "Back", "The page you were on before. Mouse button 4 does the same.", function() ns.PanelBack() end)
  panel.back:SetPoint("LEFT", 14, 0)
  panel.forward = TopButton(top, "forward", "Forward", "Mouse button 5 does the same.", function() ns.PanelForward() end)
  panel.forward:SetPoint("LEFT", panel.back, "RIGHT", 2, 0)

  -- The search box: opens Search (Ctrl+K while the window is open, or /wc find).
  local search = CreateFrame("Button", nil, top)
  search:SetSize(300, 32)
  search:SetPoint("LEFT", panel.forward, "RIGHT", 10, 0)
  UI.Round(search, 8, C.control, 1, C.edge)
  UI.Round(search, 8, { 1, 1, 1 }, 0.04, nil, "HIGHLIGHT")
  local glass = UI.Icon(search, "search", 14, C.muted)
  glass:SetPoint("LEFT", 12, 0)
  search.hint = UI.Label(search, "Search pages, members, enemies", "Muted")
  search.hint:SetPoint("LEFT", glass, "RIGHT", 9, 0)
  search.hint:SetPoint("RIGHT", -64, 0)
  search.hint:SetWordWrap(false)
  local keys = UI.Label(search, "Ctrl K", "MutedSmall")
  keys:SetPoint("RIGHT", -12, 0)
  search:SetScript("OnClick", function() if ns.OpenSearch then ns.OpenSearch() end end)
  panel.searchButton = search

  local close = TopButton(top, "close", "Close", "Escape does the same.", function() panel:Hide() end)
  close:SetPoint("RIGHT", -10, 0)
  panel.helpButton = TopButton(top, "help", "Help", "How Warcrest works, page by page.", function() if ns.ShowHelp then ns.ShowHelp() end end)
  panel.helpButton:SetPoint("RIGHT", close, "LEFT", -4, 0)
  panel.settingsButton = TopButton(top, "settings", "Settings", "Changes save as you go.", function() ShowSection(SETTINGS, 1) end)
  panel.settingsButton:SetPoint("RIGHT", panel.helpButton, "LEFT", -4, 0)
  panel.bell = TopButton(top, "bell", "Recent alerts", "The last 50 alerts, so one that went by too fast isn't lost.", function()
    ns.db.alertsSeen = GetServerTime()
    if ns.ShowAlertLog then ns.ShowAlertLog() end
    ns.RefreshPanel()
  end)
  panel.bell:SetPoint("RIGHT", panel.settingsButton, "LEFT", -4, 0)
  panel.bell.dot = panel.bell:CreateTexture(nil, "OVERLAY")
  panel.bell.dot:SetSize(7, 7)
  panel.bell.dot:SetPoint("TOPRIGHT", -6, -6)
  panel.bell.dot:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
  panel.bell.dot:Hide()

  -- The page's name and what it's for.
  panel.heading = UI.Label(panel, "", "PageTitle")
  panel.heading:SetPoint("TOPLEFT", SIDEBAR + 22, -TOPBAR - 12)
  panel.subheading = UI.Label(panel, "", "Muted")
  panel.subheading:SetPoint("TOPLEFT", panel.heading, "BOTTOMLEFT", 0, -5)
  panel.pin = TopButton(panel, "star", "Pin this page", "Pinned pages come first in Search (Ctrl+K), so they're two keys away.", function()
    local on = ns.TogglePin(section.id, item)
    if ns.Toast then ns.Toast(on and ns.T("Pinned. Find it first in Search (Ctrl+K).") or ns.T("Unpinned.")) end
    ns.RefreshPanel()
  end)
  panel.pin:SetSize(26, 26)
  panel.pin.icon:SetSize(15, 15)
  panel.pin:SetPoint("LEFT", panel.heading, "RIGHT", 6, -1)
  -- "?": what this page is for, and a click for its help.
  panel.pageHelp = TopButton(panel, "help", "About this page", function()
    local t = currentTab()
    return ((t.subtitle and t.subtitle()) or ns.T(TAB_INFO[t.id] or "")) .. "\n\n" .. ns.T("Click for help on this page.")
  end, function()
    local t = currentTab()
    if ns.ShowHelp then ns.ShowHelp(HELP_TOPIC[t.id] or 1) end
  end)
  panel.pageHelp:SetSize(26, 26)
  panel.pageHelp.icon:SetSize(15, 15)
  panel.pageHelp.icon:SetVertexColor(C.faint[1], C.faint[2], C.faint[3])
  panel.pageHelp:SetPoint("LEFT", panel.pin, "RIGHT", 0, 0)

  -- Ctrl+K: Search. Other keys go on to the game as usual.
  panel:EnableKeyboard(true)
  panel:SetPropagateKeyboardInput(true) -- (the window is never built in combat)
  panel:SetScript("OnKeyDown", function(self, key)
    local ctrl = IsControlKeyDown and IsControlKeyDown()
    local mine = ctrl and key == "K" and not InCombatLockdown()
    if not InCombatLockdown() then self:SetPropagateKeyboardInput(not mine) end
    if mine and ns.OpenSearch then ns.OpenSearch() end
  end)

  -- The corner handle for resizing.
  local grip = CreateFrame("Button", nil, panel)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -3, 3)
  grip:SetFrameLevel(panel:GetFrameLevel() + 20)
  local gripIcon = UI.Icon(grip, "grip", 16, C.faint)
  gripIcon:SetAllPoints()
  grip:SetScript("OnEnter", function() gripIcon:SetVertexColor(C.accent[1], C.accent[2], C.accent[3]) end)
  grip:SetScript("OnLeave", function() gripIcon:SetVertexColor(C.faint[1], C.faint[2], C.faint[3]) end)
  grip:SetScript("OnMouseDown", function() panel:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function()
    panel:StopMovingOrSizing()
    local size = ns.SizeStore()
    size.panelWidth, size.panelHeight = math.floor(panel:GetWidth() + 0.5), math.floor(panel:GetHeight() + 0.5)
  end)

  -- One page per tab. In sections with views, pages start under the row of views.
  for _, t in ipairs(UI.tabs) do
    local sec = find(t.id)
    local below = (sec and #sec.items > 1) and SWITCH_H or 0
    local page = CreateFrame("Frame", nil, panel)
    page:SetPoint("TOPLEFT", SIDEBAR + 12, -HEADER - 4 - below)
    page:SetPoint("BOTTOMRIGHT", -12, 12)
    page:Hide()
    -- Room in the header, left of the close button, for the tab's own controls
    -- (shown and hidden with the tab). Anchor them to its right edge.
    page.headerBar = CreateFrame("Frame", nil, page)
    page.headerBar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, -TOPBAR - 16)
    page.headerBar:SetSize(520, 26)
    t.page = page
    page.below = below
    -- 6.0: a page is built the first time it's shown (UI.BuildPage), so the
    -- window opens quickly. Home and Settings are built straight away
    -- (Settings' search needs its pages).
    if t.id == "home" or t.id == "settings" then UI.BuildPage(t) end
  end

  -- The switch for each section with more than one view.
  for _, s in ipairs(SECTIONS) do
    if s.items and #s.items > 1 then
      local options = {}
      for i, it in ipairs(s.items) do options[i] = { i, it.label } end
      s.switch = UI.Segmented(panel, options, function(i) ShowSection(s, i) end)
      s.switch:SetPoint("TOPLEFT", SIDEBAR + 14, -HEADER - 2)
      s.switch:Hide()
      s.more = UI.Button(panel, "More", 80)
      s.more:SetHeight(26)
      s.more:Hide()
      s.more:SetScript("OnClick", function(self) UI.PickMenu(self, self.items, function(i) return s.items[i].label end,
        function(i) ShowSection(s, i) end) end)
    end
  end

  panel:SetScript("OnShow", function()
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
    ns.RequestRoster()
    UpdateTabVisibility()
    ns.RefreshPanel()
    -- Coming from 5.x: a short tour of the new layout, once.
    if ns.TourDue and ns.TourDue() then C_Timer.After(0.3, function() if ns.TourDue() then ns.StartTour() end end) end
  end)
  panel:SetScript("OnHide", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE) end)

  -- Open where you were last time (or Home).
  local s, i
  for _, x in ipairs({ SETTINGS, CREDITS, unpack(SECTIONS) }) do
    if x.id and x.id == ns.db.lastSection then s, i = x, ns.db.lastItem end
  end
  if not s and ns.db.lastTab then s, i = find(ns.db.lastTab) end
  UpdateTabVisibility()
  ShowSection(s or SECTIONS[1], i or 1)
end

-- Where the window's size is kept: for the account, or (/wc size mine) for
-- this character alone.
function ns.SizeStore()
  local db = ns.db
  if not db.sizePerChar then return db end
  db.charSizes = db.charSizes or {}
  local k = ns.Key(UnitName("player") or "")
  db.charSizes[k] = db.charSizes[k] or {}
  return db.charSizes[k]
end

-- /wc size mine | shared: keep the window size for this character, or share it.
function ns.SetSizePerCharacter(on)
  local db = ns.db
  if on and not db.sizePerChar then
    local cur = { panelWidth = db.panelWidth, panelHeight = db.panelHeight, panelScale = db.panelScale }
    db.sizePerChar = true
    local mine = ns.SizeStore()
    if next(mine) == nil then for k, v in pairs(cur) do mine[k] = v end end
  elseif not on then
    db.sizePerChar = nil
  end
  local st = ns.SizeStore()
  if panel then
    panel:SetSize(math.max(WIDTH, math.min(MAX_WIDTH, st.panelWidth or WIDTH)),
      math.max(HEIGHT, math.min(MAX_HEIGHT, st.panelHeight or HEIGHT)))
  end
  ns.SetPanelScale(st.panelScale or 1)
  ns.Say(on and ns.T("This character now keeps its own window size.") or ns.T("The window size is shared by all your characters again."))
end

-- Window size setting: scales the guild window and its pop-ups (text and all).
function ns.SetPanelScale(scale)
  scale = math.max(MIN_SCALE, math.min(MAX_SCALE, scale or 1))
  ns.SizeStore().panelScale = scale
  if panel then panel:SetScale(scale) end
  for _, w in ipairs(UI.windows) do w:SetScale(scale) end
end

-- Back to the normal size, in the middle of the screen.
function ns.ResetPanelSize()
  local st = ns.SizeStore()
  st.panelWidth, st.panelHeight = nil, nil
  ns.SetPanelScale(1)
  if panel then
    panel:SetSize(WIDTH, HEIGHT)
    panel:ClearAllPoints()
    panel:SetPoint("CENTER")
  end
end

-- Many things ask for a refresh: every roster update, and every entry that
-- arrives while the guild's history syncs (hundreds in a few seconds). Redrawing
-- the page for each made a lot of garbage and could lag the game, so requests
-- made while handling game events and guildmates' messages are drawn at most
-- every 0.3 s. Clicks and other things the player does draw straight away.
local REFRESH_GAP = 0.3
local lastRefresh, refreshQueued = -1, false
local refreshNow

function ns.RefreshPanel()
  local now = GetTime()
  if (ns.busy or 0) == 0 or now - lastRefresh >= REFRESH_GAP then return refreshNow() end
  if refreshQueued then return end
  refreshQueued = true
  C_Timer.After(REFRESH_GAP - (now - lastRefresh), function()
    if refreshQueued then refreshNow() end
  end)
end

function refreshNow()
  refreshQueued = false
  lastRefresh = GetTime()
  if ns.RefreshPlayerCard then ns.Guarded("player card", ns.RefreshPlayerCard) end
  if not (panel and panel:IsShown()) then return end
  local seen = currentTab()
  -- Looking at the loot history (from Raids > Loot's own switch, too): everything won so far is seen.
  if seen and seen.id == "dkp" and seen.view and seen.view.value == "loot" then ns.db.lootSeen = GetServerTime() end
  UpdateTabVisibility()
  local t, it = currentTab()
  if t and t.refresh then ns.Guarded("page " .. tostring(t.id), t.refresh, t.page) end
  -- A view picked from the section's switch: the tab's own switch isn't needed.
  if it.view and t.view then t.view:Hide() end
  setHeader()
  layoutSwitch()
  panel.startCard:Update()
  panel.back:SetAlpha(ns.PanelCanGo(-1) and 1 or 0.35)
  panel.forward:SetAlpha(ns.PanelCanGo(1) and 1 or 0.35)
  local log = ns.AlertLog and ns.AlertLog() or {}
  local newest = log[#log]
  panel.bell.dot:SetShown(newest ~= nil and (newest.t or 0) > (tonumber(ns.db.alertsSeen) or 0))
end

-- The window holds secure buttons, so it can't be opened, moved or closed
-- during combat. It closes when combat starts and reopens afterwards.
local reopenAfterCombat = false

local function blockedByCombat()
  if InCombatLockdown() then
    ns.Say("Warcrest can't be opened during combat.")
    return true
  end
end

-- Build the window without showing it (Search needs its pages and settings).
function UI.EnsurePanel()
  if not panel and not InCombatLockdown() then CreatePanel() end
end

function ns.TogglePanel()
  if blockedByCombat() then return end
  if not panel then CreatePanel() end
  panel:SetShown(not panel:IsShown())
  if panel:IsShown() and ns.NoteStarted then ns.NoteStarted("open") end
end

-- tab: a tab's id ("kills", "settings", ...), or its position. view: one
-- of the tab's views (Raids' "progress", say), if it has them.
function ns.OpenPanel(tab, view)
  if blockedByCombat() then return end
  if not panel then CreatePanel() end
  if tonumber(tab) then tab = (UI.tabs[tonumber(tab)] or UI.tabs[1]).id end
  panel:Show()
  if ns.NoteStarted then ns.NoteStarted("open") end
  local s, i = find(tab or "home", view)
  ShowSection(s or SECTIONS[1], i)
  local t, it = currentTab()
  if view and not it.view and t.view and t.id == tab then
    t.view:Pick(view)
  end
end

-- Which section and view are showing (for tests): section id, tab id.
function ns.PanelSection()
  local t = currentTab()
  return section.id, t and t.id
end

ns.OnEvent("PLAYER_REGEN_DISABLED", function()
  if panel and panel:IsShown() then
    reopenAfterCombat = true
    panel:Hide()
  end
end)

ns.OnEvent("PLAYER_REGEN_ENABLED", function()
  if reopenAfterCombat and panel then
    reopenAfterCombat = false
    panel:Show()
  end
end)

------------------------------------------------------------------------
-- Entry in Esc > Options > AddOns
------------------------------------------------------------------------
ns.OnLoad(function()
  if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
    return
  end
  local canvas = CreateFrame("Frame")

  local icon = canvas:CreateTexture(nil, "ARTWORK")
  icon:SetSize(56, 56)
  icon:SetPoint("TOPLEFT", 16, -16)
  ns.Emblem(icon, "PORTRAIT")

  local title = UI.Label(canvas, "", "GameFontNormalHuge")
  ns.OnLook(function() title:SetText(ns.COLOR .. ns.BRAND .. "|r") end)
  title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -2)
  local sub = UI.Label(canvas, "Guild tools  -  version " .. (ns.version or "?"), "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)

  local desc = UI.Label(canvas, "PvP kill and level-up alerts, raid sign-ups and DKP for the whole guild, plus roster tools "
    .. "and an activity log for officers. Everything lives in the guild tools window.", "GameFontHighlight")
  desc:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -20)
  desc:SetWidth(520)

  local open = UI.Button(canvas, "Open Guild Tools", 180)
  open:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
  open:SetScript("OnClick", function()
    if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    ns.OpenPanel("roster")
  end)

  local hint = UI.Label(canvas, "You can also type /warcrest (or /wc) or click Warcrest in the addons menu by the minimap.",
    "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -10)

  local minimapCheck = CreateFrame("CheckButton", nil, canvas, "UICheckButtonTemplate")
  minimapCheck:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", -4, -8)
  local minimapLabel = UI.Label(minimapCheck, "Show the minimap button")
  minimapLabel:SetPoint("LEFT", minimapCheck, "RIGHT", 2, 0)
  minimapCheck:SetScript("OnClick", function(self)
    if ns.SetMinimapButtonShown then ns.SetMinimapButtonShown(self:GetChecked() and true or false) end
  end)
  canvas:SetScript("OnShow", function()
    minimapCheck:SetChecked(ns.IsMinimapButtonShown and ns.IsMinimapButtonShown())
  end)
  ns.OnMinimapButtonChanged = function()
    minimapCheck:SetChecked(ns.IsMinimapButtonShown and ns.IsMinimapButtonShown())
  end

  -- The artwork, with a thin gold frame.
  local frame = canvas:CreateTexture(nil, "BACKGROUND")
  frame:SetPoint("TOPLEFT", minimapCheck, "BOTTOMLEFT", 2, -10)
  frame:SetSize(324, 324)
  frame:SetColorTexture(0.83, 0.69, 0.22, 0.9)
  local art = canvas:CreateTexture(nil, "ARTWORK")
  art:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
  art:SetSize(320, 320)
  ns.Emblem(art, "ARTWORK")

  local category = Settings.RegisterCanvasLayoutCategory(canvas, "Warcrest")
  Settings.RegisterAddOnCategory(category)
  ns.optionsCategory = category
end)
