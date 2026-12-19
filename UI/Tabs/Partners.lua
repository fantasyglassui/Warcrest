--[[
  Warcrest
  Guild > Levelling: guildmates online near your level, to quest and run
  dungeons with. At max level it lists everyone still levelling, so you can
  lend a hand. Whisper or invite with one click; nothing goes in chat.
  While levelling, Ask for an escort calls guildmates at max level to you.
]]

local _, ns = ...
local UI = ns.UI

local P = {}
local W, H = 740, 410

local function Refresh()
  local list, atMax = ns.LevellingPartners()
  P.box.heading:SetText(atMax and "Guildmates levelling now" or "Near your level")
  P.hint:SetText(atMax
    and ns.T("Everyone online who isn't level 60 yet. Same zone first.")
    or ns.TF("Online guildmates within %d levels of you. Same zone first.", ns.PARTNER_RANGE))
  P.list:SetEmptyText(atMax and "Nobody online is levelling right now."
    or "Nobody online is near your level right now. Try again later, or post a group in Guild > Groups.")
  P.list:SetItems(list)
  P.escort:SetShown(not atMax)
  -- A dungeon for you and who's near your level, one click to post it.
  local sug = not atMax and ns.DungeonSuggestion and ns.DungeonSuggestion()
  P.dungeon:SetShown(sug and true or false)
  P.post:SetShown(sug and true or false)
  if sug then
    P.dungeon:SetText(ns.TF("A dungeon for you and %s: %s", table.concat(sug.names, ", "), sug.dungeon))
  end
end

local function Build(page)
  local box = UI.Box(page, 0, 0, W, H, "Near your level")
  P.box = box
  P.hint = UI.Label(box, "", "MutedSmall")
  P.hint:SetPoint("TOPLEFT", 14, -32)
  P.hint:SetWidth(W - 200)
  P.hint:SetWordWrap(false)
  P.escort = UI.Button(box, "Ask for an escort", 150, "primary")
  P.escort:SetHeight(24)
  P.escort:SetPoint("TOPRIGHT", -12, -6)
  P.escort:SetScript("OnClick", function() ns.AskForEscort() end)
  UI.Tooltip(P.escort, "Ask for an escort",
    "Asks guildmates at max level to come and see you through a dangerous zone. They get a banner and a mark on the map. Or type /wc escort.")
  P.dungeon = UI.Label(box, "", "Small")
  P.dungeon:SetPoint("BOTTOMLEFT", 14, 14)
  P.dungeon:SetWidth(W - 220)
  P.dungeon:SetWordWrap(false)
  P.post = UI.Button(box, "Post it in Groups", 170)
  P.post:SetHeight(24)
  P.post:SetPoint("BOTTOMRIGHT", -12, 10)
  P.post:SetScript("OnClick", function()
    if ns.PostDungeonSuggestion() then ns.Say(ns.T("Posted in Guild > Groups.")) end
  end)
  UI.Tooltip(P.post, "Post it in Groups", "Shows it to guildmates with Warcrest in Guild > Groups for an hour. Nothing goes in chat.")
  P.list = UI.List(box, W - 24, H - 100, 44,
    function(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("TOPLEFT", 12, -5)
      row.name:SetWidth(W - 260)
      row.name:SetWordWrap(false)
      row.info = UI.Label(row, "", "MutedSmall")
      row.info:SetPoint("TOPLEFT", 12, -24)
      row.info:SetWidth(W - 260)
      row.info:SetWordWrap(false)
      row.invite = UI.Button(row, "Invite", 86)
      row.invite:SetHeight(24)
      row.invite:SetPoint("RIGHT", -10, 0)
      row.invite:SetScript("OnClick", function(self)
        local it = self:GetParent().item
        if it and ns.InviteName(it.name) then ns.Say(ns.TF("Invited %s to your group.", it.name)) end
      end)
      UI.Tooltip(row.invite, "Invite", "Invites them to your group.")
      row.whisper = UI.Button(row, "Whisper", 96)
      row.whisper:SetHeight(24)
      row.whisper:SetPoint("RIGHT", row.invite, "LEFT", -6, 0)
      row.whisper:SetScript("OnClick", function(self)
        local it = self:GetParent().item
        if it then ChatFrameUtil.SendTell(it.name) end
      end)
      UI.Tooltip(row.whisper, "Whisper", "Starts a whisper to them in chat.")
      row:SetScript("OnClick", function(self)
        if self.item and ns.ShowPlayerCard then ns.ShowPlayerCard(self.item.name) end
      end)
      UI.RowLine(row)
    end,
    function(row, m)
      local r, g, b = UI.ClassColor(m.classFile)
      row.name:SetText(ns.TF("%s, level %d", m.name, m.level))
      row.name:SetTextColor(r, g, b)
      local zone = m.zone ~= "" and m.zone or ns.T("an unknown zone")
      local info = (m.className ~= "" and (m.className .. " · ") or "") .. zone
      if m.sameZone then info = info .. " · " .. UI.Code("good") .. ns.T("in your zone") .. "|r" end
      row.info:SetText(info)
    end, true)
  P.list.frame:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -54)
  UI.Grow(page, P.box, 1, 1)
  UI.Grow(page, P.list, 1, 1)
end

UI.AddTab({ id = "partners", title = "Levelling", build = Build, refresh = Refresh,
  subtitle = function() return "Guildmates to level with" end })
