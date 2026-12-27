--[[
  Warcrest
  PvP > War campaigns: the guild's wars on the left (running ones first), the
  war picked on the right: the score, time left, each week, our top fighters
  and their top killers. Officers declare a war (or end one) at the bottom.
]]

local _, ns = ...
local UI = ns.UI

local P = {}
local LIST_W = 300
local SIDE_X = LIST_W + 14
local SIDE_W = 740 - SIDE_X
local INNER = SIDE_W - 28
local HALF = math.floor((INNER - 14) / 2)
local RIVAL = "|cffff8c3a"
local selected
local length = 7

local function resultText(c, sc)
  if not sc.result then
    local left = c.to - GetServerTime()
    local days = math.ceil(left / 86400)
    return days > 1 and ns.TF("%d days left", days) or ns.T("Ends today")
  end
  if sc.result == "won" then return UI.Code("good") .. ns.T("Won") .. "|r" end
  if sc.result == "lost" then return UI.Code("bad") .. ns.T("Lost") .. "|r" end
  return ns.T("Even")
end

local function topLines(list, empty)
  local out = {}
  for i = 1, math.min(5, #list) do
    local r = list[i]
    local m = ns.Member(r.name)
    local cr, cg, cb = UI.ClassColor(m and m.classFile)
    out[#out + 1] = ("%d. |cff%02x%02x%02x%s|r  %s"):format(i, cr * 255, cg * 255, cb * 255, r.name, UI.Code("muted") .. r.n .. "|r")
  end
  return #out > 0 and table.concat(out, "\n") or (UI.Code("muted") .. ns.T(empty) .. "|r")
end

local function Refresh()
  local wars = ns.Campaigns()
  local items, found = {}, nil
  -- Running wars first, then the rest, newest first.
  for _, live in ipairs({ true, false }) do
    for _, c in ipairs(wars) do
      if (GetServerTime() < c.to) == live then
        local sc = ns.CampaignScore(c)
        items[#items + 1] = { c = c, sc = sc }
        if c.id == selected then found = items[#items] end
      end
    end
  end
  if not found then found = items[1]; selected = found and found.c.id or nil end
  P.list:SetEmptyText(ns.EmptyHint("No wars yet. Officers declare one below: a week, two weeks or a month against an enemy guild."))
  P.list:SetItems(items)

  local d = P.detail
  if not found then
    d.label:SetText("")
    d.name:SetText(ns.T("No war yet"))
    d.score:SetText("")
    d.when:SetText(UI.Code("muted") .. ns.T("When an officer declares war, every kill on that guild is a point for us and every guildmate they kill is a point for them.") .. "|r")
    d.ours:SetText("")
    d.theirs:SetText("")
    d.oursHead:Hide(); d.theirsHead:Hide()
    d.weeks:SetText("")
  else
    local c, sc = found.c, found.sc
    local live = not sc.result
    d.label:SetText(live and (RIVAL .. ns.Upper(ns.T("War running")) .. "|r") or ns.Upper(ns.T("War over")))
    d.name:SetText(RIVAL .. "<" .. c.guild .. ">|r")
    local us = sc.us >= sc.them and UI.Code("good") or UI.Code("text")
    local them = sc.them > sc.us and UI.Code("bad") or UI.Code("text")
    d.score:SetText(us .. sc.us .. "|r  " .. UI.Code("faint") .. "-|r  " .. them .. sc.them .. "|r")
    d.when:SetText(resultText(c, sc) .. UI.Code("muted") .. "  ·  " .. ns.TF("%s to %s", ns.Date("%b %d", c.from),
      ns.Date("%b %d", c.to)) .. "  ·  " .. ns.TF("declared by %s", c.by) .. "|r")
    d.oursHead:Show(); d.theirsHead:Show()
    d.ours:SetText(topLines(sc.top, "No kills yet."))
    d.theirs:SetText(topLines(sc.theirTop, "None of ours yet."))
    local weeks = {}
    local n = math.ceil((c.to - c.from) / (7 * 86400))
    for w = 1, n do
      local v = sc.weeks[w]
      if v or c.from + (w - 1) * 7 * 86400 <= GetServerTime() then
        v = v or { us = 0, them = 0 }
        weeks[#weeks + 1] = ns.TF("Week %d: %d - %d", w, v.us, v.them)
      end
    end
    d.weeks:SetText(UI.Code("muted") .. table.concat(weeks, "    ") .. "|r")
  end

  local officer = ns.IsAddonOfficer()
  P.form:SetShown(officer)
  P.note:SetShown(not officer)
  P.endWar:SetShown(officer and found ~= nil and not found.sc.result)
end

local function Build(page)
  local card = UI.Box(page, 0, 0, LIST_W, 450)
  P.card = card
  P.list = UI.List(card, LIST_W - 16, 434, 44,
    function(row)
      UI.RowSelection(row)
      row.guild = UI.Label(row, "", "Subheading"); row.guild:SetPoint("TOPLEFT", 12, -6); row.guild:SetWidth(LIST_W - 110)
      row.guild:SetWordWrap(false)
      row.score = UI.Label(row, "", "Number"); row.score:SetPoint("TOPRIGHT", -14, -6); row.score:SetJustifyH("RIGHT")
      row.sub = UI.Label(row, "", "MutedSmall"); row.sub:SetPoint("TOPLEFT", 12, -24); row.sub:SetWidth(LIST_W - 40)
      UI.RowLine(row)
      row:SetScript("OnClick", function(self) selected = self.item.c.id; ns.RefreshPanel() end)
    end,
    function(row, it)
      row.guild:SetText(RIVAL .. "<" .. it.c.guild .. ">|r")
      row.score:SetText(it.sc.us .. " - " .. it.sc.them)
      row.sub:SetText(resultText(it.c, it.sc) .. "  ·  " .. ns.Date("%b %d", it.c.from))
      UI.SetRowSelected(row, it.c.id == selected)
    end, true)
  P.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -8)

  local d = UI.Box(page, SIDE_X, 0, SIDE_W, 334)
  P.detail = d
  d.label = UI.Label(d, "", "Label"); d.label:SetPoint("TOPLEFT", 14, -14)
  d.name = UI.Label(d, "", "Title"); d.name:SetPoint("TOPLEFT", 14, -30); d.name:SetWidth(INNER); d.name:SetWordWrap(false)
  d.score = UI.Label(d, "", "Display"); d.score:SetPoint("TOPLEFT", 14, -60)
  d.when = UI.Label(d, "", "Small"); d.when:SetPoint("TOPLEFT", 14, -104); d.when:SetWidth(INNER)
  d.oursHead = UI.Label(d, "Our top fighters", "Label"); d.oursHead:SetPoint("TOPLEFT", 14, -142)
  d.ours = UI.Label(d, "", "Small"); d.ours:SetPoint("TOPLEFT", 14, -160); d.ours:SetWidth(HALF); d.ours:SetSpacing(3)
  d.theirsHead = UI.Label(d, "Their top killers", "Label"); d.theirsHead:SetPoint("TOPLEFT", 28 + HALF, -142)
  d.theirs = UI.Label(d, "", "Small"); d.theirs:SetPoint("TOPLEFT", 28 + HALF, -160); d.theirs:SetWidth(HALF); d.theirs:SetSpacing(3)
  d.weeks = UI.Label(d, "", "Small"); d.weeks:SetPoint("BOTTOMLEFT", 14, 14); d.weeks:SetWidth(INNER)

  local box = UI.Box(page, SIDE_X, -346, SIDE_W, 104, "Declare war")
  P.box = box
  P.note = UI.Label(box, "Officers declare wars. Fight on the winning side for the title the Victorious.", "MutedSmall")
  P.note:SetPoint("TOPLEFT", 14, -40); P.note:SetWidth(INNER)
  P.form = CreateFrame("Frame", nil, box)
  P.form:SetPoint("TOPLEFT", 0, -36)
  P.form:SetSize(SIDE_W, 64)
  P.guild = UI.EditBox(P.form, INNER - 210, 40)
  P.guild:SetHeight(26)
  P.guild:SetPoint("TOPLEFT", 14, -4)
  P.guild.hint = UI.Label(P.guild, "Enemy guild", "MutedSmall")
  P.guild.hint:SetPoint("LEFT", 8, 0)
  P.guild:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  local lengths = {}
  for _, n in ipairs(ns.WAR_LENGTHS) do lengths[#lengths + 1] = { n, n == 7 and "1 week" or n == 14 and "2 weeks" or "1 month" } end
  P.length = UI.Cycle(P.form, 100, lengths, function(v) length = v end)
  P.length:SetHeight(26)
  P.length:SetPoint("LEFT", P.guild, "RIGHT", 6, 0)
  P.declare = UI.Button(P.form, "Declare", 98, "primary")
  P.declare:SetHeight(26)
  P.declare:SetPoint("LEFT", P.length, "RIGHT", 6, 0)
  P.declare:SetScript("OnClick", function()
    local g = strtrim(P.guild:GetText() or ""):gsub("^<", ""):gsub(">$", "")
    if g ~= "" and ns.DeclareWar(g, length) then
      P.guild:SetText("")
      P.guild:ClearFocus()
      selected = nil
    end
  end)
  UI.Tooltip(P.declare, "Declare war", "The whole guild hears it. Every kill on that guild counts for us, every guildmate they kill counts for them. They don't need Warcrest.")
  P.endWar = UI.Button(box, "End this war now", 150)
  P.endWar:SetHeight(22)
  P.endWar:SetPoint("TOPRIGHT", -14, -10)
  P.endWar:SetScript("OnClick", function() if selected then ns.EndWar(selected) end end)

  UI.Grow(page, P.card, 0, 1)
  UI.Grow(page, P.list, 0, 1)
  UI.Grow(page, P.detail, 1, 1)
  UI.Follow(page, P.box, 0, 1)
  UI.Grow(page, P.box, 1, 0)
end

UI.AddTab({ id = "campaigns", title = "War campaigns", build = Build, refresh = Refresh,
  subtitle = function() return "Declared wars on enemy guilds: a score per side, every week" end })
