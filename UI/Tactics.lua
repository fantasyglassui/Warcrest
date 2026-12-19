--[[
  Warcrest
  The tactic card that pops up when you target a boss, and Raids > Tactics.
]]

local _, ns = ...
local UI = ns.UI

local ROLE_LABEL = { all = "Everyone", tank = "Tanks", healer = "Healers", dps = "Damage" }

------------------------------------------------------------------------
-- The pop-up card
------------------------------------------------------------------------
local card
function ns.ShowTacticCard(boss)
  local lines = ns.TacticLinesFor(boss)
  if not lines or #lines == 0 then return end
  if not card then
    card = UI.Window("WarcrestTacticCard", 340, 150, "Tactics")
    card:ClearAllPoints()
    card:SetPoint("TOP", 0, -180)
    card.body = UI.Label(card, "", "GameFontHighlight")
    card.body:SetPoint("TOPLEFT", 16, -38)
    card.body:SetWidth(308)
    card.body:SetJustifyH("LEFT")
    card.body:SetWordWrap(true)
  end
  local parts = {}
  for _, l in ipairs(lines) do
    parts[#parts + 1] = UI.Code("accent") .. ns.T(ROLE_LABEL[l.role]) .. ":|r " .. l.text
  end
  card.title:SetText(boss)
  card.body:SetText(table.concat(parts, "\n\n"))
  card:SetHeight(math.max(110, (card.body:GetStringHeight() or 40) + 60))
  card:Show()
end

------------------------------------------------------------------------
-- Raids > Tactics
------------------------------------------------------------------------
local P = {}
local LEFT_W = 300
local SIDE_X = LEFT_W + 14
local SIDE_W = 740 - SIDE_X
local INNER = SIDE_W - 28

local function showCard(c)
  P.current = c
  P.head:SetText(c and c.boss or ns.T("Pick a boss"))
  for _, role in ipairs(ns.TACTIC_ROLES) do
    local t = c and c.lines[role]
    P.read[role]:SetText(UI.Code("accent") .. ns.T(ROLE_LABEL[role]) .. ":|r " .. (t or (UI.Code("faint") .. ns.T("nothing yet") .. "|r")))
  end
  if c and ns.IsAddonOfficer() then
    P.boss:SetText(c.boss)
    P.text:SetText(c.lines[P.role.value or "all"] or "")
  end
end

local function Refresh()
  local cards = ns.TacticCards()
  P.list:SetItems(cards)
  if P.current then P.current = ns.TacticCard(P.current.boss) end
  showCard(P.current or cards[1])
  P.form:SetShown(ns.IsAddonOfficer())
end

local function Build(page)
  P.list = UI.List(page, LEFT_W, 410, 40,
    function(row)
      row.name = UI.Label(row, "", "Subheading"); row.name:SetPoint("TOPLEFT", 10, -5); row.name:SetWidth(LEFT_W - 30)
      row.sub = UI.Label(row, "", "MutedSmall"); row.sub:SetPoint("TOPLEFT", 10, -22); row.sub:SetWidth(LEFT_W - 30)
      row:SetScript("OnClick", function(self) showCard(self.item) end)
      UI.RowLine(row)
    end,
    function(row, c)
      row.item = c
      row.name:SetText(c.boss)
      local roles = {}
      for _, r in ipairs(ns.TACTIC_ROLES) do if c.lines[r] then roles[#roles + 1] = ns.T(ROLE_LABEL[r]) end end
      row.sub:SetText(table.concat(roles, ", ") .. "  ·  " .. ns.TF("by %s", c.by))
    end)
  P.list:SetEmptyText(ns.T("No tactic cards yet. Officers write one for each boss, and it pops up when you target the boss."))
  P.list.frame:SetPoint("TOPLEFT", 4, 0)

  local side = UI.Box(page, SIDE_X, 0, SIDE_W, 410)
  P.side = side
  P.head = UI.Label(side, "", "Title")
  P.head:SetPoint("TOPLEFT", 14, -14)
  P.read = {}
  local y = -44
  for _, role in ipairs(ns.TACTIC_ROLES) do
    local l = UI.Label(side, "", "GameFontHighlightSmall")
    l:SetPoint("TOPLEFT", 14, y)
    l:SetWidth(INNER)
    l:SetJustifyH("LEFT")
    l:SetWordWrap(true)
    P.read[role] = l
    y = y - 40
  end

  P.form = CreateFrame("Frame", nil, side)
  P.form:SetPoint("BOTTOMLEFT", 0, 0)
  P.form:SetSize(SIDE_W, 150)
  UI.FieldLabel(P.form, "Write a card (officers)", 14, -4)
  P.boss = UI.EditBox(P.form, INNER - 110, 40)
  P.boss:SetHeight(24)
  P.boss:SetPoint("TOPLEFT", 14, -26)
  local target = UI.Button(P.form, "My target", 100)
  target:SetHeight(24)
  target:SetPoint("LEFT", P.boss, "RIGHT", 10, 0)
  target:SetScript("OnClick", function()
    local n = ns.Usable(UnitName("target"))
    if type(n) == "string" then P.boss:SetText(n) end
  end)
  local roles = {}
  for _, r in ipairs(ns.TACTIC_ROLES) do roles[#roles + 1] = { r, ROLE_LABEL[r] } end
  P.role = UI.Cycle(P.form, INNER, roles, function(v)
    local c = ns.TacticCard(P.boss:GetText())
    P.text:SetText(c and c.lines[v] or "")
  end)
  P.role:SetHeight(24)
  P.role:SetPoint("TOPLEFT", 14, -56)
  P.text = UI.EditBox(P.form, INNER, 150)
  P.text:SetHeight(24)
  P.text:SetPoint("TOPLEFT", 14, -86)
  P.text.hint = UI.Label(P.text, "The line for this role", "MutedSmall")
  P.text.hint:SetPoint("LEFT", 8, 0)
  P.text:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  local save = UI.Button(P.form, "Save", INNER, "primary")
  save:SetHeight(26)
  save:SetPoint("TOPLEFT", 14, -116)
  save:SetScript("OnClick", function()
    if ns.SetTactic(P.boss:GetText(), P.role.value or "all", P.text:GetText()) then
      P.current = { boss = strtrim(P.boss:GetText()) }
    end
  end)
  UI.Tooltip(save, "Save", "One line for the chosen role (150 letters). Empty clears that line.")

  UI.Grow(page, P.list, 0, 1)
  UI.Follow(page, side, 1, 0)
end

UI.AddTab({ id = "tactics", title = "Tactics", build = Build, refresh = Refresh,
  subtitle = function() return "Each boss on one card: pops up when you target it" end })
