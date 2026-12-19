--[[
  Warcrest
  Player card: one guild member at a glance. Their profile (spec, when they
  play, birthday), PvP this month and overall, streaks, nemesis, DKP,
  attendance and recent loot, and a showcase of their rarest achievements.
  Opened by clicking a
  name on the Roster, Kills, DKP or Raids tabs, or with /warcrest card Name.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate
local UI = ns.UI
local C = UI.C

local WIDTH, HEIGHT = 420, 616
local REP_H = 30 -- the guild rep line and its bar
local DOWN = 100 + REP_H -- room for the rep and the profile under the name
local card -- the window
local shownName

-- A stat tile: a big number with a word under it.
local function Tile(parent, x, y, w, label)
  local t = CreateFrame("Frame", nil, parent)
  t:SetPoint("TOPLEFT", x, y)
  t:SetSize(w, 56)
  UI.Card(t)
  t.number = UI.Label(t, "", "Heading")
  t.number:SetPoint("TOPLEFT", 10, -10)
  t.label = UI.Label(t, label:upper(), "Label")
  t.label:SetPoint("TOPLEFT", 10, -34)
  t.label:SetWidth(w - 16)
  t.label:SetWordWrap(false)
  return t
end

local function Section(parent, text, y)
  local fs = UI.Label(parent, text, "Heading")
  fs:SetPoint("TOPLEFT", 16, y)
  return fs
end

local function Build()
  local f = UI.Window("WarcrestPlayerCard", WIDTH, HEIGHT, "Player card")
  card = f
  local inner = WIDTH - 32
  local tileW = (inner - 3 * 8) / 4

  f.name = UI.Label(f, "", "Title")
  f.name:SetPoint("TOPLEFT", 16, -42)
  f.name:SetWidth(inner - 130)
  f.name:SetWordWrap(false)
  f.badge = CreateFrame("Frame", nil, f)
  f.badge:SetHeight(18)
  local rc0 = ns.BANNER_KINDS and ns.BANNER_KINDS.rep and ns.BANNER_KINDS.rep.color or C.accent
  UI.Fill(f.badge, rc0, 0.16)
  UI.Border(f.badge, rc0[1], rc0[2], rc0[3], 0.8)
  f.badge.text = UI.Label(f.badge, "", "Label")
  f.badge.text:SetPoint("CENTER")
  f.badge.text:SetTextColor(rc0[1], rc0[2], rc0[3])
  UI.Tooltip(f.badge, "Guild rep", "A rep badge, for Friendly or better with the guild.")
  f.badge:EnableMouse(true)
  f.badge:Hide()
  f.info = UI.Label(f, "", "Small")
  f.info:SetPoint("TOPLEFT", 16, -64)
  f.info:SetWidth(inner - 130)
  f.info:SetWordWrap(false)
  f.status = UI.Label(f, "", "MutedSmall")
  f.status:SetPoint("TOPLEFT", 16, -80)
  f.status:SetWidth(inner - 130)
  f.status:SetWordWrap(false)

  -- Their guild rep: the rank, the total and a bar to the next rank.
  f.rep = UI.Label(f, "", "Small")
  f.rep:SetPoint("TOPLEFT", 16, -102)
  f.rep:SetWidth(inner)
  f.rep:SetWordWrap(false)
  f.repHover = CreateFrame("Frame", nil, f)
  f.repHover:SetPoint("TOPLEFT", 12, -98)
  f.repHover:SetSize(inner + 8, 28)
  f.repHover:EnableMouse(true)
  UI.Tooltip(f.repHover, "Guild rep", function() return shownName and ns.RepRewardsText(shownName) or "" end)
  f.repBar = CreateFrame("Frame", nil, f)
  f.repBar:SetPoint("TOPLEFT", 16, -120)
  f.repBar:SetSize(inner, 4)
  UI.Fill(f.repBar, C.sidebar)
  f.repFill = f.repBar:CreateTexture(nil, "ARTWORK")
  f.repFill:SetPoint("TOPLEFT")
  f.repFill:SetPoint("BOTTOMLEFT")
  local rc = ns.BANNER_KINDS and ns.BANNER_KINDS.rep and ns.BANNER_KINDS.rep.color or C.accent
  f.repFill:SetColorTexture(rc[1], rc[2], rc[3], 1)

  -- What they've told the guild about themselves.
  f.profile = {}
  for i = 1, 5 do
    local fs = UI.Label(f, "", "Small")
    fs:SetPoint("TOPLEFT", 16, -104 - REP_H - (i - 1) * 18)
    fs:SetWidth(inner)
    fs:SetWordWrap(false)
    f.profile[i] = fs
  end

  -- PvP
  Section(f, "PvP", -104 - DOWN)
  f.monthKills = Tile(f, 16, -124 - DOWN, tileW, "This month")
  f.kills = Tile(f, 16 + (tileW + 8), -124 - DOWN, tileW, "All time")
  -- Hover: their first recorded kill.
  f.kills:EnableMouse(true)
  UI.Tooltip(f.kills, "All time", function()
    local k = f.firstKill
    if not k then return ns.T("Killing blows on enemy players, as far back as the guild's record goes.") end
    return ns.TF("First recorded kill: %s in %s, %s.", k.victim or "?", k.zone or "?", ns.Date("%b %d, %Y", k.t))
  end)
  f.assists = Tile(f, 16 + 2 * (tileW + 8), -124 - DOWN, tileW, "Assists")
  f.deaths = Tile(f, 16 + 3 * (tileW + 8), -124 - DOWN, tileW, "Deaths")
  f.pvpLines = UI.Label(f, "", "Small")
  f.pvpLines:SetPoint("TOPLEFT", 16, -190 - DOWN)
  f.pvpLines:SetWidth(inner)
  f.pvpLines:SetSpacing(4)

  -- Raids and DKP
  Section(f, "Raids and DKP", -256 - DOWN)
  f.dkp = Tile(f, 16, -276 - DOWN, tileW, "DKP")
  f.attendance = Tile(f, 16 + (tileW + 8), -276 - DOWN, tileW, "Attended")
  f.noShows = Tile(f, 16 + 2 * (tileW + 8), -276 - DOWN, tileW, "No-shows")
  f.items = Tile(f, 16 + 3 * (tileW + 8), -276 - DOWN, tileW, "Items won")
  f.dkp.number:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
  f.lootLines = UI.Label(f, "", "Small")
  f.lootLines:SetPoint("TOPLEFT", 16, -342 - DOWN)
  f.lootLines:SetWidth(inner)
  f.lootLines:SetSpacing(4)

  f.whisper = UI.Button(f, "Whisper", 120)
  f.whisper:SetHeight(26)
  f.whisper:SetPoint("TOPRIGHT", -16, -46)
  f.whisper:SetScript("OnClick", function()
    if not shownName then return end
    if ns.IsMe(shownName) then
      if ns.ShowProfileEditor then ns.ShowProfileEditor() end
      return
    end
    ChatFrameUtil.SendTell(shownName)
  end)
  UI.Tooltip(f.whisper, function() return shownName and ns.IsMe(shownName) and "Edit profile" or "Whisper" end,
    function() return shownName and ns.IsMe(shownName)
      and "Tell the guild your main spec, when you play, your birthday and a short note."
      or "Starts a whisper to them in chat." end)

  f.achievements = UI.Button(f, "", 120)
  f.achievements:SetHeight(22)
  f.achievements:SetPoint("TOPRIGHT", -16, -78)
  f.achievements:SetScript("OnClick", function()
    if not shownName then return end
    -- The card sits on top of the guild window, so it closes to show what opens behind it.
    local name = shownName
    f:Hide()
    ns.ShowAchievements(name)
  end)
  UI.Tooltip(f.achievements, "Achievements", function()
    local n = shownName and ns.TitleCount and ns.TitleCount(shownName) or 0
    local text = ns.T("Opens their achievements in the guild window.")
    if n > 0 then text = text .. "\n" .. ns.TP(n, "1 title earned.", "%d titles earned.", n) end
    -- Compared with yours.
    if shownName and not ns.IsMe(shownName) and ns.CompareAchievements then
      local both, theirs, mine = ns.CompareAchievements(shownName, UnitName("player"))
      text = text .. "\n" .. ns.TF("You both have %d. They have %d you don't; you have %d they don't.", both, theirs, mine)
    end
    return text
  end)

  -- A shout-out: thank them for a carry, a craft or a hand in a fight.
  f.thank = UI.Button(f, "Say thanks", 120)
  f.thank:SetHeight(22)
  f.thank:SetPoint("TOPRIGHT", -16, -104)
  f.thank:SetScript("OnClick", function()
    if not shownName then return end
    StaticPopupDialogs.WARCREST_THANKS.text = ns.T("Thank %s. What for? (You can leave it blank.)")
    StaticPopup_Show("WARCREST_THANKS", shownName, nil, shownName)
  end)
  UI.Tooltip(f.thank, "Say thanks", "Thank them for a carry, a craft or a hand in a fight. It shows on their card and in the weekly recap. Once a day each.")
end

StaticPopupDialogs["WARCREST_THANKS"] = {
  text = "Thank %s. What for? (You can leave it blank.)",
  button1 = OKAY,
  button2 = CANCEL,
  hasEditBox = true,
  maxLetters = 80,
  OnShow = function(self)
    local box = self.editBox or self.EditBox
    if box then box:SetText("") end
  end,
  OnAccept = function(self, name)
    local box = self.editBox or self.EditBox
    if name then ns.Thank(name, box and box:GetText() or "") end
  end,
  EditBoxOnEnterPressed = function(self)
    local parent = self:GetParent()
    if parent.data then ns.Thank(parent.data, self:GetText()) end
    parent:Hide()
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

-- Someone outside your guild: their guild, if the game can tell (they're your
-- target, mouseover, focus, in your group or on a nameplate).
local function guildOf(name)
  local units = { "target", "mouseover", "focus" }
  for i = 1, 40 do units[#units + 1] = "raid" .. i end
  for i = 1, 4 do units[#units + 1] = "party" .. i end
  for _, u in ipairs(ns.NameplateUnits and ns.NameplateUnits() or {}) do units[#units + 1] = u end
  local key = ns.Key(name)
  for _, u in ipairs(units) do
    local ok, unitName = pcall(UnitName, u)
    unitName = ok and ns.Usable(unitName)
    if unitName and ns.Key(unitName) == key then
      local ok2, guild = pcall(GetGuildInfo, u)
      guild = ok2 and ns.Usable(guild)
      return true, (type(guild) == "string" and guild ~= "") and guild or nil
    end
  end
  return false
end

local function fill(p)
  local f = card
  local m = p.member
  local title = ns.TitleOf and ns.TitleOf(p.name)
  -- Exalted with the guild: the title in Exalted orange.
  local exalted = title and ns.RepBadge and select(2, ns.RepBadge(p.name)) == 5
  local titleCode = exalted and ("|cff" .. ns.EXALTED_TITLE_COLOR) or UI.Code("accent")
  f.name:SetText(Ambiguate(p.name, "short") .. (title and (" " .. titleCode .. title .. "|r") or ""))
  -- Friendly and up: a rep badge after the name.
  local badge = ns.RepBadge and ns.RepBadge(p.name)
  f.badge:SetShown(badge ~= nil)
  if badge then
    f.badge.text:SetText(ns.Upper(ns.T(badge)))
    f.badge:SetWidth(f.badge.text:GetStringWidth() + 16)
    f.badge:ClearAllPoints()
    f.badge:SetPoint("LEFT", f.name, "LEFT", math.min(f.name:GetStringWidth(), f.name:GetWidth()) + 8, 0)
  end
  if ns.AchievementCount then
    local n = ns.AchievementCount(p.name)
    f.achievements:SetText(ns.TP(n, "1 achievement", "%d achievements", n))
  end
  f.name:SetTextColor(UI.ClassColor(m and m.classFile))
  if m then
    local guild = ns.GuildName()
    f.info:SetText(ns.TF("Level %d %s", m.level, m.className) .. "  ·  " .. m.rankName
      .. (guild and ("  ·  " .. UI.Code("accent") .. "<" .. guild .. ">|r") or ""))
    f.status:SetText(m.online and ns.TF("Online in %s", m.zone ~= "" and m.zone or ns.T("an unknown zone"))
      or ns.T(m.mobile and "On mobile" or "Offline"))
  else
    local seen, guild = guildOf(p.name)
    f.info:SetText(UI.Code("muted") .. (guild and ns.TF("In %s", "<" .. guild .. ">")
      or ns.T(seen and "Not in a guild" or "Not in your guild")) .. "|r")
    f.status:SetText(UI.Code("faint") .. ns.T("Their record here is from your guild's history.") .. "|r")
  end
  if p.main then
    f.status:SetText(f.status:GetText() .. "  ·  alt of " .. p.main)
  elseif #p.alts > 0 then
    f.status:SetText(f.status:GetText() .. "  ·  alts: " .. table.concat(p.alts, ", "))
  end
  -- A new member's buddy (or the new member a buddy looks after).
  local pair = ns.BuddyOf and ns.BuddyOf(p.name)
  if pair then
    local left = math.max(1, math.ceil((pair.from + ns.BUDDY_WINDOW - GetServerTime()) / 86400))
    f.status:SetText(f.status:GetText() .. "  ·  " .. ns.TF("Buddy: %s, %d days left", pair.partner, left))
  end

  -- Their guild rep.
  local total, today, _, rankName, floor, nextAt = ns.Rep(p.name)
  local base = ns.TF("Guild rep: %s", UI.Code("text") .. ns.T(rankName) .. "|r") .. "  ·  " .. ns.Number(total)
  local nextPart = nextAt and (UI.Code("muted") .. " / " .. ns.Number(nextAt) .. "|r") or ""
  local todayPart = today > 0 and ("  ·  " .. ns.TF("%s today", ns.Number(today))) or ""
  local share = nextAt and (total - floor) / (nextAt - floor) or 1
  -- Room for Say thanks on the right, on a guildmate's card.
  local canThank = m ~= nil and not ns.IsMe(p.name)
  f.thank:SetShown(canThank)
  UI.SetEnabled(f.thank, canThank and not (ns.ThankedToday and ns.ThankedToday(p.name)))
  local barW = canThank and (WIDTH - 32 - 130) or (WIDTH - 32)
  f.rep:SetWidth(barW)
  f.repBar:SetWidth(barW)
  -- When it doesn't fit (longer languages), today's rep goes first, then the next rank.
  for _, text in ipairs({ base .. nextPart .. todayPart, base .. nextPart, base }) do
    f.rep:SetText(text)
    local w = (f.rep.GetUnboundedStringWidth and tonumber(f.rep:GetUnboundedStringWidth())) or f.rep:GetStringWidth()
    if w <= barW then break end
  end
  f.repFill:SetWidth(math.max(1, barW * math.min(1, math.max(0, share))))

  -- Their profile.
  local me = ns.IsMe(p.name)
  f.whisper:SetText(ns.T(me and "Edit profile" or "Whisper"))
  local pf = ns.MemberProfile and ns.MemberProfile(p.name)
  local plines = {}
  if pf then
    local top = {}
    if pf.spec ~= "" then top[#top + 1] = UI.Code("text") .. pf.spec .. "|r" end
    if pf.role ~= "" then top[#top + 1] = ns.T(({ tank = "Tank", healer = "Healer", dps = "DPS" })[pf.role]) end
    if pf.ilvl > 0 then top[#top + 1] = ns.TF("Item level %d", pf.ilvl) end
    if #top > 0 then plines[#plines + 1] = table.concat(top, "  ·  ") end
    local second = {}
    local avail = ns.AvailabilityText(pf)
    if avail ~= "" then second[#second + 1] = ns.T("Plays") .. " " .. UI.Code("text") .. avail .. "|r" end
    local bday = ns.BirthdayText(pf.bday)
    if bday ~= "" then second[#second + 1] = ns.T("Birthday") .. " " .. UI.Code("text") .. bday .. "|r" end
    if #second > 0 then plines[#plines + 1] = table.concat(second, "  ·  ") end
    if pf.note ~= "" then plines[#plines + 1] = UI.Code("muted") .. "\"" .. pf.note .. "\"|r" end
  else
    plines[#plines + 1] = UI.Code("muted") .. ns.T(me and "You haven't shared a profile yet. Click Edit profile to tell the guild about you."
      or "No profile shared yet.") .. "|r"
  end
  local extra = {}
  -- Away (from the website, if the Companion brought it in).
  local away = ns.InboxAbsence and ns.InboxAbsence(p.name)
  if away then
    extra[#extra + 1] = UI.Code("warn") .. ns.TF("Away %s to %s", away.from:sub(6), away.to:sub(6)) .. "|r"
      .. (away.note ~= "" and (UI.Code("muted") .. "  \"" .. away.note .. "\"|r") or "")
  end
  -- Officers: their own private note on this member (Officers > To-do).
  local onote = ns.IsAddonOfficer() and ns.OfficerNote and ns.OfficerNote(p.name)
  if onote then extra[#extra + 1] = UI.Code("warn") .. ns.TF("Officer note: %s", onote.text) .. "|r" end
  if ns.IsAddonOfficer() and ns.GuildText and ns.GuildText("rules") and ns.AcceptedRules then
    local acc = ns.AcceptedRules(p.name)
    extra[#extra + 1] = acc and ns.TF("Accepted the rules %s", ns.Date("%b %d", acc)) or ns.T("Hasn't accepted the rules yet")
  end
  -- The days you both usually play.
  local shared = not me and ns.SharedPlayDays and ns.SharedPlayDays(UnitName("player"), p.name)
  if shared then extra[#extra + 1] = ns.TF("Plays on your days: %s", shared) end
  -- Time grouped with you, this month and in all.
  if not me and ns.PlayedTogether then
    local month, all = ns.PlayedTogether(p.name)
    if all >= 600 then
      extra[#extra + 1] = month >= 60 and ns.TF("Grouped with you: %s this month, %s in all", ns.DurationText(month), ns.DurationText(all))
        or ns.TF("Grouped with you: %s in all", ns.DurationText(all))
    end
  end
  -- Mentor: new members they saw through their first two weeks as a buddy.
  local mentored = ns.MentoredBy and ns.MentoredBy(p.name) or {}
  if #mentored > 0 then
    extra[#extra + 1] = UI.Code("accent") .. ns.TP(#mentored, "Mentor of 1 new member", "Mentor of %d new members", #mentored)
      .. "|r" .. UI.Code("muted")
  end
  -- Seasons they topped the guild's rep in.
  local seasons = ns.SeasonChampionships and ns.SeasonChampionships(p.name) or {}
  if #seasons > 0 then extra[#extra + 1] = UI.Code("accent") .. ns.TF("Season champion: %s", seasons[1]) .. "|r" .. UI.Code("muted") end
  -- Their last promotion, from the officer log.
  local promo = m and ns.LastPromotion and ns.LastPromotion(p.name)
  if promo then extra[#extra + 1] = ns.TF("Promoted to %s on %s", promo.rank, ns.Date("%b %d", promo.t)) end
  local since = m and ns.MemberSince and ns.MemberSince(p.name)
  if since then extra[#extra + 1] = ns.T("Member since") .. " " .. ns.Date("%b %Y", since) end
  local events = ns.EventsAttended and ns.EventsAttended(p.name, 30) or 0
  if events > 0 then extra[#extra + 1] = ns.TF(events == 1 and "%d guild event in 30 days" or "%d guild events in 30 days", events) end
  local helped = ns.HelpAnsweredTimes and #ns.HelpAnsweredTimes(p.name) or 0
  if helped > 0 then extra[#extra + 1] = ns.TP(helped, "answered a call for help", "answered %d calls for help", helped) end
  -- Shout-outs from guildmates.
  local thanks = ns.ThanksFor and ns.ThanksFor(p.name) or {}
  if #thanks > 0 and #plines < 5 then
    plines[#plines + 1] = UI.Code("accent") .. ns.TP(#thanks, "Thanked once", "Thanked %d times", #thanks) .. "|r"
      .. UI.Code("muted") .. "  ·  " .. ns.ThanksText(thanks[1]) .. "|r"
  end
  -- Their showcase: the rarest achievements they've earned in the guild.
  local rare = ns.RarestAchievements and ns.RarestAchievements(p.name, 3) or {}
  if #rare > 0 and #plines < 5 then
    -- As many as fit on the line (longer languages may fit fewer).
    local probe, line = f.profile[5], nil
    for n = #rare, 1, -1 do
      local names = {}
      for i = 1, n do names[i] = UI.Code("text") .. ns.T(rare[i].name) .. "|r" end
      line = ns.TF("Rarest: %s", table.concat(names, UI.Code("muted") .. ", |r"))
      probe:SetText(line)
      local w = (probe.GetUnboundedStringWidth and tonumber(probe:GetUnboundedStringWidth())) or probe:GetStringWidth()
      if w <= WIDTH - 32 then break end
    end
    plines[#plines + 1] = line
  end
  -- The small facts, as many to a line as fit (longer languages need more lines).
  local probe, cur = f.profile[5], {}
  local function width(text)
    probe:SetText(text)
    return (probe.GetUnboundedStringWidth and tonumber(probe:GetUnboundedStringWidth())) or probe:GetStringWidth()
  end
  for _, e in ipairs(extra) do
    if #plines >= 5 then break end
    local try = cur[1] and (table.concat(cur, "  ·  ") .. "  ·  " .. e) or e
    if cur[1] and width(try) > WIDTH - 32 then
      plines[#plines + 1] = UI.Code("muted") .. table.concat(cur, "  ·  ") .. "|r"
      cur = { e }
    else
      cur[#cur + 1] = e
    end
  end
  if cur[1] and #plines < 5 then plines[#plines + 1] = UI.Code("muted") .. table.concat(cur, "  ·  ") .. "|r" end
  for i, fs in ipairs(f.profile) do fs:SetText(plines[i] or "") end

  f.monthKills.number:SetText(p.monthKills)
  f.kills.number:SetText(p.kills)
  f.firstKill = p.firstKill
  f.assists.number:SetText(p.assists)
  f.deaths.number:SetText(p.deaths)
  local lines = {}
  local function col(code, v) return UI.Code(code) .. tostring(v) .. "|r" end
  local streak = p.streak > 0 and ns.TF("%s right now", col("accent", p.streak)) or ns.T("none right now")
  lines[#lines + 1] = ns.TF("Streak: %s  ·  best %s", streak, col("text", p.bestStreak))
  if p.nemesis then
    lines[#lines + 1] = ns.TF(p.nemesisCount == 1 and "Nemesis: %s, who has killed them once"
      or "Nemesis: %s, who has killed them %d times", col("bad", p.nemesis), p.nemesisCount)
  else
    lines[#lines + 1] = ns.T("Nemesis: nobody yet")
  end
  if p.favorite then
    lines[#lines + 1] = ns.TF(p.favoriteCount == 1 and "Most killed: %s, once" or "Most killed: %s, %d times",
      col("text", p.favorite), p.favoriteCount)
  else
    lines[#lines + 1] = ns.T("Most killed: nobody yet")
  end
  -- Who they fight alongside most (kills they both had a hand in).
  if p.partner then
    lines[#lines + 1] = ns.TP(p.partnerCount, "Fights alongside: %s, 1 kill together", "Fights alongside: %s, %d kills together",
      col("text", p.partner), p.partnerCount)
  end
  f.pvpLines:SetText(table.concat(lines, "\n"))

  f.dkp.number:SetText(ns.UsesDKP() and p.dkp or "-")
  f.attendance.number:SetText(p.raids > 0 and (p.attended .. " / " .. p.raids) or "-")
  f.noShows.number:SetText(#p.noShows)
  local noShowColor = #p.noShows > 0 and C.bad or C.text
  f.noShows.number:SetTextColor(noShowColor[1], noShowColor[2], noShowColor[3])
  f.items.number:SetText(p.itemsWon)
  local loot = {}
  if p.bossKills > 0 then
    local kills = ns.TF("Boss kills: %s", col("text", p.bossKills))
    if p.bossFirsts > 0 then
      kills = kills .. " " .. ns.TF(p.bossFirsts == 1 and "(1 guild first)" or "(%d guild firsts)", p.bossFirsts)
    end
    loot[#loot + 1] = kills
  end
  -- Raid nights in a row.
  local inARow = ns.AttendanceStreak and ns.AttendanceStreak(p.name) or 0
  if inARow >= 2 then
    if #loot > 0 then
      loot[#loot] = loot[#loot] .. "  ·  " .. ns.TF("%s raid nights in a row", col("text", inARow))
    else
      loot[#loot + 1] = ns.TF("%s raid nights in a row", col("text", inARow))
    end
  end
  -- Attunements and keys, when their addon has shared them.
  local set = ns.AttunementsOf and ns.AttunementsOf(p.name)
  if set then
    local have = {}
    for _, a in ipairs(ns.ATTUNEMENTS) do if set[a.key] then have[#have + 1] = a.short end end
    loot[#loot + 1] = ns.TF("Attuned: %s", #have > 0 and col("text", table.concat(have, ", ")) or ns.T("none yet"))
  end
  if #p.wishes > 0 then
    -- The first item they want (Need first), cut short so the line fits.
    local first = p.wishes[1].name
    if #first > 24 then first = first:sub(1, 22) .. "..." end
    if #p.wishes == 1 then
      loot[#loot + 1] = ns.TF("Wishlist: %s (%s)", col("text", first), ns.T(p.wishNeed > 0 and "Need" or "Want"))
    elseif p.wishNeed > 0 then
      loot[#loot + 1] = ns.TF("Wishlist: %s items (%d Need), like %s", col("text", #p.wishes), p.wishNeed, first)
    else
      loot[#loot + 1] = ns.TF("Wishlist: %s items, like %s", col("text", #p.wishes), first)
    end
  end
  if #p.loot > 0 then loot[#loot + 1] = ns.T("Recent loot:") end
  for _, l in ipairs(p.loot) do
    loot[#loot + 1] = ("%s%s|r  %s  %s"):format(UI.Code("muted"), ns.Date("%b %d", l.t), l.item,
      l.roll and (UI.Code("muted") .. ns.T("free roll") .. "|r") or (l.council and (UI.Code("muted") .. ns.T("loot council") .. "|r")
        or (UI.Code("text") .. l.amount .. " DKP|r")))
  end
  if #p.loot == 0 then loot[#loot + 1] = UI.Code("muted") .. ns.T("No loot won yet.") .. "|r" end
  f.lootLines:SetText(table.concat(loot, "\n"))
  -- As tall as what's on it: no empty space under a short record.
  f:SetHeight(math.min(HEIGHT, math.max(400 + DOWN, 342 + DOWN + math.ceil(f.lootLines:GetStringHeight()) + 30)))
end

-- Open a guild member's card.
function ns.ShowPlayerCard(name)
  if not name or name == "" then return end
  name = Ambiguate(name, "short")
  if not card then Build() end
  shownName = name
  fill(ns.PlayerProfile(name))
  card:Show()
end

-- Refresh it when something changes while it's open.
function ns.RefreshPlayerCard()
  if card and card:IsShown() and shownName then fill(ns.PlayerProfile(shownName)) end
end
