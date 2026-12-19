--[[
  Warcrest
  News from the guild's website, brought in by the Warcrest Companion app:
  sign-ups made on the website or with the Discord bot's buttons, absences,
  and raids planned on the website. Warcrest itself never goes online: the
  Companion (if you run it) writes Inbox.lua in this add-on's folder, and the
  game reads it when you log in or /reload.

    WarcrestInbox = { v = 1, t, guild,
      signups = { { raid, name, status, role, note, source, t } },
      absences = { { name, from = "YYYY-MM-DD", to, note } },
      siteRaids = { { id, title, start, status, signups = { { name, role, status, class } } } } }

  Sign-ups from the website join the in-game ones on the Raids page (the
  newest answer counts), marked with where they came from.
]]

local _, ns = ...

local STATUS = { accept = true, tentative = true, decline = true }
local ROLE = { tank = true, healer = true, dps = true }
local STALE = 14 * 86400 -- an inbox this old is ignored

local inbox -- checked once

local function str(v, max) return type(v) == "string" and v:gsub("[|\r\n]", " "):sub(1, max or 80) or "" end

function ns.Inbox()
  if inbox ~= nil then return inbox or nil end
  local raw = rawget(_G, "WarcrestInbox")
  inbox = false
  if type(raw) ~= "table" or tonumber(raw.v) ~= 1 then return nil end
  local t = tonumber(raw.t) or 0
  if GetServerTime() - t > STALE then return nil end
  local mine = ns.GuildName and ns.GuildName()
  if not mine or str(raw.guild):lower() ~= mine:lower() then return nil end
  local out = { t = t, signups = {}, absences = {}, siteRaids = {} }
  for _, s in ipairs(type(raw.signups) == "table" and raw.signups or {}) do
    if type(s) == "table" and STATUS[s.status] and str(s.raid) ~= "" and str(s.name) ~= "" then
      out.signups[#out.signups + 1] = { raid = str(s.raid), name = ns.Ambiguate(str(s.name), "short"), status = s.status,
        role = ROLE[s.role] and s.role or "dps", note = str(s.note, 120), source = s.source == "discord" and "discord" or "web",
        t = tonumber(s.t) or t }
    end
  end
  for _, a in ipairs(type(raw.absences) == "table" and raw.absences or {}) do
    if type(a) == "table" and str(a.name) ~= "" and str(a.from):match("^%d%d%d%d%-%d%d%-%d%d$") and str(a.to):match("^%d%d%d%d%-%d%d%-%d%d$") then
      out.absences[#out.absences + 1] = { name = ns.Ambiguate(str(a.name), "short"), from = a.from, to = a.to, note = str(a.note, 120) }
    end
  end
  for _, r in ipairs(type(raw.siteRaids) == "table" and raw.siteRaids or {}) do
    if type(r) == "table" and str(r.title) ~= "" and tonumber(r.start) then
      local su = {}
      for _, s in ipairs(type(r.signups) == "table" and r.signups or {}) do
        if type(s) == "table" and str(s.name) ~= "" then
          su[#su + 1] = { name = ns.Ambiguate(str(s.name), "short"), role = str(s.role, 12), status = str(s.status, 12), class = str(s.class, 20) }
        end
      end
      out.siteRaids[#out.siteRaids + 1] = { id = str(r.id), title = str(r.title), start = tonumber(r.start), status = str(r.status, 12), signups = su }
    end
  end
  table.sort(out.siteRaids, function(a, b) return a.start < b.start end)
  inbox = out
  return out
end

-- For tests: forget what was read.
function ns.ReloadInbox() inbox = nil end

function ns.InboxSignups(raidId)
  local box = ns.Inbox()
  if not box then return {} end
  local out = {}
  for _, s in ipairs(box.signups) do
    if s.raid == raidId and ns.RankOf(s.name) ~= nil then out[#out + 1] = s end
  end
  return out
end

-- A member's absence that covers today or is still to come: { from, to, note }, or nil.
function ns.InboxAbsence(name)
  local box = ns.Inbox()
  if not box then return nil end
  local today, k = date("%Y-%m-%d", GetServerTime()), ns.Key(name)
  for _, a in ipairs(box.absences) do
    if ns.Key(a.name) == k and a.to >= today then return a end
  end
end

-- Raids planned on the website, from today on.
function ns.InboxSiteRaids()
  local box = ns.Inbox()
  if not box then return {} end
  local out, now = {}, GetServerTime()
  for _, r in ipairs(box.siteRaids) do
    if r.start >= now - 6 * 3600 and r.status ~= "cancelled" then out[#out + 1] = r end
  end
  return out
end

function ns.InboxAge()
  local box = ns.Inbox()
  return box and box.t
end
