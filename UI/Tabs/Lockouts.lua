--[[
  Warcrest
  The Raids tab's Lockouts view: who is saved to which raid this week, with
  how many bosses are down. Hover a cell for its lockout ID, when it resets and
  who else is on the same lockout. From what guildmates' addons share.
]]

local _, ns = ...
local UI = ns.UI

local M = {}
UI.Lockouts = M

local W, H = 740, 450
local NAME_W = 190
local COL_W = 64
local MAX_COLS = 8
local raids = {} -- the raid keys shown, in order
local onlineOnly = false

local function cellText(l)
  if not l then return UI.Code("faint") .. "–|r" end
  local done = l.total > 0 and l.done >= l.total
  local text = l.total > 0 and (l.done .. "/" .. l.total) or tostring(l.done)
  return UI.Code(done and "good" or "warn") .. text .. "|r"
end

local function resetIn(t)
  local s = math.max(0, t - time())
  if s >= 86400 then return ns.TF("%d days", math.floor(s / 86400)) end
  return ns.TF("%d h", math.max(1, math.floor(s / 3600)))
end

function M.Build(parent)
  local f = CreateFrame("Frame", nil, parent)
  M.frame = f
  f:SetPoint("TOPLEFT")
  f:SetSize(W, H)

  local card = UI.Box(f, 0, 0, W, H - 44)
  M.card = card
  M.heads = {}
  UI.Label(card, "PLAYER", "Label"):SetPoint("TOPLEFT", 12, -13)
  for i = 1, MAX_COLS do
    local fs = UI.Label(card, "", "Label")
    fs:SetPoint("TOPLEFT", NAME_W + (i - 1) * COL_W, -13)
    fs:SetWidth(COL_W - 6)
    fs:SetWordWrap(false)
    M.heads[i] = fs
  end
  M.list = UI.List(card, W - 24, H - 44 - 40, 24,
    function(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("LEFT", 12, 0)
      row.name:SetWidth(NAME_W - 20)
      row.name:SetWordWrap(false)
      row.cells = {}
      for i = 1, MAX_COLS do
        local cell = CreateFrame("Frame", nil, row)
        cell:SetSize(COL_W - 6, 22)
        cell:SetPoint("LEFT", NAME_W - 12 + (i - 1) * COL_W, 0)
        cell.text = UI.Label(cell, "", "Small")
        cell.text:SetPoint("LEFT", 0, 0)
        cell:EnableMouse(true)
        cell:SetScript("OnEnter", function(self)
          local l = self.lockout
          if not l then return end
          local name = ns.LockoutRaidName(l.key)
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:SetText(name)
          GameTooltip:AddLine(ns.TF("%d of %d bosses down", l.done, l.total), 1, 1, 1)
          GameTooltip:AddLine(ns.TF("Lockout %d · resets in %s", l.id, resetIn(l.reset)), 0.8, 0.8, 0.8)
          local same = ns.SameLockout(l.key, l.id)
          if #same > 1 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(ns.TF("On this lockout: %s", table.concat(same, ", ")), 1, 1, 1, true)
          end
          GameTooltip:Show()
        end)
        cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.cells[i] = cell
      end
      UI.RowLine(row)
      row:SetScript("OnClick", function(self) ns.ShowPlayerCard(self.item.name) end)
    end,
    function(row, r)
      row.name:SetText(r.name)
      row.name:SetTextColor(UI.ClassColor(r.classFile))
      row.name:SetAlpha(r.online and 1 or 0.55)
      for i, cell in ipairs(row.cells) do
        local key = raids[i]
        cell.lockout = key and r.by[key] or nil
        cell.text:SetText(key and cellText(cell.lockout) or "")
        cell:SetShown(key ~= nil)
      end
    end, true)
  M.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -36)

  M.filter = UI.Segmented(f, { { "all", "Everyone" }, { "online", "Online" } }, function(v)
    onlineOnly = v == "online"
    M.Refresh()
  end, 24)
  M.filter:SetPoint("BOTTOMLEFT", 0, 6)
  M.ask = UI.Button(f, "Ask again", 100)
  M.ask:SetHeight(24)
  M.ask:SetPoint("BOTTOMRIGHT", 0, 6)
  M.ask:SetScript("OnClick", function() ns.AskLockouts() end)
  UI.Tooltip(M.ask, "Ask again", "Asks guildmates online for their lockouts (at most once a minute).")
  M.note = UI.Label(f, "", "MutedSmall")
  M.note:SetPoint("LEFT", M.filter, "RIGHT", 12, 0)
  M.note:SetPoint("RIGHT", M.ask, "LEFT", -12, 0)
  M.note:SetWordWrap(true) -- two lines in longer languages
end

function M.Refresh()
  ns.AskLockouts()
  local rows, keys = ns.GuildLockouts()
  raids = {}
  for i = 1, math.min(MAX_COLS, #keys) do raids[i] = keys[i] end
  for i, fs in ipairs(M.heads) do
    local short
    if raids[i] then _, short = ns.LockoutRaidName(raids[i]) end
    fs:SetText(short and short:upper() or "")
  end
  if onlineOnly then
    local keep = {}
    for _, r in ipairs(rows) do if r.online then keep[#keep + 1] = r end end
    rows = keep
  end
  M.list:SetEmptyText("No lockouts shared yet. Guildmates with Warcrest share theirs when they log in.")
  M.list:SetItems(rows)
  M.note:SetText(ns.T("Saved raids from guildmates' Warcrest, kept until they reset. Green: cleared. Hover for the lockout ID."))
end
