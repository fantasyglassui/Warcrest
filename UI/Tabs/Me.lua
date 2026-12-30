--[[
  Warcrest
  My Character > Overview (6.0): you at a glance. Your profile strip (class,
  spec, role, rank), your DKP, attendance and achievements, every character
  you play with Warcrest, and the achievements you're closest to.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local P = {}
UI.MePage = P -- (for tests)
local GAP = 12
local STRIP_H = 84
local ROWS = 6

local function me() return UnitName("player") end

local function Stat(parent, label)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(96, 44)
  f.value = UI.Label(f, "", "Display")
  f.value:SetPoint("TOPLEFT", 0, 0)
  f.label = UI.Label(f, label, "MutedSmall")
  f.label:SetPoint("TOPLEFT", f.value, "BOTTOMLEFT", 0, -3)
  return f
end

local function Build(page)
  -- The strip: who you are.
  local strip = CreateFrame("Frame", nil, page)
  strip:SetPoint("TOPLEFT")
  strip:SetPoint("TOPRIGHT")
  strip:SetHeight(STRIP_H)
  UI.Card(strip, 0)
  strip.swatch = CreateFrame("Frame", nil, strip)
  strip.swatch:SetSize(48, 48)
  strip.swatch:SetPoint("LEFT", 18, 0)
  strip.swatchFill = UI.Round(strip.swatch, 10, C.accent)
  strip.initial = UI.Label(strip.swatch, "", "Display")
  strip.initial:SetPoint("CENTER")
  strip.initial:SetTextColor(C.onAccent[1], C.onAccent[2], C.onAccent[3])
  strip.name = UI.Label(strip, "", "Heading")
  strip.name:SetPoint("TOPLEFT", strip.swatch, "TOPRIGHT", 14, -4)
  strip.line = UI.Label(strip, "", "Small")
  strip.line:SetPoint("TOPLEFT", strip.name, "BOTTOMLEFT", 0, -6)
  strip.line:SetWordWrap(false)
  strip.stats = {}
  local labels = { "DKP", "raids, last 30 days", "achievements" }
  for i = #labels, 1, -1 do
    local st = Stat(strip, labels[i])
    if i == #labels then st:SetPoint("RIGHT", -18, -2) else st:SetPoint("RIGHT", strip.stats[i + 1], "LEFT", -12, 0) end
    strip.stats[i] = st
  end
  P.strip = strip

  -- Your characters.
  local chars = CreateFrame("Frame", nil, page)
  chars:SetPoint("TOPLEFT", 0, -(STRIP_H + GAP))
  UI.Card(chars, 0)
  chars.heading = UI.Label(chars, "Your characters", "Heading")
  chars.heading:SetPoint("TOPLEFT", 16, -14)
  chars.gold = UI.Label(chars, "", "MutedSmall")
  chars.gold:SetPoint("TOPRIGHT", -16, -16)
  chars.rows = {}
  for i = 1, ROWS do
    local row = CreateFrame("Button", nil, chars)
    row:SetHeight(40)
    row:SetPoint("TOPLEFT", 12, -40 - (i - 1) * 44)
    row:SetPoint("RIGHT", -12, 0)
    UI.Round(row, 8, C.control)
    row.dot = CreateFrame("Frame", nil, row)
    row.dot:SetSize(22, 22)
    row.dot:SetPoint("LEFT", 9, 0)
    row.dotFill = UI.Round(row.dot, 6, C.accent)
    row.name = UI.Label(row, "", "Subheading")
    row.name:SetPoint("TOPLEFT", 40, -6)
    row.name:SetWordWrap(false)
    row.sub = UI.Label(row, "", "MutedSmall")
    row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
    row.money = UI.Label(row, "", "Small")
    row.money:SetPoint("TOPRIGHT", -10, -7)
    row.money:SetJustifyH("RIGHT")
    row.locks = UI.Label(row, "", "MutedSmall")
    row.locks:SetPoint("TOPRIGHT", row.money, "BOTTOMRIGHT", 0, -3)
    row.locks:SetJustifyH("RIGHT")
    row.locks:SetWordWrap(false)
    row:SetScript("OnClick", function() if ns.ShowAltsWindow then ns.ShowAltsWindow() end end)
    row:Hide()
    chars.rows[i] = row
  end
  chars.empty = UI.Label(chars, "Log in on another character once and it shows up here.", "MutedSmall")
  chars.empty:SetWordWrap(true)
  P.chars = chars

  -- The achievements you're closest to.
  local near = CreateFrame("Frame", nil, page)
  near:SetPoint("TOPLEFT", chars, "TOPRIGHT", GAP, 0)
  UI.Card(near, 0)
  near.heading = UI.Label(near, "Almost there", "Heading")
  near.heading:SetPoint("TOPLEFT", 16, -14)
  near.hint = UI.Label(near, "Achievements you're closest to", "MutedSmall")
  near.hint:SetPoint("TOPRIGHT", -16, -16)
  near.rows = {}
  for i = 1, 4 do
    local row = CreateFrame("Frame", nil, near)
    row:SetHeight(48)
    row:SetPoint("TOPLEFT", 16, -44 - (i - 1) * 54)
    row:SetPoint("RIGHT", -16, 0)
    row.name = UI.Label(row, "", "Subheading")
    row.name:SetPoint("TOPLEFT")
    row.name:SetWordWrap(false)
    row.count = UI.Label(row, "", "MutedSmall")
    row.count:SetPoint("TOPRIGHT")
    row.desc = UI.Label(row, "", "MutedSmall")
    row.desc:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
    row.desc:SetWordWrap(false)
    row.track = row:CreateTexture(nil, "ARTWORK")
    row.track:SetPoint("BOTTOMLEFT", 0, 6)
    row.track:SetPoint("BOTTOMRIGHT", 0, 6)
    row.track:SetHeight(4)
    row.track:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
    row.fill = row:CreateTexture(nil, "OVERLAY")
    row.fill:SetPoint("BOTTOMLEFT", 0, 6)
    row.fill:SetHeight(4)
    row.fill:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    row:Hide()
    near.rows[i] = row
  end
  near.empty = UI.Label(near, "Nothing half done yet. Kills, raids and events all count.", "MutedSmall")
  near.empty:SetPoint("TOPLEFT", 16, -46)
  near.title = UI.Button(near, "Pick a title", 120)
  near.title:SetHeight(28)
  near.title:SetPoint("BOTTOMRIGHT", -14, 12)
  near.title:SetScript("OnClick", function() ns.ShowTitleChooser() end)
  ns.MeTitleButton = near.title -- (for tests)
  near.titleText = UI.Label(near, "", "Small")
  near.titleText:SetPoint("BOTTOMLEFT", 16, 19)
  near.titleText:SetWordWrap(false)
  P.near = near

  local edit = UI.Button(page.headerBar, "Edit profile", 110)
  edit:SetHeight(28)
  edit:SetPoint("RIGHT")
  edit:SetScript("OnClick", function() if ns.ShowProfileEditor then ns.ShowProfileEditor() end end)
  UI.Tooltip(edit, "Edit profile", "Your spec, role, when you play and your birthday, for the guild to see.")

  -- Laid out for the page's size, and again when the window grows.
  P.w, P.h = UI.PAGE_W, UI.PAGE_H
  page.growth = page.growth or {}
  table.insert(page.growth, function(dw, dh) P.w, P.h = UI.PAGE_W + dw, UI.PAGE_H + dh; P.Layout() end)
  P.Layout()
end

function P.Layout()
  local w, h = P.w, P.h
  local half = math.floor((w - GAP) / 2)
  local ch = h - STRIP_H - GAP
  P.chars:SetSize(half, ch)
  P.near:SetSize(w - half - GAP, ch)
  P.strip.line:SetWidth(w - 420)
  P.chars.empty:ClearAllPoints()
  P.chars.empty:SetPoint("BOTTOMLEFT", 16, 14)
  P.chars.empty:SetWidth(half - 32)
  for _, r in ipairs(P.chars.rows) do r.name:SetWidth(half - 190); r.locks:SetWidth(140) end
  for _, r in ipairs(P.near.rows) do
    r.name:SetWidth(w - half - GAP - 110)
    r.desc:SetWidth(w - half - GAP - 32)
    r.fill:SetWidth(math.max(1, (w - half - GAP - 32) * (r.share or 0)))
  end
  P.near.titleText:SetWidth(w - half - GAP - 160)
  -- Only as many character rows as fit above the note at the bottom.
  local fit = math.max(1, math.floor((ch - 40 - 34) / 44))
  for i, r in ipairs(P.chars.rows) do if i > fit then r:Hide() end end
end

local function gold(copper)
  return ns.TF("%s gold", ns.Number(math.floor((copper or 0) / 10000)))
end

local ROLE = { tank = "Tank", healer = "Healer", dps = "Damage" }

local function Refresh()
  local name = me()
  local m = ns.Member(name) or {}
  local s = P.strip
  local r, g, b = UI.ClassColor(m.classFile or select(2, UnitClass("player")))
  s.swatchFill:SetColor(r or C.accent[1], g or C.accent[2], b or C.accent[3], 1)
  s.initial:SetText((name or "?"):sub(1, 1))
  s.name:SetText(ns.TitledName and ns.TitledName(name) or name)
  s.name:SetTextColor(r or 1, g or 1, b or 1)
  local parts = {}
  local p = ns.MemberProfile(name)
  if p and p.spec ~= "" then parts[#parts + 1] = p.spec end
  local role = ns.MyRaidRole and ns.MyRaidRole()
  if role and ROLE[role] then parts[#parts + 1] = ns.T(ROLE[role]) end
  parts[#parts + 1] = ns.TF("Level %d", m.level or UnitLevel("player") or 0)
  if m.rankName and m.rankName ~= "" then parts[#parts + 1] = m.rankName end
  s.line:SetText(table.concat(parts, "  ·  "))
  local attended, total = ns.Attendance(name)
  s.stats[1].value:SetText(ns.UsesDKP() and tostring(ns.Balance(name)) or "-")
  s.stats[1]:SetShown(ns.UsesDKP())
  s.stats[2].value:SetText(total > 0 and (math.floor(attended / total * 100 + 0.5) .. "%") or "-")
  s.stats[3].value:SetText(tostring(ns.AchievementCount(name)))
  for _, st in ipairs(s.stats) do
    st:SetWidth(math.max(st.label:GetStringWidth(), st.value:GetStringWidth(), 48) + 4)
  end

  local chars = ns.MyCharacters and ns.MyCharacters() or {}
  P.chars.gold:SetText(#chars > 1 and ns.TF("%s in all", gold(ns.MyCharactersGold())) or "")
  for i, row in ipairs(P.chars.rows) do
    local c = chars[i]
    row:SetShown(c ~= nil)
    if c then
      local cr, cg, cb = UI.ClassColor(c.class)
      row.dotFill:SetColor(cr or 0.6, cg or 0.6, cb or 0.6, 1)
      row.name:SetText(c.name)
      row.name:SetTextColor(cr or 1, cg or 1, cb or 1)
      row.sub:SetText(ns.TF("Level %d", c.level or 0) .. (c.realm and c.realm ~= "" and ("  ·  " .. c.realm) or ""))
      row.money:SetText(gold(c.money))
      local n = 0
      for _, reset in pairs(c.lockouts or {}) do if (tonumber(reset) or 0) > GetServerTime() then n = n + 1 end end
      row.locks:SetText(n > 0 and ns.TP(n, "1 raid lockout", "%d raid lockouts", n) or ns.T("No lockouts"))
    end
  end
  P.chars.empty:SetShown(#chars <= 1)

  local nearly = ns.NearlyDone(name, #P.near.rows)
  for i, row in ipairs(P.near.rows) do
    local a = nearly[i]
    row:SetShown(a ~= nil)
    if a then
      local def = ns.Achievement(a.id) or {}
      row.name:SetText(ns.T(a.name))
      row.count:SetText(ns.TF("%d of %d", a.progress, a.goal))
      row.desc:SetText(ns.T(def.desc or ""))
      row.share = a.progress / a.goal
    end
  end
  P.near.empty:SetShown(#nearly == 0)
  local title = ns.TitleOf(name)
  P.near.titleText:SetText(title and ns.TF("Your title: %s", ns.T(title)) or ns.TF("%d of %d titles earned", ns.TitleCount(name), ns.TITLE_TOTAL))
  P.Layout()
end

UI.AddTab({ id = "me", title = "My Character", build = Build, refresh = Refresh,
  heading = function() return ns.T("My Character") end })
