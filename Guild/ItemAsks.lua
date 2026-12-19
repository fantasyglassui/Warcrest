--[[
  Warcrest
  Items the guild is asking for, in two kinds:

  - The bank needs (Guild > Bank > The bank needs): officers list materials
    the guild bank wants (BN { item, name, n }; n 0: no longer), like herbs for
    flasks. Members see "Guild bank wants this" on those items' tooltips, with
    how many are still missing (what the bank holds counts).
  - Material requests (Guild > Crafters > Materials): any member asks for
    materials, say to level a profession (MQ { item, name, n, note }; the latest
    of theirs for an item counts, n 0 closes it). Guildmates offer some (MG
    { ref = "asker:item", n, state }), and the asker sees who.

  Both show on item tooltips, so the guild sees it where it looks: in bags.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local NOTE_MAX = 60
local MAX_N = 1000

local function itemName(id, name)
  if name and name ~= "" then return name end
  local n = ns.GetItemInfo and ns.GetItemInfo(id)
  return type(n) == "string" and n or ("#" .. id)
end

------------------------------------------------------------------------
-- The bank needs
------------------------------------------------------------------------
local needs, needsStamp
local function buildNeeds()
  local stamp = ns.LedgerStamp("BN")
  if needs and needsStamp == stamp then return needs end
  needs, needsStamp = {}, stamp
  for _, e in ipairs(ns.LedgerEntries("BN")) do
    local id = tonumber(e.item)
    if id then
      if (e.n or 0) > 0 then needs[id] = { id = id, name = itemName(id, e.name), want = e.n, by = Ambiguate(e.a, "short"), t = e.t }
      else needs[id] = nil end
    end
  end
  return needs
end

-- Officers: the bank wants n of an item (0 to take it off the list).
function ns.SetBankNeed(item, n)
  local id = ns.ItemID(item) or tonumber(item)
  n = math.max(0, math.min(MAX_N, math.floor(tonumber(n) or 0)))
  if not (id and ns.IsAddonOfficer()) then return false end
  return ns.LedgerAdd("BN", { item = id, name = itemName(id, type(item) == "string" and item:match("%[(.-)%]") or nil), n = n }) and true or false
end

-- What the bank wants: { id, name, want, have, missing }, most missing first.
function ns.BankNeeds()
  local out = {}
  for _, it in pairs(buildNeeds()) do
    local have = ns.BankCount and ns.BankCount(it.id) or 0
    out[#out + 1] = { id = it.id, name = it.name, want = it.want, have = have, missing = math.max(0, it.want - have), by = it.by }
  end
  table.sort(out, function(a, b)
    if a.missing ~= b.missing then return a.missing > b.missing end
    return a.name < b.name
  end)
  return out
end

function ns.BankNeed(id)
  local it = buildNeeds()[tonumber(id) or 0]
  if not it then return nil end
  local have = ns.BankCount and ns.BankCount(it.id) or 0
  return { id = it.id, name = it.name, want = it.want, have = have, missing = math.max(0, it.want - have) }
end

------------------------------------------------------------------------
-- Material requests
------------------------------------------------------------------------
local asks, asksStamp
local function refOf(asker, id) return ns.Key(Ambiguate(asker, "short")) .. ":" .. id end

local function buildAsks()
  local stamp = ns.LedgerStamp("MQ", "MG")
  if asks and asksStamp == stamp then return asks end
  asks, asksStamp = {}, stamp
  for _, e in ipairs(ns.LedgerEntries("MQ")) do
    local id = tonumber(e.item)
    if id then
      local ref = refOf(e.a, id)
      if (e.n or 0) > 0 then
        asks[ref] = { ref = ref, id = id, name = itemName(id, e.name), n = e.n, note = e.note or "",
          by = Ambiguate(e.a, "short"), t = e.t, offers = {} }
      else
        asks[ref] = nil
      end
    end
  end
  for _, e in ipairs(ns.LedgerEntries("MG")) do
    local a = asks[e.ref or ""]
    if a and e.t >= a.t then
      local who = Ambiguate(e.a, "short")
      a.offers[ns.Key(who)] = e.state ~= "off" and { name = who, n = e.n or 0, t = e.t } or nil
    end
  end
  return asks
end

-- Ask the guild for materials. n 0 closes your request for that item.
function ns.AskForMaterials(item, n, note)
  local id = ns.ItemID(item) or tonumber(item)
  if not id then ns.Say(ns.T("Shift-click an item into the box first.")) return false end
  n = math.max(0, math.min(MAX_N, math.floor(tonumber(n) or 0)))
  note = strtrim(tostring(note or "")):gsub("[\r\n|]", " "):sub(1, NOTE_MAX)
  return ns.LedgerAdd("MQ", { item = id, name = itemName(id, type(item) == "string" and item:match("%[(.-)%]") or nil),
    n = n, note = note }) and true or false
end

function ns.CloseMaterialAsk(ref)
  local a = buildAsks()[ref]
  if not (a and ns.IsMe(a.by)) then return false end
  return ns.AskForMaterials(a.id, 0)
end

-- Offer n towards someone's request (0 takes your offer back).
function ns.OfferMaterials(ref, n)
  local a = buildAsks()[ref]
  if not a or ns.IsMe(a.by) then return false end
  n = math.max(0, math.min(MAX_N, math.floor(tonumber(n) or 0)))
  return ns.LedgerAdd("MG", { ref = ref, n = n, state = n > 0 and "on" or "off" }) and true or false
end

-- Open requests, newest first; each with offers = list and offered = total.
function ns.MaterialAsks()
  local out = {}
  for _, a in pairs(buildAsks()) do
    local list, total = {}, 0
    for _, o in pairs(a.offers) do list[#list + 1] = o; total = total + o.n end
    table.sort(list, function(x, y) return x.name < y.name end)
    out[#out + 1] = { ref = a.ref, id = a.id, name = a.name, n = a.n, note = a.note, by = a.by, t = a.t,
      offers = list, offered = total, mine = ns.IsMe(a.by), myOffer = a.offers[ns.Key(UnitName("player"))] }
  end
  table.sort(out, function(x, y) return x.t > y.t end)
  return out
end

-- Requests for one item (for its tooltip).
function ns.MaterialAsksFor(id)
  id = tonumber(id)
  local out = {}
  for _, a in ipairs(ns.MaterialAsks()) do if a.id == id then out[#out + 1] = a end end
  return out
end

------------------------------------------------------------------------
-- Tooltip lines: who makes it, the bank wants it, someone asked for it
------------------------------------------------------------------------
local MAX_NAMES = 4
function ns.ItemAskLines(link)
  local id = ns.ItemID(link)
  if not id then return {} end
  local lines = {}
  local need = ns.BankNeed(id)
  if need and need.missing > 0 then
    lines[#lines + 1] = "|cff6fd08c" .. ns.TF("Guild bank wants this: %d more (has %d)", need.missing, need.have) .. "|r"
  end
  for _, a in ipairs(ns.MaterialAsksFor(id)) do
    if not a.mine then
      lines[#lines + 1] = "|cff6fd08c" .. ns.TF("%s is asking for %d of these", a.by, a.n) .. "|r"
    end
  end
  if ns.db.craftTooltips ~= false and ns.CraftersOf then
    local who = ns.CraftersOf(id)
    if #who > 0 then
      local names = {}
      for i, n in ipairs(who) do
        if i > MAX_NAMES then names[#names + 1] = ns.TF("and %d more", #who - MAX_NAMES) break end
        local m = ns.Member(n)
        names[#names + 1] = (m and m.online) and ("|cffffffff" .. Ambiguate(n, "short") .. "|r") or Ambiguate(n, "short")
      end
      lines[#lines + 1] = "|cffa0a6b4" .. ns.TF("Guild crafters: %s", table.concat(names, ", ")) .. "|r"
    end
  end
  return lines
end
