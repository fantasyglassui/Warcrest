--[[
  Warcrest
  What to bring: for the next raid, the consumables and gear your role usually
  needs there (fire resistance for Molten Core, frost for Sapphiron, ...).
  Shown on Home's raid card. Plain advice from a fixed list: nothing is shared.

  The shopping list: the same advice as real potions and elixirs, counted in
  your bags, so Home (hover Bring) and /wc bring say what you're short of
  and which guild crafter makes it (from the crafters directory).
]]

local _, ns = ...

-- What each raid asks of everyone, matched by a word in the raid's title.
local RAIDS = {
  { match = { "molten core", "mc" }, all = "fire resistance gear", tank = "fire protection potions" },
  { match = { "onyxia", "ony" }, tank = "fire resistance gear" },
  { match = { "blackwing", "bwl" }, all = "Onyxia Scale Cloak", tank = "fire protection potions" },
  { match = { "zul'gurub", "zg" } },
  { match = { "ruins of ahn", "aq20" }, all = "nature resistance gear" },
  { match = { "temple of ahn", "aq40" }, all = "nature resistance gear", tank = "frost resistance for Viscidus" },
  { match = { "naxxramas", "naxx" }, all = "frost resistance gear for Sapphiron" },
}

-- What each role always brings.
local ROLES = {
  tank = { "stoneshield potions", "healing potions", "health elixirs" },
  healer = { "mana potions", "mana regeneration elixirs" },
  dps = { "your elixirs", "healing potions" },
}

local shopRaidOf -- (below)

-- The shopping list: item IDs and how many to have, per role and per raid.
local POTIONS = {
  stoneshield = { id = 13455, name = "Greater Stoneshield Potion", want = 3 },
  healing = { id = 13446, name = "Major Healing Potion", want = 5 },
  defense = { id = 13445, name = "Elixir of Superior Defense", want = 2 },
  fortitude = { id = 3825, name = "Elixir of Fortitude", want = 2 },
  mana = { id = 13444, name = "Major Mana Potion", want = 5 },
  mageblood = { id = 20007, name = "Mageblood Potion", want = 2 },
  mongoose = { id = 13452, name = "Elixir of the Mongoose", want = 2 },
  giants = { id = 9206, name = "Elixir of Giants", want = 2 },
  arcane = { id = 13454, name = "Greater Arcane Elixir", want = 2 },
  fire = { id = 13457, name = "Greater Fire Protection Potion", want = 2 },
  nature = { id = 13458, name = "Greater Nature Protection Potion", want = 2 },
  frost = { id = 13456, name = "Greater Frost Protection Potion", want = 2 },
}
-- What a raiding guild wants someone to make: the potions above, and flasks.
local RAID_MADE = { "stoneshield", "healing", "defense", "fortitude", "mana", "mageblood", "mongoose", "giants",
  "arcane", "fire", "nature", "frost" }
local FLASKS = {
  { id = 13510, name = "Flask of the Titans" },
  { id = 13511, name = "Flask of Distilled Wisdom" },
  { id = 13512, name = "Flask of Supreme Power" },
}

-- Raid consumables nobody in the guild has shared a recipe for:
-- { { id, name } }. Empty until someone has shared recipes at all.
function ns.ProfessionGaps()
  local people = ns.CraftStats and ns.CraftStats() or 0
  if people == 0 or not ns.CraftersOf then return {} end
  local out = {}
  local function check(id, name)
    if #ns.CraftersOf(id) == 0 then out[#out + 1] = { id = id, name = ns.GetItemInfo(id) or name } end
  end
  for _, f in ipairs(FLASKS) do check(f.id, f.name) end
  for _, k in ipairs(RAID_MADE) do check(POTIONS[k].id, POTIONS[k].name) end
  return out
end

local SHOP_ROLES = {
  tank = { "stoneshield", "healing", "defense", "fortitude" },
  healer = { "mana", "mageblood" },
  melee = { "healing", "mongoose", "giants" },
  caster = { "mana", "arcane", "healing" },
}
local CASTERS = { MAGE = true, WARLOCK = true, PRIEST = true, DRUID = true, SHAMAN = true }
local SHOP_RAIDS = {
  { match = { "molten core", "mc" }, all = { "fire" }, resist = 2, resistName = "fire" },
  { match = { "onyxia", "ony" }, tank = { "fire" }, resist = 2, resistName = "fire" },
  { match = { "blackwing", "bwl" }, tank = { "fire" } },
  { match = { "temple of ahn", "aq40" }, all = { "nature" }, resist = 3, resistName = "nature" },
  { match = { "naxxramas", "naxx" }, all = { "frost" }, resist = 4, resistName = "frost" },
}

