--[[
  Warcrest
  The officers' desk (Officers > To-do): a shared to-do list, and private notes
  on members, so officers on different schedules stay in step.

  Kept off the guild's shared record, which every member's Warcrest holds:
  everything here goes over the game's officer channel only (OD), so only
  ranks that can read officer chat ever receive it, and it's only accepted from
  officers on that channel. Each officer keeps their own copy; when one logs
  in they ask (ODQ, with the newest change they have) and officers online send
  what's newer. The latest change to an item wins.

  An item: { id, kind = "task" | "note", who (a task's officer, or a note's
  member), text, by, u (when last changed), done, gone }.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local TEXT_MAX = 140
local CATCH_UP_MAX = 60 -- items sent in answer to one ask

local function guildKey() return ns.GuildName() or "" end

local function store()
  ns.db.officerDesk = type(ns.db.officerDesk) == "table" and ns.db.officerDesk or {}
  local g = guildKey()
  ns.db.officerDesk[g] = ns.db.officerDesk[g] or {}
  return ns.db.officerDesk[g]
end

local function clean(text) return strtrim((tostring(text or ""):gsub("[\r\n|]", " "))):sub(1, TEXT_MAX) end

local function send(it)
  ns.SendOfficers("OD", it.id, it.kind, it.who or "", it.text or "", it.by or "", it.u, it.done and 1 or 0, it.gone and 1 or 0)
end

-- Take an item in: the newest change wins.
local function merge(it)
  local s = store()
  local old = s[it.id]
  if old and (old.u or 0) >= (it.u or 0) then return false end
  s[it.id] = it
  if ns.RefreshPanel then ns.RefreshPanel() end
  return true
end

local function save(it)
  it.u = math.max(GetServerTime(), ((store()[it.id] or {}).u or 0) + 1)
  it.by = Ambiguate(UnitName("player"), "short")
  merge(it)
  send(it)
  return it
end

------------------------------------------------------------------------
-- Tasks
------------------------------------------------------------------------
local counter = 0
function ns.AddOfficerTask(text, who)
  if not ns.IsAddonOfficer() then return nil end
  text = clean(text)
  if text == "" then return nil end
  counter = counter + 1
  local id = ("t%d.%d.%s"):format(GetServerTime(), counter, ns.Key(UnitName("player")))
  return save({ id = id, kind = "task", who = who and Ambiguate(who, "short") or "", text = text })
end

function ns.SetOfficerTaskDone(id, done)
  local it = store()[id]
  if not (it and ns.IsAddonOfficer()) then return end
  local copy = {}
  for k, v in pairs(it) do copy[k] = v end
  copy.done = done and true or false
  return save(copy)
end

function ns.RemoveOfficerItem(id)
  local it = store()[id]
  if not (it and ns.IsAddonOfficer()) then return end
  local copy = {}
  for k, v in pairs(it) do copy[k] = v end
  copy.gone = true
  return save(copy)
end

-- Bring back something just removed (the toast's Undo).
function ns.RestoreOfficerItem(id)
  local it = store()[id]
  if not (it and it.gone and ns.IsAddonOfficer()) then return end
  local copy = {}
  for k, v in pairs(it) do copy[k] = v end
  copy.gone = nil
  return save(copy)
end

-- Open tasks first (newest first), then done ones.
function ns.OfficerTasks()
  local out = {}
  for _, it in pairs(store()) do
    if it.kind == "task" and not it.gone then out[#out + 1] = it end
  end
  table.sort(out, function(a, b)
    if (a.done or false) ~= (b.done or false) then return not a.done end
    return (a.u or 0) > (b.u or 0)
  end)
  return out
end

------------------------------------------------------------------------
-- Notes on members (one per member; the latest counts)
------------------------------------------------------------------------
function ns.SetOfficerNote(member, text)
  if not ns.IsAddonOfficer() then return nil end
  member = Ambiguate(member or "", "short")
  if member == "" then return nil end
  text = clean(text)
  return save({ id = "n:" .. ns.Key(member), kind = "note", who = member, text = text, gone = text == "" })
end

function ns.OfficerNote(member)
  if not member then return nil end
  local it = store()["n:" .. ns.Key(Ambiguate(member, "short"))]
  if it and not it.gone and it.text ~= "" then return it end
end

function ns.OfficerNotes()
  local out = {}
  for _, it in pairs(store()) do
    if it.kind == "note" and not it.gone and (it.text or "") ~= "" then out[#out + 1] = it end
  end
  table.sort(out, function(a, b) return a.who < b.who end)
  return out
end

------------------------------------------------------------------------
-- Over the officer channel
------------------------------------------------------------------------
local function fromOfficer(sender, channel)
  return channel == "OFFICER" and ns.IsOfficerName(sender) and ns.IsAddonOfficer()
end

ns.OnMessage("OD", function(p, sender, channel)
  if ns.IsMe(sender) or not fromOfficer(sender, channel) then return end
  local id, kind = p[2], p[3]
  if not id or (kind ~= "task" and kind ~= "note") then return end
  merge({ id = id:sub(1, 80), kind = kind, who = p[4] or "", text = clean(p[5]), by = p[6] or "",
    u = tonumber(p[7]) or 0, done = p[8] == "1", gone = p[9] == "1" })
end)

-- An officer catching up: send what's newer than what they have.
ns.OnMessage("ODQ", function(p, sender, channel)
  if ns.IsMe(sender) or not fromOfficer(sender, channel) then return end
  local since = tonumber(p[2]) or 0
  local newer = {}
  for _, it in pairs(store()) do if (it.u or 0) > since then newer[#newer + 1] = it end end
  table.sort(newer, function(a, b) return (a.u or 0) > (b.u or 0) end)
  -- Spread out, so several officers online don't all answer at once.
  C_Timer.After(1 + math.random() * 4, function()
    for i = 1, math.min(#newer, CATCH_UP_MAX) do send(newer[i]) end
  end)
end)

function ns.AskOfficerDesk()
  if not ns.IsAddonOfficer() then return end
  local newest = 0
  for _, it in pairs(store()) do newest = math.max(newest, it.u or 0) end
  ns.SendOfficers("ODQ", newest)
end

table.insert(ns.OnGuildReady, function() C_Timer.After(40 + math.random() * 20, ns.AskOfficerDesk) end)
