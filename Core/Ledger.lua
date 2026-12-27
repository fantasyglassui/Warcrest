--[[
  Warcrest
  Ledger: the guild's shared record of raids, sign-ups and DKP.

  Every change is an entry that is never edited or deleted (a mistake is
  fixed with a new entry). Entries are sent to the guild when they're made,
  and guildmates fill in each other's gaps when they log in, day by day.

  Who may write what:
    - Raids, raid cancellations, DKP changes, raid sessions and bounties: officers only.
    - Sign-ups, wishlists, titles, boss kills and achievements earned: any guild
      member, in their own name.
  Officer entries are only accepted straight from the officer who made them,
  or passed along by another officer, so nobody can slip in fake DKP. For the
  same reason only officers answer catch-up requests; members ask again every
  15 minutes so they catch up whenever an officer is online.
]]

local _, ns = ...

local OFFICER_KINDS = { EV = true, EX = true, DK = true, RS = true, RE = true, KD = true,
  AT = true, SB = true, DS = true, UN = true, SN = true, SS = true, BO = true, BX = true, BC = true,
  RG = true, AG = true, RC = true, RM = true, WR = true,
  GG = true, GQ = true, RA = true, QT = true, SX = true, GL = true, GH = true, TG = true, BN = true, CT = true, BT = true,
  WC = true, WQ = true }
-- Member entries that must come straight from the player who made them (or
-- be passed along by an officer), so nobody can make one in someone else's name.
local DIRECT_ONLY = { SU = true, AL = true, WL = true, TI = true, BK = true, AE = true, AW = true, AB = true,
  GE = true, GX = true, GS = true, GT = true, PF = true, AN = true,
  PO = true, PV = true, PC = true, CO = true, CU = true, BP = true, GR = true, HL = true, BU = true, BY = true,
  TY = true, SR = true, IR = true, IU = true, MQ = true, MG = true, RU = true, CS = true, BG = true }
