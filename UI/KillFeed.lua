--[[
  Warcrest
  The kill feed: a small window with the guild's last ten kills, newest at
  the top, for keeping an eye on the fighting (or showing it on stream).
  /wc feed opens or closes it; it stays where you drag it and comes back
  after a reload if you left it open. It's on the medium strata, so it sits
  under the game's own windows.
]]

local _, ns = ...
local UI = ns.UI

local W, H = 300, 236
local ROWS = 10
local win, ticker, lastStamp

local function stamp()
  local log = ns.db.killLog or {}
  return (ns.HistoryVersion and ns.HistoryVersion() or 0) .. ":" .. #log .. ":" .. (log[1] and log[1].t or 0)
end

-- The last kills, newest first, as lines.
function ns.KillFeedLines(n)
  local out = {}
  for _, k in ipairs(ns.db.killLog or {}) do
    if not ns.KillHidden(k) then
      local who = ns.KillingBlow(k) or "?"
      out[#out + 1] = UI.Code("muted") .. ns.Date("%H:%M", k.t) .. "|r  " .. ns.TF("%s killed %s",
        UI.Code("accent") .. ns.Ambiguate(who, "short") .. "|r", "|cffffffff" .. (k.victim or "?") .. "|r")
      if #out >= (n or ROWS) then break end
    end
  end
  return out
end

local function refresh(force)
  if not (win and win:IsShown()) then return end
  local s = stamp()
  if not force and s == lastStamp then return end
  lastStamp = s
  local lines = ns.KillFeedLines(ROWS)
  for i, fs in ipairs(win.rows) do fs:SetText(lines[i] or "") end
  win.empty:SetShown(#lines == 0)
end

local function build()
  win = UI.Window("WarcrestKillFeed", W, H, ns.T("Guild kills"), true)
  win:SetFrameStrata("MEDIUM")
  win:ClearAllPoints()
  local pos = ns.db.killFeedPos
  if type(pos) == "table" and tonumber(pos[2]) and tonumber(pos[3]) then
    win:SetPoint(pos[1] or "TOPLEFT", UIParent, pos[1] or "TOPLEFT", pos[2], pos[3])
  else
    win:SetPoint("RIGHT", UIParent, "RIGHT", -40, 80)
  end
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, _, x, y = self:GetPoint(1)
    ns.db.killFeedPos = { point, x, y }
  end)
  win.rows = {}
  for i = 1, ROWS do
    local fs = UI.Label(win, "", "Small")
    fs:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 19)
    fs:SetWidth(W - 24)
    fs:SetWordWrap(false)
    win.rows[i] = fs
  end
  win.empty = UI.Label(win, "No guild kills yet.", "MutedSmall")
  win.empty:SetPoint("TOPLEFT", 12, -38)
  win.close:SetScript("OnClick", function() ns.ToggleKillFeed(false) end)
end

-- Open or close the feed (on = true or false; nil switches it).
function ns.ToggleKillFeed(on)
  if not win then build() end
  if on == nil then on = not win:IsShown() end
  ns.db.killFeed = on and true or nil
  if on then
    win:Show()
    refresh(true)
    if not ticker then ticker = C_Timer.NewTicker(2, function() refresh(false) end) end
  else
    win:Hide()
    if ticker then ticker:Cancel(); ticker = nil end
  end
  return win
end

ns.OnLoad(function()
  if ns.db.killFeed then C_Timer.After(3, function() ns.ToggleKillFeed(true) end) end
end)
