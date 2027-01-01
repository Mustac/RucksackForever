-- Rucksack / Bags: Keyring (1 Jan 2027)
-- A player: "Rucksack prevents opening the Keyring and does not have a box or group for displaying the keys
-- stored within. It is useful to access the keyring to verify what keys have been obtained."
-- Why it couldn't be opened: the game's key button sits on its bag bar, which Rucksack makes invisible, and
-- the game shows the keyring in one of its bag windows, which Rucksack keeps under a hidden frame.
-- Now Rucksack has a small Keyring window of its own. The key button in the tool row opens it (it's there
-- once you have a key), and so does the game's own key button. The places are the game's own item buttons
-- under a frame that carries the keyring's number, like in the bag: tooltips, linking, moving and using a
-- key work as usual. Nothing here opens or shows a window of the game's.
local ns = Rucksack
if not ns or not ns.Bags or not ns.Bags.MAIN then return end
local B = ns.Bags
local f = B.MAIN.frame
local K = {}
B.Keys = K
local C = C_Container
local RING = KEYRING_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Keyring)
if RING and B.BANK and B.BANK.main == RING then RING = nil end -- (an older game where that number is the bank)
K.BAG = RING

local CELL, PITCH, COLS = 37, 40, 4
local function size() return RING and C.GetContainerNumSlots(RING) or 0 end
-- how many keys you have, and the last place that holds one
local function look()
  local n, last = 0, 0
  for slot = 1, size() do
    local it = C.GetContainerItemInfo(RING, slot)
    if it and it.itemID then n, last = n + 1, slot end
  end
  return n, last
end
function K.Count() return (look()) end
-- shown: full rows, up to the last key (at least one row)
function K.Places()
  local _, last = look()
  return math.min(size(), math.max(COLS, math.ceil(last / COLS) * COLS))
end

local win = CreateFrame("Frame", "RucksackKeyring", UIParent, ns.BACKDROP_TMPL)
win:SetSize(COLS * PITCH - 3 + 20, 80)
win:SetFrameStrata("HIGH")
win:SetToplevel(true)
win:EnableMouse(true)
win:SetMovable(true)
win:SetClampedToScreen(true)
win:RegisterForDrag("LeftButton")
if win.SetBackdrop then
  win:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  win:SetBackdropColor(0.04, 0.035, 0.03, 0.97)
  win:SetBackdropBorderColor(0.62, 0.5, 0.3, 1)
end
win:Hide()
tinsert(UISpecialFrames, "RucksackKeyring") -- (Escape closes it)
win:SetScript("OnDragStart", function(self) self:StartMoving() end)
win:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local a, _, b, x, y = self:GetPoint()
  if B.db and a then B.db.keysPos = { a, b, x, y } end
end)
local pic = win:CreateTexture(nil, "ARTWORK")
pic:SetSize(16, 16)
pic:SetPoint("TOPLEFT", 10, -8)
pic:SetTexture("Interface\\AddOns\\Rucksack_Bags\\Icons\\keys.tga")
pic:SetVertexColor(1, 0.82, 0.25)
local title = win:CreateFontString(nil, "ARTWORK", "GameFontNormal")
title:SetPoint("LEFT", pic, "RIGHT", 5, 0)
title:SetText("Keyring")
local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
close:SetSize(18, 18)
close:SetPoint("TOPRIGHT", -6, -6)
close:SetScript("OnClick", function() K.Toggle(false) end)

local home = CreateFrame("Frame", nil, win) -- (carries the keyring's number for the buttons in it)
home:SetPoint("TOPLEFT", 10, -32)
home:SetSize(COLS * PITCH - 3, CELL)
if RING then home:SetID(RING) end
local slots = {}
local function place(i)
  local b = slots[i]
  if b then return b end
  local name = "RucksackKeyringSlot" .. i
  local ok
  ok, b = pcall(CreateFrame, "ItemButton", name, home, "ContainerFrameItemButtonTemplate")
  if not ok or not b then b = CreateFrame("Button", name, home, "ContainerFrameItemButtonTemplate") end
  b:SetID(i)
  b:SetSize(CELL, CELL)
  b:ClearAllPoints() -- (the game's slot comes hung on a corner of its own: both together stretch it)
  b:SetPoint("TOPLEFT", ((i - 1) % COLS) * PITCH, -math.floor((i - 1) / COLS) * PITCH)
  pcall(b.RegisterForClicks, b, "LeftButtonUp", "RightButtonUp")
  slots[i] = b
  return b
end

function K.Paint()
  if not RING or not win:IsShown() then return end
  local n = K.Places()
  for i = 1, math.max(n, #slots) do
    local b = place(i)
    b:SetShown(i <= n)
    if i <= n then
      local it = C.GetContainerItemInfo(RING, i)
      pcall(B.PaintItem, b, { bag = RING, slot = i, icon = it and it.iconFileID, quality = it and it.quality, link = it and it.hyperlink,
        busy = it and it.isLocked }, it and it.stackCount or 0)
    end
  end
  local rows = math.max(1, math.ceil(n / COLS))
  home:SetHeight(rows * PITCH - 3)
  win:SetHeight(32 + rows * PITCH - 3 + 11)
end
-- beside the bag (above the delivery bag when that's open), where the bag would be when it's closed, or
-- where you dragged it
local function put()
  win:ClearAllPoints()
  local p = B.db and B.db.keysPos
  if p then win:SetPoint(p[1], UIParent, p[2], p[3], p[4]) return end
  if not f:IsShown() then win:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0) return end
  local mail = B.Mail and B.Mail.Shown() and _G.RucksackDelivery
  if mail then win:SetPoint("BOTTOMRIGHT", mail, "TOPRIGHT", 0, 3) return end
  local left, off = f:GetLeft(), (B.sideLeftW or 0) + 3
  if left and left < win:GetWidth() + off then win:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", (B.sideRightW or 0) + 3, 0)
  else win:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", -off, 0) end
end
function K.Shown() return win:IsShown() and true or false end
function K.Toggle(want)
  if not RING then return end
  if want == nil then want = not win:IsShown() end
  if want then
    if not win:IsShown() then put() win:Show() end
    K.Paint()
  else
    win:Hide()
  end
  if B.PaintTools then pcall(B.PaintTools) end
end
win:SetScript("OnHide", function() if B.PaintTools then pcall(B.PaintTools) end end)
f:HookScript("OnHide", function() win:Hide() end)

if RING then
  -- the game's own key button and its key both ask for the keyring this way
  if type(ToggleBag) == "function" then
    pcall(hooksecurefunc, "ToggleBag", function(id) if id == RING and B.db and B.db.replace then K.Toggle() end end)
  end
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, e)
    K.Paint()
    if e == "BAG_UPDATE_DELAYED" and B.PaintTools then pcall(B.PaintTools) end
  end)
end