-- Fields of each kind, in message order.
local FIELDS = {
  EV = { "title", "start", "notes" },          -- a scheduled raid
  WC = { "guild", "days" },                    -- a guild war declared on an enemy guild (6.5)
  WQ = { "ref" },                              -- a guild war ended early
  EX = { "ref" },                              -- a raid cancelled
  SU = { "ref", "status", "role" },            -- a sign-up
  DK = { "amount", "names", "reason" },        -- DKP added (or removed, if negative)
  RS = { "ref", "onTime", "hourly", "title", "boss" }, -- a raid session started
  RE = { "ref" },                              -- a raid session ended
  KD = { "ref" },                              -- a kill removed by an officer
  AT = { "ref", "names", "how" },              -- who attended a raid session ("raid" or "standby")
  SB = { "ref", "names", "state" },            -- standby added to ("on") or removed from ("off") a session
  DS = { "decay", "auto", "hidden" },          -- DKP rules: decay %, weekly decay, hidden bids
  UN = { "ref", "reason" },                    -- a DKP change undone by an officer
  AL = { "alt", "main", "state" },             -- alt link: "req" (from the alt), "ok" (from the main),
                                               -- "set" (officer) or "off" (unlink)
  SN = { "name", "parts" },                    -- a new DKP season starts; history before it is archived
  SS = { "ref", "amount", "names" },           -- a season's starting balances (parts of the snapshot)
  BK = { "boss", "name", "raid", "size", "names" }, -- a raid boss killed: encounter ID, boss, raid, guild members there
  AE = { "ach", "when" },                       -- an achievement a member earned, and when (kept with the guild,
                                               -- so it isn't lost with one player's saved data)
  AB = { "list" },                             -- achievements a member earned, several at once ("id.when,id.when")
  AN = { "list" },
  PO = { "q", "opts", "lasts" },                -- a guild poll: the question, answers ("a;b;c"), days it stays open
  PV = { "ref", "choice" },                    -- a vote in a poll (the latest counts)
  PC = { "ref" },
  CO = { "crafter", "recipe", "mats", "note" }, -- a crafting order: who should make it, the recipe, bringing materials
  CU = { "ref", "status" },
  BP = { "raid", "enc", "ok", "secs" },        -- a boss pull: the raid, the boss, killed ("1") or wiped, how long
  AG = { "who", "list" },                      -- officer: achievements a member had earned, put back after
                                               -- they lost them ("id.when,id.when")
  AW = { "who", "list" },                      -- a guildmate vouching for achievements a member had earned;
                                               -- counts once two different guildmates agree
  GE = { "title", "start", "etype", "notes", "mins" }, -- a guild event (not a raid): any member can make one
  GX = { "ref" },                              -- a guild event cancelled (by whoever made it, or an officer)
  GS = { "ref", "status" },                    -- going to a guild event: "going", "maybe" or "no"
  GT = { "ref", "names" },                     -- who came to a guild event (taken by whoever made it, or an officer)
  PF = { "spec", "role", "days", "hours", "bday", "ilvl", "note" }, -- a member's profile (the latest one counts)
  RC = { "name", "class", "level", "note", "status" }, -- officer: a recruit and where they're up to
  RM = { "text" },                             -- officer: the guild's recruiting message
  WR = { "guild", "on" },
  RA = { "raid", "enc", "v", "part", "parts", "text" }, -- officer: a part of the raid assignments for a boss ("enc")
  GG = { "kind", "amount", "period" },         -- officer: a guild goal: what to count ("kills", ...), how many, "week" or "month"
  GQ = { "ref" },                              -- officer: a guild goal removed
  TI = { "title" },                            -- the title a member shows: an achievement's id, or "" for none
  RG = { "ref", "name", "group" },             -- a raid plan: someone put in group 1-8, the bench (0), or out (-1)
  BO = { "target", "amount", "note" },         -- a bounty on an enemy player (DKP reward)
  BX = { "ref" },                              -- a bounty withdrawn
  BC = { "ref", "killer", "when" },            -- a bounty claimed: who killed the target, and when
  WL = { "item", "name", "prio" },             -- a wishlist item: item ID, name, "need", "want" or "off" (removed)
  GR = { "from", "mins", "names" },            -- time grouped with guildmates: when it started, minutes, who
  HL = { "ref", "zone", "names" },             -- a call for help ended: who answered and came (rep for them)
  BU = { "state" },                            -- volunteering as a buddy for new members: "on" or "off"
  BY = { "who" },                              -- becoming a new member's buddy (for their first two weeks)
  TY = { "who", "why" },                       -- thanking a guildmate (a shout-out), and what for
  QT = { "who", "text", "ref" },               -- officer: a guild quote pinned (ref "") or taken down (ref = its id)
  SX = { "ref", "per" },                       -- officer: soft reserve for a raid, "per" reserves each (0: off)
  SR = { "ref", "item", "name", "state" },     -- a soft reserve for a raid: item ID, its name, "on" or "off"
  GL = { "tab", "lines" },                     -- officer: lines of the guild bank log ("op,who,item,n,hour,occ,to;...")
  GH = { "tab", "state" },                     -- officer: a bank tab "officers" only, for the "guild", or "" (decided by itself)
  IR = { "item", "name", "n", "note" },        -- asking the guild bank for an item: item ID, its name, how many
  IU = { "ref", "status", "dkp" },
  TG = { "class", "role", "v", "part", "parts", "text" },
  RU = { "ref" },
  BT = { "enc", "role", "text" },              -- officer: a boss's (enc) tactic card line for a role ("all", "tank", "healer", "dps")
  CT = { "kind", "mins", "title" },            -- officer: a guild contest starts now: "kills" or "fish", for so many minutes
  CS = { "ref", "n" },
  BG = { "map", "won", "kb", "hk", "deaths", "dmg", "heal" }, -- a battleground you played: the map, won ("1"), and your own score                         -- your score in a contest (the latest counts)                              -- accepting the guild's rules (ref: the rules' entry id)
  BN = { "item", "name", "n" },                -- officer: the guild bank wants n of an item (0: no longer)
  MQ = { "item", "name", "n", "note" },        -- asking guildmates for materials (n of an item; the latest of yours counts, 0 closes it)
  MG = { "ref", "n", "state" },                -- offering n towards an MQ (ref: "asker:item"), "on", or taking it back, "off"
  -- (TG above: officer: the guild's talent build for a class and role, in parts.
  --  IU above: a bank request "given" (DKP it cost) or "declined" (officer), "cancelled".)
}
local NUMERIC = { start = true, amount = true, onTime = true, hourly = true, decay = true, boss = true,
  parts = true, size = true, when = true, group = true, mins = true, ilvl = true, level = true, part = true,
  choice = true, lasts = true, secs = true, from = true, per = true, n = true, dkp = true }
