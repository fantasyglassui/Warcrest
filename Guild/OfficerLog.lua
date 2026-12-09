--[[
  Warcrest
  Officer Log: records guild changes seen while you're online.
  Promotions, demotions, removals, joins and leaves come from the game's own
  system messages, so they're logged no matter how they were done.
  Note, MOTD and settings changes made through the addon are shared by the
  addon itself (without the note text).
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate
local MAX_ENTRIES = 300

ns.OnLoad(function()
  ns.db.audit = ns.db.audit or {}
end)

local function add(actor, action, target, detail)
  if ns.IsWiped and ns.IsWiped("audit", time()) then return end
  local log = ns.db.audit
  table.insert(log, 1, { t = time(), actor = actor or "", action = action,
    target = target or "", detail = detail or "" })
  while #log > MAX_ENTRIES do table.remove(log) end
  if ns.RefreshPanel then ns.RefreshPanel() end
end

local ADDON_ACTIONS = { note = true, onote = true, motd = true, settings = true }

function ns.LogAction(action, target, detail)
  ns.Send("A", action, target or "", detail or "")
end

ns.OnMessage("A", function(parts, sender)
  if not ADDON_ACTIONS[parts[2]] then return end
  add(Ambiguate(sender, "short"), parts[2], parts[3], parts[4])
end)

local SYSTEM = {
  { global = "ERR_GUILD_PROMOTE_SSS", action = "promote", map = function(a, b, c) return a, b, c end },
  { global = "ERR_GUILD_DEMOTE_SSS",  action = "demote",  map = function(a, b, c) return a, b, c end },
  { global = "ERR_GUILD_REMOVE_SS",   action = "remove",  map = function(target, by) return by, target end },
  { global = "ERR_GUILD_JOIN_S",      action = "join",    map = function(a) return a, a end },
  { global = "ERR_GUILD_LEAVE_S",     action = "leave",   map = function(a) return a, a end },
}

ns.OnLoad(function()
  for _, s in ipairs(SYSTEM) do s.pattern = ns.FormatToPattern(_G[s.global]) end
end)

ns.OnEvent("CHAT_MSG_SYSTEM", function(text)
  text = ns.Usable(text)
  if type(text) ~= "string" then return end
  text = text:gsub("|H.-|h%[?(.-)%]?|h", "%1")
  for _, s in ipairs(SYSTEM) do
    if s.pattern then
      local caps = { text:match(s.pattern) }
      if caps[1] then
        local actor, target, detail = s.map(unpack(caps))
        add(actor, s.action, target, detail)
        return
      end
    end
  end
end)

local DESCRIBE = {
  promote  = function(e) return ns.TF("%s promoted %s to %s", e.actor, e.target, e.detail) end,
  demote   = function(e) return ns.TF("%s demoted %s to %s", e.actor, e.target, e.detail) end,
  remove   = function(e) return ns.TF("%s removed %s from the guild", e.actor, e.target) end,
  join     = function(e) return ns.TF("%s joined the guild", e.target) end,
  leave    = function(e) return ns.TF("%s left the guild", e.target) end,
  note     = function(e) return ns.TF("%s edited %s's public note", e.actor, e.target) end,
  onote    = function(e) return ns.TF("%s edited %s's officer note", e.actor, e.target) end,
  motd     = function(e) return ns.TF("%s changed the Message of the Day", e.actor) end,
  settings = function(e) return ns.TF("%s changed the guild alert settings", e.actor) end,
  motdtext = function(e) return ns.TF("Message of the Day: %s", e.detail) end,
}

function ns.DescribeAction(e)
  local f = DESCRIBE[e.action]
  return f and f(e) or (e.actor .. " " .. tostring(e.action))
end

-- When a member was last promoted, as seen in the officer log: { t, rank, by }, or nil.
function ns.LastPromotion(name)
  local key = ns.Key(Ambiguate(name or "", "short"))
  for _, e in ipairs(ns.db.audit or {}) do -- newest first
    if e.action == "promote" and ns.Key(Ambiguate(e.target or "", "short")) == key then
      return { t = e.t, rank = e.detail, by = e.actor }
    end
  end
end

-- The Message of the Day as it changes, so officers can look back at old ones.
-- Kept on this character only; the first one seen is remembered, not logged.
function ns.SeenMOTD(text)
  text = ns.Usable(text)
  if type(text) ~= "string" then return end
  local last = ns.db.lastMotd
  ns.db.lastMotd = text
  if last == nil or last == text or text == "" then return end
  add("", "motdtext", "", text)
end

ns.OnEvent("GUILD_MOTD", function(text) ns.SeenMOTD(text) end)

function ns.MOTDHistory()
  local out = {}
  for _, e in ipairs(ns.db.audit or {}) do
    if e.action == "motdtext" then out[#out + 1] = { t = e.t, text = e.detail } end
  end
  return out
end

function ns.ClearAudit() ns.WipeLog("audit") end
