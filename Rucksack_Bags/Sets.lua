-- Rucksack / Bags: Armour sets (19 Nov)
-- He: "implement a Armor Sets Category where its sorted by equipment manager starting from item in
-- first set, then another, those items are locked and cant be sold, unless I unlock that category,
-- right from the category is a lock and it makes red overlay on items, transparent red overlay so we
-- cant touch them, if there is no item in inventory that belongs in any set then category is not
-- present in bag, as soon as its from some set then it appears".
-- Sets come from the game's equipment manager (C_EquipmentSet, if this client has it) and from
-- ItemRack's sets (names starting with "~" are ItemRack's own, skipped). Order: the game's sets in
-- its order, then ItemRack's by name; inside a set by equipment slot. An item in two sets counts
-- for the first.
-- Locked (as it comes, RucksackBagsDB.setsLock ~= false): Clean-up never sells or throws them away
-- (ns.keepers), and each one in your bags has a see-through red cover that takes the mouse, so it
-- can't be clicked, dragged or equipped by accident. The padlock right of the group's name
-- unlocks them (or locks them again).
local ns = Rucksack
if not ns or not ns.Bags or not ns.Bags.MAIN then return end
local B = ns.Bags
local S = {}
B.Sets = S

local cache, cacheAt, cacheSig = {}, -10, nil
local own, ownAt -- (1 Jan: which copies are the sets' own, see pieces below)
S.names = {}

local function irID(s)
  if type(s) ~= "string" then return nil end
  local id = tonumber(s:match("^(%-?%d+)"))
  return id and id > 0 and id or nil
end

-- itemID -> { set = order, slot = equipment slot, name = set name }
function S.Read(force)
  local now = GetTime and GetTime() or 0
  if not force and now - cacheAt < 2 then return cache end
  cacheAt = now
  if force then own = nil end
  local of, names, n = {}, {}, 0
  local function add(name, slotIDs)
    n = n + 1
    names[n] = name
    for slot = 0, 19 do
      local id = slotIDs[slot]
      if id and id > 1 and not of[id] then of[id] = { set = n, slot = slot, name = name } end
    end
  end
  local ES = C_EquipmentSet
  if ES and ES.GetEquipmentSetIDs then
    local ok, ids = pcall(ES.GetEquipmentSetIDs)
    for _, setID in ipairs(ok and ids or {}) do
      local okN, name = pcall(ES.GetEquipmentSetInfo, setID)
      local okI, items = pcall(ES.GetItemIDs, setID)
      if okI and type(items) == "table" then add(okN and name or ("Set " .. setID), items) end
    end
  end
  local IR = rawget(_G, "ItemRackUser")
  if type(IR) == "table" and type(IR.Sets) == "table" then
    local list = {}
    for name, set in pairs(IR.Sets) do
      if type(name) == "string" and name:sub(1, 1) ~= "~" and type(set) == "table" and type(set.equip) == "table" then list[#list + 1] = name end
    end
    table.sort(list)
    for _, name in ipairs(list) do
      local slots = {}
      for slot, s in pairs(IR.Sets[name].equip) do
        local k = tonumber(slot)
        if k then slots[k] = irID(s) end
      end
      add(name, slots)
    end
  end
  cache, S.names = of, names
  local sig = {}
  for id, r in pairs(of) do sig[#sig + 1] = id .. ":" .. r.set .. ":" .. r.slot end
  table.sort(sig)
  sig = table.concat(sig, ",")
  if cacheSig and sig ~= cacheSig and B.Changed then C_Timer.After(0, B.Changed) end
  cacheSig = sig
  return of
end

function S.Of(id)
  if not id then return nil end
  return S.Read()[id]
end
-- (1 Jan 2027) A player: "Duplicates of items in equipment sets cannot be sold or deleted ... this forces
-- us to repeatedly modify equipment sets to sell the duplicates". So: which copies are the sets' own. The
-- game says where each piece of a set is (GetItemLocations); ItemRack's are told apart by enchant and
-- suffix ("of the Bear" and "of the Eagle" are one item number). Any other copy is a spare: you can sell,
-- delete, mail or disenchant it by hand. Clean-up's own rules still leave every copy alone, and when it
-- isn't certain which copy is the set's, all of them are kept.
local function sigOf(s)
  if type(s) ~= "string" then return nil end
  s = s:match("item:([%-%d:]+)") or s
  local id, ench, suf = s:match("^(%d+):(%d*):%d*:%d*:%d*:%d*:(%-?%d*)")
  if not id then return nil end
  return tonumber(id) .. ":" .. (tonumber(ench) or 0) .. ":" .. (tonumber(suf) or 0), tonumber(id)
end
local function pieces()
  local now = GetTime and GetTime() or 0
  if own and ownAt == now then return own end -- (once per drawn picture)
  local keep, unsure = {}, {}
  own, ownAt = { keep = keep, unsure = unsure }, now
  local ES = C_EquipmentSet
  if ES and ES.GetEquipmentSetIDs then
    local ok, ids = pcall(ES.GetEquipmentSetIDs)
    for _, setID in ipairs(ok and ids or {}) do
      local okI, items = pcall(ES.GetItemIDs, setID)
      local okL, locs
      if ES.GetItemLocations and EquipmentManager_GetLocationData then okL, locs = pcall(ES.GetItemLocations, setID) end
      if okI and type(items) == "table" then
        local used = {}
        for slot = 0, 19 do
          local id = items[slot]
          if id and id > 1 then
            local loc = okL and type(locs) == "table" and locs[slot]
            local key
            if type(loc) == "number" and loc > 1 then
              local okD, d = pcall(EquipmentManager_GetLocationData, loc)
              if okD and type(d) == "table" then
                if d.isBank then key = "bank:" .. loc
                elseif d.isBags then if d.bag and ns.SlotInfo(d.bag, d.slot) == id then key = d.bag .. ":" .. d.slot end
                elseif d.isPlayer and GetInventoryItemID("player", d.slot) == id then key = "worn:" .. d.slot end
              end
            end
            if key and not used[key] then used[key] = true keep[key] = true else unsure[id] = true end
          end
        end
      end
    end
  end
  local IR = rawget(_G, "ItemRackUser")
  if type(IR) == "table" and type(IR.Sets) == "table" then
    local need, idOf = {}, {}
    for name, set in pairs(IR.Sets) do
      if type(name) == "string" and name:sub(1, 1) ~= "~" and type(set) == "table" and type(set.equip) == "table" then
        local n = {}
        for _, s in pairs(set.equip) do
          local id = irID(s)
          if id then
            local sig = sigOf(s)
            if sig then n[sig] = (n[sig] or 0) + 1 idOf[sig] = id else unsure[id] = true end
          end
        end
        for sig, c in pairs(n) do need[sig] = math.max(need[sig] or 0, c) end
      end
    end
    if next(need) then
      for s = 1, 19 do
        local sig = sigOf(GetInventoryItemLink("player", s))
        if sig and (need[sig] or 0) > 0 then need[sig] = need[sig] - 1 end
      end
      for bag = 0, ns.LAST_BAG or 4 do
        for slot = 1, (ns.GetNumSlots(bag) or 0) do
          local _, _, link = ns.SlotInfo(bag, slot)
          local sig = sigOf(link)
          if sig and (need[sig] or 0) > 0 then need[sig] = need[sig] - 1 keep[bag .. ":" .. slot] = true end
        end
      end
      for sig, c in pairs(need) do if c > 0 then unsure[idOf[sig]] = true end end -- (it isn't here: in the bank, or changed)
    end
  end
  return own
end
-- this very copy isn't one of the sets' own
function S.Spare(id, bag, slot)
  if not id or not bag or not slot or bag < 0 or bag > (ns.LAST_BAG or 4) or not S.Of(id) then return false end
  if ns.SlotInfo(bag, slot) ~= id then return false end
  local o = pieces()
  return not o.unsure[id] and not o.keep[bag .. ":" .. slot]
end
-- the set this copy is kept for, or nil (it's in no set, or it's a spare)
function S.Kept(id, bag, slot)
  local r = S.Of(id)
  if not r or S.Spare(id, bag, slot) then return nil end
  return r
end
-- for sorting: first set first, then the equipment slot
function S.Order(id)
  local r = S.Of(id)
  return r and (r.set * 100 + r.slot) or nil
end
-- (19 Nov, 21:02) he: "I should be able to drag and drop locked items onto my character but I should not be
-- able to delete or disenchant or sell that item unless that item is outside Equipment manager set,
-- remove lock this is default behaviours". So: no padlock, always kept; the slot is tinted red
-- (Bags.lua show); the item works like any other (click, drag, equip) except at a vendor and while a
-- spell waits for an item (Disenchant and the like): then an invisible cover over it takes the click.
-- At a vendor a left-click or a drag still picks it up (to put it on); a right-click (sell) is refused.
-- Deleting it (dropping it outside the bag) is refused in Delete.lua.
function S.Locked() return true end
function S.SetLocked() end

-- Clean-up keeps them
-- (1 Jan: with a bag and slot, asked about a copy you picked yourself: a spare one may go)
table.insert(ns.keepers, function(id, bag, slot) return S.Kept(id, bag, slot) ~= nil end)

local covers = setmetatable({}, { __mode = "k" })
local function vendorOpen() return MerchantFrame and MerchantFrame.IsShown and MerchantFrame:IsShown() and true or false end
local function targeting() return SpellIsTargeting and SpellIsTargeting() and true or false end
local function guarding() return vendorOpen() or targeting() end
-- (28 Nov) locked items (Core.lua ns.ToggleLock): covered at a vendor, mailbox, trade, auction house, bank
-- or guild bank, and while a spell waits for an item; every click on them is refused there
local function shownF(n) local fr = _G[n] return fr and fr.IsShown and fr:IsShown() and true or false end
local function lockGuard()
  return vendorOpen() or targeting() or shownF("MailFrame") or shownF("TradeFrame") or shownF("AuctionHouseFrame")
    or shownF("AuctionFrame") or shownF("BankFrame") or shownF("GuildBankFrame") or (ns.Bags and ns.Bags.bankOpen) and true or false
end
local function lockWhere()
  if targeting() then return "it isn't used for that spell (right-click to stop the spell)" end
  if vendorOpen() then return "it isn't sold" end
  if shownF("MailFrame") then return "it can't be mailed" end
  if shownF("TradeFrame") then return "it can't be traded" end
  if shownF("AuctionHouseFrame") or shownF("AuctionFrame") then return "it can't be auctioned" end
  return "it stays in your bags"
end
local function name(e) return (e and (e.link or ns.NameOf(e.id))) or "That item" end
local function coverTip(self)
  local e = self.e
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if e and e.bag and e.slot and GameTooltip.SetBagItem then
    pcall(GameTooltip.SetBagItem, GameTooltip, e.bag, e.slot)
  elseif e and e.link then
    pcall(GameTooltip.SetHyperlink, GameTooltip, e.link)
  end
  GameTooltip:AddLine(" ")
  if self.kind == "lock" then
    GameTooltip:AddLine("|cffffd100Locked|r: it's never sold, deleted, banked, mailed or traded. Middle-click it to unlock it.", 1, 1, 1, true)
    GameTooltip:Show()
    return
  end
  local r = e and S.Of(e.id)
  GameTooltip:AddLine("|cffff6060In your set|r \"" .. (r and r.name or "?") .. "\": it can't be sold, deleted or disenchanted.", 1, 1, 1, true)
  if vendorOpen() then GameTooltip:AddLine("Drag it onto your character to wear it.", 0.75, 0.75, 0.75, true) end
  GameTooltip:Show()
end
local function pickup(self)
  local e = self.e
  if not e or not e.bag or not e.slot or InCombatLockdown() then return end
  local C = C_Container
  local fn = C and C.PickupContainerItem or PickupContainerItem
  if fn then pcall(fn, e.bag, e.slot) end
end
function S.Cover(b, e, on, kind)
  if InCombatLockdown() then return end
  local c = covers[b]
  if not on then
    if c then c:Hide() c.e = nil end
    return
  end
  if not c then
    c = CreateFrame("Button", nil, b)
    c:SetAllPoints(b)
    c:EnableMouse(true)
    c:RegisterForClicks("AnyUp")
    c:RegisterForDrag("LeftButton")
    c:SetScript("OnClick", function(self, button)
      if self.kind == "lock" then
        if button == "MiddleButton" and self.e and self.e.bag and not InCombatLockdown() then
          ns.ToggleLock(self.e.bag, self.e.slot) -- (unlocking works here too)
        else
          ns.LockRefuse(name(self.e), lockWhere())
        end
        return
      end
      if targeting() then
        ns.Print(name(self.e) .. " is in one of your equipment sets: it isn't used for that. Right-click to stop the spell.")
      elseif button == "LeftButton" then
        pickup(self)
      else
        ns.Print(name(self.e) .. " is in one of your equipment sets: it isn't sold. Take it out of the set first.")
      end
    end)
    c:SetScript("OnDragStart", function(self) if self.kind ~= "lock" and not targeting() then pickup(self) end end)
    c:SetScript("OnReceiveDrag", function() ClearCursor() end)
    c:SetScript("OnEnter", coverTip)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    covers[b] = c
  end
  c.e = e
  c.kind = kind or "set"
  c:RegisterForClicks("AnyUp")
  c:SetFrameLevel((b:GetFrameLevel() or 1) + 6)
  c.wanted = true
  c:SetShown(c.kind == "lock" and lockGuard() or (c.kind ~= "lock" and guarding()))
end
-- the vendor opened or closed, a spell started or stopped waiting for an item: covers on or off
function S.Guard()
  if InCombatLockdown() then return end
  local on, lockOn = guarding(), lockGuard()
  for _, c in pairs(covers) do if c.e then c:SetShown(c.kind == "lock" and lockOn or (c.kind ~= "lock" and on)) end end
end
function S.LockButton() end -- (the padlock is gone)

do
  local gev = CreateFrame("Frame")
  for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "CURRENT_SPELL_CAST_CHANGED", "CURSOR_CHANGED", "SPELLCAST_STOP",
    "MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED" }) do pcall(gev.RegisterEvent, gev, e) end
  gev:SetScript("OnEvent", function(_, event)
    if event:find("SHOW") or event:find("OPENED") then C_Timer.After(0, S.Guard) C_Timer.After(0.3, S.Guard) else S.Guard() end
  end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "EQUIPMENT_SETS_CHANGED", "PLAYER_EQUIPMENT_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function() S.Read(true) end)
