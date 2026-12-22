--[[
  Warcrest
  Home: what's happening in the guild, on one page. A greeting, your next
  Getting started step, then cards: the next raid (and your job in it), your
  DKP and guild rep, the open poll, PvP this week and the guild's news. Each card opens its
  section.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C
local Ambiguate = ns.Ambiguate

local P = {}
UI.HomeCards = P -- (the cards, for tests)
local GAP = 12
local STRIP_H = 40

local function me() return UnitName("player") end

-- A card: a dark box with a small heading. Clicking it opens `open` (a section's tab).
local function Card(parent, open)
  local f = CreateFrame("Button", nil, parent)
  UI.Card(f, 0)
  UI.Round(f, 10, { 1, 1, 1 }, 0.02, nil, "HIGHLIGHT")
  f.kicker = UI.Label(f, "", "Label")
  f.kicker:SetPoint("TOPLEFT", 16, -14)
  if open then f:SetScript("OnClick", function() ns.OpenPanel(open[1], open[2]) end) end
  return f
end

-- Lines of text in a card, one under another from y.
local function Lines(card, n, y, font)
  card.lines = {}
  for i = 1, n do
    local l = UI.Label(card, "", font or "Body")
    l:SetPoint("TOPLEFT", 16, y - (i - 1) * 20)
    l:SetWordWrap(false)
    card.lines[i] = l
  end
end

local function fit(card, w)
  for _, l in ipairs(card.lines or {}) do l:SetWidth(w - 32) end
end

------------------------------------------------------------------------
-- Building
------------------------------------------------------------------------
local function BuildStrip(page)
  local s = CreateFrame("Frame", nil, page)
  s:SetHeight(STRIP_H)
  UI.Fill(s, C.accent, 0.08)
  UI.Border(s, C.accent[1], C.accent[2], C.accent[3], 0.45)
  s.label = UI.Label(s, "Next step", "Subheading")
  s.label:SetPoint("LEFT", 14, 0)
  s.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
  s.text = UI.Label(s, "", "Small")
  s.text:SetPoint("LEFT", s.label, "RIGHT", 14, 0)
  -- Two lines when it's long (French, Spanish and German take more room).
  s.text:SetWordWrap(true)
  if s.text.SetMaxLines then s.text:SetMaxLines(2) end
  s.later = UI.Button(s, "Later", 96)
  s.later:SetHeight(26)
  s.later:SetPoint("RIGHT", -8, 0)
  s.later:SetScript("OnClick", function() P.later = true; ns.RefreshPanel() end)
  UI.Tooltip(s.later, function() return s.later.tip == "nudge" and ns.T("Hide") or ns.T("Later") end,
    function() return s.later.tip == "bar" and ns.T("You can turn the bar on later in Settings > Everyday.") or s.later.tip == "nudge"
      and ns.T("Hides this reminder. It comes back only if 5 or more active members are still without Warcrest.")
      or ns.T("Hides this until you next log in. The Getting started card in the side menu stays.") end)
  s.go = UI.Button(s, "", 150, "primary")
  s.go:SetHeight(26)
  s.go:SetPoint("RIGHT", s.later, "LEFT", -6, 0)
  P.strip = s
end

local function BuildRaid(page)
  local c = Card(page, { "raids" })
  c.title = UI.Label(c, "", "Display")
  c.title:SetPoint("TOPLEFT", 16, -34)
  c.title:SetWordWrap(false)
  c.info = UI.Label(c, "", "Body")
  c.info:SetPoint("TOPLEFT", 16, -64)
  c.info:SetWordWrap(false)
  c.roles = UI.Label(c, "", "Small")
  c.roles:SetPoint("TOPLEFT", 16, -88)
  c.roles:SetWordWrap(false)
  c.jobsLabel = UI.Label(c, "", "Label")
  c.jobsLabel:SetPoint("TOPLEFT", 16, -116)
  c.job = CreateFrame("Frame", nil, c)
  c.job:SetPoint("TOPLEFT", 16, -132)
  c.job:SetHeight(48)
  UI.Fill(c.job, C.sidebar)
  c.jobText = UI.Label(c.job, "", "Body")
  c.jobText:SetPoint("TOPLEFT", 10, -8)
  c.jobText:SetSpacing(4)
  if c.jobText.SetMaxLines then c.jobText:SetMaxLines(2) end
  -- What to bring, for your role.
  c.bring = UI.Label(c, "", "Small")
  c.bring:SetPoint("BOTTOMLEFT", 16, 14)
  c.bring:SetWordWrap(false)
  -- Hover Bring for what you're short of, and who in the guild makes it.
  c.bringHit = CreateFrame("Frame", nil, c)
  c.bringHit:SetPoint("TOPLEFT", c.bring, "TOPLEFT")
  c.bringHit:SetPoint("BOTTOMRIGHT", c.bring, "BOTTOMRIGHT")
  c.bringHit:EnableMouse(true)
  c.bringHit:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(ns.T("Shopping list"))
    local list = c.shopping or {}
    local resist, school = ns.MyRaidResistance(c.shoppingFor)
    if resist then
      local labels = { fire = "Your fire resistance: %d", nature = "Your nature resistance: %d", frost = "Your frost resistance: %d" }
      GameTooltip:AddLine(ns.TF(labels[school], resist), 1, 0.82, 0)
    end
    if #list == 0 then
      GameTooltip:AddLine(ns.T("Your bags have the potions and elixirs on the list."), 0.7, 0.7, 0.7, true)
    else
      for _, it in ipairs(list) do GameTooltip:AddLine(ns.ShoppingLine(it), 1, 1, 1, true) end
      GameTooltip:AddLine(ns.T("Counted in your bags. Type /wc bring for this list in chat."), 0.7, 0.7, 0.7, true)
    end
    GameTooltip:Show()
  end)
  c.bringHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  c.open = UI.Button(c, "Open raid", 110)
  c.open:SetHeight(26)
  c.open:SetPoint("TOPRIGHT", -14, -36)
  c.open:SetScript("OnClick", function() ns.OpenPanel("raids") end)
  -- Answer the raid right here (6.0): I'm going, Maybe, Can't come. Your answer is the gold one.
  c.answers = {}
  local ANSWERS = { { "accept", "I'm going" }, { "tentative", "Maybe" }, { "decline", "Can't come" } }
  for i = #ANSWERS, 1, -1 do
    local a = ANSWERS[i]
    local b = UI.Button(c, a[2], 92)
    b:SetHeight(28)
    if i == #ANSWERS then b:SetPoint("TOPRIGHT", -14, -34) else b:SetPoint("RIGHT", c.answers[i + 1], "LEFT", -6, 0) end
    b.status = a[1]
    b:SetScript("OnClick", function(self)
      local e = c.event
      if not e then return end
      ns.SignUp(e.id, self.status, ns.MyRaidRole(e.id))
      if ns.Toast then ns.Toast(ns.TF(self.status == "accept" and "You're going to %s." or self.status == "tentative"
        and "You might come to %s." or "You can't come to %s.", e.title)) end
      ns.RefreshPanel()
    end)
    c.answers[i] = b
  end
  P.raid = c
end

local function BuildDKP(page)
  local c = Card(page, { "dkp", "standings" })
  c.big = UI.Label(c, "", "Display")
  c.big:SetPoint("TOPLEFT", 16, -34)
  c.big:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
  Lines(c, 3, -66, "Small")
  -- Your guild rep, at the bottom of the card.
  c.repLabel = UI.Label(c, ns.Upper(ns.T("Guild rep")), "Label")
  c.repLabel:SetPoint("BOTTOMLEFT", 16, 46)
  c.repToday = UI.Label(c, "", "MutedSmall")
  c.repToday:SetPoint("BOTTOMRIGHT", -16, 46)
  c.repText = UI.Label(c, "", "Small")
  c.repText:SetPoint("BOTTOMLEFT", 16, 26)
  c.repText:SetWordWrap(false)
  c.repBar = CreateFrame("Frame", nil, c)
  c.repBar:SetPoint("BOTTOMLEFT", 16, 14)
  c.repBar:SetHeight(4)
  UI.Fill(c.repBar, C.sidebar)
  c.repFill = c.repBar:CreateTexture(nil, "ARTWORK")
  c.repFill:SetPoint("TOPLEFT")
  c.repFill:SetPoint("BOTTOMLEFT")
  local rc = ns.BANNER_KINDS.rep.color
  c.repFill:SetColorTexture(rc[1], rc[2], rc[3], 1)
  -- Hover the rep for what each rank gives.
  c.repHover = CreateFrame("Frame", nil, c)
  c.repHover:SetPoint("BOTTOMLEFT", 10, 8)
  c.repHover:SetPoint("BOTTOMRIGHT", -10, 8)
  c.repHover:SetHeight(56)
  c.repHover:EnableMouse(true)
  UI.Tooltip(c.repHover, "Guild rep", function() return ns.RepRewardsText(me()) end)
  -- What the big number counts.
  c.bigHover = CreateFrame("Frame", nil, c)
  c.bigHover:SetPoint("TOPLEFT", 10, -28)
  c.bigHover:SetPoint("TOPRIGHT", -10, -28)
  c.bigHover:SetHeight(110)
  c.bigHover:EnableMouse(true)
  UI.Tooltip(c.bigHover, function() return ns.UsesDKP() and ns.T("Your DKP") or ns.T("Your achievements") end, function()
    if ns.UsesDKP() then
      return ns.T("DKP earned on raid nights (on time, each hour, each boss) and from awards, minus what you've spent on loot. Place: where you stand among everyone with DKP. Attended: raid nights in the last 30 days. Click for the standings.")
    end
    return ns.T("Achievements you've earned, out of all there are to earn. Click to see them.")
  end)
  c.bigHover:SetScript("OnMouseUp", function() if c:GetScript("OnClick") then c:GetScript("OnClick")(c) end end)
  P.dkp = c
end

local function BuildPoll(page)
  local c = Card(page, { "events", "polls" })
  c.q = UI.Label(c, "", "Subheading")
  c.q:SetPoint("TOPLEFT", 16, -32)
  c.q:SetSpacing(3)
  if c.q.SetMaxLines then c.q:SetMaxLines(2) end
  c.opts = {}
  for i = 1, 3 do
    local b = CreateFrame("Button", nil, c)
    b:SetHeight(24)
    b.bg = UI.Fill(b, C.sidebar)
    b.mine = UI.Fill(b, C.accent, 0.14, "BORDER")
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.05)
    b.text = UI.Label(b, "", "Small")
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetWordWrap(false)
    b.count = UI.Label(b, "", "MutedSmall")
    b.count:SetPoint("RIGHT", -8, 0)
    b:SetScript("OnClick", function(self)
      if self.poll and ns.VotePoll(self.poll.id, self.choice) then ns.RefreshPanel() end
    end)
    UI.Tooltip(b, "Vote", "Click an answer to vote. You can change your vote while the poll is open.")
    c.opts[i] = b
  end
  c.empty = UI.Label(c, "", "Small")
  c.empty:SetPoint("TOPLEFT", 16, -34)
  -- Who said today's guild quote, under it.
  c.by = UI.Label(c, "", "MutedSmall")
  c.by:SetPoint("TOPLEFT", c.q, "BOTTOMLEFT", 0, -8)
  -- Needs you (6.0): up to three things waiting for you, each with its button.
  c.needs = {}
  for i = 1, 3 do
    local row = CreateFrame("Frame", nil, c)
    row:SetHeight(44)
    row.title = UI.Label(row, "", "Subheading")
    row.title:SetPoint("TOPLEFT", 0, -4)
    row.title:SetWordWrap(false)
    row.text = UI.Label(row, "", "MutedSmall")
    row.text:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -4)
    row.text:SetWordWrap(false)
    row:EnableMouse(true)
    UI.Tooltip(row, function() return row.item and row.item.title end,
      function() return row.item and (row.item.kicker .. "\n" .. row.item.text) end)
    row.go = UI.Button(row, "", 84)
    row.go:SetHeight(26)
    row.go:SetPoint("RIGHT", 0, 0)
    row.go:SetScript("OnClick", function(self)
      local item = self.item
      if not item then return end
      item.go()
      if item.kind == "raid" and ns.Toast then ns.Toast(ns.TF("You're going to %s.", item.answers.title)) end
      ns.RefreshPanel()
    end)
    row:Hide()
    c.needs[i] = row
  end
  P.poll = c
