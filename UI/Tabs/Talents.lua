--[[
  Warcrest
  Guild > Talents: everyone's talent build (from guildmates' Warcrest), the
  guild's builds for each class and role, and how close each build is to the
  guild's. Pick one to copy its import string for the game's talent window.
  Also /warcrest talents.
]]

local _, ns = ...
local UI = ns.UI

local W = UI.PAGE_W
local win
local classFilter -- a class file ("WARRIOR"), or nil for all
local picked      -- the row picked
local role = "dps"
local TAB = { id = "talents", title = "Talents" }

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local ROLE_LABEL = { tank = "Tank", healer = "Healer", dps = "DPS", pvp = "PvP" }

local function className(c)
  local names = LOCALIZED_CLASS_NAMES_MALE
  return (names and names[c]) or (c and (c:sub(1, 1) .. c:sub(2):lower())) or ""
end

local function classOptions()
  local opts = { { "", "All classes" } }
  for _, c in ipairs(CLASSES) do opts[#opts + 1] = { c, className(c) } end
  return opts
end

-- The guild build closest to a member's: (build, points off), or nil.
local function closest(b)
  local best, off
  for _, g in ipairs(ns.GuildBuilds(b.class)) do
    local d = ns.TalentDifference(b.ranks, g.ranks)
    if not off or d < off then best, off = g, d end
  end
  return best, off
end

local function rows()
  local out = {}
  for _, g in ipairs(ns.GuildBuilds(classFilter)) do
    out[#out + 1] = { guild = g, class = g.class, key = "g:" .. g.class .. ":" .. g.role }
  end
  for _, b in ipairs(ns.GuildTalents(classFilter)) do
    out[#out + 1] = { member = b, class = b.class, key = "m:" .. b.name }
  end
  return out
end

local function Build(page)
  win = page
  win.class = UI.Dropdown(page, 200, classOptions(), function(v)
    classFilter = v ~= "" and v or nil
    ns.RefreshTalents()
  end)
  win.class:SetHeight(26)
  win.class:SetPoint("TOPLEFT", 1, 0)
  win.ask = UI.Button(page, "Ask again", 100)
  win.ask:SetHeight(26)
  win.ask:SetPoint("TOPRIGHT", -1, 0)
  win.ask:SetScript("OnClick", function() ns.AskTalents() end)
  UI.Tooltip(win.ask, "Ask again", "Asks guildmates online for their talents (at most once a minute).")

  local box = CreateFrame("Frame", nil, page)
  win.box = box
  box:SetPoint("TOPLEFT", 1, -37)
  box:SetSize(W - 2, 326)
  UI.Card(box, 1)
  local y = UI.TableHeads(box, { { "NAME", 12 }, { "SPEC", 200 }, { "POINTS", 340 }, { "GUILD BUILD", 540 } })
  win.list = UI.List(box, W - 4, 326 + y - 2, 26,
    function(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("LEFT", 12, 0)
      row.name:SetWidth(180)
      row.name:SetWordWrap(false)
      row.spec = UI.Label(row, "", "Small")
      row.spec:SetPoint("LEFT", 200, 0)
      row.spec:SetWidth(130)
      row.spec:SetWordWrap(false)
      row.points = UI.Label(row, "", "Small")
      row.points:SetPoint("LEFT", 340, 0)
      row.points:SetWidth(190)
      row.points:SetWordWrap(false)
      row.diff = UI.Label(row, "", "Small")
      row.diff:SetPoint("LEFT", 540, 0)
      row.diff:SetWidth(W - 560)
      row.diff:SetWordWrap(false)
      UI.RowSelection(row)
      UI.RowLine(row)
      row:SetScript("OnClick", function(self) picked = self.item; ns.RefreshTalents() end)
      UI.Tooltip(row, function()
        local it = row.item
        return it.guild and ns.TF("Guild build: %s", ns.T(ROLE_LABEL[it.guild.role])) or it.member.name
      end, function()
        local it = row.item
        local b = it.guild or it.member
        local lines = { ns.TalentSplitText(b) }
        if it.guild then
          lines[#lines + 1] = ns.TF("%s's build, set by %s.", b.name, ns.Ambiguate(b.by, "short"))
          if (b.note or "") ~= "" then lines[#lines + 1] = "\"" .. b.note .. "\"" end
        else
          lines[#lines + 1] = ns.TF("Updated %s.", ns.AgoWords(b.t or 0))
        end
        lines[#lines + 1] = ns.T("Click to copy it, or (officers) make it a guild build.")
        return table.concat(lines, "\n")
      end)
    end,
    function(row, it)
      local r, g, b = UI.ClassColor(it.class)
      if it.guild then
        row.name:SetText(UI.Code("accent") .. ns.TF("Guild: %s", ns.T(ROLE_LABEL[it.guild.role])) .. "|r")
        row.spec:SetText(className(it.class) .. " · " .. (ns.TalentSpecName(it.guild) or ""))
        row.points:SetText(table.concat(it.guild.split or {}, " / "))
        row.diff:SetText((it.guild.note or "") ~= "" and (UI.Code("muted") .. it.guild.note .. "|r") or "")
      else
        local m = it.member
        local member = ns.Member(m.name)
        row.name:SetText(m.name)
        row.name:SetTextColor(r, g, b)
        row.name:SetAlpha((member == nil or member.online) and 1 or 0.6)
        row.spec:SetText(ns.TalentSpecName(m) or className(m.class))
        row.points:SetText(table.concat(m.split or {}, " / "))
        local gb, off = closest(m)
        if not gb then
          row.diff:SetText(UI.Code("faint") .. "–|r")
        elseif off == 0 then
          row.diff:SetText(UI.Code("good") .. ns.TF("Matches %s", ns.T(ROLE_LABEL[gb.role])) .. "|r")
        else
          row.diff:SetText(UI.Code("warn") .. ns.TP(off, "1 point off %s", "%d points off %s", off, ns.T(ROLE_LABEL[gb.role])) .. "|r")
        end
      end
      if it.guild then row.name:SetTextColor(1, 1, 1) end
      UI.SetRowSelected(row, picked ~= nil and picked.key == it.key)
    end, true)
  win.list.frame:SetPoint("TOPLEFT", box, "TOPLEFT", 0, y - 1)

  win.hint = UI.Label(page, "Builds come from guildmates' Warcrest, read from the game. Pick one to copy it for the game's talent window (Import).", "MutedSmall")
  win.hint:SetPoint("TOPLEFT", 4, -376)
  win.hint:SetWidth(W - 8)
  win.hint:SetWordWrap(true)

  -- The row picked: copy it; officers make it (or stop it being) a guild build.
  local a = CreateFrame("Frame", nil, page)
  win.bar = a
  a:SetPoint("TOPLEFT", 1, -372)
  a:SetSize(W - 2, 48)
  a.what = UI.Label(a, "", "Subheading")
  a.what:SetPoint("TOPLEFT", 0, -2)
  a.what:SetWidth(W - 10)
  a.what:SetWordWrap(false)
  a.copy = UI.Button(a, "Copy build", 120, "primary")
  a.copy:SetHeight(24)
  a.copy:SetPoint("TOPLEFT", 0, -24)
  a.copy:SetScript("OnClick", function()
    local b = picked and (picked.guild or picked.member)
    if b and b.import and ns.ShowRecapCopy then
      ns.ShowRecapCopy(b.import, "Talent build", "Press Ctrl+C, then in the game's talent window click Import and paste it.")
    end
  end)
  a.role = UI.Cycle(a, 110, { { "dps", "DPS" }, { "tank", "Tank" }, { "healer", "Healer" }, { "pvp", "PvP" } }, function(v) role = v end)
  a.role:SetHeight(24)
  a.role:SetPoint("LEFT", a.copy, "RIGHT", 16, 0)
  a.note = UI.EditBox(a, 220, 120)
  a.note:SetHeight(24)
  a.note:SetPoint("LEFT", a.role, "RIGHT", 8, 0)
  a.note.hint = UI.Label(a.note, "Note (optional)", "MutedSmall")
  a.note.hint:SetPoint("LEFT", 8, 0)
  a.note:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  a.set = UI.Button(a, "Make guild build", 150)
  a.set:SetHeight(24)
  a.set:SetPoint("LEFT", a.note, "RIGHT", 8, 0)
  a.set:SetScript("OnClick", function()
    if picked and picked.member and ns.SetGuildBuild(role, picked.member.name, a.note:GetText()) then
      a.note:SetText("")
      ns.Say(ns.TF("%s's build is now the guild's %s build for %s.", picked.member.name, ns.T(ROLE_LABEL[role]),
        className(picked.member.class)))
    end
  end)
  a.remove = UI.Button(a, "Remove guild build", 160)
  a.remove:SetHeight(24)
  a.remove:SetPoint("LEFT", a.copy, "RIGHT", 16, 0)
  a.remove:SetScript("OnClick", function()
    if picked and picked.guild then
      ns.ClearGuildBuild(picked.guild.class, picked.guild.role)
      picked = nil
    end
  end)

  UI.Grow(page, box, 1, 1)
  UI.Grow(page, win.list, 1, 1)
  UI.Follow(page, a, 0, 1)
  UI.Follow(page, win.hint, 0, 1)
end

local function Refresh()
  local list = rows()
  local still
  for _, it in ipairs(list) do if picked and it.key == picked.key then still = it end end
  picked = still
  win.bar:SetShown(picked ~= nil)
  win.hint:SetShown(picked == nil)
  if picked then
    local a = win.bar
    local b = picked.guild or picked.member
    local officer = ns.IsAddonOfficer()
    a.what:SetText((picked.guild and ns.TF("Guild %s build: %s's", ns.T(ROLE_LABEL[picked.guild.role]), b.name) or b.name)
      .. UI.Code("muted") .. "  ·  " .. ns.TalentSplitText(b) .. "|r")
    UI.SetEnabled(a.copy, b.import ~= nil)
    a.role:SetShown(officer and picked.member ~= nil)
    a.note:SetShown(officer and picked.member ~= nil)
    a.set:SetShown(officer and picked.member ~= nil)
    a.remove:SetShown(officer and picked.guild ~= nil)
  end
  win.list:SetEmptyText(ns.T("No builds yet. Guildmates' talents show up here once they log in with Warcrest."))
  win.list:SetItems(list)
end

function ns.RefreshTalents()
  if win and win:IsShown() then Refresh() end
end

local function Subtitle()
  local n = #ns.GuildTalents()
  return ns.TP(n, "1 build", "%d builds", n) .. " · " .. ns.TP(#ns.GuildBuilds(), "1 guild build", "%d guild builds", #ns.GuildBuilds())
end

function ns.ShowTalents()
  ns.OpenPanel("talents")
  ns.AskTalents()
end

TAB.build, TAB.refresh, TAB.subtitle = Build, Refresh, Subtitle
UI.AddTab(TAB)
