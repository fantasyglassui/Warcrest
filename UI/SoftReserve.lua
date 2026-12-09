--[[
  Warcrest
  The soft reserve window (a raid's page > Soft reserve): officers turn it on
  for the raid; members pick their reserves; everyone sees who reserved what,
  items several people reserved first (they roll for them).
]]

local _, ns = ...
local UI = ns.UI
local C = UI.C

local W, H = 560, 470
local win
local eventId

local WHY = {
  off = "Soft reserve isn't on for this raid.",
  locked = "Reserves locked when the raid night started.",
  full = "You've used all your reserves. Remove one first.",
  item = "Put an item in first: Shift-click it into the item box.",
}

local function Refresh()
  if not win or not win:IsShown() then return end
  local e = ns.RaidEvent(eventId)
  if not e then win:Hide() return end
  local sr = ns.SoftReserves(eventId)
  local officer = ns.IsAddonOfficer()
  win.title:SetText(ns.TF("Soft reserve: %s", e.title))
  win.per:SetShown(officer)
  win.per:SetValue(tostring(sr.per))
  -- The status line keeps clear of the officers' switch, which is wider in some languages.
  win.status:SetWidth(W - 32 - (officer and (win.per:GetWidth() + 12) or 0))
  local locked = sr.lockedAt ~= nil
  if sr.per == 0 then
    win.status:SetText(officer and ns.T("Off. Pick how many reserves each player gets to turn it on.")
      or ns.T("Soft reserve isn't on for this raid."))
  elseif locked then
    win.status:SetText(UI.Code("warn") .. ns.TF("Locked: the raid night started %s.", ns.Date("%a %H:%M", sr.lockedAt)) .. "|r")
  else
    win.status:SetText(ns.TP(sr.per, "1 reserve each", "%d reserves each", sr.per) .. "  ·  " .. ns.T("locks when the raid night starts"))
  end

  -- Yours.
  local mine = ns.MySoftReserves(eventId)
  for i, slot in ipairs(win.mine) do
    local r = mine[i]
    slot:SetShown(i <= math.max(sr.per, 1) and sr.per > 0)
    slot.item = r
    slot.text:SetText(r and r.name or (UI.Code("faint") .. ns.T("Free") .. "|r"))
    slot.remove:SetShown(r ~= nil and not locked)
  end
  local open = sr.per > 0 and not locked and #mine < sr.per
  win.item:SetShown(open)
  win.add:SetShown(open)
  win.wish:SetShown(open)
  if open then
    local opts = { { "", ns.T("From your wishlist...") } }
    for _, w in ipairs(ns.Wishes(UnitName("player"))) do
      if not w.won then opts[#opts + 1] = { tostring(w.id), w.name } end
    end
    win.wish.options = opts
    win.wish.value = ""
    win.wish:SetText(opts[1][2])
    UI.SetEnabled(win.wish, #opts > 1)
  end

  -- Everyone's.
  win.list:SetEmptyText(sr.per == 0 and "" or "Nobody has reserved anything yet.")
  win.list:SetItems(sr.items)
  win.count:SetText(#sr.items > 0 and ns.TP(#sr.items, "1 item reserved", "%d items reserved", #sr.items) or "")
  win.post:SetShown(sr.per > 0)
end

local function reserve(item, name)
  local ok, why = ns.SoftReserve(eventId, item, name)
  if not ok then ns.Say(WHY[why] or WHY.item) return end
  win.item:SetText("")
  win.item:ClearFocus()
  Refresh()
end

local function Build()
  win = UI.Window("WarcrestSoftReserve", W, H, ns.T("Soft reserve"))
  win.status = UI.Label(win, "", "Small")
  win.status:SetPoint("TOPLEFT", 16, -42)
  win.status:SetWordWrap(false)
  win.per = UI.Segmented(win, { { "0", "Off" }, { "1", "1 each" }, { "2", "2 each" } }, function(v)
    ns.SetSoftReserve(eventId, tonumber(v))
    C_Timer.After(0.1, Refresh)
  end, 24)
  win.per:SetPoint("TOPRIGHT", -16, -38)
  UI.Tooltip(win.per, "Soft reserve", "Officers: turn soft reserve on for this raid, with how many items each player may reserve.")

  -- Your reserves.
  local yours = UI.Box(win, 15, -72, W - 30, 112)
  UI.Label(yours, "YOUR RESERVES", "Label"):SetPoint("TOPLEFT", 14, -12)
  win.mine = {}
  for i = 1, 2 do
    local slot = CreateFrame("Frame", nil, yours)
    slot:SetSize((W - 30 - 40) / 2, 26)
    slot:SetPoint("TOPLEFT", 14 + (i - 1) * ((W - 30 - 40) / 2 + 12), -32)
    UI.Fill(slot, C.control)
    UI.Border(slot, C.edge[1], C.edge[2], C.edge[3], 1)
    slot.text = UI.Label(slot, "", "Small")
    slot.text:SetPoint("LEFT", 8, 0)
    slot.text:SetPoint("RIGHT", -28, 0)
    slot.text:SetWordWrap(false)
    slot.remove = UI.Button(slot, "", 22)
    slot.remove:SetHeight(20)
    slot.remove:SetPoint("RIGHT", -3, 0)
    UI.Icon(slot.remove, "close", 10, C.muted):SetPoint("CENTER")
    slot.remove:SetScript("OnClick", function()
      if slot.item then ns.SoftUnreserve(eventId, slot.item.id); C_Timer.After(0.1, Refresh) end
    end)
    UI.Tooltip(slot.remove, "Remove", "Take this reserve back (until the raid night starts).")
    win.mine[i] = slot
  end
  win.item = UI.EditBox(yours, 230, 255)
  win.item:SetHeight(26)
  win.item:SetPoint("TOPLEFT", 14, -70)
  win.item.hint = UI.Label(win.item, "Shift-click an item to put it here", "MutedSmall")
  win.item.hint:SetPoint("LEFT", 8, 0)
  win.item:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  win.item:SetScript("OnEnterPressed", function(self) reserve(self:GetText()) end)
  win.add = UI.Button(yours, "Reserve", 80, "primary")
  win.add:SetHeight(26)
  win.add:SetPoint("LEFT", win.item, "RIGHT", 6, 0)
  win.add:SetScript("OnClick", function() reserve(win.item:GetText()) end)
  win.wish = UI.Dropdown(yours, W - 30 - 14 - 230 - 6 - 80 - 6 - 14, { { "", "From your wishlist..." } }, function(v)
    if v == "" then return end
    for _, o in ipairs(win.wish.options) do
      if o[1] == v then reserve(tonumber(v), o[2]) return end
    end
  end)
  win.wish:SetHeight(26)
  win.wish:SetPoint("LEFT", win.add, "RIGHT", 6, 0)

  -- Everyone's.
  local card = UI.Box(win, 15, -194, W - 30, H - 194 - 50)
  local heads = { { "ITEM", 12 }, { "RESERVED BY", 250 } }
  local y = UI.TableHeads(card, heads)
  win.count = UI.Label(card, "", "MutedSmall")
  win.count:SetPoint("TOPRIGHT", -12, -12)
  win.count:SetJustifyH("RIGHT")
  win.list = UI.List(card, W - 54, H - 194 - 50 + y - 2, 24,
    function(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("LEFT", 12, 0)
      row.name:SetWidth(228)
      row.name:SetWordWrap(false)
      row.who = UI.Label(row, "", "Small")
      row.who:SetPoint("LEFT", 250, 0)
      row.who:SetPoint("RIGHT", -8, 0)
      row.who:SetWordWrap(false)
      UI.RowLine(row)
      UI.Tooltip(row, function() return row.item.name end, function()
        local who = row.item.who
        return table.concat(who, ", ") .. (#who > 1 and ("\n\n" .. ns.T("Reserved by more than one: they roll for it.")) or "")
      end)
    end,
    function(row, it)
      row.name:SetText(it.name)
      local who = table.concat(it.who, ", ")
      row.who:SetText(#it.who > 1 and (UI.Code("warn") .. who .. "  ·  " .. ns.T("roll") .. "|r") or who)
    end, true)
  win.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 1)

  win.post = UI.Button(win, "Post to raid", 120)
  win.post:SetHeight(26)
  win.post:SetPoint("BOTTOMRIGHT", -16, 12)
  win.post:SetScript("OnClick", function() ns.PostSoftReserves(eventId) end)
  UI.Tooltip(win.post, "Post to raid", "Puts the list in raid chat, so players without Warcrest see it too.")
  local note = UI.Label(win, "On the night, item tooltips and the loot window say who reserved what.", "MutedSmall")
  note:SetPoint("LEFT", win, "BOTTOMLEFT", 16, 25)
  note:SetWidth(W - 32 - 120 - 16)
  note:SetWordWrap(true) -- two lines in longer languages

  -- Shift-clicking an item puts its link in the box while it has focus.
  hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
    if win.item:HasFocus() and link then win.item:SetText(link) end
  end)
  ns.OnLedgerChanged(function() if win:IsShown() then C_Timer.After(0, Refresh) end end)
end

function ns.ShowSoftReserve(id)
  if not win then Build() end
  eventId = id
  win:Show()
  Refresh()
end

function ns.SoftReserveWindow() return win end