end

local function BuildPvP(page)
  local c = Card(page, { "kills" })
  c.rows = {}
  for i = 1, 3 do
    local name = UI.Label(c, "", "Body")
    name:SetPoint("TOPLEFT", 16, -34 - (i - 1) * 22)
    name:SetWordWrap(false)
    local n = UI.Label(c, "", "Number")
    n:SetPoint("TOPRIGHT", -16, -34 - (i - 1) * 22)
    c.rows[i] = { name = name, n = n }
  end
  -- Your own week, under the guild's top three.
  c.mine = UI.Label(c, "", "Small")
  c.mine:SetPoint("BOTTOMLEFT", 16, 32)
  c.mine:SetWordWrap(false)
  c.wanted = UI.Label(c, "", "Small")
  c.wanted:SetPoint("BOTTOMLEFT", 16, 14)
  c.wanted:SetWordWrap(false)
  UI.Tooltip(c, "PvP this week", function()
    local text = ns.T("The guild's top killers this week, and yours. Click for the kill log.")
    if c.goal then
      local p = ns.GoalProgress(c.goal, 0)
      text = ns.TF("Guild goal: %s (%d so far).", ns.GoalText(c.goal), p.count) .. "\n\n" .. text
    end
    return text
  end)
  P.pvp = c
end

