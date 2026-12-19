--[[
  Warcrest
  The new-member welcome window (Guild/NewMembers.lua): the welcome message,
  the rules with "I accept the rules", the raids coming up, the guild's Discord.
]]

local _, ns = ...
local UI = ns.UI

local W, H = 500, 470
local win

local function create()
  win = UI.Window("WarcrestNewMember", W, H, "")
  local sf = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 18, -44)
  sf:SetPoint("BOTTOMRIGHT", -34, 128)
  UI.SkinScrollBar(sf)
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(W - 56, 10)
  sf:SetScrollChild(content)
  win.body = UI.Label(content, "", "Body")
  win.body:SetPoint("TOPLEFT", 0, 0)
  win.body:SetWidth(W - 56)
  win.body:SetSpacing(4)
  win.content = content

  win.discordLabel = UI.Label(win, "The guild's Discord (click, Ctrl+C, paste in your browser):", "MutedSmall")
  win.discordLabel:SetPoint("BOTTOMLEFT", 18, 102)
  win.discord = UI.CopyBox(win, W - 36, "")
  win.discord:SetPoint("BOTTOMLEFT", 18, 70)

  win.ok = UI.Button(win, "Got it", 110)
  win.ok:SetPoint("BOTTOMRIGHT", -18, 16)
  win.ok:SetScript("OnClick", function() ns.db.newMemberWelcomed = true; win:Hide() end)
  win.accept = UI.Button(win, "I accept the rules", 170, "primary")
  win.accept:SetPoint("RIGHT", win.ok, "LEFT", -8, 0)
  win.accept:SetScript("OnClick", function()
    if ns.AcceptRules() then
      ns.Say(ns.T("Thanks! The officers can see you've accepted the rules."))
      ns.db.newMemberWelcomed = true
      win:Hide()
    end
  end)
end

local H_ = "|cffe3ad57"
function ns.ShowNewMemberWelcome(always)
  if not always and not ns.NeedsNewMemberWelcome() then return nil end
  if not win then create() end
  win.title:SetText(ns.TF("Welcome to %s", ns.GuildName() or ns.T("the guild")))
  local parts = {}
  local welcome, rules, discord = ns.GuildText("welcome"), ns.GuildText("rules"), ns.GuildText("discord")
  if welcome then parts[#parts + 1] = welcome.text end
  if rules then parts[#parts + 1] = H_ .. ns.T("Guild rules") .. "|r\n" .. rules.text end
  local now, raids = time(), {}
  for _, e in ipairs(ns.RaidEvents and ns.RaidEvents() or {}) do
    if e.start > now and #raids < 3 then raids[#raids + 1] = "·  " .. e.title .. "  " .. ns.Date("%a %b %d %H:%M", e.start) end
  end
  if #raids > 0 then
    parts[#parts + 1] = H_ .. ns.T("Raids coming up") .. "|r\n" .. table.concat(raids, "\n") .. "\n"
      .. ns.T("Sign up in Warcrest (Raids), on the guild's website, or with the guild's Discord bot.")
  end
  if #parts == 0 then parts[1] = ns.T("Glad to have you. Warcrest shows the guild's raids, DKP and more: type /wc any time.") end
  win.body:SetText(table.concat(parts, "\n\n"))
  win.content:SetHeight(math.max(10, win.body:GetStringHeight() + 10))
  win.discordLabel:SetShown(discord ~= nil)
  win.discord:SetShown(discord ~= nil)
  if discord then win.discord:SetCopyText(discord.text) end
  local accepted = ns.AcceptedRules(UnitName("player"))
  win.accept:SetShown(rules ~= nil and not accepted)
  win:Show()
  return win
end
