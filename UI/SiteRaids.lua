--[[
  Warcrest
  Raids planned on the guild's website, as the Companion brought them in:
  each raid's time and who signed up (on the website or Discord), by role.
]]

local _, ns = ...
local UI = ns.UI

local win
local ROLE_NAME = { tank = "Tanks", healer = "Healers", melee = "Melee", ranged = "Ranged" }
local ORDER = { "tank", "healer", "melee", "ranged" }

function ns.SiteRaidLines(r)
  local lines = { UI.Code("accent") .. r.title .. "|r  " .. ns.Date("%a %b %d, %H:%M", r.start) }
  local by, counts = {}, { signed = 0, tentative = 0, bench = 0, absent = 0 }
  for _, s in ipairs(r.signups) do
    counts[s.status] = (counts[s.status] or 0) + 1
    if s.status == "signed" or s.status == "tentative" then
      by[s.role] = by[s.role] or {}
      table.insert(by[s.role], s.name .. (s.status == "tentative" and "?" or ""))
    end
  end
  lines[#lines + 1] = UI.Code("muted") .. ns.TF("%d signed up, %d tentative, %d on the bench, %d absent",
    counts.signed, counts.tentative, counts.bench, counts.absent) .. "|r"
  for _, role in ipairs(ORDER) do
    if by[role] then
      table.sort(by[role])
      lines[#lines + 1] = ns.T(ROLE_NAME[role]) .. ": " .. table.concat(by[role], ", ")
    end
  end
  return lines
end

function ns.ShowSiteRaids()
  if not win then
    win = UI.Window("WarcrestSiteRaids", 460, 380, "Website raids")
    local sf = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 16, -36)
    sf:SetPoint("BOTTOMRIGHT", -32, 34)
    local body = CreateFrame("Frame", nil, sf)
    body:SetSize(410, 10)
    sf:SetScrollChild(body)
    win.body = UI.Label(body, "", "GameFontHighlightSmall")
    win.body:SetPoint("TOPLEFT")
    win.body:SetWidth(410)
    win.body:SetJustifyH("LEFT")
    win.body:SetWordWrap(true)
    win.bodyFrame = body
    win.age = UI.Label(win, "", "MutedSmall")
    win.age:SetPoint("BOTTOMLEFT", 16, 12)
    tinsert(UISpecialFrames, "WarcrestSiteRaids")
  end
  local parts = {}
  for _, r in ipairs(ns.InboxSiteRaids()) do parts[#parts + 1] = table.concat(ns.SiteRaidLines(r), "\n") end
  win.body:SetText(#parts > 0 and table.concat(parts, "\n\n") or ns.T("No raids planned on the website."))
  win.bodyFrame:SetHeight(math.max(10, win.body:GetStringHeight() or 10))
  local t = ns.InboxAge()
  win.age:SetText(t and ns.TF("From the website, %s", ns.Date("%b %d %H:%M", t)) or "")
  win:Show()
end
