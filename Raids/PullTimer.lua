--[[
  Warcrest
  Pull timer: /wc pull 10 counts down to the pull for everyone in the raid
  with Warcrest, in big numbers in the middle of the screen. The raid leader
  or an assistant (or an officer) starts it; it's said once in raid warning
  too, so players without Warcrest see it. /wc pull 0 cancels it.

  Message (raid channel): PT seconds   (0 cancels). Versions before 5.5 ignore it.
]]

local _, ns = ...

local MAX = 60
local display, ticker, pullAt

local function canStart()
  local ok, leader = pcall(UnitIsGroupLeader, "player")
  local ok2, assist = pcall(UnitIsGroupAssistant, "player")
  return (ok and ns.Usable(leader)) or (ok2 and ns.Usable(assist)) or ns.IsAddonOfficer()
end

local function build()
  display = CreateFrame("Frame", "WarcrestPullTimer", UIParent)
  display:SetSize(400, 80)
  display:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
  display:SetFrameStrata("HIGH")
  display.text = ns.UI.Label(display, "", "Display")
  display.text:SetPoint("CENTER")
  display:Hide()
end

local function stop()
  if ticker then ticker:Cancel(); ticker = nil end
  pullAt = nil
  if display then display:Hide() end
end

local function tick()
  if not pullAt then return stop() end
  local left = math.ceil(pullAt - GetTime())
  if left > 0 then
    display.text:SetText(ns.TF("Pull in %d", left))
    if left <= 3 then ns.PlaySoundID("wc:TickTock") end
  elseif left > -2 then
    display.text:SetText(ns.T("Pull!"))
  else
    stop()
  end
end

-- Show the countdown here (every client does this when the message comes).
function ns.ShowPullTimer(seconds)
  seconds = math.floor(tonumber(seconds) or 0)
  if seconds <= 0 then stop() return end
  if not display then build() end
  pullAt = GetTime() + math.min(MAX, seconds)
  display:Show()
  if ticker then ticker:Cancel() end
  ticker = C_Timer.NewTicker(0.25, tick)
  tick()
end

function ns.PullTimeLeft()
  return pullAt and math.max(0, math.ceil(pullAt - GetTime())) or nil
end

-- /wc pull [seconds]: start (10 by default) or cancel (0) the pull timer.
function ns.StartPullTimer(seconds)
  if not ns.InHomeRaid() then ns.Say(ns.T("The pull timer is for raids.")) return false end
  if not canStart() then ns.Say(ns.T("Only the raid leader, an assistant or an officer can start the pull timer.")) return false end
  seconds = math.floor(tonumber(seconds) or 10)
  if seconds < 0 or seconds > MAX then ns.Say(ns.TF("Pick a pull timer between 1 and %d seconds.", MAX)) return false end
  ns.SendRaid("PT", seconds)
  ns.ShowPullTimer(seconds)
  if seconds > 0 then
    ns.SendChat(ns.TF("Pull in %d seconds", seconds), "RAID_WARNING")
  else
    ns.SendChat(ns.T("Pull cancelled"), "RAID_WARNING")
  end
  return true
end

ns.OnMessage("PT", function(p, sender, channel)
  if ns.IsMe(sender) or channel ~= "RAID" then return end
  ns.ShowPullTimer(p[2])
end)
