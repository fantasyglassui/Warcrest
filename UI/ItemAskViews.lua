--[[
  Warcrest
  The views for Guild/ItemAsks.lua:
  - Guild > Bank > The bank needs: what the guild bank wants, how many it
    holds and how many are missing. Officers add and remove items.
  - Guild > Crafters > Materials: guildmates asking for materials, with an
    offer button; ask for your own at the top.
  Both have an item box: shift-click an item into it.
]]

local _, ns = ...
local UI = ns.UI

local W = UI.PAGE_W
local boxes = {}

-- An edit box that takes a shift-clicked item link.
local function itemBox(parent, width)
  local e = UI.EditBox(parent, width, 255)
  e:SetHeight(26)
  e.hint = UI.Label(e, "Shift-click an item to put it here", "MutedSmall")
  e.hint:SetPoint("LEFT", 8, 0)
  e:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  boxes[#boxes + 1] = e
  return e
end

if ChatFrameUtil and ChatFrameUtil.InsertLink then
  hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
    for _, e in ipairs(boxes) do
      if e:HasFocus() and link then e:SetText(link) end
    end
  end)
end

local function amountBox(parent)
  local e = UI.EditBox(parent, 60, 4)
  e:SetHeight(26)
  e:SetNumeric(true)
  e:SetText("20")
  return e
end

------------------------------------------------------------------------
-- The bank needs
------------------------------------------------------------------------
function ns.BuildBankNeeds(page)
  local box = CreateFrame("Frame", nil, page)
  box:SetPoint("TOPLEFT", 1, 0)
  box:SetSize(W - 2, 364)
  -- Officers: add one.
  box.form = CreateFrame("Frame", nil, box)
  box.form:SetPoint("TOPLEFT", 0, 0)
  box.form:SetSize(W - 2, 34)
  box.item = itemBox(box.form, 300)
  box.item:SetPoint("TOPLEFT", 2, -2)
  box.n = amountBox(box.form)
  box.n:SetPoint("LEFT", box.item, "RIGHT", 8, 0)
  box.add = UI.Button(box.form, "The bank needs this", 170, "primary")
  box.add:SetHeight(26)
  box.add:SetPoint("LEFT", box.n, "RIGHT", 8, 0)
  box.add:SetScript("OnClick", function()
    if ns.SetBankNeed(box.item:GetText(), box.n:GetText()) then box.item:SetText(""); box.item:ClearFocus() end
  end)
  UI.Tooltip(box.add, "The bank needs this", "Guildmates see it on the item's tooltip, with how many are still missing.")

  local card = CreateFrame("Frame", nil, box)
  box.card = card
  card:SetPoint("TOPLEFT", 0, -40)
  card:SetSize(W - 2, 324)
  UI.Card(card, 1)
  local y = UI.TableHeads(card, { { "ITEM", 12 }, { "WANTED", 330 }, { "IN THE BANK", 420 }, { "MISSING", 530 } })
  box.list = UI.List(card, W - 4, 324 + y - 2, 28,
    function(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("LEFT", 12, 0)
      row.name:SetWidth(300)
      row.name:SetWordWrap(false)
      row.want = UI.Label(row, "", "Small"); row.want:SetPoint("LEFT", 330, 0)
      row.have = UI.Label(row, "", "Small"); row.have:SetPoint("LEFT", 420, 0)
      row.miss = UI.Label(row, "", "Small"); row.miss:SetPoint("LEFT", 530, 0)
      row.remove = UI.Button(row, "Remove", 80)
      row.remove:SetHeight(22)
      row.remove:SetPoint("RIGHT", -8, 0)
      row.remove:SetScript("OnClick", function(self) ns.SetBankNeed(self:GetParent().item.id, 0) end)
      UI.RowLine(row)
    end,
    function(row, it)
      row.name:SetText(it.name)
      row.want:SetText(it.want)
      row.have:SetText(it.have)
      row.miss:SetText(it.missing > 0 and (UI.Code("warn") .. it.missing .. "|r") or (UI.Code("good") .. ns.T("Enough") .. "|r"))
      row.remove:SetShown(ns.IsAddonOfficer())
    end, true)
  box.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 1)
  UI.Grow(page, card, 1, 1)
  UI.Grow(page, box.list, 1, 1)
  return box
end

