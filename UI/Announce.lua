--[[
  Warcrest
  "Warcrest has a website": shown once per account, a little after logging in,
  to tell everyone about warcrest-addon.com and their guild's own pages.
  Reopen it any time with /warcrest website.

  Add-ons can't open web pages (and Warcrest never goes online), so the link is
  in a box to copy.
]]

local _, ns = ...
local UI = ns.UI

local SITE = "www.warcrest-addon.com"
local win

local function create()
  win = UI.Window("WarcrestAnnounce", 470, 356, ns.T("Warcrest has a website"))

  local heading = UI.Label(win, "Your guild has its own page now", "Title")
  heading:SetPoint("TOPLEFT", 18, -44)
  heading:SetWidth(434)

  local lines = {
    "Raid sign-ups, DKP, loot, the roster and PvP, on your computer or your phone.",
    "Sign up for a raid on the site, in Discord or right here in game: it all lands in one list.",
    "A Discord bot posts each raid with sign-up buttons and reminds people who haven't answered.",
  }
  -- Each line sits under the one before, so wrapped lines (and longer
  -- translations) push the rest down instead of overlapping.
  local above = heading
  for i, text in ipairs(lines) do
    local l = UI.Label(win, text, "Body")
    l:SetPoint("TOPLEFT", above, "BOTTOMLEFT", i == 1 and 14 or 0, i == 1 and -12 or -8)
    l:SetWidth(420)
    local dot = UI.Label(win, "|cffe3ad57·|r", "Title")
    dot:SetPoint("TOPRIGHT", l, "TOPLEFT", -4, 3)
    above = l
  end
  win.officer = UI.Label(win, "Officers: add your guild with /wc export, or let Warcrest Companion upload for you.", "MutedSmall")
  win.officer:SetPoint("TOPLEFT", above, "BOTTOMLEFT", -14, -12)
  win.officer:SetWidth(434)

  local hint = UI.Label(win, "Click the box, press Ctrl+C, then paste it in your browser.", "MutedSmall")
  hint:SetPoint("BOTTOMLEFT", 18, 92)
  hint:SetWidth(434)
  win.box = UI.CopyBox(win, 434, SITE)
  win.box:SetPoint("BOTTOMLEFT", 18, 60)

  win.ok = UI.Button(win, "Got it", 110, "primary")
  win.ok:SetPoint("BOTTOMRIGHT", -18, 16)
  win.ok:SetScript("OnClick", function() win:Hide() end)
  win.export = UI.Button(win, "Get the upload code", 170)
  win.export:SetPoint("RIGHT", win.ok, "LEFT", -8, 0)
  win.export:SetScript("OnClick", function()
    win:Hide()
    if ns.ShowSiteExport then ns.ShowSiteExport() end
  end)
end

function ns.ShowAnnouncement()
  if not win then create() end
  local officer = ns.IsAddonOfficer and ns.IsAddonOfficer() or false
  win.officer:SetShown(officer)
  win.export:SetShown(officer)
  win.box:SetCopyText(SITE)
  win:Show()
  return win
end

-- Once per account: after logging in, when nothing else is in the way (the
-- Updates panel, combat, a dungeon or battleground). Tries for a few minutes.
local function busy()
  if InCombatLockdown() then return true end
  local inInstance = IsInInstance()
  if inInstance then return true end
  local updates = _G.WarcrestUpdates
  return updates and updates:IsShown() or false
end

local function tryShow(triesLeft)
  if ns.db.seenWebsiteNotice then return end
  if busy() then
    if triesLeft > 0 then C_Timer.After(15, function() tryShow(triesLeft - 1) end) end
    return
  end
  ns.db.seenWebsiteNotice = true
  ns.ShowAnnouncement()
end

ns.OnEvent("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
  if not (isLogin or isReload) or ns.db.seenWebsiteNotice then return end
  C_Timer.After(12, function() tryShow(20) end)
end)