local CLAIM_WINDOW = 30

local counter = 0
local version = 0 -- goes up with every change, so caches can tell they're stale
local kindVersion = {} -- kind -> its own count of changes
local epoch = 0        -- goes up when everything may have changed (archiving)

-- Bumped whenever the record changes. Caches keep the version they were built at.
function ns.LedgerVersion() return version end

-- A stamp for some kinds of entry: the same until one of them changes, so a
-- cache of boss kills isn't rebuilt because someone was given DKP.
function ns.LedgerStamp(...)
  local s = tostring(epoch)
  for i = 1, select("#", ...) do s = s .. ":" .. (kindVersion[(select(i, ...))] or 0) end
  return s
end
local listeners = {}
local changePending = false



function ns.OnLedgerChanged(fn) listeners[#listeners + 1] = fn end

local function changed()
  if changePending then return end
  changePending = true
  C_Timer.After(0.5, function()
    changePending = false
    for _, fn in ipairs(listeners) do ns.SafeCall("ledger listener", fn) end
    if ns.RefreshPanel then ns.RefreshPanel() end
  end)
end

------------------------------------------------------------------------
-- Entries
------------------------------------------------------------------------
local function encode(e)
  local parts = { "X", e.id, e.t, e.a, e.k }
  for _, f in ipairs(FIELDS[e.k]) do parts[#parts + 1] = e[f] ~= nil and tostring(e[f]) or "" end
  return parts
end

local function decode(p)
  local kind = p[5]
  local fields = FIELDS[kind]
  if not fields then return end
  local e = { id = p[2], t = tonumber(p[3]), a = p[4], k = kind }
  if not e.id or e.id == "" or #e.id > 160 or not ns.Finite(e.t) or e.t % 1 ~= 0
      or e.t > GetServerTime() + 300 or not e.a or e.a == "" or #e.a > 100 then return end
  local author, stamp = e.id:match("^(.+):(%d+):%d+$")
  if not author or ns.Key(author) ~= ns.Key(e.a) or tonumber(stamp) ~= e.t then return end
  for i, f in ipairs(fields) do
    local v = p[5 + i] or ""
    if NUMERIC[f] then
      v = tonumber(v)
      if not ns.Finite(v) then return end
    end
    e[f] = v
  end
  if kind == "SU" and (e.ref == "" or not ({accept=true,tentative=true,decline=true})[e.status]
      or not ({tank=true,healer=true,dps=true})[e.role]) then return end
  return e
end

function ns.IsOfficerName(name)
  return ns.IsOfficerRank(ns.RankOf(name))
end

local function authorAllowed(e)
  if OFFICER_KINDS[e.k] then return ns.IsOfficerName(e.a) end
  return ns.RankOf(e.a) ~= nil
end

------------------------------------------------------------------------
-- Seasons: archiving old history so the record stays small and fast
------------------------------------------------------------------------
-- When a season starts, everyone's DKP is saved as the season's starting
-- balances. Once all of those have arrived, older history is removed:
-- DKP changes from before the season, and raids, sign-ups and attendance
-- more than 30 days before it. Alt links, DKP rules and kill removals are kept.
local KEEP_RAIDS = 30 * 86400
local BEFORE_SEASON = { DK = true, UN = true }                  -- folded into the starting balances
local RAID_HISTORY = { RS = true, RE = true, AT = true, SB = true, EV = true, EX = true, SU = true, RG = true,
  GE = true, GX = true, GS = true, GT = true }
local byKind     -- kind -> sorted list of entries, rebuilt after any change
local season     -- the current season, once all its starting balances are here

local function before(a, b)
  if a.t ~= b.t then return a.t < b.t end
  return a.id < b.id
end

local function findSeason()
  -- The newest season whose starting balances have all arrived.
  season = nil
  local seasons = byKind.SN or {}
  for i = #seasons, 1, -1 do
    local sn, parts = seasons[i], 0
    for _, ss in ipairs(byKind.SS or {}) do
      if ss.ref == sn.id then parts = parts + 1 end
    end
    if parts >= sn.parts then season = sn break end
  end
end

-- Put a new entry into its kind's sorted list. New entries are nearly always
-- the newest, so this walks back only a step or two; it saves sorting the
-- whole record again for every entry that arrives during a catch-up.
local function indexOne(e)
  local list = byKind[e.k]
  if not list then list = {}; byKind[e.k] = list end
  local i = #list
  while i > 0 and before(e, list[i]) do i = i - 1 end
  table.insert(list, i + 1, e)
end

local function index()
  byKind = {}
  for _, e in pairs(ns.db.ledger) do
    byKind[e.k] = byKind[e.k] or {}
    table.insert(byKind[e.k], e)
  end
  for _, list in pairs(byKind) do table.sort(list, before) end
  findSeason()
end

-- The current DKP season (complete), if any.
function ns.CurrentSeason()
  if not byKind then index() end
  return season
end

-- Would this entry be archived under the current season?
local function archived(e)
  local s = ns.CurrentSeason()
  if not s or e.k == "SN" then return false end
  if BEFORE_SEASON[e.k] then return e.t < s.t end
  if RAID_HISTORY[e.k] then return e.t < s.t - KEEP_RAIDS end
  if e.k == "SS" then return e.ref ~= s.id end -- an older season's starting balances
  return false
end

local function prune()
  local removed = 0
  for id, e in pairs(ns.db.ledger) do
    if archived(e) then ns.db.ledger[id] = nil; removed = removed + 1 end
  end
  if removed > 0 then byKind = nil; version = version + 1; epoch = epoch + 1 end
  return removed
end

local function store(e)
  local existing = ns.db.ledger[e.id]
  if existing then
    if table.concat(encode(existing), ns.SEP) ~= table.concat(encode(e), ns.SEP) then ns.RecordIssue("ledger ID conflict") end
    return false
  end
  if archived(e) then return false end -- history from before the season stays archived
  ns.db.ledger[e.id] = e
  version = version + 1
  kindVersion[e.k] = (kindVersion[e.k] or 0) + 1
  if byKind then indexOne(e) end
  if e.k == "SN" or e.k == "SS" then
    index()
    if season and prune() > 0 then index() end
  end
  return true
end

-- Make a new entry as yourself, keep it and send it to the guild.
function ns.LedgerAdd(kind, fields)
  if not FIELDS[kind] or type(fields) ~= "table" then return end
  if OFFICER_KINDS[kind] and not ns.IsAddonOfficer() then
    ns.Say("Only officers can do that.")
    return
  end
  counter = counter + 1
  local me = UnitName("player")
  local t = GetServerTime()
  local e = { id = me .. ":" .. t .. ":" .. counter, t = t, a = me, k = kind }
  for _, k in ipairs(FIELDS[kind]) do e[k] = fields[k] end
  while ns.db.ledger[e.id] do
    counter = counter + 1; e.id = me .. ":" .. t .. ":" .. counter
  end
  for _, f in ipairs(FIELDS[kind]) do
    if NUMERIC[f] then e[f] = tonumber(e[f]) or 0 else e[f] = ns.Clean(e[f] or "") end
  end
  if not store(e) then return end
  ns.Send(unpack(encode(e)))
  changed()
  return e
end

ns.OnLoad(function()
  ns.db.ledger = ns.db.ledger or {}
  -- Preserve malformed records separately; never let them break the active index.
  for id, entry in pairs(ns.db.ledger) do
    if type(entry) ~= "table" or type(entry.id) ~= "string" or entry.id ~= id
        or not FIELDS[entry.k] or not ns.Finite(entry.t) or type(entry.a) ~= "string" then
      ns.db.devLedgerQuarantine = type(ns.db.devLedgerQuarantine) == "table" and ns.db.devLedgerQuarantine or {}
      ns.db.devLedgerQuarantine[id] = entry; ns.db.ledger[id] = nil
      ns.RecordIssue("malformed ledger record quarantined")
    end
  end
  index()
  if season and prune() > 0 then index() end
end)

-- Sort everything again (tests that rewrite entries' times use it).
function ns.ReindexLedger() byKind = nil; version = version + 1; epoch = epoch + 1 end

-- All entries of one kind, oldest first. The list is shared: read it, don't change it.
local EMPTY = {}
function ns.LedgerEntries(kind)
  if not byKind then index() end
  return byKind[kind] or EMPTY
end

local function receive(p, sender, retried)
  local e = decode(p)
  if not e or ns.BeforeRelease(e.t) then return end
  -- The roster isn't loaded yet: try again shortly.
  if (GetNumGuildMembers() or 0) == 0 and not retried then
    C_Timer.After(5, function() receive(p, sender, true) end)
    return
  end
  if ns.RankOf(sender) == nil then return end
  if ns.Key(sender) ~= ns.Key(e.a) then
    -- Passed along by someone other than its author: officer entries only from officers.
    if (OFFICER_KINDS[e.k] or DIRECT_ONLY[e.k]) and not ns.IsOfficerName(sender) then return end
  end
  if not authorAllowed(e) then ns.RecordIssue("ledger author not currently authorized"); return end
  if store(e) then changed() end
end

ns.OnMessage("X", function(p, sender) receive(p, sender) end)

------------------------------------------------------------------------
-- Filling gaps from guildmates, day by day
------------------------------------------------------------------------
local function dayOf(t) return math.floor(t / 86400) end

local shareMineWith

-- A number for an entry's id, so two records with the same number of entries
-- on a day can still be told apart.
local function idHash(id)
  local h = 0
  for i = 1, #id do h = (h * 31 + id:byte(i)) % 2147483647 end
  return h
end

-- day -> count, and day -> the sum of the day's id numbers.
local digestVersion, digestCounts, digestSums, digestFull, digestN, digestNewest, digestDayContent
local function digest()
  if digestVersion == version then return digestCounts, digestSums, digestFull, digestN, digestNewest, digestDayContent end
  local d, sums, full, n, newest, content = {}, {}, 0, 0, 0, {}
  for _, e in pairs(ns.db.ledger) do
    local day = dayOf(e.t)
    d[day] = (d[day] or 0) + 1
    sums[day] = ((sums[day] or 0) + idHash(e.id)) % 2147483647
    local h = idHash(table.concat(encode(e), ns.SEP))
    full = (full + h) % 2147483647
    content[day] = ((content[day] or 0) + h) % 2147483647
    n = n + 1; newest = math.max(newest, e.t)
  end
  digestVersion, digestCounts, digestSums, digestFull, digestN, digestNewest, digestDayContent = version, d, sums, full, n, newest, content
  return d, sums, full, n, newest, content
end

local function stats()
  local _, _, full, n, newest = digest()
  return n, newest, full
end

function ns.RequestLedger()
  local n, newest, full = stats()
  ns.Send("LQ", n, newest, full, "content1")
end

table.insert(ns.OnGuildReady, function()
  C_Timer.After(20, ns.RequestLedger)
  if not ns.ledgerRetryTicker then ns.ledgerRetryTicker = C_Timer.NewTicker(15 * 60, ns.RequestLedger) end
end)

local claimed = {}

-- Your own profile and title: only you (or an officer) can pass them on, so
-- without an officer online a guildmate who logged in after you saved them
-- would never get them. Each guildmate who asks for a catch-up gets your
-- latest ones straight from you, once per session.
local OWN_KINDS = { "PF", "TI" }
local sharedWith = {}
shareMineWith = function(sender)
  local who = ns.fullName(sender)
  if sharedWith[who] then return end
  sharedWith[who] = true
  local me = ns.Key(UnitName("player"))
  local mine = {}
  for _, kind in ipairs(OWN_KINDS) do
    local list = ns.LedgerEntries(kind)
    for i = #list, 1, -1 do
      if ns.Key(list[i].a) == me then mine[#mine + 1] = list[i] break end
    end
  end
  if #mine == 0 then return end
  C_Timer.After(2 + math.random() * 20, function()
    for _, e in ipairs(mine) do ns.QueueTo(sender, unpack(encode(e))) end
  end)
end

-- Someone asked: if we have more, send them a summary of entries per day.
-- Only officers answer (see the note at the top).
ns.OnMessage("LQ", function(p, sender)
  if ns.IsMe(sender) or ns.RankOf(sender) == nil then return end
  local theirCount, theirNewest = tonumber(p[2]) or 0, tonumber(p[3]) or 0
  local n, newest, full = stats()
  -- Someone far behind may have lost their saved data: put back any achievements they're missing.
  if theirCount < n / 2 and ns.RestoreAchievementsLater then ns.RestoreAchievementsLater() end
  shareMineWith(sender)
  if not ns.IsAddonOfficer() then return end
  -- Answer whenever the records differ: a member with more entries than us
  -- (their own achievements, say) can still be missing some of ours.
  if n == theirCount and newest == theirNewest then
    if not p[4] or tonumber(p[4]) == full then return end
    ns.RecordIssue("ledger content digest mismatch")
  end
  local who = ns.fullName(sender)
  local delay = 0.5 + math.random() * 2
  C_Timer.After(delay, function()
    local c = claimed[who]
    if c and GetTime() - c < CLAIM_WINDOW then return end
    ns.Send("LS", who)
    local chunk, len, rows = {}, 0, {}
    local counts, sums, _, _, _, content = digest()
    local modern = p[5] == "content1"
    if modern then sums = content end
    for day, count in pairs(counts) do
      local item = day .. ":" .. count .. ":" .. sums[day]
      if len + #item > 200 then
        rows[#rows+1] = {"LG", table.concat(chunk, ","), modern and "content1" or ""}
        chunk, len = {}, 0
      end
      chunk[#chunk + 1] = item
      len = len + #item + 1
    end
    if #chunk > 0 then rows[#rows+1] = {"LG", table.concat(chunk, ","), modern and "content1" or ""} end
    rows[#rows+1] = {"LGE"}
    ns.QueueBatch(sender, rows)
  end)
end)

ns.OnMessage("LS", function(p, sender)
  if p[2] and ns.IsOfficerName(sender) then claimed[ns.fullName(p[2])] = GetTime() end
end)

local incoming = {}
local lastCheck -- the last comparison with an officer: { at, with, days, asked }
local askedFor = {} -- bounded retry cooldown, not permanent suppression
local RETRY = 840

ns.OnMessage("LG", function(p, sender)
  if not ns.IsOfficerName(sender) then ns.RecordIssue("guild records from someone not counted as an officer ignored") return end
  local d = incoming[sender] or {}
  incoming[sender] = d
  -- "day:count:sum" (or "day:count" from versions before 4.3.0)
  for item in (p[2] or ""):gmatch("[^,]+") do
    local day, count, sum = item:match("^(%d+):(%d+):?(%d*)$")
    if day then d[tonumber(day)] = { tonumber(count), tonumber(sum), p[3] == "content1" } end
  end
end)

-- Summary complete: ask for the days where they have more than us.
ns.OnMessage("LGE", function(_, sender)
  if not ns.IsOfficerName(sender) then return end
  local theirs = incoming[sender]
  incoming[sender] = nil
  if not theirs then return end
  local mine, sums, _, _, _, content = digest()
  local want = {}
  for key, at in pairs(askedFor) do if GetTime()-at >= RETRY then askedFor[key]=nil end end
  for day, v in pairs(theirs) do
    local count, sum = v[1], v[2]
    local localSum = v[3] and content[day] or sums[day]
    -- They have more that day, or not the same entries (they may have one we
    -- lack even with fewer in all).
    -- Retry after the cooldown; conflicts remain visible rather than overwritten.
    local seen = day .. ":" .. count .. ":" .. tostring(sum)
    if (count > (mine[day] or 0) or (sum and sum ~= localSum)) and not askedFor[seen] then
      askedFor[seen] = GetTime()
      want[#want + 1] = day
    end
  end
  local theirDays = 0
  for _ in pairs(theirs) do theirDays = theirDays + 1 end
  lastCheck = { at = GetServerTime(), with = ns.Ambiguate(sender, "short"), days = theirDays, asked = #want }
  for i = 1, #want, 25 do
    if not ns.QueueTo(sender, "LR", table.concat(want, ",", i, math.min(i + 24, #want))) then
      askedFor = {}; break
    end
  end
end)

-- For /wc report: days on record here, and the last comparison with an officer
-- (when, with whom, how many days they had, and how many differed and were asked for).
function ns.LedgerSyncStats()
  local counts = digest()
  local days = 0
  for _ in pairs(counts) do days = days + 1 end
  return days, lastCheck
end

-- Send every entry from the days asked for.
ns.OnMessage("LR", function(p, sender)
  if not ns.IsAddonOfficer() or ns.RankOf(sender) == nil then return end
  local days, rows = {}, {}
  for d in (p[2] or ""):gmatch("%d+") do days[tonumber(d)] = true end
  for _, e in pairs(ns.db.ledger) do
    if days[dayOf(e.t)] then rows[#rows+1] = encode(e) end
  end
  ns.QueueBatch(sender, rows)
end)
