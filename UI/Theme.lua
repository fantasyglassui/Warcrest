--[[
  Warcrest
  Theme: the "Nightwatch" look (refreshed in 6.0: softer dark, rounded corners, larger text). Colors, fonts and icons shared by every
  window. Dark and flat, with one gold accent.

  Text styles: labels ask for the game's usual styles (GameFontNormalLarge
  and so on) and get the matching Warcrest style instead, so tabs don't
  need to know about the theme.
]]

local _, ns = ...
local UI = ns.UI or {}
ns.UI = UI

local MEDIA = "Interface\\AddOns\\Warcrest\\Media\\"

local function hex(h)
  return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
end

-- Colors as { r, g, b }.
UI.C = {
  window    = { hex("0f131a") }, -- the panel
  sidebar   = { hex("0b0e14") }, -- the side menu
  card      = { hex("151a22") }, -- lists and grouped controls
  cardEdge  = { hex("222935") },
  control   = { hex("1a202a") }, -- buttons and inputs
  controlHi = { hex("222935") }, -- a control under the mouse
  edge      = { hex("232a36") }, -- borders of controls and the window
  line      = { hex("1c222c") }, -- dividers
  text      = { hex("f2f4f8") }, -- headings and values
  textSoft  = { hex("c9cfda") }, -- body text
  muted     = { hex("8b95a7") }, -- secondary text
  faint     = { hex("6b7587") }, -- labels and hints
  navText   = { hex("a3acbc") }, -- side menu items
  accent    = { hex("e0b94c") }, -- Warcrest gold
  onAccent  = { hex("14110a") }, -- text on gold
  good      = { hex("6fd08c") },
  warn      = { hex("ffad33") },
  bad       = { hex("ff6b6b") },
  -- Set apart so a skin can change them on their own (UI/Access.lua, "WoW Forever").
  heading   = { hex("f2f4f8") }, -- titles and section headings
  label     = { hex("6b7587") }, -- small capitals over fields and columns
  buttonText = { hex("f2f4f8") },
  primary   = { hex("e0b94c") }, -- the main button on a screen
  primaryEdge = { hex("e0b94c") },
  onPrimary = { hex("14110a") },
  field     = { hex("1a202a") }, -- inside a checkbox
}
UI.GOLD = UI.C.accent

-- Color codes for text: UI.Code("accent") .. "Gold text|r"
function UI.Code(name)
  local c = UI.C[name]
  return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

------------------------------------------------------------------------
-- Fonts
------------------------------------------------------------------------
local FONT = {
  regular = MEDIA .. "Fonts\\Inter-Regular.ttf",
  semibold = MEDIA .. "Fonts\\Inter-SemiBold.ttf",
  bold = MEDIA .. "Fonts\\Inter-Bold.ttf",
  book = "Fonts\\MORPHEUS.TTF", -- the game's own book font, for the Chronicle's titles
}

function UI.FontFile(weight) return FONT[weight] end

UI.Fonts = {}
UI.FontBase = {} -- key -> { weight, size, color }: for text size and high contrast (UI/Access.lua)
local function makeFont(key, weight, size, color)
  UI.FontBase[key] = { weight = weight, size = size, color = color }
  local f = CreateFont("WarcrestFont_" .. key)
  -- If the font file can't be loaded, fall back to the game's font. (Newer
  -- clients return false on failure; older ones return nothing either way.)
  if f:SetFont(FONT[weight], size, "") == false then
    f:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
  end
  f:SetTextColor(color[1], color[2], color[3])
  f:SetShadowOffset(0, 0)
  UI.Fonts[key] = f
  return f
end

makeFont("Title", "bold", 18, UI.C.heading)        -- the heading of a window
makeFont("PageTitle", "bold", 22, UI.C.heading)    -- the name of the page showing in the panel
makeFont("Display", "bold", 22, UI.C.text)      -- big figures, like this month's leader
makeFont("Brand", "bold", 13, UI.C.text)        -- the addon's name in the side menu
makeFont("Heading", "bold", 14, UI.C.heading)      -- section headings
makeFont("Subheading", "semibold", 12, UI.C.text)
makeFont("Body", "regular", 12, UI.C.textSoft)
makeFont("Small", "regular", 11, UI.C.textSoft)
makeFont("Label", "semibold", 10, UI.C.label)   -- names of fields and columns
makeFont("Muted", "regular", 12, UI.C.muted)
makeFont("MutedSmall", "regular", 10, UI.C.muted)
makeFont("Button", "semibold", 11, UI.C.buttonText)
makeFont("ButtonDisabled", "semibold", 11, UI.C.faint)
makeFont("ButtonAccent", "bold", 11, UI.C.onPrimary)
makeFont("Nav", "semibold", 14, UI.C.navText)
makeFont("NavActive", "semibold", 14, UI.C.accent)
makeFont("NavSmall", "semibold", 12, UI.C.navText)        -- the side menu with Compact menu on
makeFont("NavSmallActive", "semibold", 12, UI.C.accent)
makeFont("Number", "bold", 12, UI.C.text)
makeFont("Hero", "bold", 40, UI.C.text)                       -- the big number on a Wrapped card (6.5)
makeFont("BookTitle", "book", 22, { 0.32, 0.20, 0.09 })        -- a Chronicle chapter's title, on parchment
makeFont("BookBody", "regular", 12, { 0.24, 0.17, 0.10 })      -- a Chronicle chapter's text
makeFont("BookSmall", "semibold", 10, { 0.45, 0.33, 0.18 })

