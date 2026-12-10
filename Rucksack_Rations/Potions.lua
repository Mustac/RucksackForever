-- Rucksack / Rations: potions (3 Dec)
-- He: "rucksack with rations give macro and buttons like we have for food and drinks a best healing
-- potion and best mana potion and have that macros that he updates also like food".
-- Two buttons beside the eat button (Heal and Mana) and two shared macros (HealPot, ManaPot), kept up
-- to date with the strongest potion you can use. They work in a fight (potions can be drunk in one),
-- but nothing can change a button or macro in a fight: so when your best potion is down to its last
-- one, the next best is listed under it, and the next press drinks that one.
-- (Not "Heal" and "Mana" as macro names: a priest may well have a macro called Heal of their own.)
local ns = Rucksack
if not ns or not ns.Eat then return end
local Eat = ns.Eat
local Print = ns.Print
local DB
local ICON = 134400 -- (the question mark: with #showtooltip the macro shows the potion's own icon)

local P = {}
Eat.Pot = P
local KINDS = {
  heal = { macro = "HealPot", label = "Heal", none = "healing potion" },
  mana = { macro = "ManaPot", label = "Mana", none = "mana potion" },
}
P.MACROS = { "HealPot", "ManaPot" }
Eat.POTION_MACROS = P.MACROS
P.list = { heal = {}, mana = {} } -- best first, at most 3
P.known = {} -- id -> { kind, value } or false (not a potion that restores health or mana)

-- (battleground potions only work in their battleground)
local ZONED = { "Arathi Basin", "Warsong Gulch", "Alterac" }
local function wrongZone(name)
  for _, z in ipairs(ZONED) do
    if name:find(z, 1, true) then return not (GetRealZoneText and (GetRealZoneText() or ""):find(z, 1, true)) end
  end
  return false
end

-- (7 Dec) he: "not detecting hp and mp potions, it should be from highest to lowest lvl". The game's own
-- potions are known by number, so they're found even while their tooltip isn't loaded yet (that's when
-- they were missed); anything else is still read from its tooltip.
local KNOWN = {
  [118] = { "heal", 80 }, [858] = { "heal", 160 }, [4596] = { "heal", 160 }, [929] = { "heal", 320 },
  [1710] = { "heal", 520 }, [3928] = { "heal", 800 }, [18839] = { "heal", 800 }, [13446] = { "heal", 1400 },
  [2456] = { "heal", 120 }, [18253] = { "heal", 1600 }, -- (rejuvenation: health and mana, counted as healing)
  [2455] = { "mana", 160 }, [3385] = { "mana", 320 }, [3827] = { "mana", 520 }, [6149] = { "mana", 800 },
  [18841] = { "mana", 800 }, [13443] = { "mana", 1200 }, [13444] = { "mana", 1800 },
}
P.KNOWN = KNOWN

-- what a potion restores: "Use: Restores 455 to 585 health." -> heal, 520. Rejuvenation potions
-- ("health and mana") count as healing potions. Healthstones, bandages, food: not potions.
local function readPotion(id, bag, slot)
  local k = P.known[id]
  if k ~= nil then return k end
  if KNOWN[id] then
    k = { kind = KNOWN[id][1], value = KNOWN[id][2] }
    P.known[id] = k
    return k
  end
  local name = ns.NameOf(id)
  if type(name) ~= "string" or name == "" then return nil end -- (not loaded yet: look again later)
  if not (name:find("Potion", 1, true) or name:find("Draught", 1, true)) then P.known[id] = false return false end
  local lines = Eat.TipLines(bag, slot)
  if #lines == 0 then return nil end -- (the game is busy: look again later)
  local low = table.concat(lines, "\n"):lower()
  local a, b, what = low:match("restores ([%d,%.]+) to ([%d,%.]+) (%a+)")
  if not a then a, what = low:match("restores ([%d,%.]+) (%a+)") b = a end
  local num = Eat.Num
  local kind = (what == "health" and "heal") or (what == "mana" and "mana") or nil
  if not kind or low:find("seated", 1, true) then P.known[id] = false return false end
  k = { kind = kind, value = ((num(a) or 0) + (num(b) or 0)) / 2 }
  P.known[id] = k
  return k
end

local function hasMana()
  local _, class = UnitClass("player")
  return class ~= "WARRIOR" and class ~= "ROGUE"
end
P.HasMana = hasMana

-- the potions you can drink, highest level first (then the strongest); P.all has every potion in your
-- bags for the Rations page, with why one is skipped
P.all = {}
local retries = 0
function P.Pick()
  local found = { heal = {}, mana = {} }
  local seen, value, req, all, rejuv = {}, {}, {}, {}, {}
  local level = UnitLevel("player") or 1
  local unread = false
  for bag = 0, ns.NUM_BAGS + 1 do
    for slot = 1, (ns.GetNumSlots(bag) or 0) do
      local id = ns.SlotInfo(bag, slot)
      if id and not seen[id] then
        seen[id] = true
        local k = readPotion(id, bag, slot)
        if k == nil then unread = true end
        if k then
          local minLevel = select(5, ns.GetInfo(id)) or 0
          value[id], req[id] = k.value, minLevel
          rejuv[id] = (ns.NameOf(id) or ""):find("Rejuvenation", 1, true) and true or false
          local why
          if minLevel > level then why = "level " .. minLevel
          elseif DB.never and DB.never[id] then why = "never"
          elseif wrongZone(ns.NameOf(id) or "") then why = "battleground only" end
          all[#all + 1] = { id = id, kind = k.kind, why = why }
          if not why then local t = found[k.kind] t[#t + 1] = id end
        end
      end
    end
  end
  local function better(x, y)
    -- (rejuvenation potions are rare and pricey: used only after the plain healing potions)
    if rejuv[x] ~= rejuv[y] then return not rejuv[x] end
    if req[x] ~= req[y] then return req[x] > req[y] end
    if value[x] ~= value[y] then return value[x] > value[y] end
    return x > y
  end
  for kind, t in pairs(found) do
    table.sort(t, better)
    for i = #t, 4, -1 do t[i] = nil end
    P.list[kind] = t
  end
  table.sort(all, function(a, b)
    if a.kind ~= b.kind then return a.kind == "heal" end
    return better(a.id, b.id)
  end)
  P.all = all
  -- (the Rations page lists them: tell it when what's found changed)
  local sig = {}
  for _, e in ipairs(all) do sig[#sig + 1] = e.id .. (e.why or "") .. ":" .. (ns.GetCount(e.id) or 0) end
  sig = table.concat(sig, ",") .. "|" .. table.concat(P.list.heal, ",") .. "|" .. table.concat(P.list.mana, ",")
  if sig ~= P.sig then P.sig = sig if ns.Changed then ns.Changed() end end
  -- something in the bags wasn't readable yet (just looted, tooltip not loaded): look again shortly
  if unread and retries < 5 then
    retries = retries + 1
    C_Timer.After(1.5, function() if not InCombatLockdown() then P.Update(false) end end)
  elseif not unread then
    retries = 0
  end
  return P.list
end

-- the macro text: the best potion, and the next one under it while the best is down to its last
local function bodyOf(kind, forButton)
  local list = P.list[kind]
  if #list == 0 then return "/run print(\"Rucksack: no " .. KINDS[kind].none .. " in your bags\")" end
  local lines = {}
  if not forButton then lines[1] = "#showtooltip item:" .. list[1] end
  lines[#lines + 1] = "/use item:" .. list[1]
  if (ns.GetCount(list[1]) or 0) <= 1 then
    for i = 2, #list do lines[#lines + 1] = "/use item:" .. list[i] end
  end
  return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- The two buttons, beside the eat button (Shift-drag moves them with it)
---------------------------------------------------------------------------
local eatBtn = Eat.Button
local SLOT, LABEL_H = 28, 12
local buttons = {}
local function potButton(name, kind)
  local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate, BackdropTemplate")
  b:SetSize(SLOT + 10, SLOT + 8 + LABEL_H)
  b:SetFrameStrata("MEDIUM")
  b:SetClampedToScreen(true)
  if b.SetBackdrop then
    b:SetBackdrop(ns.SLOT_BACKDROP)
    b:SetBackdropColor(0, 0, 0, 0.7)
    b:SetBackdropBorderColor(0.55, 0.55, 0.55)
  end
  b:RegisterForClicks("AnyDown")
  b:SetAttribute("useOnKeyDown", true)
  b:SetAttribute("type", "macro")
  b:SetAttribute("shift-type1", "none") -- (Shift + click is for moving)
  b:SetAttribute("type2", "none") -- (right-click: the Rations page)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(SLOT, SLOT)
  b.icon:SetPoint("BOTTOM", 0, 4)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local edge = b:CreateTexture(nil, "BORDER")
  edge:SetPoint("TOPLEFT", b.icon, "TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 1, -1)
  edge:SetColorTexture(0, 0, 0, 0.9)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetPoint("BOTTOM", b.icon, "TOP", 0, 1)
  b.label:SetText(KINDS[kind].label)
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  b.count:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 1, 1)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetPoint("TOPLEFT", 3, -3)
  hl:SetPoint("BOTTOMRIGHT", -3, 3)
  hl:SetColorTexture(1, 1, 1, 0.15)
  -- (3 Dec) he: "let me be able to move hp and mana separatly": Shift-drag moves this button alone
  b:SetMovable(true)
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() and not InCombatLockdown() then self.moving = true self:StartMoving() end
  end)
  b:SetScript("OnDragStop", function(self)
    if not self.moving then return end
    self.moving = nil
    self:StopMovingOrSizing()
    local pnt, _, rp, x, y = self:GetPoint()
    DB[kind .. "Pos"] = { pnt, rp, x, y }
  end)
  b:HookScript("PostClick", function(_, mouse) if mouse == "RightButton" then Rucksack_Open("eat") end end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if self.id and GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.id)
    else GameTooltip:AddLine("No " .. KINDS[kind].none .. " in your bags") end
    GameTooltip:AddLine("Click: drink your best " .. KINDS[kind].none .. " (works in a fight).", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Right-click: the Rations page.  Shift-drag to move this button.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  buttons[kind] = b
  return b
end
local healBtn = potButton("RucksackHealPotButton", "heal")
local manaBtn = potButton("RucksackManaPotButton", "mana")
-- where they sit: beside the eat button until you move one (each on its own)
local function place()
  if InCombatLockdown() or not DB then return end
  for kind, b in pairs(buttons) do
    local pos = DB[kind .. "Pos"]
    b:ClearAllPoints()
    if pos then b:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else b:SetPoint("BOTTOMLEFT", eatBtn, "BOTTOMRIGHT", kind == "heal" and 4 or (SLOT + 18), 0) end
  end
end
P.Place = place
-- "Put them back" on the Rations page
function P.ResetPlace()
  if InCombatLockdown() then Print("buttons can't be moved in a fight: try again after it.") return end
  DB.healPos, DB.manaPos = nil, nil
  place()
end
P.HealButton, P.ManaButton = healBtn, manaBtn

-- icon and count: the first potion of the list you still have (only the look: fine in a fight)
local function paint()
  for kind, b in pairs(buttons) do
    local id
    for _, x in ipairs(P.list[kind]) do if (ns.GetCount(x) or 0) > 0 then id = x break end end
    b.id = id
    b.icon:SetTexture(id and ns.GetIcon(id) or ICON)
    b.icon:SetDesaturated(not id)
    b.icon:SetAlpha(id and 1 or 0.35)
    b.count:SetText(id and (ns.GetCount(id) or 0) or "")
    b.label:SetTextColor(id and 1 or 0.5, id and 0.82 or 0.5, id and 0 or 0.5)
  end
end
P.Paint = paint

function P.Shown() return DB and DB.potButtons ~= false end
function P.SetShown(on)
  DB.potButtons = on and true or false
  P.Update(false)
end

---------------------------------------------------------------------------
-- The macros (shared by all your characters, made once like EatDrink; if you delete one it stays
-- deleted until you click Create macros)
---------------------------------------------------------------------------
local lastBodies = {}
local function setMacro(name, body, loud, noCreate, made)
  DB.madeMacros = DB.madeMacros or {}
  if not noCreate and not Eat.HasMacro(name) and (not DB.madeMacros[name] or loud) then
    local nAcc = GetNumMacros()
    if (nAcc or 0) < (MAX_ACCOUNT_MACROS or 120) and pcall(CreateMacro, name, ICON, body, false) and Eat.HasMacro(name) then
      DB.madeMacros[name] = true
      made[#made + 1] = "|cffffd100" .. name .. "|r"
      lastBodies[name] = nil
    elseif loud then
      Print("couldn't make the macro " .. name .. ": the shared (General) macros are full.")
    end
  end
  if body ~= lastBodies[name] then
    for _, index in ipairs(Eat.MacroIndexes(name)) do EditMacro(index, name, ICON, body) end
    lastBodies[name] = body
  end
end

-- (called with the eat button's own update, out of combat; after a fight Rations updates again)
function P.Update(loud)
  DB = DB or ns.eat
  if not DB then return end
  if InCombatLockdown() then paint() return end
  if DB.enabled == false then
    healBtn:Hide() manaBtn:Hide()
    if DB.macro ~= false then
      local off = "/run print(\"Rucksack: Rations is turned off (/ruck, Settings)\")"
      for _, name in ipairs(P.MACROS) do setMacro(name, off, false, true, {}) end
    end
    return
  end
  P.Pick()
  local heal, mana = bodyOf("heal"), bodyOf("mana")
  healBtn:SetAttribute("macrotext", bodyOf("heal", true))
  manaBtn:SetAttribute("macrotext", bodyOf("mana", true))
  local show = DB.potButtons ~= false
  healBtn:SetShown(show)
  manaBtn:SetShown(show and hasMana())
  paint()
  if DB.macro ~= false then
    local made = {}
    setMacro("HealPot", heal, loud, false, made)
    setMacro("ManaPot", mana, loud, false, made)
    if #made > 0 then
      Print("made the macro" .. (#made > 1 and "s " or " ") .. table.concat(made, ", ") ..
        " for all your characters (/macro, General tab): your best healing potion, your best mana potion.")
    end
  end
end

-- every Rations update does the potions too
local eatUpdate = Eat.Update
function Eat.Update(loud)
  eatUpdate(loud)
  P.Update(loud)
end

table.insert(ns.onLoad, function()
  DB = ns.eat
  if DB.potButtons == nil then DB.potButtons = true end
end)
table.insert(ns.onLogin, place)

-- counts change in a fight too (only the look)
local ev = CreateFrame("Frame")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:SetScript("OnEvent", function(_, e)
  if not DB then return end
  if e == "ZONE_CHANGED_NEW_AREA" then P.Update(false) return end
  paint()
end)

-- deleting your next potion by hand warns you
table.insert(ns.uses, function(id)
  if id == P.list.heal[1] then return "Rations: your best healing potion" end
  if id == P.list.mana[1] then return "Rations: your best mana potion" end
end)
