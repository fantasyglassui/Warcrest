--[[
  Warcrest
  The raid check window (Raids > Raid check): each raid member's flask,
  elixirs, food and world buffs, the least prepared first.
]]

local _, ns = ...
local UI = ns.UI

local W, H = 660, 460
local win
local SCHOOL_LABEL

local function yes(on) return on and (UI.Code("good") .. ns.T("Yes") .. "|r") or (UI.Code("bad") .. ns.T("No") .. "|r") end
local function count(n) return n > 0 and (UI.Code("good") .. n .. "|r") or (UI.Code("faint") .. "0|r") end

-- The resistance column: the school this raid needs, against a target you pick.
local AIMS = { { 0, "Any" }, { 50, "50+" }, { 75, "75+" }, { 100, "100+" }, { 150, "150+" }, { 200, "200+" } }
local function school() return ns.db.resistSchool or ns.RaidResistSchool() or "fire" end
local function resistText(r)
  local v = ns.ResistanceOf(r.name, school())
  if v == nil then return UI.Code("faint") .. "?|r" end
  local aim = ns.db.resistAim or 0
  return (aim > 0 and v < aim and UI.Code("bad") or UI.Code("good")) .. v .. "|r"
end

local function Refresh()
  local rows, why = ns.RaidCheck()
  if not rows then
    win.list:SetEmptyText(why == "combat" and "The game hides buffs during combat. Check again after the fight."
      or "Join a raid or a party to check it.")
    win.list:SetItems({})
    win.summary:SetText("")
    return
  end
  local flasks, fed = 0, 0
  for _, r in ipairs(rows) do
    if r.flask then flasks = flasks + 1 end
    if r.food then fed = fed + 1 end
  end
  local short, aim = 0, ns.db.resistAim or 0
  if aim > 0 then
    for _, r in ipairs(rows) do
      local v = ns.ResistanceOf(r.name, school())
      if v and v < aim then short = short + 1 end
    end
  end
  win.summary:SetText(ns.TF("%d members · %d with a flask · %d fed", #rows, flasks, fed)
    .. (aim > 0 and ("  ·  " .. ns.TF("%d under the resistance target", short)) or ""))
  win.school:SetText(ns.T(SCHOOL_LABEL[school()]))
  win.list:SetEmptyText("Nobody in the group.")
  win.list:SetItems(rows)
end

SCHOOL_LABEL = { fire = "Fire", nature = "Nature", frost = "Frost", shadow = "Shadow", arcane = "Arcane" }

local function Build()
  win = UI.Window("WarcrestRaidCheck", W, H, ns.T("Raid check"))
  win.summary = UI.Label(win, "", "Small")
  win.summary:SetPoint("TOPLEFT", 16, -42)
  local again = UI.Button(win, "Check again", 120)
  again:SetHeight(24)
  again:SetPoint("TOPRIGHT", -16, -38)
  again:SetScript("OnClick", function() ns.AskResistances(); Refresh() end)
  -- Which resistance to show, and the target.
  win.aim = UI.Cycle(win, 70, AIMS, function(v) ns.db.resistAim = v; Refresh() end)
  win.aim:SetHeight(24)
  win.aim:SetPoint("RIGHT", again, "LEFT", -8, 0)
  UI.Tooltip(win.aim, "Resistance target", "Members under it show in red. Only you see it.")
  local schools = {}
  for _, s in ipairs(ns.RESIST_SCHOOLS) do schools[#schools + 1] = { s[1], SCHOOL_LABEL[s[1]] } end
  win.school = UI.Cycle(win, 80, schools, function(v) ns.db.resistSchool = v; Refresh() end)
  win.school:SetHeight(24)
  win.school:SetPoint("RIGHT", win.aim, "LEFT", -6, 0)
  UI.Tooltip(win.school, "Resistance", "Which resistance to show. It starts on the one the raid needs (fire for Molten Core, nature for Ahn'Qiraj, frost for Naxxramas).")

  local card = UI.Box(win, 15, -72, W - 30, H - 110)
  local heads = { { "MEMBER", 12 }, { "FLASK", 200 }, { "ELIXIRS", 280 }, { "FOOD", 370 }, { "WORLD BUFFS", 430 }, { "RESIST", 540 } }
  local y = UI.TableHeads(card, heads)
  win.list = UI.List(card, W - 54, H - 110 + y - 2, 24,
    function(row)
      row.cols = {}
      for i, h in ipairs(heads) do
        local fs = UI.Label(row, "", i == 1 and "Subheading" or "Small")
        fs:SetPoint("LEFT", h[2], 0)
        fs:SetWidth(i == 1 and 180 or 70)
        fs:SetWordWrap(false)
        row.cols[i] = fs
      end
      UI.RowLine(row)
    end,
    function(row, r)
      row.cols[1]:SetText(r.name)
      row.cols[1]:SetTextColor(UI.ClassColor(r.classFile))
      row.cols[1]:SetAlpha(r.here and 1 or 0.5)
      row.cols[2]:SetText(yes(r.flask))
      row.cols[3]:SetText(count(r.elixirs))
      row.cols[4]:SetText(yes(r.food))
      row.cols[5]:SetText(count(r.world))
      row.cols[6]:SetText(resistText(r))
    end, true)
  win.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 1)
  local note = UI.Label(win, "Buffs are read from the game, so everyone shows. Resistances come from each member's Warcrest (? when they don't have it). Not during combat.", "MutedSmall")
  note:SetPoint("BOTTOMLEFT", 16, 14)
  note:SetWidth(W - 32)
end

function ns.ShowRaidCheck()
  if not win then Build() end
  ns.AskResistances()
  Refresh()
  win:Show()
end

function ns.RaidCheckWindow() return win end

ns.RefreshRaidCheck = function() if win and win:IsShown() then Refresh() end end
