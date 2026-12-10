--[[
  Warcrest
  The guild bank (Guild > Bank): see what's in it from anywhere, ask for an
  item, and keep the whole bank log, not just the game's last 25 lines a tab.

  What's in each tab: whoever opens the guild bank with Warcrest reads the tabs
  they can see and tells the guild (plain messages BT, not the shared record).
  The newest look at each tab counts. Tabs only officers have seen (or that
  officers marked "officers only") go to officers only, on the officer channel.
  At login Warcrest asks (BTQ) and guildmates with a newer look answer.

  The log: when an officer opens the bank, Warcrest reads the game's log of
  each tab and of the gold and keeps every line (kind GL, officers only, so
  nobody can make up a withdrawal). The game only says how long ago something
  happened (in hours), so a line is matched to one already kept when it's the
  same thing, by the same person, within an hour.

  Requests: IR { item, name, n, note } asks for an item (anyone, in their own
  name); IU { ref, status, dkp } is a change: "given" or "declined" by an
  officer (with the DKP it cost, if any), "cancelled" by whoever asked.
  GH { tab, state }: officers set a tab to "officers", "guild" or "" (auto).
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local PART = 180          -- characters of item list in one message
local KEEP_REQUESTS = 30  -- days a request stays listed once answered
local NOTE_MAX = 60
local MAX_TABS = 8
local MONEY_TAB = 0

ns.BANK_REQUEST_STATUSES = {
  open      = { label = "Waiting",   color = "ffd200" },
  given     = { label = "Given",     color = "5ed36b" },
  declined  = { label = "Declined",  color = "8a8a8a" },
  cancelled = { label = "Cancelled", color = "8a8a8a" },
}

------------------------------------------------------------------------
-- Stored: ns.db.bank = { tabs = { [i] = { name, icon, t, by, items = { [id] = n }, officers } },
--   money, moneyT, moneyBy, public = { [i] = true } }
------------------------------------------------------------------------
local function store()
  if type(ns.db.bank) ~= "table" then ns.db.bank = {} end
  local b = ns.db.bank
  if type(b.tabs) ~= "table" then b.tabs = {} end
  if type(b.public) ~= "table" then b.public = {} end
  return b
end

-- The officers' choice for a tab: "officers", "guild" or nil (decided by itself).
local function tabSetting(i)
  local state
  for _, e in ipairs(ns.LedgerEntries("GH")) do
    if tonumber(e.tab) == i then state = e.state end
  end
  if state == "officers" or state == "guild" then return state end
end
ns.BankTabSetting = tabSetting

-- Officers only? Unless officers say, a tab is for everyone once a guildmate
-- who isn't an officer has looked in it (so the game lets members see it).
function ns.BankTabOfficersOnly(i)
  local s = tabSetting(i)
  if s then return s == "officers" end
  return not store().public[i]
end

function ns.SetBankTab(i, state)
  if not ns.IsAddonOfficer() then return end
  if state ~= "officers" and state ~= "guild" then state = "" end
  local e = ns.LedgerAdd("GH", { tab = tostring(i), state = state })
  -- Now for everyone: send it to the guild (it only went to officers before).
  if e and not ns.BankTabOfficersOnly(i) then C_Timer.After(1, function() ns.ShareBankTab(i) end) end
  return e
end

local function canSee(i)
  return ns.IsAddonOfficer() or not ns.BankTabOfficersOnly(i)
end

------------------------------------------------------------------------
-- Sharing what's in a tab
------------------------------------------------------------------------
local function itemText(items)
  local ids = {}
  for id in pairs(items) do ids[#ids + 1] = id end
  table.sort(ids)
  local parts = {}
  for _, id in ipairs(ids) do parts[#parts + 1] = id .. ":" .. items[id] end
  return table.concat(parts, ";")
end

-- The messages for one tab: BT, tab, t, part, parts, name, icon, items.
local function messages(i, tab)
  local text = itemText(tab.items or {})
  local chunks = {}
  while #text > PART do
    local cut = text:sub(1, PART):match(".*();") or PART + 1
    chunks[#chunks + 1] = text:sub(1, cut - 1)
    text = text:sub(cut + 1)
  end
  chunks[#chunks + 1] = text
  local out = {}
  for p, chunk in ipairs(chunks) do
    out[#out + 1] = { "BT", i, tab.t, p, #chunks, (tab.name or ""):gsub("[;:]", " "), tab.icon or "", chunk }
  end
  return out
end

local function sendTab(i, to)
  local tab = store().tabs[i]
  if not tab then return end
  local officers = ns.BankTabOfficersOnly(i)
  for _, m in ipairs(messages(i, tab)) do
    if to then ns.QueueTo(to, unpack(m))
    elseif officers then ns.SendOfficers(unpack(m))
    else ns.Send(unpack(m)) end
  end
end

function ns.ShareBankTab(i) sendTab(i) end

local incoming = {} -- sender key .. tab -> { t, parts = {} }

local function heardTab(p, sender)
  local i, t, part, parts = tonumber(p[2]), tonumber(p[3]), tonumber(p[4]), tonumber(p[5])
  if not i or i < 1 or i > MAX_TABS or not t or not part or not parts or parts < 1 or parts > 20
      or part < 1 or part > parts or t > GetServerTime() + 300 then return end
  if ns.RankOf(sender) == nil then return end
  local key = ns.Key(sender) .. "#" .. i
  local got = incoming[key]
  if not got or got.t ~= t then got = { t = t, parts = {} }; incoming[key] = got end
  got.parts[part] = p[8] or ""
  got.name, got.icon = p[6] or "", p[7] or ""
  for n = 1, parts do if not got.parts[n] then return end end
  incoming[key] = nil
  local items = {}
  for id, n in table.concat(got.parts, ";"):gmatch("(%d+):(%d+)") do items[tonumber(id)] = tonumber(n) end
  local b = store()
  if not ns.IsOfficerName(sender) then b.public[i] = true end
  local have = b.tabs[i]
  if have and have.t >= t then return end
  b.tabs[i] = { name = got.name, icon = got.icon, t = t, by = Ambiguate(sender, "short"), items = items }
  ns.RefreshPanel()
end

ns.OnMessage("BT", heardTab)

-- Gold: BM, copper, t.
ns.OnMessage("BM", function(p, sender)
  local copper, t = tonumber(p[2]), tonumber(p[3])
  if not copper or not t or ns.RankOf(sender) == nil or t > GetServerTime() + 300 then return end
  local b = store()
  if (b.moneyT or 0) >= t then return end
  b.money, b.moneyT, b.moneyBy = copper, t, Ambiguate(sender, "short")
  ns.RefreshPanel()
end)

-- BTQ, "i:t,i:t": the looks you have. Guildmates with newer ones answer.
local function stamps()
  local parts = {}
  for i, tab in pairs(store().tabs) do parts[#parts + 1] = i .. ":" .. (tab.t or 0) end
  return table.concat(parts, ",") .. "/" .. (store().moneyT or 0)
end

ns.OnMessage("BTQ", function(p, sender)
  if ns.IsMe(sender) or ns.RankOf(sender) == nil then return end
  local tabsText, moneyT = tostring(p[2] or ""):match("^(.-)/(%d*)$")
  local theirs = {}
  for i, t in tostring(tabsText or ""):gmatch("(%d+):(%d+)") do theirs[tonumber(i)] = tonumber(t) end
  local officer = ns.IsOfficerName(sender)
  local b = store()
  local send = {}
  for i, tab in pairs(b.tabs) do
    if (tab.t or 0) > (theirs[i] or 0) and (officer or not ns.BankTabOfficersOnly(i)) then send[#send + 1] = i end
  end
  local money = (b.moneyT or 0) > (tonumber(moneyT) or 0)
  if #send == 0 and not money then return end
  -- A little later, and only if nobody else has answered by then.
  C_Timer.After(2 + math.random() * 10, function()
    for _, i in ipairs(send) do sendTab(i, sender) end
    if money then ns.QueueTo(sender, "BM", b.money, b.moneyT) end
  end)
end)

local lastAsk = 0
function ns.AskBank()
  if GetServerTime() - lastAsk < 60 then return end
  lastAsk = GetServerTime()
  ns.Send("BTQ", stamps())
end

------------------------------------------------------------------------
-- Reading the bank when it's open
------------------------------------------------------------------------
local function numTabs() return GetNumGuildBankTabs and GetNumGuildBankTabs() or 0 end

local function readTab(i)
  local name, icon, viewable = GetGuildBankTabInfo(i)
  if not viewable then return end
  local items = {}
  for slot = 1, 98 do
    local link = GetGuildBankItemLink(i, slot)
    local id = tonumber((ns.ItemID(link)))
    if id then
      local _, count = GetGuildBankItemInfo(i, slot)
      items[id] = (items[id] or 0) + math.max(1, tonumber(count) or 1)
    end
  end
  local b = store()
  if not ns.IsAddonOfficer() then b.public[i] = true end
  b.tabs[i] = { name = name or "", icon = icon and tostring(icon) or "", t = GetServerTime(),
    by = UnitName("player"), items = items }
  sendTab(i)
end

-- How long ago, as the log gives it, to a time (rounded down to the hour).
local function whenAgo(years, months, days, hours)
  local ago = ((((tonumber(years) or 0) * 12 + (tonumber(months) or 0)) * 30 + (tonumber(days) or 0)) * 24
    + (tonumber(hours) or 0)) * 3600
  return math.floor((GetServerTime() - ago) / 3600)
end

local OPS = { deposit = "d", withdraw = "w", move = "m", repair = "r", buyTab = "t", withdrawForTab = "t" }

-- One line of the log: op,who,item,n,hour,occ,to
local function lineText(l)
  return table.concat({ l.op, (l.who:gsub("[,;]", " ")), l.item, l.n, l.at, l.occ, l.to or "" }, ",")
end

local function parseLines(text)
  local out = {}
  for line in tostring(text or ""):gmatch("[^;]+") do
    local op, who, item, n, at, occ, to = line:match("^(%a),([^,]*),(%d*),(%d*),(%d+),(%d+),(%d*)$")
    if op then
      out[#out + 1] = { op = op, who = who, item = tonumber(item) or 0, n = tonumber(n) or 0, at = tonumber(at),
        occ = tonumber(occ), to = tonumber(to) }
    end
  end
  return out
end

-- The log Warcrest keeps: every line, oldest first, each once.
local logCache, logStamp
local function sameEvent(a, b, tab)
  return a.tab == tab and a.op == b.op and a.who == b.who and a.item == b.item and a.n == b.n
    and a.occ == b.occ and math.abs(a.at - b.at) <= 1
end

local function buildLog()
  local stamp = ns.LedgerStamp("GL")
  if logCache and logStamp == stamp then return logCache end
  logCache, logStamp = {}, stamp
  local byKey = {} -- tab|op|who|item|n|occ -> lines kept
  for _, e in ipairs(ns.LedgerEntries("GL")) do
    local tab = tonumber(e.tab) or -1
    for _, l in ipairs(parseLines(e.lines)) do
      local k = table.concat({ tab, l.op, l.who, l.item, l.n, l.occ }, "|")
      local found = false
      for _, other in ipairs(byKey[k] or {}) do
        if sameEvent(other, l, tab) then found = true break end
      end
      if not found then
        l.tab = tab
        byKey[k] = byKey[k] or {}
        table.insert(byKey[k], l)
        logCache[#logCache + 1] = l
      end
    end
  end
  table.sort(logCache, function(a, b)
    if a.at ~= b.at then return a.at < b.at end
    if a.tab ~= b.tab then return a.tab < b.tab end
    return a.occ < b.occ
  end)
  return logCache
end

-- The game's log of one tab (or MONEY_TAB for gold), as lines; occ counts
-- the same thing done more than once in the same hour.
local function readLog(tab)
  local lines, seen = {}, {}
  local function add(op, who, item, n, at, to)
    if not op or not who or who == "" then return end
    who = Ambiguate(who, "short")
    local k = table.concat({ op, who, item, n, at }, "|")
    seen[k] = (seen[k] or 0) + 1
    lines[#lines + 1] = { op = op, who = who, item = item, n = n, at = at, occ = seen[k], to = to }
  end
  if tab == MONEY_TAB then
    for i = 1, GetNumGuildBankMoneyTransactions() or 0 do
      local kind, who, amount, y, m, d, h = GetGuildBankMoneyTransaction(i)
      add(OPS[kind], who, 0, tonumber(amount) or 0, whenAgo(y, m, d, h))
    end
  else
    for i = 1, GetNumGuildBankTransactions(tab) or 0 do
      local kind, who, link, count, tab1, tab2, y, m, d, h = GetGuildBankTransaction(tab, i)
      local op = OPS[kind]
      if op ~= "r" and op ~= "t" then
        add(op, who, tonumber((ns.ItemID(link))) or 0, tonumber(count) or 1, whenAgo(y, m, d, h),
          op == "m" and (tonumber(tab2) or nil) or nil)
        if op == "m" and tab1 ~= tab then lines[#lines] = nil end -- a move is kept under the tab it left
      end
    end
  end
  return lines
end

-- Keep the lines not kept yet, a few to an entry.
local function keepLog(tab, lines)
  local have = buildLog()
  local new = {}
  for _, l in ipairs(lines) do
    local found = false
    for _, h in ipairs(have) do
      if sameEvent(h, l, tab) then found = true break end
    end
    if not found then new[#new + 1] = lineText(l) end
  end
  local batch = {}
  local function flush()
    if #batch > 0 then ns.LedgerAdd("GL", { tab = tostring(tab), lines = table.concat(batch, ";") }) end
    batch = {}
  end
  local size = 0
  for _, text in ipairs(new) do
    if size + #text > 200 then flush(); size = 0 end
    batch[#batch + 1] = text
    size = size + #text + 1
  end
  flush()
  return #new
end
ns.KeepBankLog = keepLog -- for tests

local scanning
local function scan()
  if scanning then return end
  scanning = true
  local n = numTabs()
  local officer = ns.IsAddonOfficer()
  local i = 0
  local function step()
    i = i + 1
    if i > n then
      if officer then
        QueryGuildBankLog(MAX_GUILDBANK_TABS and MAX_GUILDBANK_TABS + 1 or 9)
        C_Timer.After(1.5, function()
          ns.SafeCall("bank log", function() keepLog(MONEY_TAB, readLog(MONEY_TAB)) end)
          scanning = nil
        end)
      else
        scanning = nil
      end
      return
    end
    local _, _, viewable = GetGuildBankTabInfo(i)
    if not viewable then return step() end
    QueryGuildBankTab(i)
    if officer then QueryGuildBankLog(i) end
    C_Timer.After(1.5, function()
      ns.SafeCall("bank tab", function()
        readTab(i)
        if officer then keepLog(i, readLog(i)) end
      end)
      step()
    end)
  end
  local money = GetGuildBankMoney and GetGuildBankMoney()
  if money then
    local b = store()
    b.money, b.moneyT, b.moneyBy = money, GetServerTime(), UnitName("player")
    ns.Send("BM", money, b.moneyT)
  end
  step()
end

local openedAt = 0
local function opened()
  if GetTime() - openedAt < 5 then return end
  openedAt = GetTime()
  C_Timer.After(0.5, scan)
end
ns.OnEvent("GUILDBANKFRAME_OPENED", opened)
ns.OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind)
  local banker = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker or 10
  if kind == banker then opened() end
end)
ns.OnEvent("GUILDBANK_UPDATE_MONEY", function()
  if GetServerTime() - (store().moneyT or 0) < 2 then return end
  local money = GetGuildBankMoney and GetGuildBankMoney()
  if not money or GetTime() - openedAt > 600 then return end
  local b = store()
  b.money, b.moneyT, b.moneyBy = money, GetServerTime(), UnitName("player")
  ns.Send("BM", money, b.moneyT)
end)

table.insert(ns.OnGuildReady, function() C_Timer.After(20, ns.AskBank) end)

------------------------------------------------------------------------
-- Reading it all
------------------------------------------------------------------------
-- A tab's name, as last seen ("Tab 3" if never seen).
function ns.BankTabName(i)
  local tab = store().tabs[i]
  if tab and (tab.name or "") ~= "" then return tab.name end
  return ns.TF("Tab %d", i)
end

local function itemName(id)
  local name = ns.GetItemInfo(id)
  return name or ("#" .. id)
end
ns.BankItemName = itemName

-- The tabs you can see: { i, name, icon, t, by, count (stacks of items) }.
function ns.BankTabs()
  local out = {}
  for i, tab in pairs(store().tabs) do
    if canSee(i) then
      local count = 0
      for _ in pairs(tab.items or {}) do count = count + 1 end
      out[#out + 1] = { i = i, name = tab.name ~= "" and tab.name or ns.TF("Tab %d", i), icon = tab.icon,
        t = tab.t, by = tab.by, count = count, officers = ns.BankTabOfficersOnly(i) }
    end
  end
  table.sort(out, function(a, b) return a.i < b.i end)
  return out
end

-- The items, one row per item and tab: { id, name, n, tab, tabName }; query
-- matches the item's name, tab: just that tab.
function ns.BankItems(query, tab)
  query = (query or ""):lower()
  local out = {}
  for _, info in ipairs(ns.BankTabs()) do
    if not tab or tab == info.i then
      for id, n in pairs(store().tabs[info.i].items or {}) do
        local name = itemName(id)
        if query == "" or name:lower():find(query, 1, true) then
          out[#out + 1] = { id = id, name = name, n = n, tab = info.i, tabName = info.name }
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.tab < b.tab
  end)
  return out
end

-- How many of an item the bank holds (in the tabs you can see).
function ns.BankCount(id)
  id = tonumber(id)
  local n = 0
  for _, info in ipairs(ns.BankTabs()) do n = n + ((store().tabs[info.i].items or {})[id] or 0) end
  return n
end

function ns.BankMoney()
  local b = store()
  return b.money, b.moneyT, b.moneyBy
end

-- The kept log, newest first: { tab, op, who, item, n, at (a time), to }; query
-- matches the person or the item. Officers only.
function ns.BankLog(query)
  if not ns.IsAddonOfficer() then return {} end
  query = (query or ""):lower()
  local out = {}
  local log = buildLog()
  for k = #log, 1, -1 do
    local l = log[k]
    local nameText = l.item > 0 and itemName(l.item) or ""
    if query == "" or l.who:lower():find(query, 1, true) or nameText:lower():find(query, 1, true) then
      out[#out + 1] = { tab = l.tab, op = l.op, who = l.who, item = l.item, name = nameText, n = l.n,
        at = l.at * 3600, to = l.to }
    end
  end
  return out
end

-- Each guildmate's items in and out over the kept log: who -> { put = n, took = n, gold = copper in - out }.
function ns.BankTotals()
  local out = {}
  for _, l in ipairs(buildLog()) do
    local t = out[l.who] or { put = 0, took = 0, gold = 0 }
    out[l.who] = t
    if l.tab == MONEY_TAB then
      if l.op == "d" then t.gold = t.gold + l.n elseif l.op == "w" or l.op == "r" then t.gold = t.gold - l.n end
    elseif l.op == "d" then t.put = t.put + l.n
    elseif l.op == "w" then t.took = t.took + l.n end
  end
  return out
end

------------------------------------------------------------------------
-- Requests
------------------------------------------------------------------------
local reqCache, reqStamp
local function buildRequests()
  local stamp = ns.LedgerStamp("IR", "IU")
  if reqCache and reqStamp == stamp then return reqCache end
  reqCache, reqStamp = { list = {}, byId = {} }, stamp
  local now = GetServerTime()
  for _, e in ipairs(ns.LedgerEntries("IR")) do
    local id = tonumber(e.item)
    if id and now - e.t < 60 * 86400 then
      local r = { id = e.id, by = e.a, item = id, name = e.name ~= "" and e.name or itemName(id),
        n = math.max(1, tonumber(e.n) or 1), note = e.note or "", t = e.t, status = "open", changed = e.t, dkp = 0 }
      reqCache.byId[e.id] = r
      reqCache.list[#reqCache.list + 1] = r
    end
  end
  for _, u in ipairs(ns.LedgerEntries("IU")) do
    local r = reqCache.byId[u.ref]
    if r and r.status == "open" and ns.BANK_REQUEST_STATUSES[u.status] then
      local officer = ns.IsOfficerName(u.a)
      local asker = ns.Key(u.a) == ns.Key(r.by)
      if ((u.status == "given" or u.status == "declined") and officer) or (u.status == "cancelled" and asker) then
        r.status, r.changed, r.dkp, r.byOfficer = u.status, u.t, tonumber(u.dkp) or 0, u.a
      end
    end
  end
  local keep = {}
  for _, r in ipairs(reqCache.list) do
    if r.status == "open" or now - r.changed < KEEP_REQUESTS * 86400 then keep[#keep + 1] = r end
  end
  reqCache.list = keep
  table.sort(reqCache.list, function(a, b)
    if (a.status == "open") ~= (b.status == "open") then return a.status == "open" end
    return a.t > b.t
  end)
  return reqCache
end

function ns.BankRequest(id) return buildRequests().byId[id] end

-- Requests to show: officers see everyone's, others their own. Open ones first.
function ns.BankRequests()
  local officer = ns.IsAddonOfficer()
  local out = {}
  for _, r in ipairs(buildRequests().list) do
    if officer or ns.IsMe(r.by) then out[#out + 1] = r end
  end
  return out
end

function ns.BankRequestsWaiting()
  local n = 0
  for _, r in ipairs(buildRequests().list) do if r.status == "open" then n = n + 1 end end
  return n
end

function ns.RequestBankItem(id, n, note)
  id = tonumber(id)
  n = math.floor(tonumber(n) or 1)
  if not id or n < 1 then return end
  for _, r in ipairs(buildRequests().list) do
    if r.status == "open" and r.item == id and ns.IsMe(r.by) then
      ns.Say("You've already asked for that.")
      return
    end
  end
  note = strtrim((note or ""):gsub("[%^|~]", " ")):sub(1, NOTE_MAX)
  return ns.LedgerAdd("IR", { item = tostring(id), name = (ns.GetItemInfo(id)) or "", n = n, note = note })
end

-- Officers: "given" (dkp: what it cost, taken from their DKP) or "declined".
-- Whoever asked: "cancelled".
function ns.AnswerBankRequest(id, status, dkp)
  local r = ns.BankRequest(id)
  if not r or r.status ~= "open" or not ns.BANK_REQUEST_STATUSES[status] then return end
  if status == "cancelled" then
    if not ns.IsMe(r.by) then return end
  elseif not ns.IsAddonOfficer() then
    return
  end
  dkp = math.max(0, math.floor(tonumber(dkp) or 0))
  if status ~= "given" then dkp = 0 end
  local e = ns.LedgerAdd("IU", { ref = id, status = status, dkp = dkp })
  if e and dkp > 0 then
    local _, link = ns.GetItemInfo(r.item)
    ns.LedgerAdd("DK", { amount = -dkp, names = Ambiguate(r.by, "short"),
      reason = ns.TF("Guild bank: %s", link or r.name) })
  end
  return e
end

------------------------------------------------------------------------
-- Hearing about requests
------------------------------------------------------------------------
local function checkRequests()
  if not ns.db then return end
  ns.db.bankSeen = type(ns.db.bankSeen) == "table" and ns.db.bankSeen or {}
  local seen = ns.db.bankSeen
  local officer = ns.IsAddonOfficer()
  for _, r in ipairs(buildRequests().list) do
    local before = seen[r.id]
    if before ~= r.status then
      seen[r.id] = r.status
      local what = (r.n > 1 and (r.n .. " x ") or "") .. "|cffffffff" .. r.name .. "|r"
      if not before and r.status == "open" and officer and not ns.IsMe(r.by) then
        ns.Notify(ns.TF("%s asks the guild bank for %s. See Guild > Bank > Requests.", Ambiguate(r.by, "short"), what),
          nil, nil, nil, "event", "Guild bank")
      elseif before and ns.IsMe(r.by) and r.status == "given" then
        ns.Notify(ns.TF("Your guild bank request for %s was given%s. Check your mail.", what,
          r.dkp > 0 and (" (" .. ns.TF("%d DKP", r.dkp) .. ")") or ""), nil, nil, nil, "event", "Guild bank")
      elseif before and ns.IsMe(r.by) and r.status == "declined" then
        ns.Notify(ns.TF("Your guild bank request for %s was declined.", what), nil, nil, nil, "event", "Guild bank")
      end
    end
  end
  for id in pairs(seen) do if not buildRequests().byId[id] then seen[id] = nil end end
end
ns.CheckBankRequests = checkRequests

ns.OnLoad(function()
  ns.OnLedgerChanged(function() C_Timer.After(1, checkRequests) end)
end)
table.insert(ns.OnGuildReady, function()
  -- What happened while you were away: requests already answered aren't news.
  ns.db.bankSeen = type(ns.db.bankSeen) == "table" and ns.db.bankSeen or {}
  for _, r in ipairs(buildRequests().list) do
    if r.status ~= "open" then ns.db.bankSeen[r.id] = ns.db.bankSeen[r.id] or r.status end
  end
  C_Timer.After(30, checkRequests)
end)

-- For the website export: the tabs everyone can see, the gold and open requests.
function ns.BankForExport()
  local b = store()
  local tabs = {}
  for i, tab in pairs(b.tabs) do
    if not ns.BankTabOfficersOnly(i) then
      local items = {}
      for id, n in pairs(tab.items or {}) do items[#items + 1] = { id = id, n = n, name = itemName(id) } end
      table.sort(items, function(x, y) return x.name < y.name end)
      tabs[#tabs + 1] = { i = i, name = tab.name ~= "" and tab.name or ("Tab " .. i), t = tab.t, items = items }
    end
  end
  table.sort(tabs, function(x, y) return x.i < y.i end)
  local requests = {}
  for _, r in ipairs(buildRequests().list) do
    if r.status == "open" then
      requests[#requests + 1] = { by = Ambiguate(r.by, "short"), item = r.item, name = r.name, n = r.n, t = r.t }
    end
  end
  return { money = b.money, moneyT = b.moneyT, tabs = tabs, requests = requests }
end
