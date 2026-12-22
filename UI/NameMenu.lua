--[[
  Warcrest
  The name menu (6.0): right-click a name almost anywhere in Warcrest for the
  same short menu. A guildmate: Whisper, Invite to group, Player card. An
  enemy: Note (just for you). Lists add their own lines at the end (an
  officer's Remove kill, say).

  ns.NameMenu(owner, name, extras) -- extras: { { label, function } }
]]

local _, ns = ...
local UI = ns.UI

local function whisper(name)
  local target = ns.WhisperName and ns.WhisperName(name) or name
  if not target then ns.Say(ns.TF("%s isn't online.", ns.Ambiguate(name, "short"))) return end
  local util = ChatFrameUtil or {}
  if util.SendTell then util.SendTell(target) return end
  local open = util.OpenChat or ChatFrame_OpenChat
  if open then open("/w " .. target .. " ") end
end

StaticPopupDialogs["WARCREST_NAME_NOTE"] = {
  text = "",
  button1 = OKAY,
  button2 = CANCEL,
  hasEditBox = true,
  maxLetters = 80,
  OnShow = function(self, name)
    local box = self.editBox or self.EditBox
    if box then box:SetText(ns.EnemyNote(name) or "") end
  end,
  OnAccept = function(self, name)
    local box = self.editBox or self.EditBox
    if box and ns.SetEnemyNote then ns.SetEnemyNote(name, box:GetText()) end
    if ns.RefreshPanel then ns.RefreshPanel() end
  end,
  EditBoxOnEnterPressed = function(self)
    local p = self:GetParent()
    StaticPopupDialogs.WARCREST_NAME_NOTE.OnAccept(p, p.data)
    p:Hide()
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

-- The lines for a name: { { label, fn } }.
function ns.NameMenuLines(name, extras)
  local lines = {}
  local short = ns.Ambiguate(name or "", "short")
  if short == "" then return lines end
  local m = ns.Member and ns.Member(short)
  if m and not ns.IsMe(short) then
    if m.online then
      lines[#lines + 1] = { ns.T("Whisper"), function() whisper(short) end }
      lines[#lines + 1] = { ns.T("Invite to group"), function() ns.InviteName(short) end }
    end
    lines[#lines + 1] = { ns.T("Player card"), function() ns.ShowPlayerCard(short) end }
  elseif m then
    lines[#lines + 1] = { ns.T("Player card"), function() ns.ShowPlayerCard(short) end }
  else
    lines[#lines + 1] = { ns.EnemyNote(short) and ns.T("Edit your note") or ns.T("Add a note"), function()
      StaticPopupDialogs.WARCREST_NAME_NOTE.text = ns.TF("Your note on %s (only you see it):", short)
      StaticPopup_Show("WARCREST_NAME_NOTE", nil, nil, short)
    end }
  end
  for _, e in ipairs(extras or {}) do lines[#lines + 1] = e end
  return lines
end

function ns.NameMenu(owner, name, extras)
  local lines = ns.NameMenuLines(name, extras)
  if #lines == 0 then return end
  return UI.PickMenu(owner, lines, function(l) return l[1] end, function(l) l[2]() end)
end
