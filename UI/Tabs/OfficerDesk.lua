--[[
  Warcrest
  Officers > To-do: the officers' shared to-do list on the left, private notes
  on members on the right. Only officers see this tab (and only officers'
  Warcrest ever gets what's on it: see Guild/OfficerDesk.lua).
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate
local UI = ns.UI

local P = {}
local LEFT_W = 400
local SIDE_X = LEFT_W + 14
local SIDE_W = 740 - SIDE_X
local INNER = SIDE_W - 28

local function Refresh()
  P.tasks:SetItems(ns.OfficerTasks())
  P.notes:SetItems(ns.OfficerNotes())
end

local function Build(page)
  -- To-do
  local card = UI.Box(page, 0, 0, LEFT_W, 410, "Officer to-do")
  P.card = card
  P.task = UI.EditBox(card, LEFT_W - 140, 140)
  P.task:SetHeight(26)
  P.task:SetPoint("TOPLEFT", 14, -42)
  P.add = UI.Button(card, "Add", 100, "primary")
  P.add:SetHeight(26)
  P.add:SetPoint("LEFT", P.task, "RIGHT", 8, 0)
  local function add()
    if ns.AddOfficerTask(P.task:GetText()) then P.task:SetText(""); P.task:ClearFocus() end
  end
  P.add:SetScript("OnClick", add)
  P.task:SetScript("OnEnterPressed", add)
  UI.Tooltip(P.add, "Add a task", "Every officer with Warcrest sees it, now or when they next log in. Members never do.")
  P.tasks = UI.List(card, LEFT_W - 16, 410 - 84, 44,
    function(row)
      row.done = UI.CheckBox(row, 16)
      row.done:SetPoint("LEFT", 10, 0)
      row.done:SetScript("OnClick", function(self) ns.SetOfficerTaskDone(self:GetParent().item.id, self:GetChecked()) end)
      row.text = UI.Label(row, "", "Body")
      row.text:SetPoint("TOPLEFT", 36, -6)
      row.text:SetWidth(LEFT_W - 110)
      row.text:SetWordWrap(false)
      row.info = UI.Label(row, "", "MutedSmall")
      row.info:SetPoint("TOPLEFT", 36, -24)
      row.info:SetWidth(LEFT_W - 110)
      row.remove = UI.Button(row, "×", 26)
      row.remove:SetHeight(22)
      row.remove:SetPoint("RIGHT", -8, 0)
      row.remove:SetScript("OnClick", function(self)
        local id = self:GetParent().item.id
        if ns.RemoveOfficerItem(id) and ns.Toast then
          ns.Toast(ns.T("Removed."), function() ns.RestoreOfficerItem(id) end)
        end
      end)
      UI.Tooltip(row.remove, "Remove", "Takes it off everyone's list.")
      UI.RowLine(row)
    end,
    function(row, it)
      row.done:SetChecked(it.done and true or false)
      row.text:SetText(it.done and (UI.Code("faint") .. it.text .. "|r") or it.text)
      row.info:SetText(ns.TF("%s · %s", it.by or "?", ns.AgoShort(it.u or 0)))
    end, true)
  P.tasks:SetEmptyText("Nothing to do. Add a task above.")
  P.tasks.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -76)

  -- Notes on members
  local side = UI.Box(page, SIDE_X, 0, SIDE_W, 410, "Notes on members")
  P.side = side
  UI.FieldLabel(side, "Member", 14, -42)
  P.member = UI.EditBox(side, INNER, 24)
  P.member:SetHeight(24)
  P.member:SetPoint("TOPLEFT", 14, -58)
  UI.FieldLabel(side, "Note (only officers see it)", 14, -90)
  P.note = UI.EditBox(side, INNER, 140)
  P.note:SetHeight(24)
  P.note:SetPoint("TOPLEFT", 14, -106)
  P.save = UI.Button(side, "Save note", INNER, "primary")
  P.save:SetHeight(26)
  P.save:SetPoint("TOPLEFT", 14, -140)
  P.save:SetScript("OnClick", function()
    local m = ns.Member(P.member:GetText())
    if not m then ns.Say(ns.T("That player isn't in the guild.")) return end
    ns.SetOfficerNote(m.name, P.note:GetText())
    P.member:SetText(""); P.note:SetText(""); P.note:ClearFocus()
  end)
  UI.Tooltip(P.save, "Save note", "An empty note removes it. Officers also see it on the player's card.")
  P.notes = UI.List(side, SIDE_W - 16, 410 - 184, 44,
    function(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("TOPLEFT", 10, -6)
      row.name:SetWidth(SIDE_W - 40)
      row.text = UI.Label(row, "", "Small")
      row.text:SetPoint("TOPLEFT", 10, -24)
      row.text:SetWidth(SIDE_W - 40)
      row.text:SetWordWrap(false)
      row:SetScript("OnClick", function(self)
        P.member:SetText(self.item.who); P.note:SetText(self.item.text); P.note:SetFocus()
      end)
      UI.RowLine(row)
    end,
    function(row, it)
      local m = ns.Member(it.who)
      row.name:SetText(it.who .. "  " .. UI.Code("muted") .. ns.TF("by %s", it.by or "?") .. "|r")
      row.name:SetTextColor(UI.ClassColor(m and m.classFile))
      row.text:SetText(it.text)
    end, true)
  P.notes:SetEmptyText("No notes yet.")
  P.notes.frame:SetPoint("TOPLEFT", side, "TOPLEFT", 8, -176)

  UI.Grow(page, P.card, 0, 1)
  UI.Grow(page, P.tasks, 0, 1)
  UI.Grow(page, P.side, 1, 1)
  UI.Grow(page, P.notes, 1, 1)
end

UI.AddTab({ id = "officerdesk", title = "To-do", build = Build, refresh = Refresh, visible = ns.IsAddonOfficer,
  subtitle = function()
    local waiting = ns.NewMembersWithoutRules and ns.NewMembersWithoutRules() or {}
    if #waiting == 0 then return "Officers only: a shared to-do list and notes on members" end
    return ns.TF("New members who haven't accepted the rules: %s", table.concat(waiting, ", "))
  end })
