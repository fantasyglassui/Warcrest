--[[
  Warcrest
  A data feed for status bars (Titan Panel, ElvUI, Bazooka, ChocolateBar...):
  the next raid and your DKP, and on hover who's online. Only when one of
  those is installed (they bring LibDataBroker); Warcrest doesn't carry it.
  Click opens Warcrest; right-click signs you up for the next raid.
]]

local _, ns = ...

local feed

local function nextRaid()
  local now = time()
  for _, e in ipairs(ns.RaidEvents and ns.RaidEvents() or {}) do
    if e.start > now - 3600 then return e end
  end
end

local function text()
  local parts = {}
  local e = nextRaid()
  if e then parts[#parts + 1] = e.title .. " " .. ns.Date("%a %H:%M", e.start) end
  if ns.UsesDKP() then
    local b = ns.Balance and ns.Balance(UnitName("player"))
    if b then parts[#parts + 1] = ns.TF("%d DKP", b) end
  end
  return #parts > 0 and table.concat(parts, "  ·  ") or "Warcrest"
end

function ns.BrokerText() return text() end

local function update()
  if feed then feed.text = text() end
end

local function tooltip(tt)
  tt:AddLine("Warcrest")
  local e = nextRaid()
  if e then
    local mine = ns.MySignup and ns.MySignup(e.id)
    tt:AddDoubleLine(e.title, ns.Date("%a %b %d %H:%M", e.start), 1, 1, 1, 1, 1, 1)
    tt:AddLine(mine and mine.status == "accept" and ns.T("You're signed up.") or ns.T("You haven't signed up yet."), 0.7, 0.7, 0.7)
  else
    tt:AddLine(ns.T("No raid is scheduled yet."), 0.7, 0.7, 0.7)
  end
  local online = 0
  for _, m in ipairs(ns.GetRoster and ns.GetRoster() or {}) do if m.online then online = online + 1 end end
  tt:AddLine(" ")
  tt:AddLine(ns.TF("%d guildmates online", online), 1, 1, 1)
  tt:AddLine(" ")
  tt:AddLine(ns.T("Click: open Warcrest. Right-click: sign up for the next raid."), 0.6, 0.6, 0.6, true)
end

ns.OnLoad(function()
  local lib = LibStub and LibStub("LibDataBroker-1.1", true)
  if not lib then return end
  feed = lib:NewDataObject("Warcrest", {
    type = "data source",
    label = "Warcrest",
    text = "Warcrest",
    icon = "Interface\\AddOns\\Warcrest\\Media\\Icon",
    OnClick = function(_, button)
      if button == "RightButton" then
        if Warcrest_SignUpNext then Warcrest_SignUpNext() end
      elseif ns.TogglePanel then
        ns.TogglePanel()
      end
      update()
    end,
    OnTooltipShow = tooltip,
  })
  update()
  C_Timer.NewTicker(60, update)
  ns.OnLedgerChanged(update)
end)
