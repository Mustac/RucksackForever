-- Rucksack / Quests: its own window (5 Dec, he: "make it a separate window not in rucksack settings").
-- Your quests by zone (zone on the left, its quests under it), a tick on each, the Grey / Green filter,
-- Select all / Select none, and Abandon, which first says which quests go and which items go with them.
-- Opens from the quest button under Rucksack's icon in the bag (or its key in the game's Key Bindings).
local ns = Rucksack
if not ns or not ns.UI or not ns.Quests then return end
local UI = ns.UI
local Q = ns.Quests
local Text, Check, tip = UI.Text, UI.Check, UI.tip
local GREY, GOLD = "|cff999999", "|cffffd100"

-- the window
local win = CreateFrame("Frame", "RucksackQuestsFrame", UIParent, ns.BACKDROP_TMPL)
win:SetSize(580, 540)
win:SetPoint("CENTER")
win:SetFrameStrata("HIGH")
win:SetToplevel(true)
win:EnableMouse(true)
win:SetMovable(true)
win:SetClampedToScreen(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving)
win:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local a, _, b, x, y = self:GetPoint()
  if Q.db then Q.db.pos = { a, b, x, y } end
end)
win:SetBackdrop(ns.DIALOG_BACKDROP)
local fill = win:CreateTexture(nil, "BACKGROUND", nil, -8)
fill:SetPoint("TOPLEFT", 11, -12)
fill:SetPoint("BOTTOMRIGHT", -12, 11)
fill:SetColorTexture(0.05, 0.05, 0.05, 0.92)
win:Hide()
tinsert(UISpecialFrames, "RucksackQuestsFrame") -- (Escape closes it)
local logo = win:CreateTexture(nil, "ARTWORK")
logo:SetSize(22, 22)
logo:SetPoint("TOPLEFT", 22, -17)
logo:SetTexture(ns.ICON)
local title = win:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
title:SetText(GOLD .. "Quests|r")
local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -6, -6)
Q.Window = win

-- everything else sits in p, inside the window's edge
local p = CreateFrame("Frame", nil, win)
p:SetPoint("TOPLEFT", 22, -50)
p:SetPoint("BOTTOMRIGHT", -22, 20)
local summary = Text(p, 0, 0, "GameFontHighlight", 520)

-- the filter: Grey, Green, either or both
local y = -24
local log -- (the quest log as last read)
local refresh
local greyCheck = Check(p, 0, y, "Grey", "Show your grey quests: too low to give much experience any more.",
  function() return Q.db.show.grey end, function(v) Q.db.show.grey = v or nil refresh() end)
local greenCheck = Check(p, 130, y, "Green", "Show your green quests: still some experience, but easy for your level.",
  function() return Q.db.show.green end, function(v) Q.db.show.green = v or nil refresh() end)
local filterNote = Text(p, 250, y - 5, "GameFontDisableSmall", 280)

-- Select all, Select none, Abandon
y = y - 32
local function button(x, w, label, title, text, fn)
  local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  b:SetSize(w, 22)
  b:SetPoint("TOPLEFT", x, y)
  b:SetText(label)
  b:SetScript("OnClick", fn)
  tip(b, title, text)
  return b
end
local function shownQuests()
  local out = {}
  for _, q in ipairs(log and log.list or {}) do if Q.Shows(q) then out[#out + 1] = q end end
  return out
end
button(0, 100, "Select all", "Select all", "Ticks every quest in the list below.", function()
  for _, q in ipairs(shownQuests()) do Q.ticked[q.id] = true end
  refresh(true)
end)
button(104, 100, "Select none", "Select none", "Unticks them all.", function()
  wipe(Q.ticked)
  refresh(true)
end)
local tickedText = Text(p, 214, y - 5, "GameFontHighlight", 200)
local abandonBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
abandonBtn:SetSize(150, 22)
abandonBtn:SetPoint("TOPRIGHT", 0, y)
tip(abandonBtn, "Abandon", "Abandons the ticked quests. First it shows you which quests go and the items that go with them, and asks.")

-- the list: a zone, then its quests
y = y - 30
local ROW_H = 22
local box = CreateFrame("Frame", nil, p, ns.BACKDROP_TMPL)
box:SetPoint("TOPLEFT", 0, y)
box:SetPoint("BOTTOMRIGHT", 0, 0)
box:SetBackdrop(ns.SLOT_BACKDROP)
box:SetBackdropColor(0, 0, 0, 0.5)
box:SetBackdropBorderColor(0.4, 0.4, 0.4)
local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 5, -5)
scroll:SetPoint("BOTTOMRIGHT", -27, 5)
if scroll.SetClipsChildren then scroll:SetClipsChildren(true) end
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
  local v = self:GetVerticalScroll() - delta * ROW_H * 3
  self:SetVerticalScroll(math.max(0, math.min(v, self:GetVerticalScrollRange())))