function ns.RefreshBankNeeds(box)
  local officer = ns.IsAddonOfficer()
  box.form:SetShown(officer)
  box.card:ClearAllPoints()
  box.card:SetPoint("TOPLEFT", 0, officer and -40 or 0)
  box.list:SetEmptyText(officer and ns.T("Nothing listed. Shift-click an item into the box above to ask the guild for it.")
    or ns.T("The officers haven't listed anything the bank needs."))
  box.list:SetItems(ns.BankNeeds())
end

------------------------------------------------------------------------
-- Material requests
------------------------------------------------------------------------
function ns.BuildMaterialAsks(page)
  local box = CreateFrame("Frame", nil, page)
  box:SetPoint("TOPLEFT", 1, -37)
  box:SetSize(W - 2, 326)
  box.item = itemBox(box, 260)
  box.item:SetPoint("TOPLEFT", 2, -2)
  box.n = amountBox(box)
  box.n:SetPoint("LEFT", box.item, "RIGHT", 8, 0)
  box.note = UI.EditBox(box, 170, 60)
  box.note:SetHeight(26)
  box.note:SetPoint("LEFT", box.n, "RIGHT", 8, 0)
  box.note.hint = UI.Label(box.note, "What for (optional)", "MutedSmall")
  box.note.hint:SetPoint("LEFT", 8, 0)
  box.note:HookScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
  box.ask = UI.Button(box, "Ask the guild", 130, "primary")
  box.ask:SetHeight(26)
  box.ask:SetPoint("LEFT", box.note, "RIGHT", 8, 0)
  box.ask:SetScript("OnClick", function()
    if ns.AskForMaterials(box.item:GetText(), box.n:GetText(), box.note:GetText()) then
      box.item:SetText(""); box.note:SetText(""); box.item:ClearFocus()
    end
  end)
  UI.Tooltip(box.ask, "Ask the guild", "Guildmates see it here and on the item's tooltip in their bags, and can offer some.")

  local card = CreateFrame("Frame", nil, box)
  card:SetPoint("TOPLEFT", 0, -36)
  card:SetSize(W - 2, 290)
  UI.Card(card, 1)
  local y = UI.TableHeads(card, { { "ITEM", 12 }, { "ASKED BY", 270 }, { "OFFERED", 400 } })
  box.list = UI.List(card, W - 4, 290 + y - 2, 40,
    function(row)
      row.name = UI.Label(row, "", "Subheading")
      row.name:SetPoint("TOPLEFT", 12, -5)
      row.name:SetWidth(250)
      row.name:SetWordWrap(false)
      row.note = UI.Label(row, "", "MutedSmall")
      row.note:SetPoint("TOPLEFT", 12, -22)
      row.note:SetWidth(250)
      row.note:SetWordWrap(false)
      row.by = UI.Label(row, "", "Small"); row.by:SetPoint("LEFT", 270, 0)
      row.offers = UI.Label(row, "", "Small")
      row.offers:SetPoint("LEFT", 400, 0)
      row.offers:SetWidth(180)
      row.offers:SetWordWrap(false)
      row.act = UI.Button(row, "Offer", 100)
      row.act:SetHeight(22)
      row.act:SetPoint("RIGHT", -8, 0)
      row.act:SetScript("OnClick", function(self)
        local a = self:GetParent().item
        if a.mine then ns.CloseMaterialAsk(a.ref)
        elseif a.myOffer then ns.OfferMaterials(a.ref, 0)
        else ns.OfferMaterials(a.ref, a.n) end
      end)
      UI.RowLine(row)
    end,
    function(row, a)
      row.name:SetText(ns.TF("%d x %s", a.n, a.name))
      row.note:SetText(a.note ~= "" and a.note or ns.AgoShort(a.t))
      local m = ns.Member(a.by)
      row.by:SetText(a.by)
      row.by:SetTextColor(UI.ClassColor(m and m.classFile))
      local names = {}
      for _, o in ipairs(a.offers) do names[#names + 1] = o.name end
      row.offers:SetText(#names > 0 and table.concat(names, ", ") or (UI.Code("faint") .. ns.T("Nobody yet") .. "|r"))
      row.act:SetText(a.mine and "Close" or a.myOffer and "Take back" or "Offer")
    end, true)
  box.list.frame:SetPoint("TOPLEFT", card, "TOPLEFT", 0, y - 1)
  box.list:SetEmptyText("Nobody's asking for materials. Ask for some above, say to level a profession.")
  UI.Grow(page, card, 1, 1)
  UI.Grow(page, box.list, 1, 1)
  return box
end

function ns.RefreshMaterialAsks(box)
  box.list:SetItems(ns.MaterialAsks())
end
