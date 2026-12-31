--[[
  Warcrest
  Guild tools for World of Warcraft: Forever. Formerly The Imperium, the
  guild addon of <The Imperium>.

  Core: shared helpers, saved data, event and message routing, slash commands.
]]

local ADDON_NAME, ns = ...

-- Names without the realm. The game's Ambiguate(name, "short") keeps the realm
-- on some clients when it can't tell which realm is yours, so guildmates would
-- show as "Name-Realm". Player names never contain "-", so cutting there is safe.
local gameAmbiguate = Ambiguate
-- A character's name without its realm. Usually "Name-Realm", but some game
-- clients write "Name Realm" or "Name (Realm)". Names never have spaces.
local REALM = "[%-%s%(].*$"
ns.REALM_PATTERN = REALM

function ns.Ambiguate(name, context)
  if context == "short" and type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
    return (name:gsub(REALM, ""))
  end
  return gameAmbiguate(name, context)
end

-- Hidden addon channel used to talk to guildmates. It keeps the addon's old
-- name so Warcrest and The Imperium (2.x) understand each other while a
-- guild updates. Players never see it.
ns.PREFIX = "TheImperium"
ns.SEP = "^"
ns.COLOR = "|cffd4af37"   -- Warcrest gold
ns.NAME = "Warcrest"

-- Artwork (Media folder). Paths are given without the .tga extension.
ns.MEDIA = "Interface\\AddOns\\Warcrest\\Media\\"

-- The look: Warcrest's crest for every guild, except <The Imperium>, the
-- guild it was made for, which keeps its own emblem and name.
--   Icon     64x64 emblem: chat, addon list, minimap menu
--   Portrait 128x128 emblem on navy: window portraits
--   Artwork  512x512 artwork: Options page
ns.IMPERIUM_GUILD = "The Imperium"
local LOOKS = {
  warcrest = { folder = ns.MEDIA, brand = "Warcrest" },
  imperium = { folder = ns.MEDIA .. "Imperium\\", brand = "The Imperium" },
}
local lookHooks = {}

local function setLook(name)
  local look = LOOKS[name]
  ns.look = name
  ns.BRAND = look.brand
  ns.ICON = look.folder .. "Icon"
  ns.PORTRAIT = look.folder .. "Portrait"
  ns.ARTWORK = look.folder .. "Artwork"
  ns.ICON_TEXT = "|T" .. ns.ICON .. ":14:14|t"
end
setLook("warcrest")

-- Whether the guild uses DKP for loot (officers can turn it off in Settings).
function ns.UsesDKP()
  return not ns.cfg or ns.cfg.dkp ~= false
end

-- Your guild's name, or nil.
function ns.GuildName()
  if not (IsInGuild and IsInGuild()) then return end
  local name = GetGuildInfo("player")
  if type(name) == "string" and name ~= "" then return name end
end

