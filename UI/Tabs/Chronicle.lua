--[[
  Warcrest
  Legacy > Chronicle: the guild's history as a book, a chapter a month. The
  left page has the chapter's title and its first paragraphs, the right page
  the rest and the month's heroes. Turn the pages with the arrows.
]]

local _, ns = ...
local UI = ns.UI

local P = {}
local W, H = 740, 450
local PAGE_W = math.floor(W / 2)
local TEXT_W = PAGE_W - 64
local PARCHMENT = { 0.93, 0.87, 0.74 }
local INK = { 0.45, 0.33, 0.18 }
local at = 1 -- which chapter, 1 = the newest

function ns.OpenChronicle(key)
  for i, k in ipairs(ns.ChronicleKeys()) do if k == key then at = i end end
  ns.OpenPanel("chronicle")
end

local function setParas(fs, list)
  fs:SetText(table.concat(list, "\n\n"))
end

local function Refresh()
  local keys = ns.ChronicleKeys()
  at = math.max(1, math.min(at, #keys))
  local key = keys[at]
  local c = key and ns.ChronicleChapter(key)
  if not c then
    P.kicker:SetText(ns.Upper(ns.T("The Guild Chronicle")))
    P.title:SetText(ns.T("The first page is still blank"))
    setParas(P.left, { ns.T("Warcrest writes a chapter for every month from what the guild does together: raids, first kills, wars, new faces and the month's heroes."),
      ns.T("The first chapter appears as soon as this month has a story to tell.") })
    P.right:SetText("")
    P.heroHead:Hide(); P.heroes:SetText("")
    P.page:SetText("")
  else
    P.kicker:SetText(ns.Upper(c.kicker))
    P.title:SetText(c.title)
    local left, right = {}, {}
    for i, para in ipairs(c.paragraphs) do
      if i <= 2 then left[#left + 1] = para else right[#right + 1] = para end
    end
    setParas(P.left, left)
    setParas(P.right, right)
    local lines = {}
    for _, h in ipairs(c.heroes) do lines[#lines + 1] = "•  " .. h.why end
    P.heroHead:SetShown(#lines > 0)
    P.heroes:SetText(table.concat(lines, "\n"))
    P.page:SetText(ns.TF("Chapter %d of %d", c.number, #keys))
  end
  UI.SetEnabled(P.earlier, at < #keys)
  UI.SetEnabled(P.later, at > 1)
end

local function Build(page)
  local book = CreateFrame("Frame", nil, page)
  P.book = book
  book:SetPoint("TOPLEFT")
  book:SetSize(W, H)
  UI.Round(book, 12, PARCHMENT, 1, { 0.55, 0.42, 0.24 })
  local spine = book:CreateTexture(nil, "ARTWORK")
  spine:SetPoint("TOP", 0, -2)
  spine:SetPoint("BOTTOM", 0, 2)
  spine:SetWidth(18)
  if not (CreateColor and pcall(spine.SetGradient, spine, "HORIZONTAL", CreateColor(0.40, 0.28, 0.12, 0),
      CreateColor(0.40, 0.28, 0.12, 0.25))) then
    spine:SetColorTexture(0.40, 0.28, 0.12, 0.12)
  end
  local fold = book:CreateTexture(nil, "ARTWORK")
  fold:SetPoint("TOP", 0, -2)
  fold:SetPoint("BOTTOM", 0, 2)
  fold:SetWidth(1)
  fold:SetColorTexture(0.40, 0.28, 0.12, 0.35)

  P.kicker = UI.Label(book, "", "BookSmall"); P.kicker:SetPoint("TOPLEFT", 32, -30); P.kicker:SetWidth(TEXT_W)
  P.title = UI.Label(book, "", "BookTitle"); P.title:SetPoint("TOPLEFT", 32, -48); P.title:SetWidth(TEXT_W)
  P.title:SetSpacing(2)
  P.left = UI.Label(book, "", "BookBody"); P.left:SetPoint("TOPLEFT", P.title, "BOTTOMLEFT", 0, -16); P.left:SetWidth(TEXT_W)
  P.left:SetSpacing(4)
  P.right = UI.Label(book, "", "BookBody"); P.right:SetPoint("TOPLEFT", PAGE_W + 32, -48); P.right:SetWidth(TEXT_W)
  P.right:SetSpacing(4)
  P.heroHead = UI.Label(book, "Heroes of the month", "BookSmall")
  P.heroHead:SetPoint("BOTTOMLEFT", PAGE_W + 32, 128)
  P.heroes = UI.Label(book, "", "BookBody"); P.heroes:SetPoint("TOPLEFT", P.heroHead, "BOTTOMLEFT", 0, -8); P.heroes:SetWidth(TEXT_W)
  P.heroes:SetSpacing(4)
  P.page = UI.Label(book, "", "BookSmall"); P.page:SetPoint("BOTTOM", 0, 20)
  P.page:SetTextColor(INK[1], INK[2], INK[3])

  P.earlier = UI.Button(book, "< Earlier", 96); P.earlier:SetHeight(24); P.earlier:SetPoint("BOTTOMLEFT", 24, 14)
  P.earlier:SetScript("OnClick", function() at = at + 1; ns.RefreshPanel() end)
  P.later = UI.Button(book, "Later >", 96); P.later:SetHeight(24); P.later:SetPoint("BOTTOMRIGHT", -24, 14)
  P.later:SetScript("OnClick", function() at = at - 1; ns.RefreshPanel() end)

  UI.Grow(page, P.book, 1, 1)
end

UI.AddTab({ id = "chronicle", title = "Chronicle", build = Build, refresh = Refresh,
  subtitle = function() return "The guild's history, a chapter a month, written by Warcrest" end })
