--[[
  Warcrest
  Talents (Guild > Talents): everyone's talent build, read straight from the
  game, and the builds officers recommend for each class and role.

  WoW: Forever's talents are three trees drawn from the game's trait system
  (C_Traits): one trait tree per class, with a node group for each of the
  three trees. Warcrest reads your active build, works out the points in each
  tree, and asks the game for its own import string (the one the talent
  window's Import takes). It tells the guild (plain messages TB, not the
  shared record) when it changes, and answers TBQ at login.

  It also keeps your class's whole tree (each talent's place, ranks, spell,
  name, icon and description), for the website's talent calculator: read
  from your game, so it always matches the live game.

  Guild builds: TG { class, role, v, part, parts, text } (officers), a build
  officers recommend for a class and role, sent in parts like raid plans.
  text = name, note, trees, split, ranks and import, separated by `. The newest counts.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local PART = 180
local ASK_GAP = 60
ns.TALENT_ROLES = { "tank", "healer", "dps", "pvp" }
local ROLE_OK = { tank = true, healer = true, dps = true, pvp = true }
local NEWLINE = "`"

------------------------------------------------------------------------
-- Reading your own talents from the game
------------------------------------------------------------------------
local function spellText(fn, spell)
  if not spell or not C_Spell or not C_Spell[fn] then return nil end
  local ok, v = pcall(C_Spell[fn], spell)
  if ok then return v end
end

local function ranksText(ranks)
  local ids = {}
  for id in pairs(ranks) do ids[#ids + 1] = id end
  table.sort(ids)
  local parts = {}
  for _, id in ipairs(ids) do parts[#parts + 1] = id .. ":" .. ranks[id] end
  return table.concat(parts, ",")
end
ns.TalentRanksText = ranksText

local function parseRanks(text)
  local ranks = {}
  for id, r in tostring(text or ""):gmatch("(%d+):(%d+)") do ranks[tonumber(id)] = tonumber(r) end
  return ranks
end
ns.ParseTalentRanks = parseRanks

-- Your build: { class, trees = { names }, split = { a, b, c }, spec (index), ranks = { [node] = rank },
-- import, layout = { trees = { { id, name, icon } }, nodes = { ... } } }, or nil if the game won't say.
function ns.ReadMyTalents()
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo) then return nil end
  local ok, out = pcall(function()
    local configID = C_ClassTalents.GetActiveConfigID()
    if not configID then return nil end
    local config = C_Traits.GetConfigInfo(configID)
    local treeID = config and config.treeIDs and config.treeIDs[1]
    if not treeID then return nil end
    local trees = {}
    for _, g in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}) do
      trees[#trees + 1] = { id = g.groupID, name = g.displayName or "", icon = g.icon, order = g.orderIndex or 0 }
    end
    table.sort(trees, function(a, b) return a.order < b.order end)
    local treeOf = {}
    for i, t in ipairs(trees) do treeOf[t.id] = i end
    local nodes, ranks, split = {}, {}, {}
    for i = 1, math.max(1, #trees) do split[i] = 0 end
    for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
      local info = C_Traits.GetNodeInfo(configID, nodeID)
      if info and (info.ID or 0) ~= 0 and info.isVisible ~= false then
        local g
        for _, gid in ipairs(info.groupIDs or {}) do
          if treeOf[gid] then g = treeOf[gid] break end
        end
        g = g or 1
        local entryID = (info.activeEntry and info.activeEntry.entryID) or (info.entryIDs and info.entryIDs[1])
        local entry = entryID and C_Traits.GetEntryInfo(configID, entryID)
        local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
        local spell = def and def.spellID
        local to = {}
        for _, edge in ipairs(info.visibleEdges or {}) do to[#to + 1] = edge.targetNode end
        nodes[#nodes + 1] = {
          id = nodeID, x = info.posX or 0, y = info.posY or 0, tree = g, max = info.maxRanks or 1,
          spell = spell, name = (def and def.overrideName) or spellText("GetSpellName", spell) or "",
          icon = (def and def.overrideIcon) or spellText("GetSpellTexture", spell),
          desc = (def and def.overrideDescription) or spellText("GetSpellDescription", spell) or "",
          to = to,
        }
        local rank = info.ranksPurchased or 0
        if rank > 0 then
          ranks[nodeID] = rank
          split[g] = (split[g] or 0) + rank
        end
      end
    end
    local spec, most = 1, -1
    for i, n in ipairs(split) do if n > most then spec, most = i, n end end
    local import
    if C_Traits.GenerateImportString then
      local okImport, s = pcall(C_Traits.GenerateImportString, configID)
      if okImport and type(s) == "string" then import = s end
    end
    local names = {}
    for i, t in ipairs(trees) do names[i] = t.name end
    local _, classFile = UnitClass("player")
    return { class = classFile, trees = names, split = split, spec = spec, ranks = ranks, import = import,
      layout = { trees = trees, nodes = nodes } }
  end)
  if ok then return out end
  ns.RecordIssue("talents unreadable")
end

------------------------------------------------------------------------
-- Everyone's builds: ns.db.talents[key] = { name, class, trees, split, spec, ranks, import, t }
------------------------------------------------------------------------
local function store()
  if type(ns.db.talents) ~= "table" then ns.db.talents = {} end
  return ns.db.talents
end

local function splitText(split) return table.concat(split, "/") end
local function parseSplit(text)
  local out = {}
  for n in tostring(text or ""):gmatch("%d+") do out[#out + 1] = tonumber(n) end
  return out
end

local function keep(name, class, trees, split, ranks, import, t)
  local spec, most = 1, -1
  for i, n in ipairs(split) do if n > most then spec, most = i, n end end
  store()[ns.Key(name)] = { name = Ambiguate(name, "short"), class = class, trees = trees, split = split, spec = spec,
    ranks = ranks, import = import ~= "" and import or nil, t = t or GetServerTime() }
end

-- The messages for a build: TB, v, part, parts, class, trees, split, text.
local function messages(b)
  local text = ranksText(b.ranks) .. "~" .. (b.import or "")
  local out, n = {}, math.max(1, math.ceil(#text / PART))
  local v = tostring(b.t or GetServerTime())
  for i = 1, n do
    out[i] = { "TB", v, i, n, b.class or "", table.concat(b.trees or {}, ","):gsub("[~%^]", " "), splitText(b.split or {}),
      text:sub((i - 1) * PART + 1, i * PART) }
  end
  return out
end

local incoming = {}
ns.OnMessage("TB", function(p, sender)
  if ns.IsMe(sender) or ns.RankOf(sender) == nil then return end
  local v, part, parts = p[2], tonumber(p[3]), tonumber(p[4])
  if not v or not part or not parts or parts < 1 or parts > 8 or part < 1 or part > parts then return end
  local k = ns.Key(sender)
  local got = incoming[k]
  if not got or got.v ~= v then got = { v = v, parts = {} }; incoming[k] = got end
  got.parts[part] = p[8] or ""
  got.class, got.trees, got.split = p[5] or "", p[6] or "", p[7] or ""
  for i = 1, parts do if not got.parts[i] then return end end
  incoming[k] = nil
  local text = table.concat(got.parts, "", 1, parts)
  local ranksPart, import = text:match("^(.-)~(.*)$")
  local trees = {}
  for name in got.trees:gmatch("[^,]+") do trees[#trees + 1] = name end
  keep(sender, got.class, trees, parseSplit(got.split), parseRanks(ranksPart), import, tonumber(v))
  ns.RefreshPanel()
end)

local lastSent
local function shareMine(force, to)
  local b = ns.ReadMyTalents()
  if not b then return end
  b.t = GetServerTime()
  keep(UnitName("player"), b.class, b.trees, b.split, b.ranks, b.import or "", b.t)
  if ns.OnMyTalents then ns.OnMyTalents(b) end
  -- Your class's whole tree, for the website.
  local version, build = GetBuildInfo()
  ns.db.talentLayout = { class = b.class, build = tostring(version) .. "." .. tostring(build), t = b.t, trees = b.layout.trees, nodes = b.layout.nodes }
  local same = ranksText(b.ranks) .. (b.import or "")
  if to then
    for _, m in ipairs(messages(b)) do ns.QueueTo(to, unpack(m)) end
  elseif force or same ~= lastSent then
    lastSent = same
    for _, m in ipairs(messages(b)) do ns.Send(unpack(m)) end
  end
end
ns.ShareMyTalents = shareMine

local pending
local function changed()
  if pending then return end
  pending = true
  C_Timer.After(3, function() pending = nil; shareMine(false) end)
end
ns.OnEvent("TRAIT_CONFIG_UPDATED", changed)
ns.OnEvent("PLAYER_TALENT_UPDATE", changed)
ns.OnEvent("ACTIVE_COMBAT_CONFIG_CHANGED", changed)

ns.OnMessage("TBQ", function(_, sender)
  if ns.IsMe(sender) or ns.RankOf(sender) == nil then return end
  C_Timer.After(1 + math.random() * 8, function() shareMine(false, sender) end)
end)

local lastAsk = 0
function ns.AskTalents()
  if GetServerTime() - lastAsk < ASK_GAP then return end
  lastAsk = GetServerTime()
  ns.Send("TBQ")
end

table.insert(ns.OnGuildReady, function()
  C_Timer.After(15, function() shareMine(true) end)
  C_Timer.After(30, ns.AskTalents)
end)

-- A guildmate's build, or nil.
function ns.TalentsOf(name)
  return name and store()[ns.Key(name)]
end

-- Everyone's builds, by class then name; class: just that class.
function ns.GuildTalents(class)
  local out = {}
  for _, b in pairs(store()) do
    if ns.Member(b.name) and (not class or b.class == class) then out[#out + 1] = b end
  end
  table.sort(out, function(a, b)
    if a.class ~= b.class then return (a.class or "") < (b.class or "") end
    return a.name < b.name
  end)
  return out
end

-- "Arms 31 / Fury 20 / Protection 0", or "31/20/0" when the trees' names aren't known.
function ns.TalentSplitText(b)
  if not b then return "" end
  local parts = {}
  for i, n in ipairs(b.split or {}) do
    local name = b.trees and b.trees[i]
    parts[#parts + 1] = (name and name ~= "") and (name .. " " .. n) or tostring(n)
  end
  return table.concat(parts, " / ")
end

function ns.TalentSpecName(b)
  return b and b.trees and b.trees[b.spec or 1] or nil
end

------------------------------------------------------------------------
-- Guild builds (officers)
------------------------------------------------------------------------
local cache, cacheStamp
local function buildGuild()
  local stamp = ns.LedgerStamp("TG")
  if cache and cacheStamp == stamp then return cache end
  cache, cacheStamp = {}, stamp
  local versions = {}
  for _, e in ipairs(ns.LedgerEntries("TG")) do
    if ns.IsOfficerName(e.a) and ROLE_OK[e.role] then
      local id = e.class .. "\0" .. e.role .. "\0" .. tostring(e.v)
      local ver = versions[id]
      if not ver then
        ver = { class = e.class, role = e.role, v = tonumber(e.v) or 0, parts = {}, total = e.parts or 1, by = e.a, t = e.t }
        versions[id] = ver
      end
      ver.parts[e.part or 1] = e.text or ""
    end
  end
  for _, ver in pairs(versions) do
    local complete = true
    for i = 1, ver.total do if not ver.parts[i] then complete = false end end
    local key = ver.class .. "\0" .. ver.role
    if complete and (not cache[key] or ver.v > cache[key].v) then
      local text = table.concat(ver.parts, "", 1, ver.total)
      local name, note, trees, split, ranks, import = text:match("^(.-)" .. NEWLINE .. "(.-)" .. NEWLINE .. "(.-)"
        .. NEWLINE .. "(.-)" .. NEWLINE .. "(.-)" .. NEWLINE .. "(.*)$")
      local g = { class = ver.class, role = ver.role, v = ver.v, by = ver.by, t = ver.t }
      if name and ranks ~= "" then
        g.name, g.note, g.import = name, note, import ~= "" and import or nil
        g.trees = {}
        for n in trees:gmatch("[^,]+") do g.trees[#g.trees + 1] = n end
        g.split, g.ranks = parseSplit(split), parseRanks(ranks)
        local most = -1
        for i, n in ipairs(g.split) do if n > most then g.spec, most = i, n end end
      end
      cache[key] = g
    end
  end
  for key, g in pairs(cache) do if not g.ranks then cache[key] = nil end end -- cleared
  return cache
end

-- The guild's build for a class and role, or nil.
function ns.GuildBuild(class, role)
  return buildGuild()[(class or "") .. "\0" .. (role or "")]
end

-- Every guild build, by class then role.
function ns.GuildBuilds(class)
  local out = {}
  for _, g in pairs(buildGuild()) do
    if not class or g.class == class then out[#out + 1] = g end
  end
  table.sort(out, function(a, b)
    if a.class ~= b.class then return a.class < b.class end
    return a.role < b.role
  end)
  return out
end

-- Officers: make a guildmate's shared build (or your own) the guild's build for a
-- class and role, with a note. who = nil and note = nil clears it.
function ns.SetGuildBuild(role, who, note)
  if not ns.IsAddonOfficer() then ns.Say("Only officers can set the guild's builds.") return end
  if not ROLE_OK[role] then return end
  local b, class, text
  if who then
    b = ns.TalentsOf(who)
    if not b or not b.class or b.class == "" then return end
    class = b.class
    note = strtrim((tostring(note or ""):gsub("|", "/"):gsub("[\r\n%^~`]", " "))):sub(1, 120)
    text = table.concat({ b.name, note, table.concat(b.trees or {}, ","), splitText(b.split or {}),
      ranksText(b.ranks or {}), b.import or "" }, NEWLINE)
  else
    return
  end
  local old = ns.GuildBuild(class, role)
  local v = tostring(math.max(GetServerTime(), (old and old.v or 0) + 1))
  local n = math.max(1, math.ceil(#text / PART))
  for i = 1, n do
    ns.LedgerAdd("TG", { class = class, role = role, v = v, part = i, parts = n, text = text:sub((i - 1) * PART + 1, i * PART) })
  end
  return true
end

function ns.ClearGuildBuild(class, role)
  if not ns.IsAddonOfficer() or not ROLE_OK[role] then return end
  local old = ns.GuildBuild(class, role)
  if not old then return end
  return ns.LedgerAdd("TG", { class = class, role = role, v = tostring(math.max(GetServerTime(), old.v + 1)),
    part = 1, parts = 1, text = "" })
end

-- How far a build is from another: the points in `want` that `have` doesn't have.
function ns.TalentDifference(have, want)
  local n = 0
  for id, r in pairs(want or {}) do
    local mine = (have or {})[id] or 0
    if r > mine then n = n + (r - mine) end
  end
  return n
end

-- For the website export.
function ns.TalentsForExport()
  local builds = {}
  for _, b in ipairs(ns.GuildTalents()) do
    local ranks = {}
    for id, r in pairs(b.ranks or {}) do ranks[tostring(id)] = r end
    builds[#builds + 1] = { name = b.name, class = b.class, trees = b.trees, split = b.split, ranks = ranks,
      import = b.import, t = b.t }
  end
  local guild = {}
  for _, g in ipairs(ns.GuildBuilds()) do
    local ranks = {}
    for id, r in pairs(g.ranks or {}) do ranks[tostring(id)] = r end
    guild[#guild + 1] = { class = g.class, role = g.role, name = g.name, note = g.note, by = Ambiguate(g.by, "short"),
      trees = g.trees, split = g.split, ranks = ranks, import = g.import, t = g.t }
  end
  return { layout = ns.db.talentLayout, builds = builds, guild = guild }
end