-- The game's text styles, and the Warcrest style each one becomes.
UI.FONT_FOR = {
  GameFontNormalHuge = "Title",
  GameFontNormalLarge = "Heading",
  GameFontNormalMed3 = "Heading",
  GameFontNormal = "Subheading",
  GameFontNormalSmall = "Label",
  GameFontHighlightLarge = "Heading",
  GameFontHighlight = "Body",
  GameFontHighlightMedium = "Body",
  GameFontHighlightSmall = "Small",
  GameFontDisable = "Muted",
  GameFontDisableSmall = "MutedSmall",
  GameFontDisableLarge = "Muted",
}

-- A font object for a style name (Warcrest or game).
function UI.Font(name)
  return UI.Fonts[name] or UI.Fonts[UI.FONT_FOR[name] or ""] or UI.Fonts.Body
end

------------------------------------------------------------------------
-- Icons: white shapes, tinted with SetVertexColor
------------------------------------------------------------------------
function UI.IconPath(name) return MEDIA .. "Icons\\" .. name end

function UI.Icon(parent, name, size, color)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetTexture(UI.IconPath(name))
  t:SetSize(size or 14, size or 14)
  color = color or UI.C.text
  t:SetVertexColor(color[1], color[2], color[3])
  return t
end

------------------------------------------------------------------------
-- Painting frames
------------------------------------------------------------------------
-- A solid fill behind a frame's other textures.
function UI.Fill(frame, color, alpha, layer)
  local t = frame:CreateTexture(nil, layer or "BACKGROUND")
  t:SetAllPoints()
  t:SetColorTexture(color[1], color[2], color[3], alpha or 1)
  return t
end

-- A 1-pixel border, outside the frame's edges by pad. Returns an object
-- whose SetColor(r, g, b, a) recolors all four sides.
function UI.Border(frame, r, g, b, a, pad)
  pad = pad or 0
  local o = pad + 1
  -- Each side: two corners along one edge, and 1 pixel thick the other way.
  local edges = {
    { "TOPLEFT", -o, o, "TOPRIGHT", o, o, "height" },             -- top
    { "BOTTOMLEFT", -o, -o, "BOTTOMRIGHT", o, -o, "height" },     -- bottom
    { "TOPLEFT", -o, pad, "BOTTOMLEFT", -o, -pad, "width" },      -- left
    { "TOPRIGHT", o, pad, "BOTTOMRIGHT", o, -pad, "width" },      -- right
  }
  local border = { sides = {} }
  for i, e in ipairs(edges) do
    local t = frame:CreateTexture(nil, "BORDER")
    t:SetPoint(e[1], frame, e[1], e[2], e[3])
    t:SetPoint(e[4], frame, e[4], e[5], e[6])
    if e[7] == "height" then t:SetHeight(1) else t:SetWidth(1) end
    t:SetColorTexture(r, g, b, a)
    border.sides[i] = t
  end
  function border:SetColor(r2, g2, b2, a2)
    for _, t in ipairs(self.sides) do t:SetColorTexture(r2, g2, b2, a2 or 1) end
  end
  return border
end

-- Rounded shapes (6.0): a fill with round corners, and optionally a 1-pixel
-- edge, drawn from small corner textures (Media\Round) and plain colour for the
-- rest. radius: 6, 8, 10 or 12. pad grows the shape past the frame's edges.
-- Returns a group: SetColor (the fill; SetColorTexture does the same, so it can
-- stand in for a plain texture), SetEdgeColor, SetAlpha, Show, Hide, SetShown.
local RADII = { 6, 8, 10, 12 }
local function nearestRadius(r)
  local best = RADII[1]
  for _, x in ipairs(RADII) do if math.abs(x - r) < math.abs(best - r) then best = x end end
  return best
end

local CORNERS = {
  { "tl", "TOPLEFT", 1, -1 }, { "tr", "TOPRIGHT", -1, -1 },
  { "bl", "BOTTOMLEFT", 1, 1 }, { "br", "BOTTOMRIGHT", -1, 1 },
}

