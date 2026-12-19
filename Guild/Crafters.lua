--[[
  Warcrest
  The crafters directory: who in the guild can make what.

  When you open a profession window, the recipes you know are noted and sent
  to the guild (only when they change). Guildmates keep everyone's lists, and
  ask whoever's online for theirs when they log in, so the directory fills in
  over time. Search it by name, filter by profession, and whisper a crafter.

  Recipes are kept as item IDs (or "e" and a spell ID for enchants), so they
  read in your own language. Messages: CR (a part of someone's list) and CQ
  (asking guildmates for theirs).
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local CHUNK = 160                  -- characters of recipe IDs per message
local KEEP_DAYS = 180              -- lists not updated for this long are dropped
local ANSWER_QUIET = 300           -- seconds before answering the same guildmate again
local MAX_PROFS = 6

ns.OnLoad(function()
  ns.db.crafters = ns.db.crafters or {}     -- key -> { name, profs = { [prof] = { rank, max, v, ids = { id, ... } } } }
  ns.db.myCrafts = ns.db.myCrafts or {}     -- prof -> { rank, max, v, ids = { id = true } }
  ns.db.craftNames = ns.db.craftNames or {} -- id -> name (in your language), so lists search fast
  local cutoff = time() - KEEP_DAYS * 86400
  for k, c in pairs(ns.db.crafters) do
    for prof, p in pairs(c.profs or {}) do
      if (p.v or 0) < cutoff then c.profs[prof] = nil end
    end
    if not next(c.profs or {}) then ns.db.crafters[k] = nil end
  end
end)

local version = 0
function ns.CraftersVersion() return version end
local function changed()
  version = version + 1
  if ns.AchievementsChanged then ns.AchievementsChanged() end
  if ns.RefreshCrafters then ns.RefreshCrafters() end
end

------------------------------------------------------------------------
-- Storing a list
------------------------------------------------------------------------
local function store(name, prof, rank, max, v, ids)
  local k = ns.Key(name)
  local c = ns.db.crafters[k]
  if not c then
    c = { name = Ambiguate(name, "short"), profs = {} }
    ns.db.crafters[k] = c
  end
  local old = c.profs[prof]
  if old and (old.v or 0) >= v then return false end
  -- A guildmate can't fill the directory with professions.
  if not old then
    local n = 0
    for _ in pairs(c.profs) do n = n + 1 end
    if n >= MAX_PROFS then return false end
  end
  c.profs[prof] = { rank = rank, max = max, v = v, ids = ids }
  changed()
  return true
end

------------------------------------------------------------------------
-- Sending and receiving lists
------------------------------------------------------------------------
-- The message parts for one list: CR, owner, prof, rank, max, v, part, total, ids.
local function parts(owner, prof, p)
  local ids = {}
  for _, id in ipairs(p.ids) do ids[#ids + 1] = id end
  local chunks, cur = {}, ""
  for _, id in ipairs(ids) do
    if #cur + #id + 1 > CHUNK then chunks[#chunks + 1] = cur; cur = "" end
    cur = cur == "" and id or (cur .. "," .. id)
  end
  chunks[#chunks + 1] = cur
  local out = {}
  for i, chunk in ipairs(chunks) do
    out[i] = { "CR", owner, prof, p.rank, p.max, p.v, i, #chunks, chunk }
  end
  return out
end

local function sortedIds(set)
  local list = {}
  for id in pairs(set) do list[#list + 1] = id end
  table.sort(list)
  return list
end

local function myLists()
  local out = {}
  for prof, p in pairs(ns.db.myCrafts or {}) do
    out[prof] = { rank = p.rank, max = p.max, v = p.v, ids = sortedIds(p.ids) }
  end
  return out
end

local function sendMine(to)
  local me = UnitName("player")
  for prof, p in pairs(myLists()) do
    for _, msg in ipairs(parts(me, prof, p)) do
      if to then ns.QueueTo(to, unpack(msg)) else ns.Send(unpack(msg)) end
    end
  end
end

local pending = {} -- owner:prof:v -> { got = n, total, chunks = {} }
ns.OnMessage("CR", function(p, sender)
  local owner, prof = p[2], p[3]
  local rank, max, v = tonumber(p[4]) or 0, tonumber(p[5]) or 0, tonumber(p[6]) or 0
  local part, total = tonumber(p[7]) or 0, tonumber(p[8]) or 0
  if not owner or owner == "" or not prof or prof == "" or v <= 0 then return end
  if part < 1 or total < 1 or part > total or total > 40 then return end
  -- Lists come from the crafter, and only from guildmates.
  if ns.Key(owner) ~= ns.Key(sender) or ns.RankOf(sender) == nil then return end
  prof = prof:sub(1, 30)
  local known = ns.db.crafters[ns.Key(owner)]
  if known and known.profs[prof] and known.profs[prof].v >= v then return end
  local key = ns.Key(owner) .. ":" .. prof .. ":" .. v
  local pend = pending[key] or { got = 0, total = total, chunks = {} }
  pending[key] = pend
  if pend.chunks[part] then return end
  pend.chunks[part] = p[9] or ""
  pend.got = pend.got + 1
  if pend.got < pend.total then return end
  pending[key] = nil
  local ids = {}
  for i = 1, pend.total do
    for id in (pend.chunks[i] or ""):gmatch("[^,]+") do
      if id:match("^e?%d+$") then ids[#ids + 1] = id end
    end
  end
  store(owner, prof, rank, max, v, ids)
end)

-- A guildmate logged in and asks for lists: send yours (if you have any).
local answered = {}
ns.OnMessage("CQ", function(_, sender)
  if not next(ns.db.myCrafts or {}) then return end
  local k = ns.Key(sender)
  if answered[k] and GetTime() - answered[k] < ANSWER_QUIET then return end
  answered[k] = GetTime()
  sendMine(sender)
end)

table.insert(ns.OnGuildReady, function()
  C_Timer.After(40, function() ns.Send("CQ") end)
end)

------------------------------------------------------------------------
-- Reading your own profession windows
------------------------------------------------------------------------
local function idOf(link)
  if type(link) ~= "string" then return nil end
  local item = link:match("item:(%d+)")
  if item then return item end
  local spell = link:match("enchant:(%d+)") or link:match("spell:(%d+)")
  if spell then return "e" .. spell end
end

local sendTokens = {} -- prof -> the latest wait for sending it

-- Note a profession's recipes (and send them if anything is new).
function ns.NoteMyRecipes(prof, rank, max, found)
  if type(prof) ~= "string" or prof == "" or prof == "UNKNOWN" then return end
  local mine = ns.db.myCrafts[prof]
  local newOnes = false
  if not mine then
    mine = { rank = 0, max = 0, v = 0, ids = {} }
    ns.db.myCrafts[prof] = mine
    newOnes = true
  end
  -- Recipes found are added to what was known (a collapsed or filtered window shows fewer).
  for id, name in pairs(found) do
    if not mine.ids[id] then mine.ids[id] = true; newOnes = true end
    if name and name ~= "" then ns.db.craftNames[id] = name end
  end
  if mine.rank ~= rank or mine.max ~= max then newOnes = true end
  mine.rank, mine.max = rank or 0, max or 0
  if not newOnes or not next(mine.ids) then return end
  mine.v = math.max(time(), (mine.v or 0) + 1)
  store(UnitName("player"), prof, mine.rank, mine.max, mine.v, sortedIds(mine.ids))
  -- Rank goes up a point at a time: wait a little so a crafting spree is one update.
  sendTokens[prof] = (sendTokens[prof] or 0) + 1
  local token = sendTokens[prof]
  C_Timer.After(30, function()
    if token ~= sendTokens[prof] then return end
    local p = ns.db.myCrafts[prof]
    if p then
      for _, msg in ipairs(parts(UnitName("player"), prof, { rank = p.rank, max = p.max, v = p.v, ids = sortedIds(p.ids) })) do
        ns.Send(unpack(msg))
      end
    end
  end)
end

-- The profession window (one for every profession, enchanting too). Recipes
-- that make an item are kept by the item's id; the rest (enchants) by "e" and
-- the recipe's spell id.
local function scanTradeSkills()
  local T = C_TradeSkillUI
  -- Someone else's recipes (a linked or guild list) aren't yours.
  if T.IsTradeSkillLinked() or T.IsTradeSkillGuild() or T.IsNPCCrafting() then return end
  local base = T.GetBaseProfessionInfo()
  local child = T.GetChildProfessionInfo()
  local prof = base and base.professionName
  if type(prof) ~= "string" or prof == "" then prof = child and child.parentProfessionName end
  if type(prof) ~= "string" or prof == "" then return end
  local info = (child and (child.maxSkillLevel or 0) > 0) and child or base
  local found = {}
  for _, recipeID in ipairs(T.GetAllRecipeIDs() or {}) do
    local r = T.GetRecipeInfo(recipeID)
    if r and r.learned and not r.isRecraft then
      local id
      local schematic = T.GetRecipeSchematic(recipeID, false)
      if schematic and schematic.outputItemID then id = tostring(schematic.outputItemID) end
      if not id then id = idOf(T.GetRecipeItemLink(recipeID)) end
      id = id or ("e" .. recipeID)
      found[id] = r.name
    end
  end
  ns.NoteMyRecipes(prof, info.skillLevel or 0, info.maxSkillLevel or 0, found)
end

local function later(fn)
  local waiting = false
  return function()
    if waiting then return end
    waiting = true
    C_Timer.After(1, function() waiting = false; pcall(fn) end)
  end
end
local tradeLater = later(scanTradeSkills)
ns.OnEvent("TRADE_SKILL_SHOW", tradeLater)
ns.OnEvent("TRADE_SKILL_LIST_UPDATE", tradeLater)
ns.OnEvent("TRADE_SKILL_DATA_SOURCE_CHANGED", tradeLater)

------------------------------------------------------------------------
-- Looking things up
------------------------------------------------------------------------
-- A recipe's name in your language (nil while the game is still loading it).
function ns.RecipeName(id)
  local cached = ns.db.craftNames[id]
  if cached then return cached end
  local name
  local spell = id:match("^e(%d+)$")
  if spell then
    name = ns.SpellName(tonumber(spell))
  else
    name = ns.GetItemInfo(tonumber(id))
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, tonumber(id)) end
  end
  if type(name) == "string" and name ~= "" then ns.db.craftNames[id] = name end
  return name
end

-- A recipe's link, for whispers (or its name, for enchants).
function ns.RecipeLink(id)
  local spell = id:match("^e(%d+)$")
  if spell then return ns.RecipeName(id) end
  local _, link = ns.GetItemInfo(tonumber(id))
  return link or ns.RecipeName(id)
end

-- The professions anyone has shared, sorted.
function ns.CraftProfessions()
  local set, out = {}, {}
  for _, c in pairs(ns.db.crafters or {}) do
    if ns.Member(c.name) then -- the same check as CraftSearch, so every recipe's profession is here
      for prof in pairs(c.profs) do set[prof] = true end
    end
  end
  for prof in pairs(set) do out[#out + 1] = prof end
  table.sort(out)
  return out
end

-- Recipes matching a search (any part of the name; "" for all), and who makes
-- them: { { id, name, prof, crafters = { { name, online, rank } } } }, by name.
function ns.CraftSearch(query, onlyProf)
  query = strtrim(query or ""):lower()
  local by, out, waiting = {}, {}, 0
  for _, c in pairs(ns.db.crafters or {}) do
    local m = ns.Member(c.name)
    if m then
      for prof, p in pairs(c.profs) do
        if not onlyProf or onlyProf == prof then
          for _, id in ipairs(p.ids) do
            local name = ns.RecipeName(id)
            if not name then waiting = waiting + 1 end
            local shown = name or ("#" .. id)
            if query == "" or shown:lower():find(query, 1, true) then
              local r = by[id]
              if not r then
                r = { id = id, name = shown, prof = prof, crafters = {} }
                by[id] = r
                out[#out + 1] = r
              end
              r.crafters[#r.crafters + 1] = { name = c.name, online = m.online and true or false, rank = p.rank }
            end
          end
        end
      end
    end
  end
  for _, r in ipairs(out) do
    table.sort(r.crafters, function(a, b)
      if a.online ~= b.online then return a.online end
      return a.name < b.name
    end)
  end
  table.sort(out, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
  end)
  return out, waiting
end

-- Guildmates who make an item (by item ID), online ones first. An index from
-- item to crafters is built once per change to the lists, since item tooltips
-- ask on every hover.
local index, indexVersion
local function crafterIndex()
  if index and indexVersion == version then return index end
  index, indexVersion = {}, version
  for _, c in pairs(ns.db.crafters or {}) do
    for _, p in pairs(c.profs or {}) do
      for _, have in ipairs(p.ids or {}) do
        index[have] = index[have] or {}
        index[have][c.name] = true
      end
    end
  end
  return index
end

function ns.CraftersOf(itemID)
  local out = {}
  for name in pairs(crafterIndex()[tostring(itemID)] or {}) do
    local m = ns.Member(name)
    if m then out[#out + 1] = { name = name, online = m.online and true or false } end
  end
  table.sort(out, function(a, b)
    if a.online ~= b.online then return a.online end
    return a.name < b.name
  end)
  for i, c in ipairs(out) do out[i] = c.name end
  return out
end

-- How many members have shared lists, and how many recipes they know between them.
function ns.CraftStats()
  local people, recipes = 0, {}
  for _, c in pairs(ns.db.crafters or {}) do
    if ns.Member(c.name) then
      people = people + 1
      for _, p in pairs(c.profs) do for _, id in ipairs(p.ids) do recipes[id] = true end end
    end
  end
  local n = 0
  for _ in pairs(recipes) do n = n + 1 end
  return people, n
end

-- Ask a crafter for something: open a whisper to them.
function ns.AskCrafter(name, id)
  local what = ns.RecipeLink(id) or ""
  local text = ns.TF("Hi! Could you craft %s for me?", what)
  if not ns.OpenChat("/w " .. (ns.WhisperName(name) or Ambiguate(name, "short")) .. " " .. text) then
    ns.SendChat(text, "WHISPER", nil, ns.WhisperName(name) or name)
  end
end

-- Item names arrive after asking: refresh the window once they have.
ns.OnEvent("GET_ITEM_INFO_RECEIVED", function()
  if ns.RefreshCrafters and not ns.craftersRefreshSoon then
    ns.craftersRefreshSoon = true
    C_Timer.After(0.5, function() ns.craftersRefreshSoon = false; ns.RefreshCrafters() end)
  end
end)
