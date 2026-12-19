--[[
  Warcrest
  Guild > Bank: what's in the guild bank (from guildmates who opened it with
  Warcrest), asking for an item, the requests, and the whole bank log for
  officers. Also /warcrest bank.
]]

local _, ns = ...
local UI = ns.UI

local W = UI.PAGE_W
local win
local view = "items" -- "items", "needs", "requests" or "log"
local query, logQuery = "", ""
local tabFilter        -- a tab's number, or nil for all
local picked           -- the item row picked: { id, name, n, tab }
local TAB = { id = "bank", title = "Guild bank" }

local OP_TEXT = {
  d = "Deposited %s", w = "Withdrew %s", m = "Moved %s", r = "Repaired for %s", t = "Bought a tab for %s",
}

-- 12345 copper as "1g 23s 45c".
function ns.MoneyText(copper)
  copper = math.floor(tonumber(copper) or 0)
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = UI.Code("accent") .. g .. "g|r" end
  if s > 0 then parts[#parts + 1] = s .. "s" end
  if c > 0 or #parts == 0 then parts[#parts + 1] = c .. "c" end
  return table.concat(parts, " ")
end

local function itemIcon(id)
  local get = C_Item and C_Item.GetItemIconByID
  local ok, icon = pcall(get or function() end, id)
  return ok and icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function tabOptions()
  local opts = { { "", "All tabs" } }
  for _, t in ipairs(ns.BankTabs()) do opts[#opts + 1] = { tostring(t.i), t.name } end
  return opts
end

local function lineText(l)
  local what
  if l.tab == 0 then
    what = ns.TF(OP_TEXT[l.op] or "%s", ns.MoneyText(l.n))
    if l.op == "d" then what = ns.TF("Put in %s", ns.MoneyText(l.n))
    elseif l.op == "w" then what = ns.TF("Took out %s", ns.MoneyText(l.n)) end
  else
    local item = (l.n > 1 and (l.n .. " x ") or "") .. UI.Code("text") .. l.name .. "|r"
    what = ns.TF(OP_TEXT[l.op] or "%s", item)
    what = what .. UI.Code("muted") .. "  ·  " .. ns.BankTabName(l.tab)
      .. (l.to and (" > " .. ns.BankTabName(l.to)) or "") .. "|r"
  end
  return what
end

local function Build(page)
  win = page
  win.view = UI.Segmented(page.headerBar, { { "items", "In the bank" }, { "needs", "Needs" }, { "requests", "Requests" }, { "log", "Log" } },
    function(v) view = v; picked = nil; ns.RefreshPanel() end)
  win.view:SetPoint("RIGHT")
  TAB.view = win.view -- so OpenPanel("bank", "requests") picks the view

  ----------------------------------------------------------------------
  -- In the bank
  ----------------------------------------------------------------------
  win.search = UI.SearchBox(page, 260, "Search items", function(text) query = text; ns.RefreshBank() end)
  win.search:SetPoint("TOPLEFT", 1, 0)
  win.tab = UI.Dropdown(page, 200, tabOptions(), function(v)
    tabFilter = tonumber(v)
    ns.RefreshBank()
  end, "No tabs seen yet")
  win.tab:SetHeight(26)
  win.tab:SetPoint("LEFT", win.search, "RIGHT", 8, 0)
  -- Officers: who sees the tab picked.
  win.who = UI.Cycle(page, 170, { { "", "Seen by: decided by itself" }, { "officers", "Seen by: officers" },
    { "guild", "Seen by: everyone" } }, function(v)
    if tabFilter then ns.SetBankTab(tabFilter, v) end
  end)
  win.who:SetHeight(26)
  win.who:SetPoint("LEFT", win.tab, "RIGHT", 8, 0)
  UI.Tooltip(win.who, "Who sees this tab", "Who Warcrest shows this tab to. Decided by itself: everyone once a guildmate who isn't an officer has looked in it, otherwise officers only. Rank permissions in the game still decide who can take things out.")

  local box = CreateFrame("Frame", nil, page)
  win.itemBox = box
  box:SetPoint("TOPLEFT", 1, -37)
  box:SetSize(W - 2, 326)
  UI.Card(box, 1)
  local y = UI.TableHeads(box, { { "ITEM", 12 }, { "COUNT", 380 }, { "TAB", 460 } })
  win.items = UI.List(box, W - 4, 326 + y - 2, 26,
    function(row)
      row.icon = row:CreateTexture(nil, "ARTWORK")
      row.icon:SetSize(18, 18)
      row.icon:SetPoint("LEFT", 12, 0)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("LEFT", 38, 0)
      row.name:SetWidth(330)
      row.name:SetWordWrap(false)
      row.count = UI.Label(row, "", "Small")
      row.count:SetPoint("LEFT", 380, 0)
      row.tab = UI.Label(row, "", "Small")
      row.tab:SetPoint("LEFT", 460, 0)
      row.tab:SetWidth(W - 480)
      row.tab:SetWordWrap(false)
      UI.RowSelection(row)
      UI.RowLine(row)
      row:SetScript("OnClick", function(self) picked = self.item; ns.RefreshBank() end)
      row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local ok = pcall(GameTooltip.SetItemByID, GameTooltip, self.item.id)
        if not ok then GameTooltip:SetText(self.item.name) end
        GameTooltip:AddLine(ns.T("Click to ask for it."), 0.7, 0.7, 0.7)
        GameTooltip:Show()
      end)
      row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end,
    function(row, it)
      row.icon:SetTexture(itemIcon(it.id))
      row.name:SetText(it.name)
      row.count:SetText(tostring(it.n))
      row.tab:SetText(it.tabName)
      UI.SetRowSelected(row, picked ~= nil and picked.id == it.id and picked.tab == it.tab)
    end, true)
  win.items.frame:SetPoint("TOPLEFT", box, "TOPLEFT", 0, y - 1)

  win.hint = UI.Label(page, "", "MutedSmall")
  win.hint:SetPoint("TOPLEFT", 4, -376)
  win.hint:SetWidth(W - 8)
  win.hint:SetWordWrap(true)

  -- Asking for the item picked.
  local a = CreateFrame("Frame", nil, page)
  win.ask = a
  a:SetPoint("TOPLEFT", 1, -372)
  a:SetSize(W - 2, 48)
  a.what = UI.Label(a, "", "Subheading")
  a.what:SetPoint("TOPLEFT", 0, -2)
  a.what:SetWidth(W - 10)
  a.what:SetWordWrap(false)
  a.label = UI.Label(a, "How many", "Small")
  a.label:SetPoint("TOPLEFT", 0, -28)
  a.n = UI.EditBox(a, 50, 4)
  a.n:SetHeight(24)
  a.n:SetNumeric(true)
  a.n:SetPoint("LEFT", a.label, "RIGHT", 8, 0)
  a.note = UI.EditBox(a, 260, 60)
  a.note:SetHeight(24)
  a.note:SetPoint("LEFT", a.n, "RIGHT", 10, 0)
  a.note.hint = UI.Label(a.note, "What it's for (optional)", "MutedSmall")
  a.note.hint:SetPoint("LEFT", 8, 0)
  a.note:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  a.send = UI.Button(a, "Ask for it", 120, "primary")
  a.send:SetHeight(24)
  a.send:SetPoint("LEFT", a.note, "RIGHT", 10, 0)
  a.send:SetScript("OnClick", function()
    if picked and ns.RequestBankItem(picked.id, tonumber(a.n:GetText()) or 1, a.note:GetText()) then
      a.note:SetText("")
      ns.Say(ns.TF("Asked the guild bank for %s. Officers will see it under Requests.", picked.name))
      picked = nil
      ns.RefreshBank()
    end
  end)

  -- The bank needs (UI/ItemAskViews.lua)
  win.needsBox = ns.BuildBankNeeds(page)

  ----------------------------------------------------------------------
  -- Requests
  ----------------------------------------------------------------------
  local rb = CreateFrame("Frame", nil, page)
  win.reqBox = rb
  rb:SetPoint("TOPLEFT", 1, 0)
  rb:SetSize(W - 2, 364)
  UI.Card(rb, 1)
  local ry = UI.TableHeads(rb, { { "ITEM", 12 }, { "ASKED BY", 270 }, { "STATUS", 420 } })
  win.requests = UI.List(rb, W - 4, 364 + ry - 2, 30,
    function(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("LEFT", 12, 0)
      row.name:SetWidth(250)
      row.name:SetWordWrap(false)
      row.who = UI.Label(row, "", "Small")
      row.who:SetPoint("LEFT", 270, 0)
      row.who:SetWidth(140)
      row.who:SetWordWrap(false)
      row.status = UI.Label(row, "", "Small")
      row.status:SetPoint("LEFT", 420, 0)
      row.status:SetWidth(110)
      row.status:SetWordWrap(false)
      row.b2 = UI.Button(row, "", 76)
      row.b2:SetHeight(22)
      row.b2:SetPoint("RIGHT", -14, 0)
      row.b1 = UI.Button(row, "", 76)
      row.b1:SetHeight(22)
      row.b1:SetPoint("RIGHT", row.b2, "LEFT", -6, 0)
      for _, b in ipairs({ row.b1, row.b2 }) do
        b:SetScript("OnClick", function(self)
          if self.status then ns.AnswerBankRequest(row.item.id, self.status, tonumber(win.dkp:GetText()) or 0) end
        end)
      end
      UI.RowLine(row)
      UI.Tooltip(row, function() return row.item.name end, function()
        local r = row.item
        local lines = { ns.TF("Asked %s", ns.Date("%b %d, %H:%M", r.t)) }
        if r.note ~= "" then lines[#lines + 1] = "\"" .. r.note .. "\"" end
        local have = ns.BankCount(r.item)
        lines[#lines + 1] = ns.TF("In the bank: %d", have)
        if r.dkp > 0 then lines[#lines + 1] = ns.TF("Cost %d DKP", r.dkp) end
        return table.concat(lines, "\n")
      end)
    end,
    function(row, r)
      row.name:SetText((r.n > 1 and (r.n .. " x ") or "") .. r.name)
      row.who:SetText(ns.Ambiguate(r.by, "short"))
      local st = ns.BANK_REQUEST_STATUSES[r.status]
      row.status:SetText("|cff" .. st.color .. ns.T(st.label) .. "|r")
      local acts = {}
      if r.status == "open" then
        if ns.IsAddonOfficer() then acts = { { "Give", "given" }, { "Decline", "declined" } }
        elseif ns.IsMe(r.by) then acts = { { "Cancel", "cancelled" } } end
        if ns.IsMe(r.by) and ns.IsAddonOfficer() then acts = { { "Give", "given" }, { "Cancel", "cancelled" } } end
      end
      local buttons = { row.b1, row.b2 }
      if #acts == 1 then buttons = { row.b2 }; row.b1:Hide() end
      for i, b in ipairs(buttons) do
        local act = acts[i]
        b:SetShown(act ~= nil)
        if act then b:SetText(ns.T(act[1])); b.status = act[2] end
      end
      if #acts == 0 then row.b1:Hide(); row.b2:Hide() end
    end, true)
  win.requests.frame:SetPoint("TOPLEFT", rb, "TOPLEFT", 0, ry - 1)

  local d = CreateFrame("Frame", nil, page)
  win.dkpBar = d
  d:SetPoint("TOPLEFT", 1, -374)
  d:SetSize(W - 2, 26)
  d.label = UI.Label(d, "DKP it costs when you click Give", "Small")
  d.label:SetPoint("LEFT", 0, 0)
  win.dkp = UI.EditBox(d, 60, 5)
  win.dkp:SetHeight(24)
  win.dkp:SetNumeric(true)
  win.dkp:SetText("0")
  win.dkp:SetPoint("LEFT", d.label, "RIGHT", 8, 0)
  d.note = UI.Label(d, "Give it from the bank yourself (mail it or trade it), then click Give.", "MutedSmall")
  d.note:SetPoint("LEFT", win.dkp, "RIGHT", 12, 0)
  d.note:SetPoint("RIGHT", 0, 0)
  d.note:SetWordWrap(true)

  ----------------------------------------------------------------------
  -- Log (officers)
  ----------------------------------------------------------------------
  win.logSearch = UI.SearchBox(page, 260, "Search people or items", function(text) logQuery = text; ns.RefreshBank() end)
  win.logSearch:SetPoint("TOPLEFT", 1, 0)
  local lb = CreateFrame("Frame", nil, page)
  win.logBox = lb
  lb:SetPoint("TOPLEFT", 1, -37)
  lb:SetSize(W - 2, 326)
  UI.Card(lb, 1)
  local ly = UI.TableHeads(lb, { { "WHEN", 12 }, { "WHO", 130 }, { "WHAT", 280 } })
  win.log = UI.List(lb, W - 4, 326 + ly - 2, 24,
    function(row)
      row.when = UI.Label(row, "", "Small")
      row.when:SetPoint("LEFT", 12, 0)
      row.who = UI.Label(row, "", "Subheading")
      row.who:SetPoint("LEFT", 130, 0)
      row.who:SetWidth(140)
      row.who:SetWordWrap(false)
      row.what = UI.Label(row, "", "Small")
      row.what:SetPoint("LEFT", 280, 0)
      row.what:SetWidth(W - 300)
      row.what:SetWordWrap(false)
      UI.RowLine(row)
      UI.Tooltip(row, function() return row.item.who end, function()
        local t = ns.BankTotals()[row.item.who]
        if not t then return "" end
        return ns.TF("Put in %d items, took out %d.", t.put, t.took) .. "\n"
          .. ns.TF("Gold: %s", (t.gold < 0 and "-" or "") .. ns.MoneyText(math.abs(t.gold)))
      end)
    end,
    function(row, l)
      row.when:SetText(ns.Date("%b %d %H:00", l.at))
      local m = ns.Member(l.who)
      row.who:SetText(l.who)
      row.who:SetTextColor(UI.ClassColor(m and m.classFile))
      row.what:SetText(lineText(l))
    end, true)
  win.log.frame:SetPoint("TOPLEFT", lb, "TOPLEFT", 0, ly - 1)
  win.logHint = UI.Label(page, "", "MutedSmall")
  win.logHint:SetPoint("TOPLEFT", 4, -376)
  win.logHint:SetWidth(W - 8)
  win.logHint:SetWordWrap(true)

  UI.Grow(page, box, 1, 1)
  UI.Grow(page, win.items, 1, 1)
  UI.Grow(page, rb, 1, 1)
  UI.Grow(page, win.requests, 1, 1)
  UI.Grow(page, lb, 1, 1)
  UI.Grow(page, win.log, 1, 1)
  UI.Follow(page, a, 0, 1)
  UI.Follow(page, win.hint, 0, 1)
  UI.Follow(page, d, 0, 1)
  UI.Follow(page, win.logHint, 0, 1)
end

local function refreshItems()
  local opts = tabOptions()
  win.tab.options = opts
  local found = false
  for i, o in ipairs(opts) do
    if o[1] == (tabFilter and tostring(tabFilter) or "") then win.tab.index, win.tab.value, found = i, o[1], true end
  end
  if not found then tabFilter, win.tab.index, win.tab.value = nil, 1, "" end
  win.tab:SetText(win.tab.index == 1 and ns.T(opts[1][2]) or opts[win.tab.index][2])

  local officer = ns.IsAddonOfficer()
  win.who:SetShown(officer and tabFilter ~= nil)
  if officer and tabFilter then
    local s = ns.BankTabSetting(tabFilter) or ""
    for i, o in ipairs(win.who.options) do
      if o[1] == s then win.who.index, win.who.value = i, s; win.who:SetText(ns.T(o[2])) end
    end
  end

  local list = ns.BankItems(query, tabFilter)
  local still
  for _, it in ipairs(list) do
    if picked and it.id == picked.id and it.tab == picked.tab then still = it end
  end
  picked = still
  win.ask:SetShown(picked ~= nil)
  win.hint:SetShown(picked == nil)
  if picked then
    win.ask.what:SetText(ns.TF("Ask the guild bank for %s", UI.Code("accent") .. picked.name .. "|r")
      .. UI.Code("muted") .. "  ·  " .. ns.TF("%d in the bank", ns.BankCount(picked.id)) .. "|r")
    if (win.ask.n:GetText() or "") == "" then win.ask.n:SetText("1") end
  end
  local money = ns.BankMoney()
  local tabs = ns.BankTabs()
  local newest
  for _, t in ipairs(tabs) do if not newest or t.t > newest.t then newest = t end end
  local parts = {}
  if money then parts[#parts + 1] = ns.TF("Guild gold: %s", ns.MoneyText(money)) end
  if newest then parts[#parts + 1] = ns.TF("Last looked at %s by %s", ns.AgoWords(newest.t), newest.by) end
  parts[#parts + 1] = ns.T("Open the guild bank with Warcrest to bring this up to date.")
  win.hint:SetText(table.concat(parts, "  ·  "))
  win.items:SetEmptyText(query ~= "" and ns.T("Nothing like that in the bank.")
    or ns.T("Nothing seen yet. When a guildmate with Warcrest opens the guild bank, its tabs show up here."))
  win.items:SetItems(list)
end

local function Refresh()
  win.view:SetValue(view)
  local items, reqs, log = view == "items", view == "requests", view == "log"
  win.search:SetShown(items)
  win.tab:SetShown(items)
  win.who:SetShown(false)
  win.itemBox:SetShown(items)
  win.hint:SetShown(items)
  win.ask:SetShown(false)
  win.reqBox:SetShown(reqs)
  win.dkpBar:SetShown(reqs and ns.IsAddonOfficer())
  win.logSearch:SetShown(log)
  win.logBox:SetShown(log)
  win.logHint:SetShown(log)
  win.needsBox:SetShown(view == "needs")
  if view == "needs" then ns.RefreshBankNeeds(win.needsBox) return end
  if items then refreshItems() return end
  if reqs then
    win.requests:SetEmptyText(ns.IsAddonOfficer() and ns.T("No requests. Guildmates ask for items from In the bank.")
      or ns.T("You haven't asked for anything. Pick an item under In the bank to ask for it."))
    win.requests:SetItems(ns.BankRequests())
    return
  end
  if not ns.IsAddonOfficer() then
    win.log:SetEmptyText(ns.T("The bank log is for officers. In the game, the guild bank's Log tab shows what your rank can see."))
    win.log:SetItems({})
    win.logHint:SetText("")
    return
  end
  win.log:SetEmptyText(logQuery ~= "" and ns.T("Nothing like that in the log.")
    or ns.T("Nothing kept yet. Warcrest keeps the bank log each time an officer opens the guild bank."))
  local rows = ns.BankLog(logQuery)
  win.log:SetItems(rows)
  win.logHint:SetText(ns.TF("%d lines kept. The game shows only the last 25 of each tab; Warcrest keeps them all, each time an officer opens the bank. Hover a name for their totals.", #rows))
end

function ns.RefreshBank()
  if win and win:IsShown() then Refresh() end
end

local function Subtitle()
  local money = ns.BankMoney()
  local waiting = ns.IsAddonOfficer() and ns.BankRequestsWaiting() or 0
  local parts = { ns.TP(#ns.BankTabs(), "1 tab", "%d tabs", #ns.BankTabs()) }
  if money then parts[#parts + 1] = ns.MoneyText(money) end
  if waiting > 0 then parts[#parts + 1] = UI.Code("warn") .. ns.TP(waiting, "1 request waiting", "%d requests waiting", waiting) .. "|r" end
  return table.concat(parts, " · ")
end

-- Opens Guild > Bank; which: "items", "needs", "requests" or "log".
function ns.ShowBank(which)
  if which then view = which end
  ns.OpenPanel("bank", which)
end

TAB.build, TAB.refresh, TAB.subtitle = Build, Refresh, Subtitle
UI.AddTab(TAB)
ns.OnLoad(function() ns.OnLedgerChanged(function() if view ~= "items" then ns.RefreshBank() end end) end)