-- Your own resistance for a raid that asks for one: amount and school
-- ("fire", "nature" or "frost"), or nil. (The game only tells you your own.)
function ns.MyRaidResistance(title)
  local r = shopRaidOf(title)
  if not (r and r.resist) then return nil end
  local ok, _, total = pcall(UnitResistance, "player", r.resist)
  if not ok then return nil end
  return tonumber(ns.Usable(total)) or 0, r.resistName
end

local function raidOf(title)
  title = (title or ""):lower()
  for _, r in ipairs(RAIDS) do
    for _, word in ipairs(r.match) do
      if title == word or title:find(word, 1, true) and #word > 3 then return r end
    end
  end
end

function shopRaidOf(title)
  title = (title or ""):lower()
  for _, r in ipairs(SHOP_RAIDS) do
    for _, word in ipairs(r.match) do
      if title == word or title:find(word, 1, true) and #word > 3 then return r end
    end
  end
end

local function bagCount(id)
  local ok, n = pcall(GetItemCount, id)
  return ok and tonumber(ns.Usable(n)) or 0
end

-- What you're short of for a raid: { { id, name, want, have, crafters = { name, ... } } },
-- in the list's order. role: "tank", "healer" or "dps"; classFile picks caster or melee for DPS.
function ns.ShoppingList(title, role, classFile)
  if role ~= "tank" and role ~= "healer" then
    role = CASTERS[classFile or select(2, UnitClass("player"))] and "caster" or "melee"
  end
  local keys, seen = {}, {}
  local function add(list)
    for _, k in ipairs(list or {}) do
      if not seen[k] then seen[k] = true; keys[#keys + 1] = k end
    end
  end
  local r = shopRaidOf(title)
  if r then add(r.all); add(r[role == "tank" and "tank" or "none"]) end
  add(SHOP_ROLES[role])
  local out = {}
  for _, k in ipairs(keys) do
    local p = POTIONS[k]
    local have = bagCount(p.id)
    if have < p.want then
      out[#out + 1] = { id = p.id, name = ns.GetItemInfo(p.id) or p.name, want = p.want, have = have,
        crafters = ns.CraftersOf and ns.CraftersOf(p.id) or {} }
    end
  end
  return out
end

-- One line of the shopping list: "Major Mana Potion: 1 of 5 · Lyra makes it"
function ns.ShoppingLine(it)
  local line = ns.TF("%s: %d of %d", it.name, it.have, it.want)
  local who = it.crafters
  if #who == 1 then
    line = line .. "  ·  " .. ns.TF("%s makes it", who[1])
  elseif #who > 1 then
    line = line .. "  ·  " .. ns.TF("%s and %d more make it", who[1], #who - 1)
  end
  return line
end

-- The next raid that hasn't finished (or tonight's raid night).
function ns.NextRaid()
  local now = time()
  for _, e in ipairs(ns.RaidEvents and ns.RaidEvents() or {}) do
    if e.start >= now - 4 * 3600 then return e end
  end
end

-- /wc bring: the shopping list for the next raid, in chat.
function ns.ShowShoppingList()
  local e = ns.NextRaid and ns.NextRaid()
  if not e then ns.Say(ns.T("No raid is scheduled yet.")) return end
  local list = ns.ShoppingList(e.title, ns.MyRaidRole(e.id))
  local resist, school = ns.MyRaidResistance(e.title)
  if resist then
    local labels = { fire = "Your fire resistance: %d", nature = "Your nature resistance: %d", frost = "Your frost resistance: %d" }
    ns.Say(ns.TF(labels[school], resist))
  end
  if #list == 0 then
    ns.Say(ns.TF("You have everything on the list for %s.", e.title))
    return
  end
  ns.Say(ns.TF("What you're short of for %s:", e.title))
  for _, it in ipairs(list) do print("  " .. ns.ShoppingLine(it)) end
end

-- The bring list for a raid and role ("tank", "healer" or "dps"), as words.
function ns.BringList(title, role)
  role = ROLES[role] and role or "dps"
  local out = {}
  local r = raidOf(title)
  if r and r.all then out[#out + 1] = ns.T(r.all) end
  if r and r[role] then out[#out + 1] = ns.T(r[role]) end
  for _, item in ipairs(ROLES[role]) do out[#out + 1] = ns.T(item) end
  return out
end

-- Your role for a raid: what you signed up as, else your profile's role.
function ns.MyRaidRole(eventId)
  local mine = eventId and ns.MySignup and ns.MySignup(eventId)
  if mine and mine.role and ROLES[mine.role] then return mine.role end
  local p = ns.MemberProfile and ns.MemberProfile(UnitName("player"))
  if p and ROLES[p.role] then return p.role end
  if ns.MemberTalentSpec then
    local _, fromTalents = ns.MemberTalentSpec(UnitName("player"))
    if ROLES[fromTalents] then return fromTalents end
  end
  return "dps"
end