local Group = {}
Group.__index = Group
local function tint(t, r, g, b, a)
  if t.isCorner then t:SetVertexColor(r, g, b, a or 1) else t:SetColorTexture(r, g, b, a or 1) end
end
function Group:SetColor(r, g, b, a)
  self.color = { r, g, b, a or 1 }
  for _, t in ipairs(self.fill) do tint(t, r, g, b, a) end
end
Group.SetColorTexture = Group.SetColor
function Group:SetEdgeColor(r, g, b, a)
  for _, t in ipairs(self.edge) do tint(t, r, g, b, a) end
end
function Group:SetAlpha(a)
  for _, t in ipairs(self.fill) do t:SetAlpha(a) end
  for _, t in ipairs(self.edge) do t:SetAlpha(a) end
end
function Group:SetShown(on)
  self.shown = on and true or false
  for _, t in ipairs(self.fill) do t:SetShown(on) end
  for _, t in ipairs(self.edge) do t:SetShown(on) end
end
function Group:Show() self:SetShown(true) end
function Group:Hide() self:SetShown(false) end
function Group:IsShown() return self.shown ~= false end
-- The group's edge alone, as UI.Border returns it (SetColor recolours the edge).
function Group:EdgeOnly()
  local g = self
  return { sides = self.edge, SetColor = function(_, r, gg, b, a) g:SetEdgeColor(r, gg, b, a) end }
end

function UI.Round(frame, radius, color, alpha, edge, layer, pad)
  local r = nearestRadius(radius or 10)
  pad = pad or 0
  layer = layer or "BACKGROUND"
  local g = setmetatable({ fill = {}, edge = {}, radius = r }, Group)
  local function plain(lyr, p1, x1, y1, p2, x2, y2, w, h)
    local t = frame:CreateTexture(nil, lyr)
    t:SetPoint(p1, frame, p1, x1, y1)
    if p2 then t:SetPoint(p2, frame, p2, x2, y2) end
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    return t
  end
  local f = g.fill
  -- Fill: a full-height middle band, and the top and bottom bands between the corners.
  f[#f + 1] = plain(layer, "TOPLEFT", -pad, -r + pad, "BOTTOMRIGHT", pad, r - pad)
  f[#f + 1] = plain(layer, "TOPLEFT", r - pad, pad, "TOPRIGHT", -r + pad, pad, nil, r)
  f[#f + 1] = plain(layer, "BOTTOMLEFT", r - pad, -pad, "BOTTOMRIGHT", -r + pad, -pad, nil, r)
  for _, c in ipairs(CORNERS) do
    local t = frame:CreateTexture(nil, layer)
    t:SetTexture(MEDIA .. "Round\\fill" .. r .. "_" .. c[1])
    t:SetSize(r, r)
    t:SetPoint(c[2], frame, c[2], -c[3] * pad, -c[4] * pad)
    t.isCorner = true
    f[#f + 1] = t
  end
  if edge then
    local e, el = g.edge, (layer == "BACKGROUND" and "BORDER" or layer)
    e[#e + 1] = plain(el, "TOPLEFT", r - pad, pad, "TOPRIGHT", -r + pad, pad, nil, 1)
    e[#e + 1] = plain(el, "BOTTOMLEFT", r - pad, -pad, "BOTTOMRIGHT", -r + pad, -pad, nil, 1)
    e[#e + 1] = plain(el, "TOPLEFT", -pad, -r + pad, "BOTTOMLEFT", -pad, r - pad, 1)
    e[#e + 1] = plain(el, "TOPRIGHT", pad, -r + pad, "BOTTOMRIGHT", pad, r - pad, 1)
    for _, c in ipairs(CORNERS) do
      local t = frame:CreateTexture(nil, el)
      t:SetTexture(MEDIA .. "Round\\ring" .. r .. "_" .. c[1])
      t:SetSize(r, r)
      t:SetPoint(c[2], frame, c[2], -c[3] * pad, -c[4] * pad)
      t.isCorner = true
      e[#e + 1] = t
    end
    g:SetEdgeColor(edge[1], edge[2], edge[3], edge[4] or 1)
  end
  g:SetColor(color[1], color[2], color[3], alpha or 1)
  return g
end

-- A card: the dark grouped background used for lists and sections, with
-- rounded corners. Returns its edge (SetColor recolours it), as UI.Border does.
function UI.Card(frame, pad)
  local c = UI.C.cardEdge
  local g = UI.Round(frame, 10, UI.C.card, 1, { c[1], c[2], c[3], 1 }, nil, pad)
  return g:EdgeOnly()
end