-- fn() runs now and whenever the look changes (to update a texture or label).
function ns.OnLook(fn)
  lookHooks[#lookHooks + 1] = fn
  fn()
end

-- A texture showing the emblem: kind is "ICON", "PORTRAIT" or "ARTWORK".
function ns.Emblem(texture, kind)
  ns.OnLook(function() texture:SetTexture(ns[kind]) end)
end

-- Picks the look for the guild you're in; called when the guild is known.
function ns.ApplyGuildLook()
  local name = ns.GuildName() == ns.IMPERIUM_GUILD and "imperium" or "warcrest"
  if name == ns.look then return end
  setLook(name)
  for _, fn in ipairs(lookHooks) do pcall(fn) end
end

-- Alert types members can announce and filter. Order is the display order.
ns.TYPES = {
  { key = "pvp",          group = "death", label = "World PvP" },
  -- (A guild feature since 5.0: older versions' settings messages leave it alone.)
  { key = "help",         group = "death", label = "Calls for help", feature = true },
  { key = "environment",  group = "death", label = "Falling, drowning & fatigue" },
  { key = "kill_world",   group = "kill",  label = "World PvP kills" },
  -- Battleground and arena kills don't count since 4.3.0. Kept hidden for older versions.
  { key = "kill_bg",      group = "kill",  label = "Battleground & arena kills", hidden = true },
  -- Always on since 2.11.1 (grey kills are never logged). Kept so older versions still get it from officers.
  { key = "kill_honor",   group = "kill",  label = "Honor kills only (no grey kills)", filter = true, hidden = true },
  { key = "kill_streak",  group = "streak", label = "Kill streaks" },
  { key = "kill_revenge", group = "streak", label = "Revenge kills" },
  { key = "wanted",       group = "wanted", label = "Wanted gankers spotted" },
  { key = "bounty",       group = "wanted", label = "Bounties placed and claimed" },
  { key = "achievement",  group = "achievement", label = "Achievements earned" },
  -- (A guild feature since 3.6.2: older versions' settings messages leave it alone.)
  { key = "achievement_chat", group = "achievement", label = "Posted in guild chat", feature = true,
    youTip = "Just for you: untick and your own achievements aren't posted in guild chat." },
  { key = "boss_first",   group = "raid", label = "Guild first boss kills" },
  { key = "raid_recap",   group = "raid", label = "Raid night recaps" },
  { key = "level_ten",    group = "celebrate", label = "Every 10 levels and max level" },
  { key = "level_all",    group = "celebrate", label = "Every level up" },
}
ns.GROUP_LABELS = { death = "Deaths", kill = "PvP kills by guild members", streak = "Streaks and revenge",
  wanted = "Wanted list", achievement = "Achievements", raid = "Raids", celebrate = "Celebrations" }
ns.PVP_TYPES = { pvp = true }

-- In your own raid or group? A battleground's (or another instance's) group
-- doesn't count: Warcrest's raid tools are for the guild's raids, and the
-- raid channel there answers "You are not in a raid group".
function ns.InHomeRaid()
  local ok, yes = pcall(IsInRaid, LE_PARTY_CATEGORY_HOME or 1)
  return ok and yes == true
end
function ns.InHomeGroup()
  local ok, yes = pcall(IsInGroup, LE_PARTY_CATEGORY_HOME or 1)
  return ok and yes == true
end

local frame = CreateFrame("Frame")
local events, inits, handlers = {}, {}, {}
ns.loadErrors = {}
ns.recentErrors = {} -- { text, n, t }: the last errors, for bug reports

-- Run a piece of the addon; if it breaks, note the error instead of
-- stopping everything else.
local lastErrorShown = 0
-- The last few things Warcrest handled, so a blocked action can say what was
-- running just before it (the game's own report of it says only UNKNOWN()).
local recentWork, recentN = {}, 0
ns.recentWork = recentWork
local function safely(where, fn, ...)
  if where ~= "ADDON_ACTION_BLOCKED" and where ~= "ADDON_ACTION_FORBIDDEN" then
    recentN = recentN % 6 + 1
    recentWork[recentN] = where
    recentWork.last = recentN
  end
  local ok, err = pcall(fn, ...)
  if ok then return end
  ns.NoteError(where, err)
end

-- Note an error for /warcrest report (and in chat with debug on).
function ns.NoteError(where, err)
  if #ns.loadErrors < 20 then ns.loadErrors[#ns.loadErrors + 1] = where .. ": " .. tostring(err) end
  -- The last few, for /warcrest report (the same error again counts up instead).
  local text = (where .. ": " .. tostring(err)):sub(1, 300)
  local last = ns.recentErrors[#ns.recentErrors]
  if last and last.text == text then
    last.n, last.t = last.n + 1, time()
  else
    ns.recentErrors[#ns.recentErrors + 1] = { text = text, n = 1, t = time() }
    if #ns.recentErrors > 12 then table.remove(ns.recentErrors, 1) end
  end
  if ns.db and ns.db.debug and GetTime() - lastErrorShown > 2 then
    lastErrorShown = GetTime()
    print("|cffff6060[" .. ns.BRAND .. "] error in " .. where .. ": " .. tostring(err) .. "|r")
  end
end

ns.SafeCall = safely

-- Run fn and return its result; if it breaks, note the error and return nil,
-- so a broken tooltip or page shows in /warcrest report instead of a Lua error.
-- (The tests set WARCREST_STRICT to see the error itself.)
function ns.Guarded(where, fn, ...)
  local res = { pcall(fn, ...) }
  if res[1] then return unpack(res, 2, table.maxn(res)) end
  ns.NoteError(where, res[2])
  if WARCREST_STRICT then error(res[2], 0) end
end

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
function ns.Say(msg)
  print(ns.ICON_TEXT .. " " .. ns.COLOR .. "[" .. ns.BRAND .. "]|r " .. (ns.T and ns.T(msg) or msg))
end

-- Midnight-era clients can hand back "secret" values; never use those.
function ns.Usable(v)
  if v == nil then return nil end
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

-- Item and spell lookups (nothing, rather than an error, for an unknown one).
function ns.GetItemInfo(item)
  if item == nil then return end
  return C_Item.GetItemInfo(item)
end

function ns.SpellName(id)
  local info = C_Spell.GetSpellInfo(id)
  return info and info.name
end

-- Boss fights, keystone runs and PvP matches lock addon chat: the game sends
-- nothing an addon says (chat lines or addon messages) until they end.
-- Warcrest holds what it has to say and sends it then.
local lockedAt -- when the game last refused an addon message as locked
function ns.ChatLocked()
  if C_ChatInfo.InChatMessagingLockdown() == true then return true end
  return lockedAt ~= nil and GetTime() - lockedAt < 5
end

-- A countdown (an auction, a roll, a vote) can't end while nobody can answer:
-- while addon chat is locked, keep at least a few seconds on it. True while locked.
function ns.HoldCountdown(t, secs)
  if not (t and t.ends and ns.ChatLocked()) then return false end
  t.ends = math.max(t.ends, GetTime() + (secs or 5))
  return true
end

local heldChat = {} -- chat lines waiting for the lockdown to end
local MAX_HELD_CHAT = 20
local toldLocked -- told the player we're holding messages, this lockdown
local function noteHeld()
  if toldLocked then return end
  toldLocked = true
  ns.Say("The game blocks addon messages during boss fights and PvP matches. Warcrest will send its messages when this one ends.")
end

-- Say something in chat.
function ns.SendChat(text, chatType, language, target)
  if ns.ChatLocked() then
    if #heldChat < MAX_HELD_CHAT then heldChat[#heldChat + 1] = { text, chatType, language, target } end
    noteHeld()
    return true, "held"
  end
  return pcall(C_ChatInfo.SendChatMessage, text, chatType, language, target)
end

local function sendHeldChat()
  local lines = heldChat
  heldChat = {}
  for i, l in ipairs(lines) do
    C_Timer.After((i - 1) * 0.4, function() ns.SendChat(l[1], l[2], l[3], l[4]) end)
  end
end

-- Open the chat box with this text in it.
function ns.OpenChat(text)
  ChatFrameUtil.OpenChat(text)
  return true
end

function ns.First(...)
  for i = 1, select("#", ...) do
    local f = select(i, ...)
    if type(f) == "function" then return f end
  end
end

function ns.Clean(s)
  return ((tostring(s or "")):gsub("%" .. ns.SEP, ""))
end

-- Lowercase name without realm, for matching the same player across messages.
-- Called constantly on the same few hundred names, so the answers are kept.
local keys, keyCount = {}, 0
function ns.Key(name)
  local k = keys[name or ""]
  if k then return k end
  k = (tostring(name or ""):gsub(REALM, "")):lower()
  if keyCount > 20000 then keys, keyCount = {}, 0 end
  keys[name or ""] = k
  keyCount = keyCount + 1
  return k
end

------------------------------------------------------------------------
-- Sending, within the game's limits
------------------------------------------------------------------------
-- WoW silently drops addon messages sent too fast: each prefix gets a small
-- burst allowance that refills about once a second. Every message goes
-- through this queue, which stays under that limit and sends the most
-- important messages first. Bulk catch-up data uses a second prefix, so it
-- has its own allowance and never holds up live alerts or loot bids.
ns.PREFIX_BULK = "TheImperiumB"
local BURST, REFILL = 8, 0.9            -- messages, and messages per second, per prefix
local MAX_BULK = 600                    -- bounded bulk queue; producers apply backpressure
local URGENT = { B1 = true, B2 = true, B3 = true, B4 = true, B5 = true, K = true, D2 = true,
  S = true, L = true, W = true, L1 = true, L2 = true, L3 = true, L4 = true, WA = true }
local queues = { {}, {}, {} }           -- 1 urgent, 2 normal, 3 bulk
local tokens = {}
local lastRefill
local bulkReady = {}                    -- name key -> true once they're known to read the bulk prefix

local function encode(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[i] = ns.Clean((select(i, ...))) end
  return table.concat(parts, ns.SEP)
end

local function enqueue(level, prefix, channel, target, text)
  if level == 3 and #queues[3] >= MAX_BULK then
    if ns.RecordIssue then ns.RecordIssue("bulk queue full") end
    return false
  end
  table.insert(queues[level], { prefix = prefix, channel = channel, target = target, text = text, tries = 0, guild = GetGuildInfo("player") })
  return true
end

function ns.BulkCapacity() return MAX_BULK - #queues[3] end

-- True only when you've really left or changed guild since `queuedIn`. Right
-- after logging in the game doesn't know your guild's name yet (nil); that
-- isn't a change, so nothing queued then is thrown away.
function ns.GuildChanged(queuedIn)
  if not queuedIn then return false end
  if not IsInGuild() then return true end
  local now = GetGuildInfo("player")
  return now ~= nil and now ~= queuedIn
end

local THROTTLED, LOCKDOWN = {}, 11
local function throttleResults()
  local r = Enum and Enum.SendAddonMessageResult
  if r then
    for _, name in ipairs({ "AddonMessageThrottle", "ChannelThrottle", "GeneralError" }) do
      if r[name] then THROTTLED[r[name]] = true end
    end
    LOCKDOWN = r.AddOnMessageLockdown or LOCKDOWN
  end
end

-- An addon message from a guildmate (or from you): run its handler.
function ns.HandleAddonMessage(prefix, text, channel, sender)
  -- Private messages are only accepted from guild members.
  local member = sender and ns.RankOf and ns.RankOf(sender) ~= nil
  local trusted = channel == "GUILD" or ((channel == "WHISPER" or channel == "RAID" or channel == "OFFICER") and member)
  if (prefix == ns.PREFIX or prefix == ns.PREFIX_BULK) and trusted and sender and type(text) == "string" and #text <= 255 then
    local parts = { strsplit(ns.SEP, text) }
    local handler = handlers[parts[1]]
    if handler then
      ns.busy = (ns.busy or 0) + 1 -- (see ns.RefreshPanel)
      safely("message " .. tostring(parts[1]), handler, parts, sender, channel)
      ns.busy = ns.busy - 1
    end
    if ns.NoteAddonUser and channel ~= "RAID" then ns.NoteAddonUser(sender) end
    if ns.HeardFrom then ns.HeardFrom(sender) end
  end
end

-- Send one message now. Returns false if the game said to slow down.
-- The name to whisper a guildmate by. Some game clients report a sender as
-- "Name Realm", which the server can't whisper ("No player named ... is
-- currently playing"): use the roster's name for them, or "Name-Realm".
-- Returns nil for a guildmate the roster shows offline (don't whisper them).
function ns.WhisperName(target)
  if type(target) ~= "string" or target == "" then return nil end
  local m = ns.Member and ns.Member(target)
  if m then
    if m.online == false then return nil end
    target = m.name or target
  end
  if target:find(" ", 1, true) then
    local name, realm = target:match("^(%S+)%s+%(?(.-)%)?$")
    if name then target = (realm ~= "" and (name .. "-" .. realm:gsub("%s+", ""))) or name end
  end
  return target
end

local function deliver(m)
  if ns.GuildChanged(m.guild) then
    if ns.RecordIssue then ns.RecordIssue("queued message cancelled after guild change") end
    return true
  end
  if (m.channel == "GUILD" or m.channel == "OFFICER") and not IsInGuild() then return true end
  if m.channel == "RAID" and not ns.InHomeRaid() then return true end
  if m.channel == "WHISPER" then
    m.target = ns.WhisperName(m.target)
    if not m.target then
      if ns.RecordIssue then ns.RecordIssue("whisper recipient offline") end
      return true
    end
  end
  if ns.ChatLocked() then return "held" end
  if m.channel == "WHISPER" then ns.NoteWhispered(m.target) end
  local ok, result = pcall(C_ChatInfo.SendAddonMessage, m.prefix, m.text, m.channel, m.target)
  if not ok then
    if ns.RecordIssue then ns.RecordIssue("transport API failure") end
    return false
  end
  if result == LOCKDOWN then lockedAt = GetTime() return "held" end
  if result == false or THROTTLED[result] then return false end
  -- Everyone in the guild (or raid) gets it, you included: handle your own
  -- copy here rather than waiting for the game to send it back, which not
  -- every game client does.
  if m.channel == "GUILD" or m.channel == "RAID" then
    local me = ns.fullName(UnitName("player"))
    C_Timer.After(0, function() ns.HandleAddonMessage(m.prefix, m.text, m.channel, me) end)
  end
  return true
end

------------------------------------------------------------------------
-- Guildmates who just logged off
--
-- The game says "X has gone offline" at once, but the guild roster only
-- catches up a little later. Messages queued for them in between (answers to
-- what they asked at login) would each bring back "No player named X is
-- currently playing". So: mark them offline the moment the game says so and
-- drop what's queued for them; and if one gets through anyway, hide that line,
-- but only for a name Warcrest itself whispered in the last half minute
-- (whispers you send yourself still show it).
------------------------------------------------------------------------
local WHISPER_ECHO = 30 -- seconds a "No player named" line can follow our whisper
local whisperedAt = {}

-- Names compared without case, spaces or the dash ("Bambo Dreadborne", "Bambo-Dreadborne").
local function plain(name)
  return type(name) == "string" and name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h%[?(.-)%]?|h", "%1")
    :lower():gsub("[%s%-]", "") or ""
end

function ns.NoteWhispered(target)
  whisperedAt[plain(target)] = GetTime()
end

------------------------------------------------------------------------
-- Whispering someone who may have just logged off
--
-- The game's "No player named X" answer can't always be read (Warcrest can't
-- hide it or learn from it then), and the guild roster only refreshes when
-- asked, at most every 10 seconds. And the roster can say someone is online
-- when the server says they aren't (6.5.1: ten lines for one guildmate). So
-- whispers never rely on either:
--   * one at a time per person, a moment apart (never a burst of 8);
--   * addon whispers only go to guild members;
--   * guildmates on 6.5.1 or later: unless they've said something in the last
--     20 seconds (and had at most 4 whispers since), ask "are you there?"
--     first (WP); their Warcrest answers at once (WA). No answer in 10
--     seconds: drop everything queued for them and leave them alone for 5
--     minutes, or until they say something;
--   * older versions can't answer, and never answer bulk data even when it
--     arrives: after 2 unanswered, wait for a fresh roster and drop the rest if
--     it shows they've gone (as in 6.0.2).
------------------------------------------------------------------------
local PACE, UNANSWERED, CHECK_WAIT, TRUST = 0.4, 2, 12, 60
local FRESH, BATCH, PROBE_WAIT, MUTE = 20, 4, 10, 300
local PROBE_SINCE = "6.5.1"
local lastTo, sentSinceHeard, checkSince, trustedUntil = {}, {}, {}, {}
local heardAt, probeAt, mutedUntil = {}, {}, {}
local whisperLog, LOG_MAX = {}, 8
local rosterSeenAt -- when the guild roster last came in (see ns.RosterRefreshed)

function ns.HeardFrom(sender)
  local k = plain(sender)
  sentSinceHeard[k], heardAt[k], probeAt[k], mutedUntil[k] = 0, GetTime(), nil, nil
end

-- Does this guildmate's Warcrest answer "are you there?" (6.5.1 and later)?
local function answersProbes(target)
  local v = (ns.versions and ns.versions[ns.fullName(target)])
    or (ns.db and ns.db.addonUsers and ns.db.addonUsers[ns.Key(target)] and ns.db.addonUsers[ns.Key(target)].version)
  return v ~= nil and ns.CompareVersions and ns.CompareVersions(v, PROBE_SINCE) >= 0
end

-- The last whispers sent (for bug reports): { t, target, kind }.
function ns.WhisperLog() return whisperLog end

local function noteSent(m, now)
  local k = plain(m.target)
  lastTo[k] = now
  sentSinceHeard[k] = (sentSinceHeard[k] or 0) + 1
  table.insert(whisperLog, { t = now, target = m.target, kind = (m.text or ""):match("^[^" .. ns.SEP .. "]*") })
  while #whisperLog > LOG_MAX do table.remove(whisperLog, 1) end
end

local dropQueuedTo, sendProbe -- (below)

-- May this whisper go now? true, "wait" (try again in a moment) or "drop".
local function whisperReady(m, now)
  local target = ns.WhisperName(m.target)
  if not target then return true end -- (deliver drops it: offline)
  local roster = ns.GetRoster and ns.GetRoster() or {}
  if #roster > 0 and ns.Member and not ns.Member(target) then return "drop" end
  local k = plain(target)
  if mutedUntil[k] then
    if now < mutedUntil[k] then return "drop", "not answering" end
    mutedUntil[k] = nil
  end
  if lastTo[k] and now - lastTo[k] < PACE then return "wait" end
  if m.probe then return true end
  if answersProbes(target) then
    if heardAt[k] and now - heardAt[k] <= FRESH and (sentSinceHeard[k] or 0) < BATCH then return true end
    if not probeAt[k] then
      probeAt[k] = now
      sendProbe(target)
      return "wait"
    end
    if now - probeAt[k] < PROBE_WAIT then return "wait" end
    -- No answer: they can't be reached, whatever the roster says.
    probeAt[k], mutedUntil[k] = nil, now + MUTE
    dropQueuedTo(k)
    return "drop", "not answering"
  end
  -- (Older versions: they never answer bulk data even when it arrives, so
  -- silence can't mean "gone". The roster decides, as in 6.0.2.)
  if (sentSinceHeard[k] or 0) >= UNANSWERED and not (trustedUntil[k] and now < trustedUntil[k]) then
    if not checkSince[k] then
      checkSince[k] = now
      if ns.RequestRoster then ns.RequestRoster() end
      return "wait"
    end
    local fresh = rosterSeenAt and rosterSeenAt > checkSince[k]
    if not fresh and now - checkSince[k] < CHECK_WAIT then return "wait" end
    checkSince[k] = nil
    trustedUntil[k] = now + TRUST
    sentSinceHeard[k] = 0
  end
  return true
end

-- A game message format ("%s has gone offline.") as a pattern that captures the name.
local function formatPattern(fmt, fallback)
  fmt = type(fmt) == "string" and fmt or fallback
  local parts = {}
  -- (the "%s" added at the end makes the text after the last one a piece too)
  for piece in (fmt .. "%s"):gmatch("(.-)%%s") do parts[#parts + 1] = (piece:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
  return "^" .. table.concat(parts, "(.+)") .. "$"
end
local OFFLINE = formatPattern(_G.ERR_FRIEND_OFFLINE_S, "%s has gone offline.")
local NOT_FOUND = formatPattern(_G.ERR_CHAT_PLAYER_NOT_FOUND_S, "No player named '%s' is currently playing.")

-- Someone just logged off (or the server says they aren't on): stop messaging them.
dropQueuedTo = function(key)
  for _, q in ipairs(queues) do
    for i = #q, 1, -1 do
      if q[i].channel == "WHISPER" and plain(q[i].target) == key then table.remove(q, i) end
    end
  end
end

-- "Are you there?": jumps the queue, and waits only for the pace.
sendProbe = function(target)
  table.insert(queues[1], 1, { prefix = ns.PREFIX, channel = "WHISPER", target = target, text = encode("WP"), tries = 0,
    guild = GetGuildInfo("player"), probe = true })
end

function ns.MarkOffline(name)
  local m = ns.Member and ns.Member((name:gsub(" ", "-")))
  if not m and ns.Member then m = ns.Member(name) end
  if m then m.online = false end
  dropQueuedTo(plain(name))
end

-- (Registered with the other events below, once ns.OnEvent exists.)
local function onSystemMessage(msg)
  -- In battlegrounds and instances the game can hand over "secret" lines that
  -- can't be read; touching one is an error, so leave those alone.
  msg = ns.Usable(msg)
  if type(msg) ~= "string" then return end
  local who = msg:match(OFFLINE) or msg:match(NOT_FOUND)
  if who then ns.MarkOffline((who:gsub("|H.-|h%[?(.-)%]?|h", "%1"))) end
end

-- "[Name] has joined the battle." / "Name has left the battle.": a line for
-- every player coming and going in a battleground. Hidden there unless
-- Settings > General > PvP says otherwise (6.5.3).
local bgLines
local function isBattlegroundComing(text)
  if not bgLines then
    bgLines = {}
    for _, g in ipairs({ "ERR_BG_PLAYER_JOINED_SS", "ERR_BG_PLAYER_LEFT_S" }) do
      local pattern = ns.FormatToPattern(_G[g])
      if pattern then bgLines[#bgLines + 1] = pattern end
    end
  end
  for _, pattern in ipairs(bgLines) do
    if text:match(pattern) then return true end
  end
  return false
end
ns.IsBattlegroundJoinLine = isBattlegroundComing

local function hideOurEcho(_, _, msg, ...)
  -- This runs for every system line shown in chat: a secret one (battlegrounds)
  -- must pass through untouched, or the chat window errors on each one.
  local readable = ns.Usable(msg)
  if type(readable) == "string" then
    local who = readable:match(NOT_FOUND)
    local at = who and whisperedAt[plain(who)]
    if at and GetTime() - at <= WHISPER_ECHO then return true end
    if ns.db and ns.db.hideBGJoins ~= false and ns.InBattleground and ns.InBattleground()
      and isBattlegroundComing(readable) then
      return true
    end
  end
  return false, msg, ...
end
local function addEchoFilter()
  local add = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or _G.ChatFrame_AddMessageEventFilter
  if type(add) == "function" then pcall(add, "CHAT_MSG_SYSTEM", hideOurEcho) end
end

local locked    -- addon chat was locked last tick
local unlocking -- it just ended: once a message goes out, send the rest
-- After a long lockdown (a battleground, a boss fight), guildmates may have
-- logged off without Warcrest seeing it: the game's "has gone offline" lines
-- can't be read in there, nor its "No player named" answers just after. So
-- whispers wait for a fresh guild roster (at most a few seconds) and only go
-- to those still online.
local LONG_LOCK, ROSTER_WAIT = 10, 5
local lockedSince, rosterWait
function ns.RosterRefreshed() rosterWait, rosterSeenAt = nil, GetTime() end
local function unlocked()
  unlocking, toldLocked = nil, nil
  sendHeldChat()
  if ns.OnChatUnlocked then ns.OnChatUnlocked() end
end

local function pump()
  if ns.ChatLocked() then
    if not locked then
      locked = true
      if ns.QueueSize() > 0 or #heldChat > 0 then noteHeld() end
    end
    lockedSince = lockedSince or GetTime()
    return
  end
  if locked then
    locked, unlocking = nil, true
    if lockedSince and GetTime() - lockedSince >= LONG_LOCK and ns.RequestRoster then
      rosterWait = GetTime() + ROSTER_WAIT
      ns.RequestRoster()
    end
    if ns.QueueSize() == 0 then unlocked() end
  end
  lockedSince = nil
  local now = GetTime()
  if rosterWait and now >= rosterWait then rosterWait = nil end
  local elapsed = lastRefill and (now - lastRefill) or 0
  lastRefill = now
  tokens[ns.PREFIX] = math.min(BURST, (tokens[ns.PREFIX] or BURST) + elapsed * REFILL)
  tokens[ns.PREFIX_BULK] = math.min(BURST, (tokens[ns.PREFIX_BULK] or BURST) + elapsed * REFILL)
  -- (Nothing waiting, the usual case: done. This runs ten times a second.)
  if not (queues[1][1] or queues[2][1] or queues[3][1]) then return end
  for level = 1, 3 do
    local q = queues[level]
    local i = 1
    while q[i] do
      -- Nothing more can go out this tick: stop, rather than look through a long queue.
      -- (Only bulk data, level 3, ever uses the second prefix.)
      if tokens[ns.PREFIX] < 1 and (level < 3 or tokens[ns.PREFIX_BULK] < 1) then break end
      local m = q[i]
      local ready, why = true, nil
      if m.channel == "WHISPER" then
        if rosterWait then ready = "wait" else ready, why = whisperReady(m, now) end
      end
      if ready == "drop" then
        if ns.RecordIssue then
          ns.RecordIssue(why == "not answering" and "whisper to someone not answering" or "whisper to someone outside the guild")
        end
        if q[i] == m then table.remove(q, i) end
      elseif ready == "wait" then
        -- (See LONG_LOCK and whisperReady.)
        i = i + 1
      else
        -- Bulk data on the main prefix always leaves room for alerts and bids.
        local need = (level == 3 and m.prefix == ns.PREFIX) and 4 or 1
        if tokens[m.prefix] >= need then
          tokens[m.prefix] = tokens[m.prefix] - 1
          local sent = deliver(m)
          if sent == "held" then
            -- Addon chat is locked (a boss fight, say): keep it all for later.
            tokens[m.prefix] = tokens[m.prefix] + 1
            locked = true
            noteHeld()
            return
          elseif sent then
            table.remove(q, i)
            if m.channel == "WHISPER" and m.target then noteSent(m, now) end
            if unlocking then unlocked() end
          else
            -- The game held it back: wait a moment, then try again (a few times).
            tokens[m.prefix] = 0
            m.tries = m.tries + 1
            if m.tries > 5 then
              if ns.RecordIssue then ns.RecordIssue("transport retries exhausted") end
              table.remove(q, i)
            else i = i + 1 end
          end
        else
          i = i + 1
        end
      end
    end
  end
end

-- Started once the addon has loaded (see the end of this file).
ns.StartSendQueue = function()
  throttleResults()
  C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX_BULK)
  C_Timer.NewTicker(0.1, pump)
end

-- Can this guildmate read the bulk prefix? (Version 2.6.0 and later.)
local function readsBulk(target)
  local k = ns.Key(target)
  if bulkReady[k] then return true end
  local v = (ns.versions and ns.versions[ns.fullName(target)])
    or (ns.db and ns.db.addonUsers and ns.db.addonUsers[k] and ns.db.addonUsers[k].version)
  if v and ns.CompareVersions(v, "2.6.0") >= 0 then bulkReady[k] = true return true end
  return false
end

-- Send a message to one guildmate's addon only.
function ns.SendTo(target, ...)
  local text = encode(...)
  enqueue(URGENT[(...)] and 1 or 2, ns.PREFIX, "WHISPER", target, text)
end

-- Send a message to everyone in your raid running the addon.
function ns.SendRaid(...)
  if not ns.InHomeRaid() then return end
  enqueue(URGENT[(...)] and 1 or 2, ns.PREFIX, "RAID", nil, encode(...))
end

-- Bulk data for one guildmate (catch-up history), sent after everything else.
function ns.QueueTo(target, ...)
  return enqueue(3, readsBulk(target) and ns.PREFIX_BULK or ns.PREFIX, "WHISPER", target, encode(...))
end

-- Send a message to every guildmate running the addon.
function ns.Send(...)
  if not IsInGuild() then return end
  enqueue(URGENT[(...)] and 1 or 2, ns.PREFIX, "GUILD", nil, encode(...))
end

-- Send a message to the guild's officers only (those who can hear officer chat).
function ns.SendOfficers(...)
  if not IsInGuild() then return end
  enqueue(2, ns.PREFIX, "OFFICER", nil, encode(...))
end

-- How many messages are waiting (for troubleshooting).
function ns.QueueSize()
  return #queues[1] + #queues[2] + #queues[3]
end

function ns.fullName(name)
  if not name then return nil end
  -- "Name Realm" or "Name (Realm Name)", as some game clients write it: "Name-RealmName".
  if name:find("[%s%(]") then
    local short, realm = name:match("^([^%s%(]+)%s*%(?(.-)%)?%s*$")
    if short then
      realm = (realm or ""):gsub("[%s%-]", "")
      name = realm ~= "" and (short .. "-" .. realm) or short
    end
  end
  if name:find("-", 1, true) then return name end
  local realm = GetNormalizedRealmName and GetNormalizedRealmName()
  return realm and (name .. "-" .. realm) or name
end

-- Is this you? By name, without the realm: the game may add a realm to your
-- own messages that doesn't match the one it reports for you, and a guild (and
-- everyone in it) is on one realm.
function ns.IsMe(name)
  if type(name) ~= "string" or name == "" then return false end
  local me = UnitName("player")
  if not me then return false end
  return (name:gsub(REALM, "")):lower() == me:lower()
end

-- Turn a Blizzard format string like "%s has promoted %s to %s." into a pattern.
-- Also returns which argument each capture is, for formats like
-- "%2$s has promoted %1$s" where the order is swapped.
local function escape(str)
  return (str:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"))
end

function ns.FormatToPattern(fmt)
  if type(fmt) ~= "string" then return nil end
  local out, order, seq, i = {}, {}, 0, 1
  while i <= #fmt do
    local s, e, pos, conv = fmt:find("%%(%d*)%$?([sd])", i)
    if not s then
      out[#out + 1] = escape(fmt:sub(i))
      break
    end
    out[#out + 1] = escape(fmt:sub(i, s - 1))
    seq = seq + 1
    order[#order + 1] = tonumber(pos) or seq
    out[#out + 1] = (conv == "d") and "(%d+)" or "(.+)"
    i = e + 1
  end
  return "^" .. table.concat(out) .. "$", order
end

local function parseVersion(v)
  local a, b, c = tostring(v or ""):match("^(%d+)%.?(%d*)%.?(%d*)")
  return tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0
end

-- 1 if a is newer than b, -1 if older, 0 if the same.
function ns.CompareVersions(a, b)
  local a1, a2, a3 = parseVersion(a)
  local b1, b2, b3 = parseVersion(b)
  if a1 ~= b1 then return a1 > b1 and 1 or -1 end
  if a2 ~= b2 then return a2 > b2 and 1 or -1 end
  if a3 ~= b3 then return a3 > b3 and 1 or -1 end
  return 0
end

------------------------------------------------------------------------
-- Module registration
------------------------------------------------------------------------
function ns.OnLoad(fn) inits[#inits + 1] = fn end

function ns.OnEvent(event, fn)
  if not events[event] then
    events[event] = {}
    -- A game client without this event (each version has its own set) says so
    -- with an error: skip it rather than stop loading.
    pcall(frame.RegisterEvent, frame, event)
  end
  table.insert(events[event], fn)
end

function ns.OnMessage(kind, fn) handlers[kind] = fn end

-- "Are you there?" from a guildmate about to whisper you: answer at once (see whisperReady).
ns.OnMessage("WP", function(_, sender) ns.SendTo(sender, "WA") end)
ns.OnMessage("WA", function() end) -- (hearing it is the answer: ns.HeardFrom)

ns.OnEvent("CHAT_MSG_SYSTEM", onSystemMessage)
ns.OnLoad(addEchoFilter)

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "ADDON_LOADED" then
    if ... ~= ADDON_NAME then
      local list = ns.db and events.ADDON_LOADED
      if list then for _, fn in ipairs(list) do safely("ADDON_LOADED", fn, ...) end end
      return
    end
    ns.isNewInstall = WarcrestDB == nil
    if type(WarcrestDB) ~= "table" then WarcrestDB = {} end
    ns.db = WarcrestDB
    ns.version = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "0"
    C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX)
    for _, fn in ipairs(inits) do safely("startup", fn) end
    return
  end
  if not ns.db then return end

  if event == "CHAT_MSG_ADDON" then
    local prefix, text, channel, sender = ...
    -- During a lockdown the game can hand these over as secret values: skip them.
    if not (ns.Usable(prefix) and ns.Usable(text) and ns.Usable(channel) and ns.Usable(sender)) then return end
    -- Your own guild and raid messages are handled as they're sent (see deliver),
    -- since some game clients send them back to you and some don't.
    if (channel == "GUILD" or channel == "RAID") and sender and ns.IsMe(sender) then return end
    ns.HandleAddonMessage(prefix, text, channel, sender)
    return
  end

  local list = events[event]
  if list then
    -- While game events and guildmates' messages are handled, window redraws
    -- are bunched together (see ns.RefreshPanel).
    ns.busy = (ns.busy or 0) + 1
    for _, fn in ipairs(list) do safely(event, fn, ...) end
    ns.busy = ns.busy - 1
  end
end)

------------------------------------------------------------------------
-- Alerts and quiet mode
------------------------------------------------------------------------
-- Every alert goes through ns.Notify. In quiet mode, alerts are held and
-- shown together once you're out of the dungeon, raid or combat, or your
-- quiet hours are over: a count of each kind, then the latest few.
local held = {}
local MAX_HELD = 200
local SHOW_HELD = 6

-- Quiet hours (Settings > General): from quietFrom to quietTo o'clock, your
-- computer's time. 23 to 7 runs over midnight.
function ns.InQuietHours(hour)
  local db = ns.db
  if not db.quietHours then return false end
  local from, to = tonumber(db.quietFrom) or 23, tonumber(db.quietTo) or 7
  hour = hour or tonumber(date("%H"))
  if from == to then return false end
  local inside
  if from < to then inside = hour >= from and hour < to else inside = hour >= from or hour < to end
  -- Weekdays only: quiet hours that start on a Friday or Saturday evening don't count.
  if inside and db.quietWeekdays then
    local started = (from > to and hour < to) and (time() - 86400) or time()
    local wday = tonumber(date("%w", started)) -- 0 Sunday ... 6 Saturday
    if wday == 5 or wday == 6 then return false end
  end
  return inside
end

-- Inside a dungeon, raid or scenario: no enemy players can be there, so the
-- scans that look for them (Wanted, enemy guilds, who's attacking you) rest.
-- Checked at most once a second.
local pveAt, pve = -1, false
function ns.InPvEInstance()
  local now = GetTime()
  if now - pveAt < 1 then return pve end
  pveAt = now
  local ok, inInstance, instanceType = pcall(IsInInstance)
  pve = ok and inInstance and (instanceType == "party" or instanceType == "raid" or instanceType == "scenario") or false
  return pve
end

function ns.IsQuiet()
  local db = ns.db
  if ns.InQuietHours() then return true end
  if db.quietInstances then
    local inInstance, instanceType = IsInInstance()
    if inInstance and (instanceType == "party" or instanceType == "raid" or instanceType == "scenario") then
      return true
    end
  end
  if db.quietCombat then
    local ok, inCombat = pcall(UnitAffectingCombat, "player")
    if InCombatLockdown() or (ok and ns.Usable(inCombat)) then return true end
  end
  -- Away from the keyboard: held like quiet hours, summed up when you're back.
  if db.quietAFK ~= false and UnitIsAFK then
    local ok, afk = pcall(UnitIsAFK, "player")
    if ok and ns.Usable(afk) then return true end
  end
  return false
end


-- How alerts show on screen: "banner" (Warcrest's own), "warning" (the game's
-- raid warning text) or "off" (chat only).
function ns.AlertStyle()
  local s = ns.db.alertStyle
  if s then return s end
  return ns.db.warning == false and "off" or "banner"
end

-- chat: the chat line. warning: the on-screen text (defaults to chat).
-- sound: a SOUNDKIT id to play instead of the kind's sound (rarely needed: each
-- kind has a sound you can choose in Settings > Sounds, Core/Sounds.lua).
-- kind: what it is, for the banner's colour, icon and heading (UI/Banner.lua)
-- and the sound; title overrides the heading.
-- who: the guildmate it's about, for their rep border on the banner.
function ns.Notify(chat, warning, sound, force, kind, title, who)
  ns.LogAlert(chat, kind)
  -- Muted for today (right-click on one of their banners): chat only.
  if who and not force and ns.MutedToday(who) then ns.Say(chat) return end
  if not force and ns.IsQuiet() then
    if #held < MAX_HELD then held[#held + 1] = { chat = chat, kind = kind } end
    return
  end
  ns.Say(chat)
  local style = ns.AlertStyle()
  if style == "banner" and ns.ShowBanner then
    -- The banner has its own icon: drop the little ones around the text.
    local text = (ns.Unlink and ns.Unlink(warning or chat) or (warning or chat)):gsub("|T.-|t", ""):gsub("^%s+", ""):gsub("%s+$", "")
    -- One colour around everything: the banner's own white reads better under its coloured heading.
    local inner = text:match("^|c%x%x%x%x%x%x%x%x(.*)|r$")
    if inner and not inner:find("|c", 1, true) then text = inner end
    local _, merged = ns.ShowBanner(kind, text, title, who)
    if merged then return end -- counted into the banner already showing: no second sound
  elseif style ~= "off" then
    pcall(RaidWarningUtil.AddMessage, ns.Unlink and ns.Unlink(warning or chat) or (warning or chat), ChatTypeInfo["RAID_WARNING"])
  end
  if sound then
    if ns.db.sound then pcall(PlaySound, sound, ns.db.soundChannel or "Master") end
  elseif ns.PlayAlertSound then
    ns.PlayAlertSound(kind)
  end
end

-- Guildmates whose alerts are muted for the rest of the day (banners and sounds;
-- the chat line stays). Cleared when the day changes, or with /warcrest unmute.
local function mutedList()
  local today = date("%Y-%m-%d")
  local m = ns.db and ns.db.mutedWho
  if type(m) ~= "table" or m.day ~= today then
    m = { day = today, keys = {} }
    if ns.db then ns.db.mutedWho = m end
  end
  return m.keys
end

function ns.MutedToday(who)
  if not who or who == "" or not ns.db then return false end
  return mutedList()[ns.Key(ns.Ambiguate(who, "short"))] == true
end

function ns.MuteToday(who)
  if not who or who == "" then return end
  mutedList()[ns.Key(ns.Ambiguate(who, "short"))] = true
  ns.Say(ns.TF("Alerts about %s are muted until tomorrow. /warcrest unmute brings them back.", ns.Ambiguate(who, "short")))
end

function ns.UnmuteAll()
  if ns.db then ns.db.mutedWho = nil end
  ns.Say(ns.T("Alerts about everyone are back on."))
end

-- The last alerts, newest last, so a banner that went by too fast can be read
-- again (/warcrest last). Kept between sessions.
local ALERT_LOG_MAX = 50
function ns.LogAlert(chat, kind)
  if not ns.db then return end
  local log = ns.db.alertLog
  if type(log) ~= "table" then log = {}; ns.db.alertLog = log end
  log[#log + 1] = { t = GetServerTime(), text = tostring(chat or ""), kind = kind }
  while #log > ALERT_LOG_MAX do table.remove(log, 1) end
end

function ns.AlertLog() return type(ns.db.alertLog) == "table" and ns.db.alertLog or {} end

-- Print the last n alerts again, oldest first.
function ns.ShowLastAlerts(n)
  local log = ns.AlertLog()
  if #log == 0 then ns.Say(ns.T("No alerts yet.")) return 0 end
  n = math.min(#log, n or 5)
  ns.Say(ns.TP(n, "The last alert:", "The last %d alerts:", n))
  for i = #log - n + 1, #log do
    local a = log[i]
    print("   " .. "|cff8a8f98" .. date("%H:%M", a.t) .. "|r  " .. a.text)
  end
  return n
end

-- "5 guild kills, 2 members down": what came in while you were quiet, by kind.
function ns.HeldSummary(list)
  local counts, order = {}, {}
  for _, h in ipairs(list) do
    local k = h.kind or "other"
    if not counts[k] then order[#order + 1] = k end
    counts[k] = (counts[k] or 0) + 1
  end
  table.sort(order, function(a, b) return counts[a] > counts[b] end)
  local parts = {}
  for _, k in ipairs(order) do
    local kd = ns.BANNER_KINDS and ns.BANNER_KINDS[k]
    parts[#parts + 1] = ("%d %s"):format(counts[k], ns.T(kd and kd.title or "Guild alert"))
  end
  return table.concat(parts, ", ")
end

local function flushHeld()
  if #held == 0 or ns.IsQuiet() then return end
  ns.Say(ns.TP(#held, "While you were busy, %d alert came in:", "While you were busy, %d alerts came in:", #held)
    .. " " .. ns.HeldSummary(held))
  local from = math.max(1, #held - SHOW_HELD + 1)
  for i = from, #held do print("   " .. held[i].chat) end
  if from > 1 then print("   " .. ns.TF("...and %d more on the Kills and other tabs.", from - 1)) end
  wipe(held)
  if ns.db.sound and ns.PlaySoundID then ns.PlaySoundID("wc:NotifyDing") end
end
-- Quiet hours end on their own: look once a minute.
ns.OnLoad(function() C_Timer.NewTicker(60, flushHeld) end)
-- Back from being away: the summary straight away.
ns.OnEvent("PLAYER_FLAGS_CHANGED", function(unit)
  if unit == "player" then C_Timer.After(1, flushHeld) end
end)

-- Where the player is on the map: mapID, x, y (x and y from 0 to 1).
-- Returns nothing where the game hides your position, such as in instances.
function ns.PlayerPosition()
  if not (C_Map and C_Map.GetBestMapForUnit) then return end
  local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
  mapID = ok and ns.Usable(mapID)
  if not mapID then return end
  local ok2, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
  if not (ok2 and pos) then return end
  local ok3, x, y = pcall(pos.GetXY, pos)
  x, y = ok3 and ns.Usable(x), ok3 and ns.Usable(y)
  if type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0) then return end
  return mapID, x, y
end

-- Login greeting, then let modules sync once the guild roster is ready.
ns.OnEvent("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
  if isLogin then
    ns.Say("v" .. ns.version .. " loaded. Type |cffffffff/warcrest|r (or |cffffffff/wc|r) to open it, or |cffffffff/warcrest help|r for help.")
  end
  if isLogin or isReload then
    C_Timer.After(8, function()
      if not IsInGuild() then return end
      if ns.RequestRoster then ns.RequestRoster() end
      if ns.OnGuildReady then
        for _, fn in ipairs(ns.OnGuildReady) do fn() end
      end
    end)
  end
end)
ns.OnGuildReady = {}

-- The Warcrest website: guides, every achievement, and a contact form.
ns.WEBSITE = "https://warcrest-addon.com/"
ns.DISCORD = "https://discord.gg/qeSMwQWyPR"

ns.OnEvent("PLAYER_REGEN_ENABLED", function() C_Timer.After(1, flushHeld) end)
ns.OnEvent("ZONE_CHANGED_NEW_AREA", function() C_Timer.After(2, flushHeld) end)
ns.OnEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(3, flushHeld) end)

-- The game stopped something Warcrest tried (an "interface action failed").
-- Say what, and keep it for /warcrest report, with where it came from.
local toldAbout = {} -- what's been said once this session
local function blocked(kind, who, func)
  if who ~= ADDON_NAME then return end
  local f = tostring(func)
  local about = f:find("ChatFrame") and "chat" or (f:find("Guild") and "guild") or f
  if not toldAbout[about] then
    toldAbout[about] = true
    if about == "chat" then
      ns.Say(ns.db.chatTitles
        and ns.T("The game blocked a chat window action in combat because Warcrest changes chat lines for titles. Turn off Show titles in chat (My Character > Achievements > Titles) and type /reload.")
        or ns.T("The game blocked a chat window action in combat. If it keeps happening, type /reload, and send /warcrest report if it comes back."))
    elseif about == "guild" then
      ns.Say(ns.TF("The game blocked %s for addons. Use the regular Guild window for that action.", f))
    else
      ns.Say(ns.TF("The game blocked %s for addons. If it keeps happening, send /warcrest report.", f))
    end
  end
  -- What Warcrest was doing just before, newest first (the stack here is only this handler's).
  local before = {}
  local n = recentWork.last or 0
  for i = 0, 5 do
    local w = recentWork[(n - i - 1) % 6 + 1]
    if w and not before[w] then before[#before + 1] = w; before[w] = true end
  end
  local where = table.concat(before, ", ")
  if ns.chatTitleSeen and ns.chatTitleSeen.lines > 0 then where = where .. "; titles in chat on" end
  local text = (kind .. ": " .. tostring(func) .. " (in combat: " .. tostring(InCombatLockdown()) .. ") after " .. where):sub(1, 300)
  local last = ns.recentErrors[#ns.recentErrors]
  if last and last.text == text then
    last.n, last.t = last.n + 1, time()
  else
    ns.recentErrors[#ns.recentErrors + 1] = { text = text, n = 1, t = time() }
    if #ns.recentErrors > 10 then table.remove(ns.recentErrors, 1) end
  end
end
ns.OnEvent("ADDON_ACTION_BLOCKED", function(who, func) blocked("blocked", who, func) end)
ns.OnEvent("ADDON_ACTION_FORBIDDEN", function(who, func) blocked("forbidden", who, func) end)

------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------
-- The commands, for "did you mean?" on a typo.
local COMMANDS = { "raids", "calendar", "dkp", "auction", "kills", "wanted", "quiet", "sync", "test", "sound", "warn",
  "minimap", "share", "invite", "council", "raidrecap", "bosses", "profile", "profiles", "craft", "events", "recruit",
  "check", "debug", "addon", "versions", "help", "website", "discord", "attune", "assign", "thanks", "unmute", "last",
  "stats", "levelling", "polls", "orders", "export", "sos", "coming", "flex", "inactive", "report", "access", "start",
  "setup", "updates", "recap", "achievements", "wishlist", "card", "version", "escort", "bring", "quote", "unquote",
  "feed", "pull", "rules", "chars", "guilddiscord", "newmember", "tactics", "nights", "contests", "bgs", "todo", "welcome", "wishtips", "afk", "clock", "monday", "achfriends", "wantedgap", "ach", "size", "find", "search", "bar", "tour",
  "wrapped", "chronicle", "season", "seasons", "renown", "wars" }

local function distance(a, b)
  local prev, cur = {}, {}
  for j = 0, #b do prev[j] = j end
  for i = 1, #a do
    cur[0] = i
    for j = 1, #b do
      local cost = a:sub(i, i) == b:sub(j, j) and 0 or 1
      cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
    end
    prev, cur = cur, prev
  end
  return prev[#b]
end

-- The real command closest to a typo (two letters off at most), or nil.
function ns.ClosestCommand(word)
  word = (word or ""):lower()
  if #word < 3 then return nil end
  local best, bestD
  for _, c in ipairs(COMMANDS) do
    local d = distance(word, c)
    if d <= 2 and d < #c and (not bestD or d < bestD) then best, bestD = c, d end
  end
  return best
end

SLASH_WARCREST1 = "/warcrest"
SLASH_WARCREST2 = "/wc"
SLASH_WARCREST3 = "/imperium" -- the addon's old name, so old habits still work
SLASH_WARCREST4 = "/imp"
SlashCmdList.WARCREST = function(input)
  input = input or ""
  local msg = input:lower():match("^%s*(.-)%s*$")
  local function toggle(key, label)
    ns.db[key] = not ns.db[key]
    ns.Say(label .. ": " .. (ns.db[key] and "on" or "off"))
    if ns.RefreshPanel then ns.RefreshPanel() end
  end
  if msg == "" then
    if ns.TogglePanel then ns.TogglePanel() end
  elseif msg == "raids" or msg == "raid" then
    if ns.OpenPanel then ns.OpenPanel("raids") end
  elseif msg == "calendar" or msg == "cal" then
    if ns.OpenPanel then ns.OpenPanel("calendar") end
  elseif msg == "dkp" then
    if ns.OpenPanel then ns.OpenPanel("dkp") end
  elseif msg:find("^auction") then
    -- /warcrest auction [item link] [minimum bid]
    local raw = input:gsub("^%s*[Aa][Uu][Cc][Tt][Ii][Oo][Nn]%s*", "")
    local link = raw:match("(|c.-|r)") or raw:match("(|H.-|h.-|h)")
    local min = tonumber(raw:match("(%d+)%s*$"))
    if ns.StartAuction then ns.StartAuction(link or "", min or 10, 30) end
  elseif msg:find("^find") or msg:find("^search") then
    -- /warcrest find [words]: Search, anywhere (pages, settings, members, raids, enemies...).
    if ns.OpenSearch then ns.OpenSearch(input:match("^%s*%S+%s+(.-)%s*$")) end
  elseif msg == "tour" then
    -- /warcrest tour: the walk around the window again.
    if ns.StartTour then ns.StartTour() end
  elseif msg == "bar" then
    -- /warcrest bar: the Warcrest bar on or off.
    if ns.SetBarShown then ns.SetBarShown(not ns.BarOn()) end
  elseif msg == "kills" then
    if ns.OpenPanel then ns.OpenPanel("kills") end
  elseif msg == "wanted" then
    if ns.OpenPanel then ns.OpenPanel("wanted") end
  elseif msg == "quiet weekdays" then
    ns.db.quietWeekdays = not ns.db.quietWeekdays
    ns.Say(ns.db.quietWeekdays and ns.T("Quiet hours: weekdays only. Friday and Saturday nights stay loud.")
      or ns.T("Quiet hours: every day."))
  elseif msg == "quiet" then
    ns.db.quietCombat = not ns.db.quietCombat
    ns.Say("Hold alerts during combat: " .. (ns.db.quietCombat and "on" or "off"))
    if ns.RefreshPanel then ns.RefreshPanel() end
  elseif msg == "sync" then
    if ns.RequestHistory then ns.RequestHistory(true) end
    if ns.SyncKills then ns.SyncKills() end
  elseif msg == "test" then
    if ns.TestAlert then ns.TestAlert() end
  elseif msg == "sound" then toggle("sound", "Sound")
  elseif msg == "warn" then
    -- On-screen alerts on (as a banner) or off (chat only).
    local on = ns.AlertStyle() == "off"
    ns.db.alertStyle = on and "banner" or "off"
    ns.db.warning = on
    ns.Say(on and "On-screen alerts on." or "On-screen alerts off: chat only.")
  elseif msg == "minimap" then
    if ns.SetMinimapButtonShown then
      local show = not ns.IsMinimapButtonShown()
      ns.SetMinimapButtonShown(show)
      ns.Say("Minimap button " .. (show and "shown." or "hidden. Type /warcrest minimap to bring it back."))
    end
  elseif msg == "share" then
    ns.ShowShare()
  elseif msg == "invite" then
    ns.ShowInvite()
  elseif msg == "council" or msg == "lc" then
    ns.OpenCouncil()
  elseif msg == "raidrecap" or msg == "night" then
    if ns.ShowLastRaidNight then ns.ShowLastRaidNight() end
  elseif msg == "bosses" or msg == "boss" then
    ns.ShowBossChecks()
  elseif msg == "profile" or msg == "me" then
    if ns.ShowProfileEditor then ns.ShowProfileEditor() end
  elseif msg == "profiles" then
    if ns.ShowProfiles then ns.ShowProfiles() end
  elseif msg:find("^craft") then
    -- /warcrest craft [search]: who in the guild can make something.
    if ns.ShowCrafters then ns.ShowCrafters(input:match("^%s*%S+%s+(.-)%s*$")) end
  elseif msg == "events" or msg == "event" then
    if ns.OpenPanel then ns.OpenPanel("events") end
  elseif msg == "recruit" or msg == "recruits" then
    if ns.OpenPanel then ns.OpenPanel("recruit") end
  elseif msg:find("^check") then
    -- /warcrest check [name]: why achievements have or haven't counted.
    if ns.AchievementCheck then ns.AchievementCheck(input:match("^%s*%S+%s+(%S+)")) end
  elseif msg == "debug" then
    ns.db.debug = not ns.db.debug
    ns.Say("Debug messages " .. (ns.db.debug and "on. Error details will show in chat." or "off."))
  elseif msg == "addon" or msg == "who" then
    if ns.OpenPanel then ns.OpenPanel("addon") end
  elseif msg == "versions" then
    if ns.CheckVersions then ns.CheckVersions() end
  elseif msg == "help" or msg == "?" then
    if ns.ShowHelp then ns.ShowHelp() end
  elseif msg == "website" or msg == "site" or msg == "feedback" or msg == "contact" then
    ns.Say(ns.TF("Guides, every achievement and a contact form for bugs and ideas: %s", "|cffffffff" .. ns.WEBSITE .. "|r"))
    if ns.ShowAnnouncement then ns.ShowAnnouncement() elseif ns.ShowHelp then ns.ShowHelp(nil, true) end
  elseif msg == "attune" or msg == "attunements" or msg == "attunement" then
    if ns.ShowAttunements then ns.ShowAttunements() end
  elseif msg == "assign" or msg == "assignments" or msg:find("^assign ") then
    if ns.ShowAssignments then ns.ShowAssignments() end
  elseif msg == "thanks" or msg == "thank" or msg:find("^thanks? ") or msg:find("^ty ") then
    -- /warcrest thanks Name [what for]: a shout-out for a guildmate.
    local who, why = input:match("^%s*%S+%s+(%S+)%s*(.-)%s*$")
    if ns.Thank then ns.Thank(who, why) end
  elseif msg == "unmute" then
    ns.UnmuteAll()
  elseif msg == "last" or msg:find("^last %d+$") then
    ns.ShowLastAlerts(tonumber(msg:match("%d+")) or 5)
  elseif msg == "stats" or msg == "mystats" then
    if ns.ShowMyStats then ns.ShowMyStats() end
  elseif msg == "levelling" or msg == "leveling" or msg == "partners" then
    if ns.OpenPanel then ns.OpenPanel("partners") end
  elseif msg == "tactics" then
    if ns.OpenPanel then ns.OpenPanel("tactics") end
  elseif msg == "nights" or msg == "timeline" then
    if ns.OpenPanel then ns.OpenPanel("timeline") end
  elseif msg == "contests" or msg == "contest" then
    if ns.OpenPanel then ns.OpenPanel("contests") end
  elseif msg == "wrapped" then
    if ns.ShowWrapped then ns.ShowWrapped() end
  elseif msg == "chronicle" then
    if ns.OpenPanel then ns.OpenPanel("chronicle") end
  elseif msg == "season" or msg == "seasons" then
    if ns.OpenPanel then ns.OpenPanel("seasons") end
  elseif msg == "renown" then
    if ns.OpenPanel then ns.OpenPanel("renown") end
  elseif msg == "wars" then
    if ns.OpenPanel then ns.OpenPanel("campaigns") end
  elseif msg == "bgs" or msg == "battlegrounds" then
    if ns.OpenPanel then ns.OpenPanel("bgboard") end
  elseif msg == "todo" then
    if ns.OpenPanel then ns.OpenPanel("officerdesk") end
  elseif msg == "polls" or msg == "poll" then
    if ns.OpenPanel then ns.OpenPanel("events", "polls") end
  elseif msg == "orders" then
    if ns.ShowCrafters then ns.ShowCrafters(nil, "orders") end
  elseif msg == "talents" or msg == "talent" then
    if ns.ShowTalents then ns.ShowTalents() end
  elseif msg == "chars" or msg == "characters" or msg == "alts" then
    if ns.ShowMyCharacters then ns.ShowMyCharacters() end
  elseif msg == "bank" then
    if ns.ShowBank then ns.ShowBank("items") end
  elseif msg == "export" then
    if ns.ShowSiteExport then ns.ShowSiteExport() end
  elseif msg == "sos" then
    if ns.CallForHelp then ns.CallForHelp() end
  elseif msg == "sos end" then
    if ns.EndHelpCall and not ns.EndHelpCall() then ns.Say(ns.T("You haven't called for help.")) end
  elseif msg == "quote" or msg == "quotes" or msg:find("^quote ") then
    if ns.QuoteCommand then ns.QuoteCommand(input:match("^%s*%S+%s+(.-)%s*$")) end
  elseif msg:find("^unquote") then
    if ns.UnquoteCommand then ns.UnquoteCommand(input:match("^%s*%S+%s+(%S+)")) end
  elseif msg:find("^welcome set") then
    -- (/wc welcome on its own opens Getting started, as before.)
    if ns.GuildTextCommand then ns.GuildTextCommand("welcome", input:match("^%s*%S+%s+(.-)%s*$")) end
  elseif msg == "rules" or msg:find("^rules ") then
    if ns.GuildTextCommand then ns.GuildTextCommand("rules", input:match("^%s*%S+%s+(.-)%s*$")) end
  elseif msg == "guilddiscord" or msg:find("^guilddiscord ") then
    -- (The link keeps its letter case: read it from what was typed.)
    if ns.GuildTextCommand then ns.GuildTextCommand("discord", input:match("^%s*%S+%s+(.-)%s*$")) end
  elseif msg == "newmember" or msg == "joined" then
    if ns.ShowNewMemberWelcome then ns.ShowNewMemberWelcome(true) end
  elseif msg == "pull" or msg:find("^pull %d") then
    if ns.StartPullTimer then ns.StartPullTimer(msg:match("%d+")) end
  elseif msg == "wishtips" then
    if ns.ToggleWishTooltips then ns.ToggleWishTooltips() end
  elseif msg == "monday" then
    ns.db.weekMonday = not ns.db.weekMonday
    ns.Say(ns.db.weekMonday and ns.T("The calendar's weeks start on Monday.") or ns.T("The calendar's weeks start on Sunday."))
    if ns.RefreshPanel then ns.RefreshPanel() end
  elseif msg == "size mine" or msg == "size shared" then
    if ns.SetSizePerCharacter then ns.SetSizePerCharacter(msg == "size mine") end
  elseif msg == "clock" then
    ns.db.clock12 = not ns.db.clock12
    ns.Say(ns.db.clock12 and ns.T("Times are shown on a 12-hour clock (8:30 pm).") or ns.T("Times are shown on a 24-hour clock (20:30)."))
    if ns.RefreshPanel then ns.RefreshPanel() end
  elseif msg == "achfriends" then
    ns.db.achFriendsOnly = not ns.db.achFriendsOnly
    ns.Say(ns.db.achFriendsOnly and ns.T("Achievement alerts: only from your buddy and guildmates you've grouped with this week.")
      or ns.T("Achievement alerts: from everyone in the guild."))
  elseif msg:find("^wantedgap") then
    ns.SetWantedGap(msg:match("%d+"))
  elseif msg == "afk" then
    ns.db.quietAFK = ns.db.quietAFK == false
    ns.Say(ns.db.quietAFK and ns.T("Alerts are held while you're away from the keyboard.")
      or ns.T("Alerts show even while you're away from the keyboard."))
  elseif msg == "feed" or msg == "killfeed" then
    if ns.ToggleKillFeed then ns.ToggleKillFeed() end
  elseif msg == "bring" or msg == "shopping" then
    if ns.ShowShoppingList then ns.ShowShoppingList() end
  elseif msg == "escort" then
    if ns.AskForEscort then ns.AskForEscort() end
  elseif msg == "escort end" then
    if ns.EndHelpCall and not ns.EndHelpCall() then ns.Say(ns.T("You haven't called for help.")) end
  elseif msg == "coming" then
    if ns.AnswerHelpCall then ns.AnswerHelpCall() end
  elseif msg == "flex" or msg == "title" then
    if ns.FlexTitle then ns.FlexTitle() end
  elseif msg == "inactive" then
    if ns.OpenPanel then ns.OpenPanel("officers", "inactive") end
  elseif msg == "discord" then
    ns.Say(ns.TF("Join the Warcrest Discord for help, news and other guilds using it: %s", "|cffffffff" .. ns.DISCORD .. "|r"))
    if ns.ShowHelp then ns.ShowHelp(nil, "discord") end
  elseif msg == "report" or msg == "bugreport" or msg == "bug" or msg == "bug report" then
    if ns.ShowBugReport then ns.ShowBugReport() end
  elseif msg == "access" or msg == "accessibility" then
    if ns.OpenPanel then ns.OpenPanel("settings", "access") end
  elseif msg == "start" or msg == "welcome" or msg == "started" then
    if ns.ShowGettingStarted then ns.ShowGettingStarted() end
    if msg == "welcome" and ns.GuildText and ns.GuildText("welcome") then ns.GuildTextCommand("welcome") end
  elseif msg == "setup" then
    if ns.ShowWelcome then ns.ShowWelcome(2) end
  elseif msg == "updates" or msg == "news" or msg == "changes" then
    if ns.ShowUpdates then ns.ShowUpdates(nil) end
  elseif msg == "recap" or msg == "recap now" or msg == "recap week" then
    if ns.ShowRecap then ns.ShowRecap(msg == "recap" and -1 or 0) end
    if ns.ShowRecapPage then ns.ShowRecapPage(msg == "recap" and -1 or 0) end
  elseif msg:find("^ach%S* ") then
    -- /warcrest ach word: find achievements.
    ns.SearchAchievements(input:match("^%s*%S+%s+(.-)%s*$"))
  elseif msg == "achievements" or msg == "ach" then
    ns.ShowAchievements()
  elseif msg == "wishlist" or msg == "wish" then
    ns.OpenPanel("wishlist")
  elseif msg:find("^card") then
    -- /warcrest card [name]: a guild member's player card (yours if no name).
    local who = input:match("^%s*%S+%s+(%S+)") or UnitName("player")
    if ns.ShowPlayerCard then ns.ShowPlayerCard(who) end
  elseif msg == "version" then
    ns.Say("Version " .. ns.version .. (ns.QueueSize() > 0 and (" (" .. ns.QueueSize() .. " messages waiting to send)") or ""))
    if #ns.loadErrors > 0 then
      ns.Say(("|cffff6060%d problem%s so far. The first was:|r"):format(#ns.loadErrors, #ns.loadErrors == 1 and "" or "s"))
      print("  " .. ns.loadErrors[1])
    else
      print("  No problems so far.")
    end
  else
    -- A typo: the closest real command.
    local guess = ns.ClosestCommand(msg:match("^(%S+)") or "")
    if guess then ns.Say(ns.TF("No command \"%s\". Did you mean /wc %s?", msg:match("^(%S+)") or msg, guess)) end
    ns.Say("Commands:")
    print("  /warcrest - open Warcrest (or /wc)")
    print("  /warcrest raids | dkp | kills | wanted | wishlist | achievements - open that page")
    print("  /warcrest card [name] - a guild member's player card")
    print("  /warcrest share | invite - spread the word about Warcrest")
    print("  /warcrest help - the help window, with every command")
  end
end

------------------------------------------------------------------------
-- Addon compartment (the addons button by the minimap)
------------------------------------------------------------------------
-- Key Bindings > AddOns > Warcrest (Bindings.xml): a key to open or close the window.
BINDING_HEADER_WARCREST = "Warcrest"
BINDING_NAME_WARCREST_TOGGLE = "Open or close Warcrest"
BINDING_NAME_WARCREST_HELP = "Call the guild for help"
BINDING_NAME_WARCREST_SIGNUP = "Sign up for the next raid"
BINDING_NAME_WARCREST_RAIDCHECK = "Raid check"
BINDING_NAME_WARCREST_BID = "Bid on the loot auction"
ns.OnLoad(function()
  BINDING_NAME_WARCREST_TOGGLE = ns.T("Open or close Warcrest")
  BINDING_NAME_WARCREST_HELP = ns.T("Call the guild for help")
  BINDING_NAME_WARCREST_SIGNUP = ns.T("Sign up for the next raid")
  BINDING_NAME_WARCREST_RAIDCHECK = ns.T("Raid check")
  BINDING_NAME_WARCREST_BID = ns.T("Bid on the loot auction")
end)

function Warcrest_CallForHelp()
  if ns.CallForHelp then ns.CallForHelp() end
end

-- The next raid you haven't said yes to: sign up as your usual role.
function Warcrest_SignUpNext()
  local now = time()
  for _, e in ipairs(ns.RaidEvents and ns.RaidEvents() or {}) do
    local mine = ns.MySignup(e.id)
    if e.start > now and not (mine and mine.status == "accept") then
      local role = ns.MyRaidRole and ns.MyRaidRole(e.id) or "dps"
      ns.SignUp(e.id, "accept", role)
      ns.Say(ns.TF("Signed up for %s as %s.", e.title, ns.T(role == "tank" and "Tank" or role == "healer" and "Healer" or "Damage")))
      if ns.RefreshPanel then ns.RefreshPanel() end
      return true
    end
  end
  ns.Say(ns.T("You're signed up for every raid coming up."))
  return false
end

function Warcrest_RaidCheck()
  if ns.ShowRaidCheck then ns.ShowRaidCheck() end
end

-- The live loot auction: open its window, with the bid box ready to type in.
function Warcrest_Bid()
  if not ns.auction or ns.auction.done then ns.Say(ns.T("No loot auction is running.")) return end
  if ns.ShowAuctionWindow then ns.ShowAuctionWindow() end
  local w = _G.WarcrestAuction
  if w and w.bid and w.bid.SetFocus then w.bid:SetFocus() end
end

function Warcrest_OnAddonCompartmentClick()
  if ns.TogglePanel then ns.TogglePanel() end
end

function Warcrest_OnAddonCompartmentEnter(_, button)
  GameTooltip:SetOwner(button, "ANCHOR_LEFT")
  GameTooltip:SetText("|T" .. ns.ICON .. ":20:20|t " .. ns.COLOR .. ns.BRAND .. "|r")
  GameTooltip:AddLine("Click to open guild tools.", 1, 1, 1)
  GameTooltip:AddLine("Version " .. (ns.version or "?"), 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

function Warcrest_OnAddonCompartmentLeave()
  GameTooltip:Hide()
end

ns.OnLoad(ns.StartSendQueue)
