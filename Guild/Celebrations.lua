--[[
  Warcrest
  Celebrations: tells the guild when a member levels up.
  Members choose between every level, or only every 10 levels and max level.
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t"
local CHEER_COLOR = "|cffffd200"

local function maxLevel()
  local ok, n = pcall(function() return GetMaxPlayerLevel and GetMaxPlayerLevel() end)
  n = ok and ns.Usable(n)
  return (type(n) == "number" and n > 0) and n or (MAX_PLAYER_LEVEL or 60)
end

-- Which alert type a level counts as.
local function kindFor(level)
  if level == maxLevel() or level % 10 == 0 then return "level_ten" end
  return "level_all"
end

ns.OnEvent("PLAYER_LEVEL_UP", function(level)
  level = tonumber(ns.Usable(level))
  if not level then return end
  local c = ns.cfg
  local kind = kindFor(level)
  -- "Every level up" includes the milestones, so send if either is on.
  if not (c.enabled and (c.types[kind] or c.types.level_all)) then return end
  ns.Send("L", level, GetServerTime())
end)

-- A linked alt whose main is at max level (their level-ups are quieter).
function ns.IsAltOfMaxLevel(who)
  local main = ns.MainOf and ns.MainOf(who)
  if not main or ns.Key(main) == ns.Key(who) then return false end
  local m = ns.Member(main)
  return m ~= nil and (m.level or 0) >= maxLevel()
end

function ns.DescribeLevel(who, level)
  if level == maxLevel() then
    -- A joke on the Max Level title, "Really Did".
    return ns.TF("%s Really Did it! Level %d! %s salutes you!", who, level, ns.GuildName() or ns.T("The guild"))
  end
  return ns.TF("%s reached level %d!", who, level)
end

function ns.ShowLevel(who, level, force)
  local kind = kindFor(level)
  if not force then
    local c, show = ns.cfg, ns.db.show
    if not c.enabled then return end
    -- Milestones show if either option is on; other levels only for "every level".
    local wanted = (kind == "level_ten" and ((c.types.level_ten and show.level_ten) or (c.types.level_all and show.level_all)))
      or (kind == "level_all" and c.types.level_all and show.level_all)
    -- An alt of someone already at max level: only its own max level is news.
    if wanted and level < maxLevel() and ns.IsAltOfMaxLevel(who) then wanted = false end
    if not wanted then return end
  end
  local text = CHEER_COLOR .. ns.DescribeLevel(who, level) .. "|r"
  ns.Notify(STAR .. " " .. text, STAR .. " " .. text .. " " .. STAR, nil, force, "celebrate",
    level == maxLevel() and "Max level" or "Level up")
end

ns.OnMessage("L", function(p, sender)
  local level = tonumber(p[2])
  if not level or level < 2 then return end
  ns.ShowLevel(Ambiguate(sender, "short"), level)
end)

ns.MaxLevel = maxLevel
