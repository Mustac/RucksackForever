-- Rucksack 1.7: the core (window, Home, Settings, Guide, Pocket, minimap button) and modules,
-- each its own folder that only loads when it's ticked in Settings > Modules:
--   Rucksack_Rations  eat and drink        Rucksack_CleanUp  delete and sell
--   Rucksack_Faire    the Darkmoon Faire
-- The modules are "load on demand": the game never loads them by itself, the core loads the
-- ticked ones. An unticked module isn't loaded at all (no code, no events, no memory).
-- All of them share one table, the global Rucksack (this file's namespace).
local ADDON, ns = ...
Rucksack = ns

-- the modules: each registers itself (key, name, folder) when it loads
ns.MODULES = {
  { key = "eat", folder = "Rucksack_Rations", name = "Rations", what = "eat and drink with one click" },
  { key = "del", folder = "Rucksack_CleanUp", name = "Clean-up", what = "sells junk, keeps bag slots free" },
  { key = "faire", folder = "Rucksack_Faire", name = "Darkmoon Faire", what = "tickets, turn-ins and prizes" },
  { key = "scrolls", folder = "Rucksack_Scrolls", name = "Scrolls", what = "mages: one click deciphers a scroll" },
  { key = "bags", folder = "Rucksack_Bags", name = "Bags", what = "your bag: groups, sell, delete and bank windows" },
  { key = "haul", folder = "Rucksack_Haul", name = "Haul", what = "what your loot is worth, per hour" }, -- (19 Nov)
  { key = "cook", folder = "Rucksack_CraftMats", name = "CraftMats", what = "your professions: materials marked, recipes" }, -- (29 Nov)
  { key = "quests", folder = "Rucksack_Quests", name = "Quests", what = "clean up your quest log: grey and green quests" }, -- (5 Dec)
}
ns.loaded = {}   -- key -> true once that module's files ran
function ns.Has(key) return ns.loaded[key] and true or false end
-- a module calls this first: when its saved settings arrive (its ADDON_LOADED), init() sets them up,
-- then its own ns.onLoad functions run, the same moment they always did
-- Done once per module, whichever comes first: its own ADDON_LOADED, LoadAddOn returning, or the
-- login (the game can hold a load-on-demand addon's ADDON_LOADED back until after login).
ns.pending = {}
local function finish(m)
  if m.done then return end
  m.done = true
  if m.init then m.init() end
  ns.loaded[m.key] = true -- (counts as loaded once its settings are in place)
  for i = m.first, m.lastLoad or #ns.onLoad do ns.onLoad[i]() end
  -- ticked while playing (after login): run its login setup now too
  if ns.loggedIn then
    for i = m.firstLogin, m.lastLogin or #ns.onLogin do pcall(ns.onLogin[i]) end
    ns.Changed()
  end
end
function ns.FinishModules() for _, m in pairs(ns.pending) do finish(m) end end
function ns.Module(key, addon, init)
  local m = { key = key, addon = addon, init = init, first = #ns.onLoad + 1, firstLogin = #ns.onLogin + 1 }
  ns.pending[addon] = m
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("ADDON_LOADED")
  ev:SetScript("OnEvent", function(self, _, name)
    if name ~= addon then return end
    self:UnregisterAllEvents()
    finish(m)
  end)
end

-- (1.7.4) which modules to load: ticked in Settings > Modules, always per character.
-- New: everything on, except Scrolls, which is on for mages only.
-- (1.9, 17 Nov) Rucksack is a bag addon now: Bags and Clean-up are one choice, "Bags" (he: "Make
-- the addon exclusivly bag addon, so from now on just make one setting, bag with this filters
-- together"). Clean-up's folder still loads on its own, but always together with Bags.
-- (24 Nov) he: "restock, hide, and always delete is separate for each character". A list kept in a
-- module's account-wide file is swapped for this character's own copy: ns.PerChar(db, "restock", "bags")
-- makes db.restock this character's list (kept in RucksackCharDB.lists["bags.restock"]). The list as it
-- was shared before is frozen once in db.shared[key], and every character starts with a copy of it, so
-- nobody loses what they had. (The account file still holds whichever character logged out last: unused.)
local function deepCopy(t)
  if type(t) ~= "table" then return t end
  local c = {}
  for k, v in pairs(t) do c[k] = deepCopy(v) end
  return c
end
ns.DeepCopy = deepCopy
function ns.PerChar(db, key, mod)
  local c = ns.char
  if not (c and db) then return end
  c.lists = c.lists or {}
  local tag = (mod or "") .. "." .. key
  db.shared = db.shared or {}
  if db.shared[key] == nil then
    db.shared[key] = deepCopy(type(db[key]) == "table" and db[key] or {}) -- (once: the list everyone had)
  end
  if type(c.lists[tag]) ~= "table" then c.lists[tag] = deepCopy(db.shared[key]) end
  db[key] = c.lists[tag]
  return db[key]
end

function ns.ModuleWanted(key)
  if key == "del" then key = "bags" end
  -- (2 Dec) he: "turn on CraftMats for everyone": once per character it's switched on, even where it was left
  -- unticked in 1.9.19; after that the tick in Settings > Modules decides as usual
  if key == "cook" and ns.char and not ns.char.craftOn then
    ns.char.craftOn = true
    if ns.char.modules then ns.char.modules.cook = nil end
  end
  local mods = ns.char and ns.char.modules
  if mods and mods[key] ~= nil then return mods[key] end
  if key == "scrolls" then
    local _, class = UnitClass("player")
    return class == "MAGE"
  end
  return true
end
function ns.SetModuleWanted(key, on)
  ns.char.modules = ns.char.modules or {}
  if key == "del" then key = "bags" end
  ns.char.modules[key] = on and true or false
  if key == "bags" then ns.char.modules.del = on and true or false end
end
-- (1.9) once per character: whoever used Clean-up or Bags before gets the whole bag. Someone who had
-- both off (Rations or Darkmoon only) keeps it off; the one-time message offers it (News.lua).
local function bagAddonOnce()
  local c = ns.char
  if c.bagAddon then return end
  local mods = c.modules or {}
  c.modules = mods
  c.hadBag = mods.bags == true or nil
  if mods.del ~= false or mods.bags == true then
    c.bagTurnedOn = (mods.bags ~= true) or nil -- (for the message: the bag is new for this character)
    mods.bags, mods.del = true, true
  else
    mods.bags, mods.del = false, false
  end
  c.bagAddon = true
end
-- (1.7.4) once per character: take over the old choices (this character's own, or the account's),
-- and decide Scrolls by class
local function moduleChoicesOnce()
  local c = ns.char
  if c.modulesPerChar then return end
  local src = (c.ownModules and c.modules) or (ns.db and ns.db.modules) or {}
  local mods = {}
  for _, m in ipairs(ns.MODULES) do
    if m.key ~= "scrolls" and src[m.key] ~= nil then mods[m.key] = src[m.key] and true or false end
  end
  local _, class = UnitClass("player")
  if class then mods.scrolls = (class == "MAGE") end
  c.modules, c.ownModules, c.modulesPerChar = mods, nil, true
end
-- load a module now; returns true, or false and why ("DISABLED" = unticked in the game's AddOns list)
local loadAddOn = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
function ns.LoadModule(m)
  if ns.Has(m.key) then return true end
  if not loadAddOn then return false, "MISSING" end
  local ok, loaded, reason = pcall(loadAddOn, m.folder)
  if not ok then return false, "ERROR" end
  if not loaded then m.why = reason return false, reason end
  m.why = nil
  -- its files and saved settings are in now: set it up right away
  local p = ns.pending[m.folder]
  if p then
    p.lastLoad, p.lastLogin = p.lastLoad or #ns.onLoad, p.lastLogin or #ns.onLogin
    finish(p)
  end
  return true
end

ns.PREFIX = "|cffc8a165Ruck|r|cffffd100sack|r: "
function ns.Print(msg) DEFAULT_CHAT_FRAME:AddMessage(ns.PREFIX .. msg) end

local C = C_Container
ns.GetNumSlots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
ns.PickupBagItem = (C and C.PickupContainerItem) or PickupContainerItem
ns.SplitBagItem = (C and C.SplitContainerItem) or SplitContainerItem
ns.GetQuestInfo = (C and C.GetContainerItemQuestInfo) or GetContainerItemQuestInfo
ns.GetFree = (C and C.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
do
  -- (18 Nov) the game throws an error on GetItemInfo(nil) instead of returning nothing
  local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  -- (19 Nov) an item's details never change, but while an auction addon scans the game can answer
  -- "don't know" for a moment: then the last answer is used, so nothing in the bag jumps
  local known = {}
  ns.GetInfo = function(item, ...)
    if item == nil then return nil end
    local t = { gi(item, ...) }
    if t[1] ~= nil then
      if not known[item] then known[item] = t end
      return unpack(t, 1, 18)
    end
    local k = known[item]
    if k then return unpack(k, 1, 18) end
    return unpack(t, 1, 18)
  end
end
ns.GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
ns.GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
ns.NUM_BAGS = NUM_BAG_SLOTS or 4
-- (18 Nov) the last bag your items can be in: WoW Forever's reagent bag comes right after the four bag
-- slots. He: "not saying anything and not selling" (Spider Ichor and Lean Wolf Flank sat in the
-- reagent bag, which selling, deleting and the vendor's "not sold" lines never looked at).
-- Free-slot counts still use NUM_BAGS: only reagents fit in that bag.
do
  local rb = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
  local ic = Constants and Constants.InventoryConstants
  ns.LAST_BAG = (rb == ns.NUM_BAGS + 1 and ic and (ic.NumReagentBagSlots or 0) > 0) and rb or ns.NUM_BAGS
end

function ns.SlotInfo(bag, slot)
  if C and C.GetContainerItemInfo then
    local i = C.GetContainerItemInfo(bag, slot)
    if i then return i.itemID, i.stackCount or 1, i.hyperlink, i.iconFileID, i.isLocked end
    return nil
  end
  local icon, count, locked, _, _, _, link, _, _, id = GetContainerItemInfo(bag, slot)
  return id, count or 1, link, icon, locked
end

-- (28 Nov) he: "middle click item in bag to lock it and again middle click to unlock it, locking meaning the
-- only thing you can do with it is to equip it ... total protection", then "lock covers only copy of that
-- item, item is locked separately, we cant lock consumables, just armor, weapons tools". A lock is kept for
-- that one item (the game's item GUID; on a client without it, the item's full link), per character, in
-- RucksackCharDB.locks[key] = { id = itemID, t = when }.
function ns.LockKey(bag, slot)
  if not bag or not slot then return nil end
  if ItemLocation and ItemLocation.CreateFromBagAndSlot and C_Item and C_Item.GetItemGUID then
    local ok, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
    if ok and loc then
      local okE, exists = pcall(C_Item.DoesItemExist, loc)
      if okE and exists then
        local okG, guid = pcall(C_Item.GetItemGUID, loc)
        if okG and type(guid) == "string" and guid ~= "" then return guid end
      end
    end
  end
  local id, _, link = ns.SlotInfo(bag, slot)
  return id and ("link:" .. (link or id)) or nil
end
-- armour, weapons and profession tools can be locked; consumables and the like can't
-- (2 Dec) he: "make it so I can lock recipes and other materials": also recipes (9), trade goods (7),
-- reagents (5) and gems (3)
local LOCKABLE = { [2] = true, [4] = true, [9] = true, [7] = true, [5] = true, [3] = true }
function ns.Lockable(id)
  if not id then return false end
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local classID = instant and select(6, instant(id))
  if classID and LOCKABLE[classID] then return true end
  return (ns.Del and ns.Del.IsTool and ns.Del.IsTool(id)) and true or false
end
function ns.ItemLocked(bag, slot, id)
  local c = ns.char
  local L = c and c.locks
  if not L or not next(L) or not bag or not slot then return false end
  local key = ns.LockKey(bag, slot)
  local r = key and L[key]
  if not r then return false end
  if id == nil then id = ns.SlotInfo(bag, slot) end
  return (not r.id or r.id == id) and true or false
end
function ns.LockOrder(bag, slot)
  local c = ns.char
  local key = c and c.locks and ns.LockKey(bag, slot)
  local r = key and c.locks[key]
  return r and r.t or nil
end
-- middle-click: lock or unlock that one item. Returns true when it's locked now.
function ns.ToggleLock(bag, slot)
  local c = ns.char
  if not c then return end
  local id = ns.SlotInfo(bag, slot)
  if not id then return end
  local key = ns.LockKey(bag, slot)
  if not key then return end
  c.locks = c.locks or {}
  local name = select(3, ns.SlotInfo(bag, slot)) or ns.NameOf(id) or "That item"
  if c.locks[key] then
    c.locks[key] = nil
    ns.Print(name .. " is unlocked.")
    if ns.Changed then ns.Changed() end
    return false
  end
  if not ns.Lockable(id) then
    ns.Print("Only armour, weapons, tools, recipes and materials can be locked (not food, potions or quest items).")
    return nil
  end
  c.lockN = (c.lockN or 0) + 1
  c.locks[key] = { id = id, t = c.lockN }
  -- (a locked item comes off every list and mark: nothing sells, deletes or banks it now)
  for _, which in ipairs({ "sellSlots", "junkSlots", "bankSlots" }) do
    local m = c[which]
    if m then m[bag .. ":" .. slot] = nil end
  end
  if c.mail and c.mail.items then c.mail.items[key] = nil end -- (22 Dec: out of Rucksack Delivery too)
  ns.Print(name .. " is locked: it's never sold, deleted, banked, mailed or traded. Middle-click it again to unlock it.")
  if ns.Changed then ns.Changed() end
  return true
end
-- the item on the cursor came from a locked item (in the bags, or worn: the game locks the slot it came from)
function ns.CursorLocked(id)
  local L = ns.char and ns.char.locks
  if not id or not L or not next(L) then return false end
  for bag = 0, ns.LAST_BAG or 4 do
    for slot = 1, (ns.GetNumSlots(bag) or 0) do
      local sid, _, _, _, locked = ns.SlotInfo(bag, slot)
      if sid == id and locked and ns.ItemLocked(bag, slot, id) then return true end
    end
  end
  if ItemLocation and ItemLocation.CreateFromEquipmentSlot and C_Item and C_Item.GetItemGUID and IsInventoryItemLocked then
    for inv = 1, 19 do
      if IsInventoryItemLocked(inv) and GetInventoryItemID("player", inv) == id then
        local ok, loc = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, inv)
        local okG, guid = false, nil
        if ok and loc then okG, guid = pcall(C_Item.GetItemGUID, loc) end
        if okG and guid and L[guid] then return true end
      end
    end
  end
  return false
end
-- (28 Nov) he: "shift click item split it and place item in new slot get combined again". Rucksack's bag
-- used to drop what you held by letting go of it (ClearCursor), and a split part then went back onto the
-- stack it came from. The split is noted here (the game's own split, hooked; Rucksack's own moves set
-- ns.selfSplit), so the bag can put that part into a free slot instead.
do
  local function noteSplit(bag, slot, n)
    if ns.selfSplit then return end
    local id = ns.SlotInfo(bag, slot)
    ns.splitHeld = { bag = bag, slot = slot, id = id, n = n, t = GetTime() }
    if id then ns.splitByHand = ns.splitByHand or {} ns.splitByHand[id] = true end -- (this session: nothing joins it back)
  end
  if C_Container and C_Container.SplitContainerItem then pcall(hooksecurefunc, C_Container, "SplitContainerItem", noteSplit) end
  if rawget(_G, "SplitContainerItem") then pcall(hooksecurefunc, "SplitContainerItem", noteSplit) end
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "CURSOR_CHANGED")
  f:SetScript("OnEvent", function()
    if ns.splitHeld and not (GetCursorInfo and GetCursorInfo() == "item") then ns.splitHeld = nil end
  end)
end
-- the cursor holds a part split off a stack (not a whole stack): where it came from
function ns.HeldSplit(id)
  local s = ns.splitHeld
  if not s or s.id ~= id or GetTime() - s.t > 600 then return nil end
  local sid = ns.SlotInfo(s.bag, s.slot)
  if sid ~= id then return nil end -- (the rest of the stack has to still be there)
  return s
end
-- why something is refused, in one chat line
function ns.LockRefuse(link, what)
  ns.Print((link or "That item") .. " is locked: " .. (what or "it stays in your bags") .. ". Middle-click it in your bag to unlock it.")
end

function ns.ItemName(link) return link and link:match("%[(.-)%]") or nil end
function ns.QualityOf(id, link)
  local _, _, q = ns.GetInfo(link or id)
  if q ~= nil then return q end
  if type(link) == "string" then
    local iq = link:match("|cnIQ(%d):")
    if iq then return tonumber(iq) end
    local hex = link:match("|cff(%x%x%x%x%x%x)")
    if hex then
      hex = hex:lower()
      if hex == "9d9d9d" then return 0
      elseif hex == "ffffff" then return 1
      elseif hex == "1eff00" then return 2
      elseif hex == "0070dd" then return 3
      elseif hex == "a335ee" then return 4
      elseif hex == "ff8000" then return 5 end
    end
  end
  return nil
end
function ns.NameOf(id, link)
  local fromLink = type(link) == "string" and ns.ItemName(link) or nil
  if fromLink and fromLink ~= "" then return fromLink end
  local meta = ns.del and ns.del.meta and ns.del.meta[id]
  if meta and meta.name and meta.name ~= "" then return meta.name end
  if not id then return nil end -- (18 Nov: the game errors on GetItemInfo(nil); an empty slot has no item)
  local name = ns.GetInfo(id)
  return name or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or ("item " .. tostring(id))
end
function ns.LinkOf(id, fallbackLink)
  local _, link = ns.GetInfo(id)
  if link then return link end
  if type(fallbackLink) == "string" then return fallbackLink end
  local meta = ns.del and ns.del.meta and ns.del.meta[id]
  if meta and type(meta.link) == "string" then return meta.link end
  return nil
end

-- free and total ordinary bag slots (core: Home and the Pocket need them without Clean-up)
function ns.FreeSlots()
  local free = 0
  for bag = 0, ns.NUM_BAGS do
    local n, family = ns.GetFree(bag)
    if n and (family == nil or family == 0) then free = free + n end
  end
  return free
end
function ns.TotalSlots()
  local n = 0
  for bag = 0, ns.NUM_BAGS do
    local _, family = ns.GetFree(bag)
    if family == nil or family == 0 then n = n + (ns.GetNumSlots(bag) or 0) end
  end
  return n
end

-- (1.7) modules can ask Clean-up to keep items (Faire turn-in items, undeciphered scrolls...):
-- each adds a function(id) to ns.keepers that says true for items to keep
ns.keepers = {}
-- (19 Nov) byHand: you put it to be sold or thrown away yourself; then the soft keepers (profession tools)
-- don't stop it, only the hard ones (quest and Faire items, armour sets, Restock...)
ns.softKeepers = ns.softKeepers or {}
-- (1 Jan) bag, slot: only for a stack you picked by hand; the keepers can then tell that copy from the others
function ns.KeepItem(id, byHand, bag, slot)
  if not id then return false end
  for _, fn in ipairs(ns.keepers) do
    local ok, keep = false, false
    if not (byHand and ns.softKeepers[fn]) then ok, keep = pcall(fn, id, bag, slot) end
    if ok and keep then return true end
  end
  return false
end

-- (1.7.4) what an item is used for, in words, so deleting it by hand warns you first. Each module
-- adds a function(id, link) to ns.uses that returns a line (or nil); a module that isn't loaded
-- adds nothing.
ns.uses = {}
function ns.UsedFor(id, link)
  local out = {}
  if not id then return out end
  for _, fn in ipairs(ns.uses) do
    local ok, line = pcall(fn, id, link)
    if ok and type(line) == "string" then out[#out + 1] = line end
  end
  local q = select(3, ns.GetInfo(link or id))
  if q and q >= 3 then out[#out + 1] = "a rare or better item" end
  return out
end

function ns.CursorItem()
  local t, id, link = GetCursorInfo()
  if t == "item" and id then return id, link end
end

-- Rucksack's own icon: custom leather backpack (minimap button, window title, General, AddOn list)
ns.ICON = "Interface\\AddOns\\Rucksack\\Icon"

ns.BACKDROP_TMPL = BackdropTemplateMixin and "BackdropTemplate" or nil
ns.DIALOG_BACKDROP = {
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
  tile = true, tileSize = 32, edgeSize = 32,
  insets = { left = 11, right = 12, top = 12, bottom = 11 },
}
ns.SLOT_BACKDROP = {
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 14,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

function ns.ShowItemTooltip(owner, id, link, anchor)
  GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
  local h = (type(link) == "string" and link:match("|H(item:[^|]+)|h")) or ("item:" .. id)
  pcall(GameTooltip.SetHyperlink, GameTooltip, h)
  GameTooltip:Show()
end

-- run when the saved settings are loaded, and on login
ns.onLoad, ns.onLogin = {}, {}
-- anything that shows items (the window) asks to be told when they change
ns.listeners = {}
function ns.Changed() for _, fn in ipairs(ns.listeners) do pcall(fn) end end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    -- the core's own settings; each module keeps its own
    ns.newInstall = RucksackDB == nil -- (1.9: a first install doesn't get the "now a bag addon" message)
    RucksackDB = RucksackDB or {}
    ns.db = RucksackDB
    -- (13 Dec) he: "turn on setting that automaticaly open boxes ... for everyone, do not give note": once per
    -- account it's switched back on, even where it was unticked; after that the tick in Settings decides. No message.
    if not ns.db.openOn then ns.db.openOn = true ns.db.autoOpen = nil end
    -- (1.7) settings from 1.x lived in this addon's saved file; the modules take them over the
    -- first time they load (after that they're saved in the module's own file)
    ns.legacy = { eat = RucksackEatDB, del = RucksackDeleteDB, faire = RucksackFaireDB, faireChar = RucksackFaireCharDB }
    -- (10 Nov) this character's own settings: warriors and rogues drink nothing, so their water goes
    RucksackCharDB = RucksackCharDB or {}
    ns.char = RucksackCharDB
    if ns.char.noWater == nil then
      local _, class = UnitClass("player")
      ns.char.noWater = (class == "WARRIOR" or class == "ROGUE") and true or false
    end
    -- (the core's own; each module runs its own when it loads, see ns.Module)
    for _, fn in ipairs(ns.onLoad) do fn() end
    self:UnregisterEvent("ADDON_LOADED")
    moduleChoicesOnce()
    bagAddonOnce()
    -- (1.7) now load the ticked modules
    for _, m in ipairs(ns.MODULES) do
      if ns.ModuleWanted(m.key) then ns.LoadModule(m) end
    end
  else
    ns.FinishModules() -- (any module still waiting for its setup)
    for _, fn in ipairs(ns.onLogin) do fn() end
    ns.loggedIn = true
  end
end)

-- (1.7.4) the only commands: /ruck and /rucksack open and close the window (anything after them is ignored)
SLASH_RUCKSACK1 = "/ruck"
SLASH_RUCKSACK2 = "/rucksack"
SlashCmdList.RUCKSACK = function() Rucksack_Toggle() end

BINDING_HEADER_RUCKSACK = "Rucksack"
BINDING_NAME_AUTODELETE_NOW = "Clean-up: delete the next item"
BINDING_NAME_AUTODELETE_TOGGLE = "Open Rucksack"
_G["BINDING_NAME_CLICK EatDrinkButton:LeftButton"] = "Rations: eat and drink"
_G["BINDING_NAME_CLICK RucksackFoodButton:LeftButton"] = "Rations: food only"
_G["BINDING_NAME_CLICK RucksackDrinkButton:LeftButton"] = "Rations: water only"
_G["BINDING_NAME_CLICK RucksackHealPotButton:LeftButton"] = "Rations: best healing potion"
BINDING_NAME_RUCKSACK_QUESTS = "Open Quests" -- (5 Dec)
_G["BINDING_NAME_CLICK RucksackManaPotButton:LeftButton"] = "Rations: best mana potion"
BINDING_NAME_RUCKSACK_CRAFTMATS = "Open CraftMats" -- (29 Nov; Shift+K to start)

-- The numbers Home and the Pocket show (10 Nov). Cheap enough to build on every bag change.
function ns.Summary()
  local S = { notes = {} }
  local Del, Eat, Sell, D, E = ns.Del, ns.Eat, ns.Sell, ns.del or {}, ns.eat or {}
  S.free = ns.FreeSlots()
  S.total = ns.TotalSlots()
  S.minFree = D.minFree or 2
  -- Rations
  if Eat and Eat.Pick and E.enabled ~= false then pcall(Eat.Pick) end
  S.food, S.drink = Eat and Eat.food, Eat and Eat.drink
  S.foodCount = S.food and (ns.GetCount(S.food) or 0) or 0
  S.drinkCount = S.drink and (ns.GetCount(S.drink) or 0) or 0
  local rules = {}
  if ns.char and ns.char.noWater then rules[#rules + 1] = "all water" end
  if E.delBelow == "auto" then rules[#rules + 1] = "food weak for your level"
  elseif type(E.delBelow) == "number" then rules[#rules + 1] = "food below level " .. E.delBelow end
  S.eatRules = #rules > 0 and table.concat(rules, ", ") or "|cff999999nothing|r"
  -- Clean-up
  S.waitStacks, S.waitItems = 0, 0
  if Del and D.enabled then
    local any, items, stacks = Del.Scan(false)
    S.waitAny, S.waitItems, S.waitStacks = any, items or 0, stacks or 0
    S.nextDel = Del.Scan(true) or any
  end
  S.sellValue, S.sellCount = 0, 0
  if Sell then
    local list, value = Sell.Items()
    S.sellList, S.sellValue, S.sellCount = list, value or 0, #list
  end
  -- what Rucksack is doing on its own
  if S.total > 0 and S.free < S.minFree then
    S.notes[#S.notes + 1] = ("|cffff6060Your bags are nearly full|r (%d free): Clean-up deletes what's on your list as you loot."):format(S.free)
  end
  local kept, names = 0, {}
  for id, n in pairs(Del and Del.KeptForQuest() or {}) do
    kept = kept + 1
    if #names < 4 then names[#names + 1] = ns.NameOf(id) .. " x" .. n end
  end
  if kept > 0 then
    S.notes[#S.notes + 1] = "Kept for your quests: " .. table.concat(names, ", ") .. (kept > 4 and (" and " .. (kept - 4) .. " more") or "") .. "."
  end
  if ns.char and ns.char.noWater then
    S.notes[#S.notes + 1] = "This character deletes water as soon as it gets it (Rations page)."
  end
  if E.delBelow == "auto" then
    S.notes[#S.notes + 1] = "Food and water too weak for your level go when your bags fill up."
  elseif type(E.delBelow) == "number" then
    S.notes[#S.notes + 1] = ("Food and water for below level %d go when your bags fill up."):format(E.delBelow)
  end
  if D.sellList then
    S.notes[#S.notes + 1] = "At a vendor, your Clean-up items are sold instead of deleted."
  end
  return S
end