end)
local child = CreateFrame("Frame", nil, scroll)
child:SetSize(1, 1)
scroll:SetScrollChild(child)
local empty = child:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
empty:SetPoint("TOPLEFT", 6, -6)
empty:SetWidth(500)
empty:SetJustifyH("LEFT")

local rows = {}
local function row(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Button", nil, child)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  r:SetPoint("RIGHT", scroll, "RIGHT", 0, 0)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.08)
  r.cb = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
  r.cb:SetSize(22, 22)
  r.text = r:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  r.text:SetPoint("LEFT", r.cb, "RIGHT", 2, 0)
  r.text:SetPoint("RIGHT", -110, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  r.tag = r:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  r.tag:SetPoint("RIGHT", -6, 0)
  local function toggle() if r.onToggle then r.onToggle() end end
  r:SetScript("OnClick", toggle)
  r.cb:SetScript("OnClick", toggle)
  r:SetScript("OnEnter", function(self)
    if not self.tipTitle then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.tipTitle)
    GameTooltip:AddLine(self.tipText, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

-- the list from the quest log as it is now (fresh = don't read the log again, only the ticks changed)
refresh = function(fresh)
  if not Q.db then return end
  if not fresh or not log then log = Q.Read() end
  local n = Q.Counts(log)
  summary:SetText(("%d quest%s in your log:  %s%d grey|r,  %s%d green|r"):format(n.all, n.all == 1 and "" or "s",
    Q.COLORS.grey, n.grey, Q.COLORS.green, n.green))
  greyCheck.label:SetText(("Grey  %s(%d)|r"):format(GREY, n.grey))
  greenCheck.label:SetText(("Green  %s(%d)|r"):format(GREY, n.green))
  greyCheck:SetChecked(Q.db.show.grey and true or false)
  greenCheck:SetChecked(Q.db.show.green and true or false)
  local s = Q.db.show
  filterNote:SetText((not s.grey and not s.green) and "nothing ticked: every quest is shown" or "")
  -- a tick on a quest that's gone or no longer shown goes too
  local still = {}
  for _, q in ipairs(log.list) do if Q.Shows(q) then still[q.id] = true end end
  for id in pairs(Q.ticked) do if not still[id] then Q.ticked[id] = nil end end

  local i = 0
  for _, zone in ipairs(log.zones) do
    local shown = {}
    for _, q in ipairs(log.byZone[zone]) do if Q.Shows(q) then shown[#shown + 1] = q end end
    if #shown > 0 then
      local all = true
      for _, q in ipairs(shown) do if not Q.ticked[q.id] then all = false end end
      i = i + 1
      local r = row(i)
      r.cb:ClearAllPoints()
      r.cb:SetPoint("LEFT", 2, 0)
      r.cb:SetChecked(all)
      r.text:SetFontObject("GameFontNormal")
      r.text:SetText(zone)
      r.tag:SetText(#shown .. (#shown == 1 and " quest" or " quests"))
      r.tipTitle, r.tipText = zone, "Click: tick or untick every quest of " .. zone .. " in the list."
      r.onToggle = function()
        for _, q in ipairs(shown) do Q.ticked[q.id] = (not all) or nil end
        refresh(true)
      end
      r:Show()
      for _, q in ipairs(shown) do
        i = i + 1
        local qr = row(i)
        qr.cb:ClearAllPoints()
        qr.cb:SetPoint("LEFT", 24, 0)
        qr.cb:SetChecked(Q.ticked[q.id] and true or false)
        qr.text:SetFontObject("GameFontHighlight")
        qr.text:SetText(("%s[%d]|r  %s%s|r"):format(Q.COLORS[q.color] or "", q.level, Q.COLORS[q.color] or "", q.title))
        qr.tag:SetText(q.complete and "|cff66dd66complete|r" or "")
        qr.tipTitle = q.title
        qr.tipText = ("Level %d, %s for you.%s\nClick to tick or untick it."):format(q.level, q.color, q.complete and " It's complete: you only have to hand it in." or "")
        qr.onToggle = function()
          Q.ticked[q.id] = (not Q.ticked[q.id]) or nil
          refresh(true)
        end
        qr:Show()
      end
    end
  end
  for k = i + 1, #rows do rows[k]:Hide() end
  child:SetWidth(scroll:GetWidth() > 0 and scroll:GetWidth() or 560)
  child:SetHeight(math.max(1, i * ROW_H))
  empty:SetText(i == 0 and (#log.list == 0 and "Your quest log is empty." or "No quests like that in your log. Tick Grey or Green above, or none for every quest.") or "")
  local t = #Q.TickedList(log)
  tickedText:SetText(t > 0 and (GOLD .. t .. "|r ticked") or (GREY .. "nothing ticked|r"))
  abandonBtn:SetText(t > 0 and ("Abandon " .. t) or "Abandon")
  abandonBtn:SetEnabled(t > 0)
end
-- the quest log changed (a quest done, picked up, abandoned): read it again while the window is open
Q.OnChange = function() if win:IsShown() then refresh() end end

function Q.Toggle()
  if win:IsShown() then win:Hide() return end
  local pos = Q.db and Q.db.pos
  if pos then win:ClearAllPoints() win:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end
  win:Show()
  refresh()
end
RucksackQuests_Toggle = Q.Toggle -- (the key binding)

-- (5 Dec) the question before abandoning, he: "show me icons like inside bag with same tooltip": the
-- quests that go, then the items that go with them as item buttons like the bag's (icon, count, quality
-- edge, the bag's tooltip on hover), then Abandon / Cancel.
local ask = CreateFrame("Frame", "RucksackQuestsAsk", UIParent, ns.BACKDROP_TMPL)
ask:SetWidth(440)
ask:SetPoint("CENTER", 0, 80)
ask:SetFrameStrata("DIALOG")
ask:SetToplevel(true)
ask:EnableMouse(true)
ask:SetBackdrop(ns.DIALOG_BACKDROP)
do
  local bg = ask:CreateTexture(nil, "BACKGROUND", nil, -8)
  bg:SetPoint("TOPLEFT", 11, -12)
  bg:SetPoint("BOTTOMRIGHT", -12, 11)
  bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
end
ask:Hide()
tinsert(UISpecialFrames, "RucksackQuestsAsk")
local askTitle = ask:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
askTitle:SetPoint("TOP", 0, -22)
local askQuests = ask:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
askQuests:SetPoint("TOP", askTitle, "BOTTOM", 0, -10)
askQuests:SetWidth(390)
askQuests:SetSpacing(2)
local askItemsHead = ask:CreateFontString(nil, "ARTWORK", "GameFontNormal")
askItemsHead:SetPoint("TOP", askQuests, "BOTTOM", 0, -14)
local itemBox = CreateFrame("Frame", nil, ask)
itemBox:SetSize(390, 1)
itemBox:SetPoint("TOP", askItemsHead, "BOTTOM", 0, -8)
local yesBtn = CreateFrame("Button", nil, ask, "UIPanelButtonTemplate")
yesBtn:SetSize(130, 24)
yesBtn:SetPoint("BOTTOMRIGHT", ask, "BOTTOM", -6, 20)
yesBtn:SetText("Abandon")
local noBtn = CreateFrame("Button", nil, ask, "UIPanelButtonTemplate")
noBtn:SetSize(130, 24)
noBtn:SetPoint("BOTTOMLEFT", ask, "BOTTOM", 6, 20)
noBtn:SetText(CANCEL or "Cancel")
noBtn:SetScript("OnClick", function() ask:Hide() end)

local SIZE, GAP, PER = 37, 6, 8
local itemBtns = {}
local function itemBtn(i)
  if itemBtns[i] then return itemBtns[i] end
  local b = CreateFrame("Button", nil, itemBox, ns.BACKDROP_TMPL)
  b:SetSize(SIZE, SIZE)
  if b.SetBackdrop then b:SetBackdrop(ns.SLOT_BACKDROP) b:SetBackdropColor(0, 0, 0, 0.8) end
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(b.icon)
  hl:SetColorTexture(1, 1, 1, 0.15)
  -- the same tooltip as in the bag: the slot it sits in (with everything Rucksack adds), or the item
  b:SetScript("OnEnter", function(self)
    local it = self.item
    if not it then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if it.bag and it.slot and GameTooltip.SetBagItem then
      GameTooltip:SetBagItem(it.bag, it.slot)
      GameTooltip:Show()
    elseif it.id then
      ns.ShowItemTooltip(self, it.id)
    else
      GameTooltip:AddLine(it.name or "?")
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  itemBtns[i] = b
  return b
end

local MAXQ = 10
abandonBtn:SetScript("OnClick", function()
  log = Q.Read()
  local list = Q.TickedList(log)
  if #list == 0 then refresh(true) return end
  askTitle:SetText(("Abandon %d quest%s?"):format(#list, #list == 1 and "" or "s"))
  local lines = {}
  for k, q in ipairs(list) do
    if k > MAXQ then lines[#lines + 1] = GREY .. "... and " .. (#list - MAXQ) .. " more|r" break end
    lines[#lines + 1] = ("%s[%d] %s|r"):format(Q.COLORS[q.color] or "", q.level, q.title)
  end
  askQuests:SetText(table.concat(lines, "\n"))
  -- the items, each once
  local items, seen = {}, {}
  for _, q in ipairs(list) do
    for _, it in ipairs(Q.ItemsOf(q)) do
      local key = it.id or it.name
      if key and not seen[key] then seen[key] = true items[#items + 1] = it end
    end
  end
  askItemsHead:SetText(#items > 0 and "|cffff6060This also destroys these items:|r" or (GREY .. "No items are destroyed.|r"))
  local rowsN = math.ceil(#items / PER)
  for i, it in ipairs(items) do
    local b = itemBtn(i)
    b.item = it
    local inRow = math.min(PER, #items - math.floor((i - 1) / PER) * PER)
    local col, row = (i - 1) % PER, math.floor((i - 1) / PER)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", itemBox, "TOP", -(inRow * (SIZE + GAP) - GAP) / 2 + col * (SIZE + GAP), -row * (SIZE + GAP))
    local icon = it.id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(it.id)) or ns.GetIcon and ns.GetIcon(it.id))
    b.icon:SetTexture(icon or 134400)
    b.count:SetText((it.count or 0) > 1 and it.count or "")
    local quality = it.id and select(3, ns.GetInfo(it.id))
    local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if b.SetBackdropBorderColor then
      if c and quality ~= 1 then b:SetBackdropBorderColor(c.r, c.g, c.b) else b:SetBackdropBorderColor(0.4, 0.4, 0.4) end
    end
    b:Show()
  end
  for i = #items + 1, #itemBtns do itemBtns[i]:Hide() end
  itemBox:SetHeight(math.max(1, rowsN * (SIZE + GAP) - GAP))
  local h = 22 + (askTitle:GetStringHeight() or 20) + 10 + (askQuests:GetStringHeight() or 0) + 14
    + (askItemsHead:GetStringHeight() or 14) + 8 + (rowsN > 0 and rowsN * (SIZE + GAP) or 0) + 20 + 24 + 20
  ask:SetHeight(math.max(160, h))
  yesBtn:SetScript("OnClick", function()
    ask:Hide()
    Q.Abandon(list)
    C_Timer.After(0.3, function() if win:IsShown() then refresh() end end)
  end)
  ask:Show()
end)
win:HookScript("OnHide", function() ask:Hide() end)
Q.ui = { ask = ask, askText = function() return askTitle:GetText(), askQuests:GetText(), askItemsHead:GetText() end, itemBtns = itemBtns, yes = yesBtn, abandon = abandonBtn, ticked = tickedText, grey = greyCheck, green = greenCheck, rows = rows, refresh = function() refresh() end } -- (for the tests)
