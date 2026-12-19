--[[
  Warcrest
  The death recap window (see PvP/DeathRecap.lua).
]]

local _, ns = ...
local UI = ns.UI

local win

local function create()
  local f = UI.Window("WarcrestDeathRecap", 380, 230, "How you died")
  win = f
  f:ClearAllPoints()
  f:SetPoint("TOP", 0, -160)
  f.body = UI.Label(f, "", "GameFontHighlightSmall")
  f.body:SetPoint("TOPLEFT", 16, -38)
  f.body:SetWidth(348)
  f.body:SetJustifyH("LEFT")
  f.body:SetWordWrap(true)
  f.note = UI.EditBox(f, 250, 80)
  f.note:SetHeight(24)
  f.note:SetPoint("BOTTOMLEFT", 16, 48)
  f.note.hint = UI.Label(f.note, "A note on them (only you see it)", "MutedSmall")
  f.note.hint:SetPoint("LEFT", 8, 0)
  f.note:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  local save = UI.Button(f, "Save note", 90)
  save:SetHeight(24)
  save:SetPoint("LEFT", f.note, "RIGHT", 8, 0)
  save:SetScript("OnClick", function()
    if f.killer then ns.SetEnemyNote(f.killer, f.note:GetText()); f.note:ClearFocus() end
  end)
  UI.Tooltip(save, "Your note", "Kept on this computer only. It shows on their name plate and in this window next time.")
  local help = UI.Button(f, "Call for help", 120, "primary")
  help:SetHeight(26)
  help:SetPoint("BOTTOMLEFT", 16, 14)
  help:SetScript("OnClick", function() ns.CallForHelp() end)
  local close = UI.Button(f, "Close", 90)
  close:SetHeight(26)
  close:SetPoint("BOTTOMRIGHT", -16, 14)
  close:SetScript("OnClick", function() f:Hide() end)
  tinsert(UISpecialFrames, "WarcrestDeathRecap")
end

function ns.ShowDeathRecap(r)
  if not win then create() end
  win.killer = r.killer
  win.body:SetText(table.concat(r.lines, "\n"))
  win.note:SetText(ns.EnemyNote(r.killer) or "")
  win:SetHeight(math.max(200, (win.body:GetStringHeight() or 60) + 130))
  win:Show()
end

-- Back on your feet: the recap has done its job.
ns.OnEvent("PLAYER_UNGHOST", function() if win then win:Hide() end end)
