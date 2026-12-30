--[[
  Warcrest
  Soft reserve: loot by reserves instead of DKP, for a raid an officer picks.

  An officer turns it on for a scheduled raid, with 1 or 2 reserves each (SX,
  officer only). Members then reserve items for that raid (SR, in their own
  name), from their wishlist or by Shift-clicking an item in. Reserves lock
  when the raid night starts. On the night, item tooltips and the loot window
  say who reserved what: one name, it's theirs; several, they roll for it.

  Warcrest has no loot tables, so any item can be reserved; the raid leader
  sees the full list and can post it to raid chat.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local MAX_PER = 2
local RECENT = 12 * 3600 -- tooltips use a soft-reserve raid from the last 12 hours (or the one on now)
local LINE_CHARS = 240   -- raid chat lines stay under the game's limit

local function itemName(link)
  return type(link) == "string" and link:match("%[(.-)%]") or nil
end

------------------------------------------------------------------------
-- Building it from the shared record
------------------------------------------------------------------------
local cache, cacheStamp
local function build()
  local stamp = ns.LedgerStamp("SX", "SR", "RS")
  if cache and cacheStamp == stamp then return cache end
  cache, cacheStamp = { per = {}, reserves = {} }, stamp
  for _, e in ipairs(ns.LedgerEntries("SX")) do -- oldest first: the latest counts
    cache.per[e.ref] = math.max(0, math.min(MAX_PER, tonumber(e.per) or 0))
  end
  -- Each player's reserves per raid: ref -> name key -> { { id, name, t } } in the order made.
  for _, e in ipairs(ns.LedgerEntries("SR")) do
    local id = tonumber(e.item)
    if id then
      local byName = cache.reserves[e.ref] or {}
      cache.reserves[e.ref] = byName
      local k = ns.Key(e.a)
      local list = byName[k] or {}
      byName[k] = list
      for i = #list, 1, -1 do if list[i].id == id then table.remove(list, i) end end
      if e.state == "on" then list[#list + 1] = { id = id, name = e.name ~= "" and e.name or ("item:" .. id), t = e.t, who = Ambiguate(e.a, "short") } end
    end
  end
  return cache
end
ns.OnLedgerChanged(function() cache = nil end)

-- How many reserves each player gets for a raid (0: soft reserve is off).
function ns.SoftReserveLimit(eventId)
  return eventId and build().per[eventId] or 0
end

-- When a raid's reserves lock: when its raid night started, or nil.
function ns.SoftReserveLockedAt(eventId)
  local s = ns.SessionForEvent(eventId)
  return s and s.t or nil
end

-- A raid's reserves.
-- items: { { id, name, who = { names } } }, contested ones first, then by name.
-- byName: name key -> its reserves. Reserves made after the raid night started, or past
-- the limit (made before an officer lowered it), don't count.
function ns.SoftReserves(eventId)
  local per = ns.SoftReserveLimit(eventId)
  local lockedAt = ns.SoftReserveLockedAt(eventId)
  local byItem, items, byName = {}, {}, {}
  if per == 0 then return { items = items, byName = byName, per = 0 } end
  for k, list in pairs(build().reserves[eventId] or {}) do
    local counted = {}
    for _, r in ipairs(list) do
      if #counted < per and (not lockedAt or r.t <= lockedAt) then counted[#counted + 1] = r end
    end
    byName[k] = counted
    for _, r in ipairs(counted) do
      local it = byItem[r.id]
      if not it then
        it = { id = r.id, name = r.name, who = {} }
        byItem[r.id] = it
        items[#items + 1] = it
      end
      it.who[#it.who + 1] = r.who
    end
  end
  for _, it in ipairs(items) do table.sort(it.who) end
  table.sort(items, function(a, b)
    if #a.who ~= #b.who then return #a.who > #b.who end
    return a.name < b.name
  end)
  return { items = items, byName = byName, per = per, lockedAt = lockedAt }
end

function ns.MySoftReserves(eventId)
  return ns.SoftReserves(eventId).byName[ns.Key(UnitName("player"))] or {}
end

------------------------------------------------------------------------
-- Changing it
------------------------------------------------------------------------
-- Officer: turn soft reserve on for a raid (1 or 2 each) or off (0).
function ns.SetSoftReserve(eventId, per)
  if not ns.IsAddonOfficer() or not ns.RaidEvent(eventId) then return end
  return ns.LedgerAdd("SX", { ref = eventId, per = math.max(0, math.min(MAX_PER, tonumber(per) or 0)) })
end

-- Reserve an item (a link, or an item ID with its name) for a raid.
-- Returns true, or nil and why: "off", "locked", "full", "item".
function ns.SoftReserve(eventId, item, name)
  local per = ns.SoftReserveLimit(eventId)
  if per == 0 then return nil, "off" end
  if ns.SoftReserveLockedAt(eventId) then return nil, "locked" end
  local id = tonumber(item) or tonumber(ns.ItemID(item))
  name = name or itemName(item)
  if not id or not name then return nil, "item" end
  local mine = ns.MySoftReserves(eventId)
  for _, r in ipairs(mine) do if r.id == id then return true end end
  if #mine >= per then return nil, "full" end
  ns.LedgerAdd("SR", { ref = eventId, item = id, name = name, state = "on" })
  return true
end

function ns.SoftUnreserve(eventId, id)
  if ns.SoftReserveLockedAt(eventId) then return nil, "locked" end
  for _, r in ipairs(ns.MySoftReserves(eventId)) do
    if r.id == id then
      ns.LedgerAdd("SR", { ref = eventId, item = id, name = r.name, state = "off" })
      return true
    end
  end
end

------------------------------------------------------------------------
-- On the night
------------------------------------------------------------------------
-- The soft-reserve raid tonight: the one whose raid night is on, else one
-- that started (or was scheduled) in the last 12 hours.
function ns.SoftReserveRaidNow()
  local s = ns.ActiveSession()
  if s and s.ref and ns.SoftReserveLimit(s.ref) > 0 then return s.ref end
  local now = time()
  local best, bestStart
  for _, e in ipairs(ns.AllRaidEvents()) do
    if ns.SoftReserveLimit(e.id) > 0 and e.start <= now + 3600 and now - e.start < RECENT
        and (not bestStart or e.start > bestStart) then
      best, bestStart = e.id, e.start
    end
  end
  return best
end

-- Who reserved an item (a link or ID) for tonight's raid: { names }, or nil.
function ns.ReservedBy(item)
  local eventId = ns.SoftReserveRaidNow()
  if not eventId then return nil end
  local id = tonumber(item) or tonumber(ns.ItemID(item))
  for _, it in ipairs(ns.SoftReserves(eventId).items) do
    if it.id == id then return it.who end
  end
end

-- One line about an item's reserves: "Bob" / "Bob, Sue (roll)".
function ns.ReserveText(who)
  if not who or #who == 0 then return nil end
  if #who == 1 then return ns.TF("Soft reserved: %s", who[1]) end
  return ns.TF("Soft reserved: %s (they roll)", table.concat(who, ", "))
end

-- A raid's reserves as lines for raid chat (or Discord).
function ns.SoftReserveLines(eventId)
  local lines, line = {}, ""
  for _, it in ipairs(ns.SoftReserves(eventId).items) do
    local part = it.name .. ": " .. table.concat(it.who, ", ")
    if #line + #part + 3 > LINE_CHARS then lines[#lines + 1] = line; line = "" end
    line = line == "" and part or (line .. "  ·  " .. part)
  end
  if line ~= "" then lines[#lines + 1] = line end
  return lines
end

function ns.PostSoftReserves(eventId)
  local lines = ns.SoftReserveLines(eventId)
  if #lines == 0 then ns.Say("Nobody has reserved anything yet."); return end
  local channel = ns.InHomeRaid() and "RAID" or (ns.InHomeGroup() and "PARTY") or nil
  if not channel then
    for _, l in ipairs(lines) do ns.Say(l) end
    return
  end
  ns.SendChat(ns.T("Soft reserves:"), channel)
  for i, l in ipairs(lines) do C_Timer.After(i * 0.4, function() ns.SendChat(l, channel) end) end
end

-- The loot window: say who reserved each item in it (in your chat only).
ns.OnEvent("LOOT_OPENED", function()
  if not ns.InHomeRaid() or not GetNumLootItems or not GetLootSlotLink then return end
  if not ns.SoftReserveRaidNow() then return end
  for slot = 1, GetNumLootItems() or 0 do
    local link = GetLootSlotLink(slot)
    local who = link and ns.ReservedBy(link)
    if who then ns.Say(link .. "  " .. ns.ReserveText(who)) end
  end
end)
