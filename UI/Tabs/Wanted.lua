--[[
  Warcrest
  Wanted tab: enemy players who keep killing guild members. A table of the
  wanted on the left; on the right, the one you picked (or the most wanted)
  and how the list works.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate
local UI = ns.UI
local C = UI.C

local P = {}
local selectedKey

local TABLE_W = 470
local SIDE_X = TABLE_W + 14
local SIDE_W = 740 - SIDE_X
local INNER = SIDE_W - 30
local WANTED = "|cffff66ff"

local function ago(t)
  local s = time() - t
  if s < 3600 then return ns.TF("%d min ago", math.max(1, math.floor(s / 60))) end
  if s < 86400 then return ns.TF("%d h ago", math.floor(s / 3600)) end
  return ns.TF("%d d ago", math.floor(s / 86400))
end

local function selectedEntry(list)
  for _, w in ipairs(list) do
    if w.key == selectedKey then return w end
  end
  return list[1]
end

local function RefreshDetail(w, list)
  local d = P.detail
  UI.SetEnabled(d.show, w ~= nil and w.seen ~= nil and w.seen.mapID ~= nil)
  UI.SetEnabled(d.hide, w ~= nil)
  UI.SetEnabled(d.note, w ~= nil)
  if not w then
    d.label:SetText("MOST WANTED")
    d.name:SetText(UI.Code("muted") .. "Nobody|r")
    d.count:SetText("")
    d.lines:SetText(UI.Code("muted") .. ns.TF("Enemy players show up here once they've killed guild members %d times in world PvP in 30 days.",
      ns.db.wantedThreshold or 3) .. "|r")
    return
  end
  d.label:SetText(w == list[1] and "MOST WANTED" or "SELECTED")
  d.name:SetText(WANTED .. w.name .. "|r")
  d.count:SetText(w.count)
  local lines = {
    -- Why they're wanted: who they killed, where, and low levels (the count is beside the name).
    UI.Code("text") .. ns.WantedReason(w, true) .. "|r",
    ns.TF("Last kill: %s in %s, %s.", UI.Code("text") .. Ambiguate(w.lastVictim, "short") .. "|r", w.lastZone or "?", ago(w.last)),
    w.seen and ns.TF("Last seen: %s by %s, %s.", w.seen.zone, Ambiguate(w.seen.by, "short"), ago(w.seen.t))
      or (UI.Code("muted") .. ns.T("Not seen lately.") .. "|r"),
  }
  local note = ns.EnemyNote(w.name)
  if note then lines[#lines + 1] = UI.Code("accent") .. ns.TF("Your note: %s", note) .. "|r" end
  local bounty = ns.BountiesOn() and ns.BountyOn(w.name)
  if bounty then
    lines[#lines + 1] = "|cffffb347" .. ns.TF("Bounty: %s, placed by %s.",
      bounty.amount > 0 and (bounty.amount .. " DKP") or ns.T("for the glory"), bounty.by) .. "|r"
  end
  d.lines:SetText(table.concat(lines, "\n"))
end

local function Refresh()
  -- Views: Wanted, Guilds (the war board) and, when the guild has them on, Bounties.
  local bounties = ns.BountiesOn()
  P.view:SetOptionShown("bounties", bounties)
  if P.view.value == "bounties" and not bounties then P.view:SetValue("wanted") end
  local view = P.view.value
  local showBounties, showWar, showBattles = view == "bounties", view == "guilds", view == "battles"
  for _, w in ipairs({ P.card, P.note, P.side, P.sort }) do w:SetShown(view == "wanted") end
  UI.BountyView.frame:SetShown(showBounties)
  UI.WarView.frame:SetShown(showWar)
  UI.BattleView.frame:SetShown(showBattles)
  P.threshold:SetShown(view == "wanted")
  -- The view switch sits next to the threshold, or at the right when it's hidden.
  P.view:ClearAllPoints()
  if view == "wanted" then P.view:SetPoint("RIGHT", P.threshold, "LEFT", -8, 0) else P.view:SetPoint("RIGHT") end
  if showBounties or showWar or showBattles then
    P.unhide:Hide()
    if showBounties then UI.BountyView.Refresh() elseif showBattles then UI.BattleView.Refresh() else UI.WarView.Refresh() end
    return
  end
  local list = ns.WantedListSorted()
  P.sort.index = ns.db.wantedSort == "seen" and 2 or 1
  P.sort.value = P.sort.options[P.sort.index][1]
  P.sort:SetText(ns.T(P.sort.options[P.sort.index][2]))
  P.list:SetEmptyText(ns.EmptyHint(ns.TF("Nobody has killed guild members %d or more times in world PvP in the last 30 days.",
    ns.db.wantedThreshold or 3)))
  local current = selectedEntry(list)
  P.current = current
  P.list:SetItems(list)
  RefreshDetail(current, list)

  for i, opt in ipairs(P.threshold.options) do
    if opt[1] == ns.db.wantedThreshold then
      P.threshold.index, P.threshold.value = i, opt[1]
      P.threshold:SetText(opt[2])
    end
  end
  P.removeOnKill:SetChecked(ns.db.wantedRemoveOnKill)
  P.how:SetText(ns.TF("Enemy players who have killed guild members %d or more times in world PvP in the last 30 days. "
    .. "When a guildmate spots one, everyone is alerted and the spot is marked on the map for 30 minutes.",
    ns.db.wantedThreshold or 3))

  local hidden = ns.HiddenWantedCount()
  P.unhide:SetShown(hidden > 0)
  P.unhide:SetText(ns.TF("Show hidden (%d)", hidden))
end

local function BuildTable(page)
  local card = UI.Box(page, 0, 0, TABLE_W, 412)
  P.card = card
  local heads = { { "PLAYER", 12 }, { "KILLS", 214 }, { "MEMBERS", 270 }, { "LAST KILL", 350 } }
  local y = UI.TableHeads(card, heads)

  -- Two lines a row: the numbers, then why they're wanted.
  P.list = UI.List(card, TABLE_W - 24, 412 + y - 2, 40,
    function(row)
      UI.RowSelection(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("TOPLEFT", 12, -5)
      row.name:SetWidth(190)
      row.name:SetWordWrap(false)
      row.count = UI.Label(row, "", "Number")
      row.count:SetPoint("TOPLEFT", 214, -5)
      row.victims = UI.Label(row, "", "Small")
      row.victims:SetPoint("TOPLEFT", 270, -6)
      row.last = UI.Label(row, "", "MutedSmall")
      row.last:SetPoint("TOPLEFT", 350, -6)
      row.last:SetPoint("RIGHT", -8, 0)
      row.last:SetWordWrap(false)
      row.why = UI.Label(row, "", "MutedSmall")
      row.why:SetPoint("BOTTOMLEFT", 12, 5)
      row.why:SetPoint("RIGHT", -8, 0)
      row.why:SetJustifyH("LEFT")
      row.why:SetWordWrap(false)
      UI.RowLine(row)
      row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
          -- A note, or hide them from the list.
          local name = self.item.name
          ns.NameMenu(self, name, { { ns.T("Hide from the list"), function() ns.HideWanted(name) end } })
        else
          selectedKey = self.item.key
          ns.RefreshPanel()
        end
      end)
      row:SetScript("OnDoubleClick", function(self)
        local w = self.item
        if w.seen and w.seen.mapID and ns.ShowDeathOnMap then ns.ShowDeathOnMap(w.seen) end
      end)
      UI.Tooltip(row, function() return WANTED .. row.item.name .. "|r" end, function()
        local note = ns.EnemyNote(row.item.name)
        local g = ns.EnemyGuild and ns.EnemyGuild(row.item.name)
        return ns.WantedReason(row.item, true) .. "\n\n"
          .. (g and (ns.TF("Guild: %s", "<" .. g .. ">") .. "\n") or "") .. (note and (ns.TF("Your note: %s", note) .. "\n\n") or "")
          .. ns.T("Click to see details. Double-click to see where they were last seen. Right-click to hide them from your list.")
      end)
    end,
    function(row, w)
      -- Their guild, when a guildmate has seen it.
      local g = ns.EnemyGuild and ns.EnemyGuild(w.name)
      row.name:SetText(WANTED .. w.name .. "|r" .. (g and (UI.Code("muted") .. " <" .. g .. ">|r") or "")
        .. (ns.EnemyNote(w.name) and (UI.Code("muted") .. "  ·  " .. ns.T("note") .. "|r") or ""))
      row.count:SetText(w.count)
      row.victims:SetText(w.victimCount)
      row.last:SetText(ago(w.last))
      row.why:SetText(ns.WantedReason(w))
      UI.SetRowSelected(row, P.current ~= nil and P.current.key == w.key)
    end, true)
  P.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 1)

  P.sort = UI.Cycle(page, 150, { { "kills", "Most kills first" }, { "seen", "Last seen first" } }, ns.SetWantedSort)
  P.sort:SetHeight(22)
  P.sort:SetPoint("TOPLEFT", 1, -424)
  UI.Tooltip(P.sort, "Order", "Most kills on the guild first, or the most recently spotted first.")
  P.note = UI.Label(page, "From the guild's deaths. Hiding only changes your list.", "MutedSmall")
  P.note:SetPoint("TOPLEFT", 160, -428)
  P.note:SetWidth(TABLE_W - 160)
  P.note:SetWordWrap(false)
end

StaticPopupDialogs["WARCREST_ENEMY_NOTE"] = {
  text = "Your note:",
  button1 = OKAY,
  button2 = CANCEL,
  hasEditBox = true,
  maxLetters = 80,
  OnShow = function(self, name)
    local box = self.editBox or self.EditBox
    if box then box:SetText(ns.EnemyNote(name) or "") end
  end,
  OnAccept = function(self, name)
    local box = self.editBox or self.EditBox
    if name and box then ns.SetEnemyNote(name, box:GetText()) end
  end,
  EditBoxOnEnterPressed = function(self)
    local parent = self:GetParent()
    if parent.data then ns.SetEnemyNote(parent.data, self:GetText()) end
    parent:Hide()
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

local function BuildSide(page)
  local side = CreateFrame("Frame", nil, page)
  P.side = side
  side:SetPoint("TOPLEFT", SIDE_X, 0)
  side:SetSize(SIDE_W, 450)

  local d = UI.Box(side, 0, 0, SIDE_W, 200)
  P.detail = d
  d.label = UI.Label(d, "MOST WANTED", "Label")
  d.label:SetPoint("TOPLEFT", 14, -13)
  d.name = UI.Label(d, "", "Display")
  d.name:SetPoint("TOPLEFT", 14, -30)
  d.name:SetWidth(INNER - 50)
  d.name:SetWordWrap(false)
  d.count = UI.Label(d, "", "Display")
  d.count:SetPoint("TOPRIGHT", -14, -30)
  d.count:SetJustifyH("RIGHT")
  d.count:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
  d.lines = UI.Label(d, "", "Small")
  d.lines:SetPoint("TOPLEFT", 14, -66)
  d.lines:SetWidth(INNER)
  d.lines:SetSpacing(5)

  local NOTE_W = 64
  local half = INNER - 12 - NOTE_W * 2
  d.show = UI.Button(d, "Map", NOTE_W)
  d.show:SetHeight(26)
  d.show:SetPoint("BOTTOMLEFT", 14, 14)
  d.show:SetScript("OnClick", function()
    local w = P.current
    if w and w.seen and w.seen.mapID and ns.ShowDeathOnMap then ns.ShowDeathOnMap(w.seen) end
  end)
  UI.Tooltip(d.show, "Show on map", "Opens the world map where they were last seen.")
  d.note = UI.Button(d, "Note", NOTE_W)
  d.note:SetHeight(26)
  d.note:SetPoint("LEFT", d.show, "RIGHT", 6, 0)
  d.note:SetScript("OnClick", function()
    local w = P.current
    if not w then return end
    StaticPopupDialogs.WARCREST_ENEMY_NOTE.text = ns.TF("Your note on %s (only you see it):", w.name)
    StaticPopup_Show("WARCREST_ENEMY_NOTE", nil, nil, w.name)
  end)
  UI.Tooltip(d.note, "Note", "A short note just for you (\"rogue, waits at the Crossroads\"). It shows here and in alerts when they're spotted. Never shared.")
  d.hide = UI.Button(d, "Hide", half)
  d.hide:SetHeight(26)
  d.hide:SetPoint("LEFT", d.note, "RIGHT", 6, 0)
  d.hide:SetScript("OnClick", function()
    if P.current then ns.HideWanted(P.current.name) end
  end)
  UI.Tooltip(d.hide, "Hide", "Takes them off your own list. Nobody else's list changes. Show hidden at the top brings them back.")

  local rules = CreateFrame("Frame", nil, side)
  P.rules = rules
  rules:SetPoint("BOTTOMLEFT", 1, 1)
  rules:SetSize(SIDE_W - 2, 236)
  UI.Card(rules, 1)
  UI.Label(rules, "How it works", "Heading"):SetPoint("TOPLEFT", 14, -12)
  P.how = UI.Label(rules, "", "Small")
  P.how:SetPoint("TOPLEFT", 14, -38)
  P.how:SetWidth(INNER)
  P.how:SetSpacing(3)

  P.removeOnKill = UI.Check(rules, "Clear when we kill them", 10, -158)
  P.removeOnKill:SetScript("OnClick", function(self) ns.SetWantedRemoveOnKill(self:GetChecked()) end)
  UI.Tooltip(P.removeOnKill, "Bounty claimed",
    "When a guild member kills a wanted player, their count starts over. They come back if they keep killing guild members.")
  local claimed = UI.Label(rules, "Their count starts over, so they come back only if they keep at it.", "MutedSmall")
  claimed:SetPoint("TOPLEFT", 42, -186)
  claimed:SetWidth(INNER - 28)
end

local function BuildHeader(bar)
  local options = { { 2, "Wanted after 2 kills" }, { 3, "Wanted after 3 kills" },
    { 5, "Wanted after 5 kills" }, { 10, "Wanted after 10 kills" } }
  P.threshold = UI.Cycle(bar, 170, options, function(v) ns.SetWantedThreshold(v) end)
  P.threshold.options = options
  P.threshold:SetHeight(26)
  P.threshold:SetPoint("RIGHT")
  UI.Tooltip(P.threshold, "When someone is wanted", "How many guild members an enemy player has to kill in 30 days to go on your list. Click to change it. This is your own choice.")

  P.unhide = UI.Button(bar, "Show hidden", 130)
  P.unhide:SetHeight(26)
  P.unhide:SetPoint("RIGHT", P.threshold, "LEFT", -8, 0)
  P.unhide:SetScript("OnClick", ns.UnhideAllWanted)

  P.view = UI.Segmented(bar, { { "wanted", "Wanted" }, { "guilds", "Guilds" }, { "battles", "Battles" }, { "bounties", "Bounties" } }, ns.RefreshPanel)
  P.view:SetPoint("RIGHT", P.threshold, "LEFT", -8, 0)
end

local TAB
local function Build(page)
  BuildHeader(page.headerBar)
  TAB.view = P.view
  BuildTable(page)
  BuildSide(page)
  local wv = UI.WarView
  wv.Build(page)
  UI.Grow(page, wv.frame, 1, 1)
  UI.Grow(page, wv.card, 1, 1)
  UI.Grow(page, wv.list, 1, 1)
  UI.Follow(page, wv.side, 1, 0)
  UI.Grow(page, wv.side, 0, 1)
  local btl = UI.BattleView
  btl.Build(page)
  UI.Grow(page, btl.frame, 1, 1)
  UI.Grow(page, btl.card, 1, 1)
  UI.Grow(page, btl.list, 1, 1)
  UI.Follow(page, btl.side, 1, 0)
  UI.Grow(page, btl.side, 0, 1)
  UI.Grow(page, btl.detail, 0, 1)
  local bv = UI.BountyView
  bv.Build(page)
  UI.Grow(page, bv.frame, 1, 1)
  UI.Grow(page, bv.card, 1, 1)
  UI.Grow(page, bv.list, 1, 1)
  UI.Follow(page, bv.side, 1, 0)
  UI.Grow(page, bv.side, 0, 1)
  UI.Grow(page, P.card, 1, 1)
  UI.Grow(page, P.list, 1, 1)
  UI.Follow(page, P.note, 0, 1)
  UI.Follow(page, P.sort, 0, 1)
  UI.Follow(page, P.side, 1, 0)
  UI.Grow(page, P.side, 0, 1)
end

-- The header's subtitle: how many are on the list.
local function Subtitle()
  if P.view and P.view.value == "guilds" then return UI.WarView.Subtitle() end
  if P.view and P.view.value == "battles" then return UI.BattleView.Subtitle() end
  if ns.BountiesOn() and P.view and P.view.value == "bounties" then
    local open = 0
    for _, b in ipairs(ns.Bounties()) do if b.state == "open" then open = open + 1 end end
    return open == 0 and "No open bounties" or (open == 1 and "1 open bounty" or (open .. " open bounties"))
  end
  local n = #ns.WantedList()
  if n == 0 then return "Nobody is wanted right now" end
  return n == 1 and "1 enemy player wanted" or (n .. " enemy players wanted")
end

TAB = { id = "wanted", title = "Wanted", build = Build, refresh = Refresh, subtitle = Subtitle }
UI.AddTab(TAB)
