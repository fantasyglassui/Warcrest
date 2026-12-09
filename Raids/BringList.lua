--[[
  Warcrest
  What to bring: for the next raid, the consumables and gear your role usually
  needs there (fire resistance for Molten Core, frost for Sapphiron, ...).
  Shown on Home's raid card. Plain advice from a fixed list: nothing is shared.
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

local function raidOf(title)
  title = (title or ""):lower()
  for _, r in ipairs(RAIDS) do
    for _, word in ipairs(r.match) do
      if title == word or title:find(word, 1, true) and #word > 3 then return r end
    end
  end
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
  return "dps"
end
