--[[
  Warcrest
  The "Your characters" window: every character on the account with its
  level, gold, free bag space, raid lockouts and profession cooldowns.
]]

local _, ns = ...
local UI = ns.UI

local W, H = 640, 400
local win

local COOLDOWN_LABEL = {}
local function cdText(c)
  if not next(COOLDOWN_LABEL) then
    for _, t in ipairs(ns.TRACKED_COOLDOWNS or {}) do COOLDOWN_LABEL[t.key] = t.label end
  end
  local parts, now = {}, time()
  for key, at in pairs(c.cds or {}) do
    local label = ns.T(COOLDOWN_LABEL[key] or key)
    if at <= now then
      parts[#parts + 1] = UI.Code("good") .. label .. "|r"
    else
      local h = math.ceil((at - now) / 3600)
      parts[#parts + 1] = label .. " " .. UI.Code("muted") .. ns.TF("%dh", h) .. "|r"
    end
  end
  table.sort(parts)
  return table.concat(parts, ", ")
end

local function Refresh()
  local list = ns.MyCharacters()
  win.total:SetText(ns.TF("%d characters · %s in all", #list, ns.MoneyText(ns.MyCharactersGold())))
  win.list:SetItems(list)
end

local function Build()
  win = UI.Window("WarcrestMyCharacters", W, H, ns.T("Your characters"))
  win.total = UI.Label(win, "", "Small")
  win.total:SetPoint("TOPLEFT", 16, -42)
  local card = UI.Box(win, 15, -66, W - 30, H - 100)
  local heads = { { "CHARACTER", 12 }, { "GOLD", 190 }, { "BAGS", 290 }, { "SAVED TO", 350 }, { "COOLDOWNS", 470 } }
  local y = UI.TableHeads(card, heads)
  win.list = UI.List(card, W - 54, H - 100 + y - 2, 40,
    function(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("TOPLEFT", 12, -5)
      row.name:SetWidth(170)
      row.name:SetWordWrap(false)
      row.sub = UI.Label(row, "", "MutedSmall")
      row.sub:SetPoint("TOPLEFT", 12, -22)
      row.sub:SetWidth(170)
      row.sub:SetWordWrap(false)
      row.cols = {}
      for i = 2, #heads do
        local fs = UI.Label(row, "", "Small")
        fs:SetPoint("LEFT", heads[i][2], 0)
        fs:SetWidth(i == #heads and 140 or (heads[i + 1][2] - heads[i][2] - 8))
        fs:SetWordWrap(false)
        row.cols[i] = fs
      end
      UI.RowLine(row)
    end,
    function(row, c)
      row.name:SetText(c.name .. (c.me and ("  " .. UI.Code("muted") .. ns.T("(this one)") .. "|r") or ""))
      row.name:SetTextColor(UI.ClassColor(c.class))
      row.sub:SetText(ns.TF("Level %d", c.level or 0) .. (c.guild and ("  ·  " .. c.guild) or "")
        .. "  ·  " .. (c.realm or ""))
      row.cols[2]:SetText(ns.MoneyText(c.money or 0))
      local full = c.free and c.free <= 2
      row.cols[3]:SetText(c.free and ((full and UI.Code("bad") or "") .. c.free .. "/" .. (c.slots or 0) .. (full and "|r" or "")) or "?")
      local saved = ns.CharacterLockouts(c)
      row.cols[4]:SetText(#saved > 0 and table.concat(saved, ", ") or (UI.Code("faint") .. "-|r"))
      local cds = cdText(c)
      row.cols[5]:SetText(cds ~= "" and cds or (UI.Code("faint") .. "-|r"))
    end, true)
  win.list:SetEmptyText("Log in on your other characters once and they show here.")
  win.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 1)
  local note = UI.Label(win, "Each character is noted when you play it. Bags: free slots. Kept on your computer only.", "MutedSmall")
  note:SetPoint("BOTTOMLEFT", 16, 12)
  note:SetWidth(W - 32)
end

function ns.ShowMyCharacters()
  ns.NoteMyCharacter()
  if not win then Build() end
  Refresh()
  win:Show()
  return win
end
