--[[
  Warcrest
  Search (6.0): one box that finds anything in Warcrest. Ctrl+K while the
  window is open, the search box in its top bar, or /wc find [words].

  It finds pages (by their new and old names), settings, guild members,
  raids, Wanted enemies, tactic cards and achievements. Up and down pick a
  result, Enter opens it, Escape closes. With nothing typed it shows your
  pinned pages (the star by a page's name) and the pages you opened last.

  ns.Search(text) -> { { kind, title, detail, open = function } }, best first.
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local W, ROW_H, MAX_ROWS = 540, 40, 8
local win
local results, selected = {}, 1

local KIND_NAMES = {
  page = "Page", setting = "Setting", member = "Member", raid = "Raid", enemy = "Enemy",
  tactic = "Tactics", achievement = "Achievement", pinned = "Pinned",
}

local function has(text, q) return text and text:lower():find(q, 1, true) ~= nil end

------------------------------------------------------------------------
-- Pins: pages you starred, kept by place and page.
------------------------------------------------------------------------
local function pins()
  ns.db.pins = type(ns.db.pins) == "table" and ns.db.pins or {}
  return ns.db.pins
end

local function pinKey(sectionId, index) return sectionId .. ":" .. index end

function ns.IsPinned(sectionId, index)
  for _, p in ipairs(pins()) do if p == pinKey(sectionId, index) then return true end end
  return false
end

function ns.TogglePin(sectionId, index)
  local list, key = pins(), pinKey(sectionId, index)
  for i, p in ipairs(list) do
    if p == key then table.remove(list, i) return false end
  end
  list[#list + 1] = key
  return true
end

-- Your pinned pages that you can still open: { page }.
function ns.PinnedPages()
  local byKey = {}
  for _, p in ipairs(UI.OpenablePages()) do byKey[pinKey(p.section.id, p.index)] = p end
  local out = {}
  for _, key in ipairs(pins()) do if byKey[key] then out[#out + 1] = byKey[key] end end
  return out
end

local function openPage(p)
  return function() ns.OpenPanel(p.item.tab, p.item.view) end
end

------------------------------------------------------------------------
-- Finding things
------------------------------------------------------------------------
local function tabTitle(id)
  for _, t in ipairs(UI.tabs) do if t.id == id then return t.title end end
end

function ns.Search(text)
  if UI.EnsurePanel then UI.EnsurePanel() end
  local q = strtrim(tostring(text or "")):lower()
  local out = {}
  local function add(kind, title, detail, open)
    -- Best first: a name that starts with what you typed, then one that has it, then the rest.
    local low = tostring(title):lower()
    local score = q ~= "" and (low:sub(1, #q) == q and 3 or low:find(q, 1, true) and 2 or 1) or 0
    out[#out + 1] = { kind = kind, title = title, detail = detail or "", open = open, score = score, n = #out }
  end
  if q == "" then
    for _, p in ipairs(ns.PinnedPages()) do add("pinned", p.title, p.path, openPage(p)) end
    return out
  end
  -- Pages: their names now, the place they're in, and their 5.x names (DKP, Loot, Events...).
  for _, p in ipairs(UI.OpenablePages()) do
    local old = tabTitle(p.item.tab)
    if has(p.title, q) or has(p.path, q) or has(old, q) or has(old and ns.T(old), q) or has(p.item.label, q) then
      add("page", p.title, p.path, openPage(p))
    end
  end
  if #q < 2 then return out end
  -- Settings.
  for i, e in ipairs(ns.SearchSettings and ns.SearchSettings(q) or {}) do
    if i > 4 then break end
    add("setting", ns.T(e.title), ns.T("Settings"), function() ns.OpenPanel("settings", e.view) end)
  end
  -- Guild members (and their notes' first words are not searched: names only).
  local members = 0
  for _, m in ipairs(ns.GetRoster()) do
    local short = ns.Ambiguate(m.name, "short")
    if has(short, q) and members < 5 then
      members = members + 1
      local detail = ns.TF("Level %d", m.level or 0) .. (m.className and ("  ·  " .. m.className) or "")
        .. (m.online and ("  ·  " .. ns.T("online")) or "")
      add("member", short, detail, function() if ns.ShowPlayerCard then ns.ShowPlayerCard(short) end end)
    end
  end
  -- Raids still to come.
  for _, e in ipairs(ns.RaidEvents and ns.RaidEvents() or {}) do
    if e.start > time() - 4 * 3600 and has(e.title, q) then
      local mine = ns.MySignup(e.id)
      add("raid", e.title, ns.Date("%a %b %d, %H:%M", e.start) .. "  ·  "
        .. (mine and ns.T(mine.status == "accept" and "you're in" or mine.status == "tentative" and "you're tentative" or "you can't come")
          or ns.T("you haven't answered")),
        function() ns.OpenPanel("raids"); if ns.SelectRaid then ns.SelectRaid(e.id) end end)
    end
  end
  -- The Wanted list.
  for _, w in ipairs(ns.WantedList and ns.WantedList() or {}) do
    if has(w.name, q) then
      add("enemy", w.name, (w.guild and w.guild ~= "" and ("<" .. w.guild .. ">  ·  ") or "") .. ns.T("on the Wanted list"),
        function() ns.OpenPanel("wanted", "wanted") end)
    end
  end
  -- Tactic cards.
  for _, c in ipairs(ns.TacticCards and ns.TacticCards() or {}) do
    if has(c.boss, q) then
      add("tactic", ns.TF("%s's tactic card", c.boss), ns.T("Raids > Tactics"), function()
        if ns.ShowTacticCard then ns.ShowTacticCard(c.boss) else ns.OpenPanel("tactics") end
      end)
    end
  end
  -- Achievements.
  for i, id in ipairs(ns.FindAchievements and ns.FindAchievements(q) or {}) do
    if i > 4 then break end
    local a = ns.Achievement(id)
    add("achievement", ns.T(a.name), ns.T(a.desc), function() ns.OpenPanel("achievements", a.cat) end)
  end
  table.sort(out, function(x, y)
    if x.score ~= y.score then return x.score > y.score end
    return x.n < y.n
  end)
  return out
end

------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------
local function paint()
  for i, row in ipairs(win.rows) do
    local r = results[i]
    row:SetShown(r ~= nil)
    if r then
      row.kind:SetText(ns.T(KIND_NAMES[r.kind] or ""))
      row.title:SetText(r.title)
      row.detail:SetText(r.detail)
      row.sel:SetShown(i == selected)
      row.enter:SetShown(i == selected)
    end
  end
  local n = math.min(#results, MAX_ROWS)
  local empty = #results == 0
  win.empty:SetShown(empty)
  local text = strtrim(win.box:GetText() or "")
  win.empty:SetText(text == "" and ns.T("Type to search. Star a page (by its name) to keep it here.")
    or ns.TF("Nothing found for \"%s\".", text))
  win:SetHeight(64 + (empty and 34 or n * ROW_H) + 30)
end

local function run()
  results = ns.Search(win.box:GetText())
  selected = 1
  paint()
end

local function openSelected()
  local r = results[selected]
  if not r then return end
  win:Hide()
  r.open()
end

local function build()
  win = CreateFrame("Frame", "WarcrestSearch", UIParent)
  win:SetSize(W, 200)
  win:SetFrameStrata("FULLSCREEN_DIALOG")
  win:EnableMouse(true)
  win:SetClampedToScreen(true)
  UI.Round(win, 12, C.window, 0.98, C.edge)
  tinsert(UISpecialFrames, "WarcrestSearch")

  win.box = CreateFrame("EditBox", nil, win)
  win.box:SetPoint("TOPLEFT", 14, -12)
  win.box:SetPoint("TOPRIGHT", -14, -12)
  win.box:SetHeight(40)
  UI.Round(win.box, 8, C.control, 1, C.edge)
  win.box:SetFontObject(UI.Fonts.Subheading)
  win.box:SetTextInsets(38, 90, 0, 0)
  win.box:SetAutoFocus(false)
  win.box:SetMaxLetters(60)
  if win.box.SetAltArrowKeyMode then win.box:SetAltArrowKeyMode(false) end
  local glass = UI.Icon(win.box, "search", 16, C.muted)
  glass:SetPoint("LEFT", 12, 0)
  local esc = UI.Label(win.box, "Esc to close", "MutedSmall")
  esc:SetPoint("RIGHT", -12, 0)
  win.box:SetScript("OnTextChanged", run)
  win.box:SetScript("OnEscapePressed", function() win:Hide() end)
  win.box:SetScript("OnEnterPressed", openSelected)
  win.box:SetScript("OnArrowPressed", function(_, key)
    local n = math.min(#results, MAX_ROWS)
    if n == 0 then return end
    if key == "UP" then selected = (selected - 2) % n + 1 elseif key == "DOWN" then selected = selected % n + 1 end
    paint()
  end)

  win.rows = {}
  for i = 1, MAX_ROWS do
    local row = CreateFrame("Button", nil, win)
    row:SetHeight(ROW_H - 4)
    row:SetPoint("TOPLEFT", 10, -60 - (i - 1) * ROW_H)
    row:SetPoint("RIGHT", -10, 0)
    row.sel = UI.Round(row, 8, C.accent, 0.12)
    row.sel:Hide()
    UI.Round(row, 8, { 1, 1, 1 }, 0.04, nil, "HIGHLIGHT")
    row.kind = UI.Label(row, "", "MutedSmall")
    row.kind:SetPoint("LEFT", 12, 0)
    row.kind:SetWidth(84)
    row.kind:SetWordWrap(false)
    row.title = UI.Label(row, "", "Subheading")
    row.title:SetPoint("TOPLEFT", 104, -4)
    row.title:SetPoint("RIGHT", -64, 0)
    row.title:SetWordWrap(false)
    row.detail = UI.Label(row, "", "MutedSmall")
    row.detail:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
    row.detail:SetPoint("RIGHT", -64, 0)
    row.detail:SetWordWrap(false)
    row.enter = UI.Label(row, "Enter", "MutedSmall")
    row.enter:SetPoint("RIGHT", -12, 0)
    row:SetScript("OnClick", function() selected = i; openSelected() end)
    row:SetScript("OnEnter", function() selected = i; paint() end)
    win.rows[i] = row
  end
  win.empty = UI.Label(win, "", "Muted")
  win.empty:SetPoint("TOPLEFT", 24, -70)
  win.empty:SetPoint("RIGHT", -24, 0)
  win.hint = UI.Label(win, "Up and down to choose, Enter to open", "MutedSmall")
  win.hint:SetPoint("BOTTOMLEFT", 16, 12)
  win:SetScript("OnShow", function() win.box:SetFocus() end)
  win:SetScript("OnHide", function() win.box:ClearFocus() end)
  win:Hide()
end

function ns.OpenSearch(text)
  if InCombatLockdown() then ns.Say(ns.T("Warcrest can't be opened during combat.")) return end
  if not win then build() end
  local panel = _G.WarcrestPanel
  win:ClearAllPoints()
  if panel and panel:IsShown() then
    win:SetScale(panel:GetScale())
    win:SetPoint("TOP", panel, "TOP", 0, -40)
  else
    win:SetScale(ns.SizeStore and ns.SizeStore().panelScale or 1)
    win:SetPoint("TOP", UIParent, "TOP", 0, -140)
  end
  win:Show()
  win.box:SetText(text or "")
  run()
  return win
end

-- For tests: what Search shows, and pressing a key in its box.
function ns.SearchShown() return results end
function ns.SearchKey(key)
  if key == "ENTER" then openSelected() else win.box:GetScript("OnArrowPressed")(win.box, key) end
end