local function BuildNews(page)
  local c = Card(page, nil)
  Lines(c, 5, -34, "Small")
  c.recap = UI.Button(c, "Weekly recap", 110)
  c.recap:SetHeight(22)
  c.recap:SetPoint("TOPRIGHT", -12, -10)
  c.recap:SetScript("OnClick", function() ns.ShowRecapPage(-1) end)
  UI.Tooltip(c.recap, "Weekly recap", "Last week at a glance, older weeks, and the recap as text for Discord.")
  -- Say hello to the newest member, in guild chat, with one click.
  c.hello = UI.Button(c, "", 190)
  c.hello:SetHeight(22)
  c.hello:SetPoint("BOTTOMLEFT", 14, 12)
  c.hello:SetScript("OnClick", function(self)
    if self.who and ns.WaveHello(self.who) then ns.RefreshPanel() end
  end)
  UI.Tooltip(c.hello, "Say hello", "Says hello to them in guild chat: \"Welcome to the guild, Name!\" Once each.")
  c.hello:Hide()
  P.news = c
end

-- Place everything for the page's size: the strip, then a 3 x 2 grid (the raid card two wide).
local function Layout(w, h)
  local y = 0
  if P.strip:IsShown() then
    P.strip:ClearAllPoints()
    P.strip:SetPoint("TOPLEFT", 0, 0)
    P.strip:SetWidth(w)
    P.strip.text:SetWidth(math.max(40, w - P.strip.label:GetStringWidth() - 270))
    y = STRIP_H + GAP
  end
  -- Cards you've hidden (Customize) leave their room to the others.
  local hidden = ns.db.homeHidden or {}
  local bottom = {}
  for _, k in ipairs({ "poll", "pvp", "news" }) do
    P[k]:SetShown(not hidden[k])
    if not hidden[k] then bottom[#bottom + 1] = P[k] end
  end
  P.dkp:SetShown(not hidden.dkp)
  local cw = math.floor((w - 2 * GAP) / 3)
  local rows = #bottom > 0 and 2 or 1
  local ch = math.floor((h - y - GAP * (rows - 1)) / rows)
  local function place(card, x, row, width)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", x, -(y + row * (ch + GAP)))
    card:SetSize(width, ch)
    fit(card, card:GetWidth())
  end
  local raidW = hidden.dkp and w or (cw * 2 + GAP)
  place(P.raid, 0, 0, raidW)
  if not hidden.dkp then place(P.dkp, raidW + GAP, 0, w - raidW - GAP) end
  local bw = #bottom > 0 and math.floor((w - GAP * (#bottom - 1)) / #bottom) or 0
  for i, card in ipairs(bottom) do place(card, (i - 1) * (bw + GAP), 1, i == #bottom and w - (i - 1) * (bw + GAP) or bw) end
  cw = bw > 0 and bw or cw
  local rw = P.raid:GetWidth()
  P.raid.info:SetWidth(rw - 32)
  P.raid.roles:SetWidth(rw - 32)
  P.raid.bring:SetWidth(rw - 32)
  P.raid.title:SetWidth(P.raid.answers[1]:IsShown() and rw - 340 or rw - 160)
  P.raid.job:SetWidth(rw - 32)
  P.raid.jobText:SetWidth(rw - 52)
  P.poll.q:SetWidth(cw - 32)
  for i, b in ipairs(P.poll.opts) do
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", 16, -72 - (i - 1) * 28)
    b:SetWidth(cw - 32)
    b.text:SetWidth(cw - 90)
  end
  for i, row in ipairs(P.poll.needs) do
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 16, -30 - (i - 1) * 50)
    row:SetWidth(cw - 32)
    row.title:SetWidth(cw - 32 - row.go:GetWidth() - 8)
    row.text:SetWidth(cw - 32 - row.go:GetWidth() - 8)
  end
  P.pvp.wanted:SetWidth(cw - 32)
  P.pvp.mine:SetWidth(cw - 32)
  local dw = P.dkp:GetWidth()
  P.dkp.repText:SetWidth(dw - 32)
  P.dkp.repBar:SetWidth(dw - 32)
  P.dkp.repFill:SetWidth(math.max(1, (dw - 32) * (P.repShare or 0)))
  for _, r in ipairs(P.pvp.rows) do r.name:SetWidth(cw - 80) end
end

local function Build(page)
  local holder = CreateFrame("Frame", nil, page)
  holder:SetAllPoints()
  P.holder = holder
  BuildStrip(holder)
  BuildRaid(holder)
  BuildDKP(holder)
  BuildPoll(holder)
  BuildPvP(holder)
  BuildNews(holder)
  -- Anyone can pass Warcrest on: a short message to copy.
  local share = UI.Button(page.headerBar, "Share Warcrest", 130)
  share:SetHeight(26)
  share:SetPoint("RIGHT")
  share:SetScript("OnClick", function() ns.ShowShare() end)
  UI.Tooltip(share, "Share Warcrest", "A short message about Warcrest to copy and send to a friend or another guild.")
  P.share = share
  -- Customize: hide the cards you don't use (the next raid always stays).
  local custom = UI.Button(page.headerBar, "Customize", 100)
  custom:SetHeight(26)
  custom:SetPoint("RIGHT", share, "LEFT", -6, 0)
  local CARDS = { { "dkp", "Your DKP and rep" }, { "poll", "Needs you and polls" }, { "pvp", "PvP this week" }, { "news", "Guild news" } }
  custom:SetScript("OnClick", function(self)
    UI.PickMenu(self, CARDS, function(c)
      local off = ns.db.homeHidden and ns.db.homeHidden[c[1]]
      return (off and UI.Code("faint") .. ns.T("Hidden") .. ":|r " or "") .. ns.T(c[2])
    end, function(c)
      ns.db.homeHidden = ns.db.homeHidden or {}
      ns.db.homeHidden[c[1]] = not ns.db.homeHidden[c[1]] or nil
      ns.RefreshPanel()
    end)
  end)
  UI.Tooltip(custom, "Customize", "Show or hide Home's cards. The next raid always stays.")
  P.custom = custom
  -- Laid out for the page's size, and again whenever the window is resized.
  P.w, P.h = UI.PAGE_W, UI.PAGE_H
  page.growth = page.growth or {}
  table.insert(page.growth, function(dw, dh)
    P.w, P.h = UI.PAGE_W + dw, UI.PAGE_H + dh
    Layout(P.w, P.h)
  end)
end

------------------------------------------------------------------------
-- Filling in
------------------------------------------------------------------------
-- The strip: officers are reminded to invite the guild when fewer than half
-- the active members have Warcrest; otherwise your next Getting started step.
StaticPopupDialogs["WARCREST_GUILD_TEXT"] = {
  text = "",
  button1 = OKAY,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

local function laterButton(label, tip, onClick)
  P.strip.later:SetText(ns.T(label))
  P.strip.later:SetScript("OnClick", onClick)
  P.strip.later.tip = tip
end

-- Buddies: your buddy (and a nudge if you haven't grouped yet), or a new member to look after.
local function whisper(name)
  if ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. name .. " ") end
end

local function RefreshBuddyStrip(s)
  if P.buddyLater then return false end
  local pair = ns.MyBuddy and ns.MyBuddy()
  local ask = not pair and ns.BuddyRequestForMe and ns.BuddyRequestForMe()
  if not pair and not ask then return false end
  s:Show()
  s.label:SetText(ns.T("Buddy"))
  if pair then
    local text
    if pair.nudge then
      text = ns.TF("You and %s haven't grouped yet. Say hello and play together!", pair.partner)
    elseif pair.new then
      text = ns.TF("%s is your buddy for %d more days: ask them anything.", pair.partner, pair.daysLeft)
    else
      text = ns.TF("You're %s's buddy for %d more days.", pair.partner, pair.daysLeft)
      -- How your new member is doing: level, and when they were last on.
      local m = ns.Member(pair.partner)
      if m then
        local days = math.floor(m.offlineDays or 0)
        local seen = m.online and ns.T("online now")
          or (days >= 1 and ns.TP(days, "last on yesterday", "last on %d days ago", days) or ns.T("on today"))
        text = text .. "  " .. UI.Code("muted") .. ns.TF("Level %d, %s.", m.level or 0, seen) .. "|r"
      end
    end
    if pair.minutes > 0 then text = text .. UI.Code("muted") .. "  ·  " .. ns.TF("%d min together, twice the rep", pair.minutes) .. "|r" end
    s.text:SetText(text)
    s.go:SetText(ns.T("Whisper"))
    s.go:SetScript("OnClick", function() whisper(pair.partner) end)
  else
    s.text:SetText(ns.TF("%s just joined the guild. Will you be their buddy for two weeks?", ask.name))
    s.go:SetText(ns.T("Be their buddy"))
    s.go:SetScript("OnClick", function() ns.BecomeBuddy(ask.name) end)
  end
  laterButton("Later", "later", function() P.buddyLater = true; ns.RefreshPanel() end)
  return true
end

local function RefreshStrip()
  local s = P.strip
  if ns.ShouldNudge() then
    local have, active = ns.WarcrestCount()
    s:Show()
    s.label:SetText(ns.T("Your guild"))
    s.text:SetText(ns.TF("%d of %d active members have Warcrest. Invite the rest.", have, active))
    s.go:SetText(ns.T("Invite"))
    s.go:SetScript("OnClick", function() ns.ShowInvite() end)
    laterButton("Hide", "nudge", function() ns.DismissNudge(); ns.RefreshPanel() end)
    P.nudging = true
    return
  end
  P.nudging = false
  if RefreshBuddyStrip(s) then return end
  -- New here: the guild's welcome message, once.
  local welcome = ns.UnreadWelcome and ns.UnreadWelcome()
  if welcome then
    s:Show()
    s.label:SetText(ns.T("Welcome"))
    s.text:SetText(welcome.text)
    s.go:SetText(ns.T("Read"))
    s.go:SetScript("OnClick", function()
      StaticPopupDialogs.WARCREST_GUILD_TEXT.text = ns.TF("A welcome from your officers:\n\n%s", welcome.text)
      StaticPopup_Show("WARCREST_GUILD_TEXT")
      ns.MarkWelcomeRead()
      ns.RefreshPanel()
    end)
    laterButton("Got it", "later", function() ns.MarkWelcomeRead(); ns.RefreshPanel() end)
    return
  end
  -- Officers: trials ending in the next three days.
  local ending = ns.IsAddonOfficer() and not P.trialsLater and ns.TrialsEndingSoon and ns.TrialsEndingSoon(3) or {}
  if #ending > 0 then
    s:Show()
    s.label:SetText(ns.T("Trials"))
    local first = ending[1]
    if #ending == 1 then
      s.text:SetText(first.left <= 0 and ns.TF("%s's trial ends today.", first.name)
        or ns.TP(first.left, "%s's trial ends tomorrow.", "%s's trial ends in %d days.", first.name, first.left))
    else
      local names = {}
      for i, t in ipairs(ending) do if i <= 4 then names[i] = t.name end end
      s.text:SetText(ns.TF("%d trials end in the next three days: %s", #ending, table.concat(names, ", ")))
    end
    s.go:SetText(ns.T("Recruits"))
    s.go:SetScript("OnClick", function() ns.OpenPanel("recruit") end)
    laterButton("Later", "later", function() P.trialsLater = true; ns.RefreshPanel() end)
    return
  end
  local step = ns.NextStartedStep and ns.NextStartedStep()
  local show = step and not P.later and not ns.db.started.dismissed
  -- New in 6.0: the Warcrest bar, offered once (off until you turn it on), after Getting started.
  if not show and ns.BarOn and not ns.BarOn() and not ns.db.barOffered then
    s:Show()
    s.label:SetText(ns.T("New in 6.0"))
    s.text:SetText(ns.T("The Warcrest bar keeps your next raid, who's online and what needs you on screen."))
    s.go:SetText(ns.T("Turn it on"))
    s.go:SetScript("OnClick", function()
      ns.SetBarShown(true)
      if ns.Toast then ns.Toast(ns.T("The bar is on. Drag it where you like."), function() ns.SetBarShown(false) end) end
    end)
    laterButton("No thanks", "bar", function() ns.db.barOffered = true; ns.RefreshPanel() end)
    return
  end
  if not show and ns.ProfileIsOld() and not P.profileLater then
    -- A gentle reminder: a profile from two months ago may not be true any more.
    s:Show()
    s.label:SetText(ns.T("Your profile"))
    s.text:SetText(ns.T("Still up to date? Spec, role, play times."))
    s.go:SetText(ns.T("Check it"))
    s.go:SetScript("OnClick", function() P.profileLater = true; ns.ShowProfileEditor() end)
    laterButton("Later", "later", function() P.profileLater = true; ns.RefreshPanel() end)
    return
  end
  s:SetShown(show and true or false)
  if not show then return end
  s.label:SetText(ns.T("Next step"))
  s.text:SetText(ns.T(step.title) .. UI.Code("muted") .. "  ·  " .. ns.T(step.hint) .. "|r")
  s.go:SetText(step.button)
  s.go:SetScript("OnClick", step.go)
  laterButton("Later", "later", function() P.later = true; ns.RefreshPanel() end)
end

-- Whether your shared profile is more than 60 days old (and you have one).
function ns.ProfileIsOld(now)
  local p = ns.MemberProfile and ns.MemberProfile(UnitName("player"))
  return p ~= nil and p.t ~= nil and (now or GetServerTime()) - p.t > 60 * 86400
end

-- The next raid that hasn't finished (or tonight's raid night).
local function nextRaid() return ns.NextRaid() end

-- Your jobs in a raid's assignments: "Boss: job" lines.
local function myJobs(raid)
  local out = {}
  if not (raid and ns.AssignmentBosses and ns.Assignment and ns.JobsIn) then return out end
  for _, boss in ipairs(ns.AssignmentBosses(raid)) do
    local plan = ns.Assignment(raid, boss)
    if plan and plan.text and plan.text ~= "" then
      for _, job in ipairs(ns.JobsIn(plan.text, me())) do
        out[#out + 1] = (boss == ns.WHOLE_RAID and ns.T("Whole raid") or boss) .. ": " .. job
      end
    end
  end
  return out
end

local STATUS = { accept = "you're in", tentative = "you're tentative", decline = "you can't come" }
local function RefreshRaid()
  local c = P.raid
  local active = ns.ActiveSession and ns.ActiveSession()
  local e = nextRaid()
  c.jobsLabel:SetText("")
  c.roles:SetText("")
  c.bring:SetText("")
  c.shopping = nil
  c.job:Hide()
  c.event = (not active) and e or nil
  local answered = c.event and ns.MySignup(c.event.id)
  for _, b in ipairs(c.answers) do
    b:SetShown(c.event ~= nil)
    b:SetStyle(answered and answered.status == b.status and "primary" or nil)
  end
  c.open:SetShown(c.event == nil)
  if active then
    c.kicker:SetText(ns.Upper(ns.T("Raid night in progress")))
    c.title:SetText(active.title or "")
  elseif e then
    c.kicker:SetText(ns.Upper(ns.T("Next raid")))
    c.title:SetText(e.title)
  else
    c.kicker:SetText(ns.Upper(ns.T("Next raid")))
    c.title:SetText(ns.T("No raids scheduled"))
    c.info:SetText(ns.IsAddonOfficer() and ns.T("Officers: schedule one with New raid in Raids.")
      or ns.T("Your officers haven't scheduled one yet."))
    c.open:SetText(ns.T("Raids"))
    return
  end
  c.open:SetText(ns.T("Open raid"))
  local parts = {}
  if e then
    parts[#parts + 1] = ns.Date("%a %b %d, %H:%M", e.start)
    local counts = ns.SignupCounts(e.id)
    parts[#parts + 1] = ns.TF("%d accepted", counts.accept)
    local mine = ns.MySignup(e.id)
    if mine then
      local s = ns.T(STATUS[mine.status] or "")
      if mine.status == "accept" then s = UI.Code("good") .. ns.TF("you're in, as %s", ns.T(mine.role == "dps" and "DPS" or (mine.role == "tank" and "Tank" or "Healer"))) .. "|r" end
      parts[#parts + 1] = s
    else
      parts[#parts + 1] = UI.Code("accent") .. ns.T("you haven't signed up") .. "|r"
    end
    -- Not attuned for it yet (when the game can tell).
    local att = ns.AttunementForRaid and ns.AttunementForRaid(e.title)
    if att and not active and ns.HaveAttunement(att.key) == false then
      parts[#parts + 1] = UI.Code("bad") .. ns.TF("you're not attuned for %s", att.short) .. "|r"
    end
  end
  c.info:SetText(table.concat(parts, "  ·  "))
  if e then
    local counts = ns.SignupCounts(e.id)
    local roles = ns.TF("Tanks %d  ·  Healers %d  ·  DPS %d", counts.tank, counts.healer, counts.dps)
    -- How many who accepted are attuned (when the raid needs it).
    local attuned, accepted
    if ns.AttunedSignups then attuned, accepted = ns.AttunedSignups(e) end
    if attuned and accepted > 0 then roles = roles .. "  ·  " .. ns.TF("%d of %d attuned", attuned, accepted) end
    local mk = ns.RaidMakeup and ns.RaidMakeup(e.id)
    local warn = mk and mk.warnings and mk.warnings[1]
    c.roles:SetText(UI.Code("muted") .. roles .. "|r" .. (warn and ("   " .. UI.Code("warn") .. warn .. "|r") or ""))
  end
  if e and not active then
    local role = ns.MyRaidRole(e.id)
    local short = ns.ShoppingList(e.title, role)
    c.shopping, c.shoppingFor = short, e.title
    local text = UI.Code("muted") .. ns.TF("Bring: %s", table.concat(ns.BringList(e.title, role), ", ")) .. "|r"
    if #short > 0 then
      text = UI.Code("warn") .. ns.TF("%d missing", #short) .. "|r  " .. text
    end
    c.bring:SetText(text)
  end
  local jobs = myJobs(e and e.title or (active and active.title))
  if #jobs == 0 and e then
    -- No jobs for you: who's coming instead.
    local names = {}
    for _, su in ipairs((ns.Signups(e.id))) do
      if su.status == "accept" then names[#names + 1] = Ambiguate(su.name, "short") end
    end
    if #names > 0 then
      table.sort(names)
      c.jobsLabel:SetText(ns.Upper(ns.T("Coming")))
      c.jobText:SetText(table.concat(names, ", "))
      c.job:Show()
    end
  elseif #jobs > 0 then
    c.jobsLabel:SetText(ns.Upper(ns.T("Your jobs")))
    c.jobText:SetText(table.concat(jobs, "\n"))
    c.job:Show()
  end
end

local function RefreshRep()
  local c = P.dkp
  local total, today, _, rankName, floor, nextAt = ns.Rep(me())
  c.repText:SetText(UI.Code("text") .. ns.T(rankName) .. "|r  " .. ns.Number(total)
    .. (nextAt and (UI.Code("muted") .. " / " .. ns.Number(nextAt) .. "|r") or ""))
  c.repToday:SetText(ns.TF("%s of %s today", ns.Number(today), ns.Number(ns.REP_DAILY_CAP)))
  local share = nextAt and (total - floor) / (nextAt - floor) or 1
  P.repShare = math.min(1, math.max(0, share)) -- the bar is sized in Layout
end

local function RefreshDKP()
  local c = P.dkp
  if ns.UsesDKP() then
    c.kicker:SetText(ns.Upper(ns.T("Your DKP")))
    c:SetScript("OnClick", function() ns.OpenPanel("dkp", "standings") end)
    local mine = ns.Balance(me())
    c.big:SetText(tostring(mine))
    local list = ns.DKPStandings()
    local place = 1
    for _, s in ipairs(list) do if s.dkp > mine then place = place + 1 end end
    local attended, total = ns.Attendance(me())
    c.lines[1]:SetText(ns.TF("Place %d of %d", place, #list))
    c.lines[2]:SetText(total > 0 and ns.TF("%d of %d raids in 30 days", attended, total) or "")
    local wish = ns.Wishes(me())[1]
    c.lines[3]:SetText(wish and ns.TF("Wishlist: %s", wish.name or "?") or ns.T("Your wishlist is empty."))
  else
    c.kicker:SetText(ns.Upper(ns.T("Your achievements")))
    c:SetScript("OnClick", function() ns.OpenPanel("achievements") end)
    local n = ns.AchievementCount(me())
    c.big:SetText(tostring(n))
    c.lines[1]:SetText(ns.TF("of %d achievements", ns.ACHIEVEMENT_TOTAL))
    local title = ns.TitleOf(me())
    c.lines[2]:SetText(title and ns.TF("Your title: %s", ns.T(title)) or ns.T("No title chosen yet."))
    c.lines[3]:SetText("")
  end
end

-- Needs you: the card shows what's waiting for you, when anything is.
local function RefreshNeeds(c)
  -- A poll you haven't voted in shows as the poll itself (vote right on the card), not as a row here.
  local items = {}
  for _, it in ipairs(ns.NeedsYou and ns.NeedsYou() or {}) do
    if it.kind ~= "poll" then items[#items + 1] = it end
  end
  for i, row in ipairs(c.needs) do
    local it = items[i]
    row:SetShown(it ~= nil)
    if it then
      row.title:SetText(it.title)
      row.text:SetText(it.kicker)
      row.item = it
      row.go:SetText(it.button)
      row.go:SetWidth(math.max(76, row.go:GetFontString():GetStringWidth() + 22))
      row.go.item = it
      row.go:SetStyle(i == 1 and "primary" or nil)
    end
  end
  if #items == 0 then return false end
  c.kicker:SetText(ns.Upper(ns.T("Needs you")) .. (#items > 3 and ("  ·  " .. ns.TF("%d more", #items - 3)) or ""))
  c:SetScript("OnClick", nil)
  c.q:SetText("")
  c.empty:Hide()
  return true
end

local function RefreshPoll()
  local c = P.poll
  local poll
  for _, p in ipairs(ns.Polls()) do if p.open then poll = p break end end
  for _, b in ipairs(c.opts) do b:Hide() end
  c.by:SetText("")
  if RefreshNeeds(c) then return end
  c:SetScript("OnClick", function() ns.OpenPanel("events", "polls") end)
  if c.q.SetMaxLines then c.q:SetMaxLines(2) end
  if not poll then
    -- No poll open: today's guild quote, when officers have pinned some.
    local q = ns.QuoteOfTheDay and ns.QuoteOfTheDay()
    if q then
      c.kicker:SetText(ns.Upper(ns.T("Guild quote")))
      if c.q.SetMaxLines then c.q:SetMaxLines(4) end
      c.q:SetText("\"" .. q.text .. "\"")
      c.by:SetText("- " .. q.who)
      c.empty:Hide()
      return
    end
    -- Or a fun fact from the guild's own history.
    local fact = ns.TriviaOfTheDay and ns.TriviaOfTheDay()
    if fact then
      c.kicker:SetText(ns.Upper(ns.T("Did you know?")))
      if c.q.SetMaxLines then c.q:SetMaxLines(3) end
      c.q:SetText(fact)
      c.empty:Hide()
      return
    end
    c.kicker:SetText(ns.Upper(ns.T("Polls")))
    c.q:SetText("")
    c.empty:SetText(ns.T("No open polls."))
    c.empty:Show()
    return
  end
  c.empty:Hide()
  local left = poll.ends - GetServerTime()
  local days = math.floor(left / 86400)
  c.kicker:SetText(ns.Upper(ns.T("Poll")) .. " · " .. ns.Upper(days >= 1 and ns.TF("%d days left", days + (left % 86400 > 0 and 1 or 0)) or ns.T("ends today")))
  c.q:SetText(poll.q)
  local mine = ns.MyVote(poll)
  for i, b in ipairs(c.opts) do
    if poll.opts[i] then
      b.poll, b.choice = poll, i
      b.text:SetText(poll.opts[i])
      b.count:SetText(tostring(poll.counts[i] or 0))
      b.mine:SetShown(mine == i)
      b:Show()
    end
  end
end

-- Your kills and deaths (to enemy players) between two times.
function ns.MyPvPWeek(fromT, toT, kills)
  local key, out = ns.Key(me()), { kills = 0, deaths = 0 }
  for _, k in ipairs(kills or ns.QueryKills("all", fromT, toT)) do
    if ns.Key(ns.KillingBlow(k) or "") == key then out.kills = out.kills + 1 end
  end
  for _, d in ipairs(ns.db.deathLog or {}) do
    if d.kind == "pvp" and d.t >= fromT and d.t < toT and ns.Key(d.who or "") == key then out.deaths = out.deaths + 1 end
  end
  return out
end

-- Raid night mode (6.0): while a raid night is on, the PvP card becomes Tonight:
-- bosses down, loot given out, and the tactic card for the next boss.
function ns.TonightSummary()
  local s = ns.ActiveSession and ns.ActiveSession()
  if not s then return end
  local bosses = ns.BossKills and ns.BossKills(s.t) or {}
  local loot = {}
  for _, l in ipairs(ns.LootHistory and ns.LootHistory() or {}) do
    if l.t >= s.t then loot[#loot + 1] = l end
  end
  return { title = s.title, from = s.t, bosses = bosses, loot = loot }
end

local function RefreshTonight(c)
  local t = ns.TonightSummary()
  if not t then return false end
  c.goal = nil
  c.kicker:SetText(ns.Upper(ns.T("Tonight")))
  c:SetScript("OnClick", function() ns.OpenPanel("timeline") end)
  local rows = {
    { ns.T("Bosses down"), tostring(#t.bosses) },
    { ns.T("Items given out"), tostring(#t.loot) },
    { ns.T("Raiding for"), ns.DurationText(GetServerTime() - t.from) },
  }
  for i, r in ipairs(c.rows) do
    r.name:SetText(rows[i][1])
    r.n:SetText(rows[i][2])
    r.n:SetTextColor(C.text[1], C.text[2], C.text[3])
  end
  local last = t.loot[1]
  c.mine:SetText(last and (UI.Code("muted") .. ns.TF("Last item went to %s", Ambiguate(last.winner or "?", "short")) .. "|r") or "")
  local lastBoss = t.bosses[#t.bosses]
  c.wanted:SetText(lastBoss and (UI.Code("good") .. ns.TF("%s down", lastBoss.name) .. "|r") or (UI.Code("muted") .. ns.T("No bosses down yet.") .. "|r"))
  return true
end

local function RefreshPvP()
  local c = P.pvp
  if RefreshTonight(c) then return end
  c:SetScript("OnClick", function() ns.OpenPanel("kills") end)
  local kicker = ns.Upper(ns.T("PvP this week"))
  c.goal = nil
  -- The guild's PvP goal (a bounty contract), if officers set one.
  for _, g in ipairs(ns.Goals and ns.Goals() or {}) do
    if ns.IsKillGoal(g) then
      local p = ns.GoalProgress(g, 0)
      kicker = kicker .. "  ·  " .. (p.done and UI.Code("good") or UI.Code("accent"))
        .. ns.Upper(ns.TF("goal %d/%d", math.min(p.count, p.target), p.target)) .. "|r"
      c.goal = g
      break
    end
  end
  c.kicker:SetText(kicker)
  local fromT, toT = ns.WeekRange(0)
  local kills = ns.QueryKills("all", fromT, toT)
  local top = ns.KillStats(kills, 3)
  local myKey = ns.Key(me())
  for i, r in ipairs(c.rows) do
    local t = top[i]
    if t then
      local you = ns.Key(t.name) == myKey and (" " .. UI.Code("muted") .. ns.T("(you)") .. "|r") or ""
      r.name:SetText(Ambiguate(t.name, "short") .. you)
      r.n:SetText(tostring(t.count))
      local col = i == 1 and C.accent or C.text
      r.n:SetTextColor(col[1], col[2], col[3])
    else
      r.name:SetText(i == 1 and #kills == 0 and UI.Code("muted") .. ns.T("No kills yet this week.") .. "|r" or "")
      r.n:SetText("")
    end
  end
  local mine = ns.MyPvPWeek(fromT, toT, kills)
  c.mine:SetText(UI.Code("muted") .. ns.TF("You: %s, %s", ns.TP(mine.kills, "%d kill", "%d kills", mine.kills),
    ns.TP(mine.deaths, "%d death", "%d deaths", mine.deaths)) .. "|r")
  local w = ns.WantedList()[1]
  if w then
    local where = w.seen and w.seen.zone or w.lastZone
    c.wanted:SetText(UI.Code("bad") .. ns.TF("Wanted: %s", w.name) .. "|r"
      .. (where and where ~= "" and (UI.Code("muted") .. ", " .. where .. "|r") or ""))
    c.wanted:Show()
  else
    c.wanted:SetText("")
  end
end

-- For three days after the Tuesday reset the card shows last week at a glance.
local RECAP_DAYS = 3
local function RefreshLastWeek(c)
  local fromT = ns.WeekRange(0)
  if GetServerTime() - fromT > RECAP_DAYS * 86400 then return false end
  local r = ns.WeeklyRecap(-1)
  if r.empty then return false end
  c.kicker:SetText(ns.Upper(ns.T("Last week")))
  c:SetScript("OnClick", function() ns.ShowRecapPage(-1) end)
  local top = {}
  for _, e in ipairs(r.hunters or {}) do
    if e.count > 0 then top[#top + 1] = ("%s %d"):format(ns.Ambiguate(e.name, "short"), e.count) end
  end
  local titles = {}
  for i, t in ipairs(r.titles or {}) do if i <= 2 then titles[#titles + 1] = t.name .. " " .. t.title end end
  local rows = {
    ns.TF("Kills %d  ·  Deaths %d", r.kills, r.deaths),
    #top > 0 and ns.TF("Top: %s", table.concat(top, ", ")) or nil,
    #r.bosses > 0 and ns.TF("Bosses down: %d", #r.bosses) or nil,
    (r.rep or 0) > 0 and ns.TF("Rep earned: %s", ns.Number(r.rep)) or nil,
    #titles > 0 and ns.TF("New titles: %s", table.concat(titles, ", ")) or nil,
  }
  local shown = {}
  for i = 1, 5 do if rows[i] then shown[#shown + 1] = rows[i] end end
  for i, l in ipairs(c.lines) do l:SetText(shown[i] or "") end
  return true
end

-- Home's Guild news, newest first: { t, text }. Birthdays coming up go first.
function ns.HomeNews()
  local since = GetServerTime() - 7 * 86400
  local items = {}
  for _, k in ipairs(ns.BossKills(since)) do
    items[#items + 1] = { t = k.t, text = ns.TF("%s down", "|cffffffff" .. k.name .. "|r") }
  end
  for i, a in ipairs(ns.GuildAchievements()) do
    if a.t < since or i > 20 then break end
    local def = ns.Achievement(a.id)
    if def then
      local text = ns.TF("%s earned %s", a.name, UI.Code("accent") .. ns.T(def.name) .. "|r")
      -- A new title in the last three days: say so.
      if def.title and GetServerTime() - a.t < 3 * 86400 then
        text = ns.TF("%s earned the title %s", a.name, UI.Code("accent") .. ns.T(def.title) .. "|r")
      end
      items[#items + 1] = { t = a.t, text = text }
    end
  end
  -- World buffs dropped in the last hour (short names: the card is narrow).
  local now = GetServerTime()
  local SHORT = { dragonslayer = "Dragonslayer", warchief = "Rend's head", zandalar = "Zandalar" }
  local drops = ns.LastWorldBuffs and ns.LastWorldBuffs() or {}
  for _, wb in ipairs(ns.WORLD_BUFFS or {}) do
    local d = drops[wb.key]
    if d and wb.spell and now - d.t < 3600 then
      items[#items + 1] = { t = now + 1, text = UI.Code("accent") .. ns.TF("%s: %s, %d min ago", ns.T(SHORT[wb.key] or wb.name),
        d.zone or "?", math.max(1, math.floor((now - d.t) / 60))) .. "|r" }
    end
  end
  -- New members, so people can say hello.
  for _, n in ipairs(ns.NewMembers and ns.NewMembers(7) or {}) do
    items[#items + 1] = { t = n.since, text = ns.TF("%s joined the guild", "|cffffffff" .. n.name .. "|r") }
  end
  table.sort(items, function(a, b) return a.t > b.t end)
  -- Birthdays coming up go first.
  for i, b in ipairs(ns.UpcomingBirthdays and ns.UpcomingBirthdays(7) or {}) do
    local when = b.inDays == 0 and ns.T("today") or b.inDays == 1 and ns.T("tomorrow") or ns.BirthdayText(b.bday)
    table.insert(items, i, { t = 0, text = UI.Code("accent") .. ns.TF("%s's birthday: %s", b.name, when) .. "|r" })
  end
  return items
end

-- The newest member (in the last three days) you haven't said hello to.
function ns.HelloCandidate()
  local waved = ns.db.waved or {}
  for _, n in ipairs(ns.NewMembers and ns.NewMembers(3) or {}) do
    if not waved[ns.Key(n.name)] then return n.name end
  end
end

-- Say hello to a new member in guild chat (from a click).
function ns.WaveHello(name)
  if not name then return false end
  ns.db.waved = ns.db.waved or {}
  ns.db.waved[ns.Key(name)] = GetServerTime()
  ns.SendChat(ns.TF("Welcome to the guild, %s!", Ambiguate(name, "short")), "GUILD")
  return true
end

local function RefreshNews()
  local c = P.news
  local hello = ns.HelloCandidate()
  c.hello.who = hello
  c.hello:SetShown(hello ~= nil)
  if hello then
    c.hello:SetText(ns.TF("Say hello to %s", hello))
  end
  if RefreshLastWeek(c) then return end
  c:SetScript("OnClick", nil)
  c.kicker:SetText(ns.Upper(ns.T("Guild news")))
  local items = ns.HomeNews()
  for i, l in ipairs(c.lines) do
    if items[i] then l:SetText(items[i].text)
    elseif i == 1 then l:SetText(UI.Code("muted") .. ns.T("A quiet week so far.") .. "|r")
    else l:SetText("") end
  end
end

local function Refresh()
  RefreshStrip()
  RefreshRaid()
  RefreshDKP()
  RefreshRep()
  RefreshPoll()
  RefreshPvP()
  RefreshNews()
  Layout(P.w, P.h)
end

-- The header: a greeting, and who's online.
local function Heading()
  local hour = tonumber(date("%H")) or 12
  local greet = hour < 5 and "Good evening, %s" or hour < 12 and "Good morning, %s"
    or hour < 18 and "Good afternoon, %s" or "Good evening, %s"
  return ns.TF(greet, me())
end

-- Seconds until the weekly reset: the game's own count when it has one, else the
-- end of Warcrest's week (Tuesday).
function ns.SecondsToReset()
  local api = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset
  local secs = api and tonumber(api())
  if secs and secs > 0 then return math.floor(secs) end
  local _, toT = ns.WeekRange(0)
  return math.max(0, toT - GetServerTime())
end

-- "2 d 5 h", "5 h 20 min", "40 min".
function ns.ResetText(secs)
  local days, hours = math.floor(secs / 86400), math.floor(secs % 86400 / 3600)
  if days >= 1 then return ns.TF("%d d %d h", days, hours) end
  return ns.DurationText(secs)
end

local function Subtitle()
  local online, total = 0, 0
  for _, m in ipairs(ns.GetRoster()) do
    total = total + 1
    if m.online then online = online + 1 end
  end
  local text = ns.TF("%d of %d online", online, total)
  if ns.ActiveSession and ns.ActiveSession() then
    text = text .. "  ·  " .. ns.T("raid night in progress")
  else
    local e = nextRaid()
    if e and date("%Y-%m-%d", e.start) == date("%Y-%m-%d") then text = text .. "  ·  " .. ns.T("raid tonight") end
  end
  -- Crafting orders waiting for your answer.
  local orders = ns.OrdersWaiting and ns.OrdersWaiting() or 0
  if orders > 0 then
    text = text .. "  ·  " .. UI.Code("accent") .. ns.TP(orders, "1 order waiting", "%d orders waiting", orders) .. "|r"
  end
  -- How long until the weekly reset (raid lockouts, and the week's numbers start over).
  local left = ns.SecondsToReset()
  if left > 0 then text = text .. "  ·  " .. ns.TF("reset in %s", ns.ResetText(left)) end
  -- Quiet hours on: say so, so missing banners don't look broken.
  if ns.InQuietHours and ns.InQuietHours() then
    text = text .. "  ·  " .. UI.Code("accent") .. ns.TF("quiet hours until %02d:00", tonumber(ns.db.quietTo) or 7) .. "|r"
  end
  return text
end

UI.AddTab({ id = "home", title = "Home", build = Build, refresh = Refresh, heading = Heading, subtitle = Subtitle })
