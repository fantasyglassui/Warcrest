--[[
  Warcrest
  Promotion suggestions: officers set simple rules (days in the guild, raid
  nights in the last 30 days, guild rep rank), and Guild > Roster's "Ready for
  promotion" shows the members who meet them, with the Promote button on their
  card. Worked out from what's already shared; the rules stay on this
  character (each officer can set their own).
]]

local _, ns = ...
local Ambiguate = ns.Ambiguate

ns.PROMO_DAYS = { 7, 14, 30, 60, 90 }
ns.PROMO_RAIDS = { 0, 1, 2, 4, 8 }

-- { days, raids, rep = a guild rep rank number (1 Neutral ... 5 Exalted) }
function ns.PromoRules()
  local r = type(ns.db.promoRules) == "table" and ns.db.promoRules or {}
  return { days = tonumber(r.days) or 14, raids = tonumber(r.raids) or 2, rep = tonumber(r.rep) or 2 }
end

function ns.SetPromoRules(days, raids, rep)
  ns.db.promoRules = {
    days = math.max(0, math.floor(tonumber(days) or 14)),
    raids = math.max(0, math.floor(tonumber(raids) or 2)),
    rep = math.max(1, math.min(#ns.REP_RANKS, math.floor(tonumber(rep) or 2))),
  }
  if ns.RefreshPanel then ns.RefreshPanel() end
end

-- The rules as words: "14+ days, 2+ raid nights, Friendly or better".
function ns.PromoRulesText(r)
  r = r or ns.PromoRules()
  return ns.TF("%d+ days in the guild, %d+ raid nights in 30 days, %s rep or better", r.days, r.raids,
    ns.T(ns.REP_RANKS[r.rep].name))
end

-- Whether a member meets the rules: true or false, and what they have
-- { days, raids, repRank }. Officers aren't suggested.
function ns.ReadyForPromotion(m, rules)
  rules = rules or ns.PromoRules()
  if not m or ns.IsOfficerRank(m.rankIndex) then return false end
  local name = Ambiguate(m.name, "short")
  local since = ns.MemberSince and ns.MemberSince(name)
  local have = {
    days = since and math.floor((GetServerTime() - since) / 86400) or 0,
    raids = ns.Attendance and (ns.Attendance(name)) or 0,
    repRank = ns.RepRank((ns.Rep(name))),
  }
  local ok = have.days >= rules.days and have.raids >= rules.raids and have.repRank >= rules.rep
  return ok, have
end

------------------------------------------------------------------------
-- The rules window
------------------------------------------------------------------------
local win
local function options(list, fmt)
  local out = {}
  for _, v in ipairs(list) do out[#out + 1] = { v, ns.TF(fmt, v) } end
  return out
end

local function pick(cycle, value)
  for i, o in ipairs(cycle.options) do
    if o[1] == value then cycle.index, cycle.value = i, value; cycle:SetText(o[2]) end
  end
end

function ns.ShowPromoRules()
  local UI = ns.UI
  if not win then
    win = UI.Window("WarcrestPromoRules", 340, 230, "Promotion rules")
    local y = -44
    local function row(label, opts)
      local l = UI.Label(win, label, "Body")
      l:SetPoint("TOPLEFT", 16, y - 5)
      local c = UI.Cycle(win, 150, opts)
      c:SetHeight(24)
      c:SetPoint("TOPRIGHT", -16, y)
      y = y - 34
      return c
    end
    win.days = row("In the guild", options(ns.PROMO_DAYS, "%d+ days"))
    win.raids = row("Raid nights (30 days)", options(ns.PROMO_RAIDS, "%d+"))
    local reps = {}
    for i, r in ipairs(ns.REP_RANKS) do reps[#reps + 1] = { i, ns.T(r.name) } end
    win.rep = row("Guild rep", reps)
    local hint = UI.Label(win, "Members who meet all three show under Ready for promotion on the Roster. Just for you.", "MutedSmall")
    hint:SetPoint("TOPLEFT", 16, y + 4)
    hint:SetWidth(308)
    local save = UI.Button(win, "Save", 308, "primary")
    save:SetHeight(26)
    save:SetPoint("BOTTOMLEFT", 16, 14)
    save:SetScript("OnClick", function()
      ns.SetPromoRules(win.days.value, win.raids.value, win.rep.value)
      win:Hide()
    end)
  end
  local r = ns.PromoRules()
  pick(win.days, r.days)
  pick(win.raids, r.raids)
  pick(win.rep, r.rep)
  win:Show()
end
