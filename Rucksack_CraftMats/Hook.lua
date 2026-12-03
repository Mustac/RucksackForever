-- Rucksack / Cooking: plugs itself into Rucksack from the outside (29 Nov). Rucksack's own files are
-- replaced by every Rucksack update, so nothing in them is changed: this file adds
--   · the Cooking row in the window's left list (after the other tools)
--   · the recipe pages (cookr<n>)
--   · in Rucksack's bag (Rucksack_Bags): the "Cooking" group, and the profession icon on items
local ns = Rucksack
if not ns or not ns.UI or not ns.Cooking then return end
local K = ns.Cooking
local UI = ns.UI

---------------------------------------------------------------------------
-- the row in the window's left list
---------------------------------------------------------------------------
do
  local rows = UI.sideRows
  local side = rows and rows[1] and rows[1]:GetParent()
  if side then
    local r = CreateFrame("Button", nil, side)
    r:SetHeight(34)
    r:SetPoint("TOPLEFT", 6, -6)
    r:SetPoint("RIGHT", -6, 0)
    r.sel = r:CreateTexture(nil, "BACKGROUND")
    r.sel:SetAllPoints()
    r.sel:SetColorTexture(1, 0.82, 0, 0.18)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(26, 26)
    r.icon:SetPoint("LEFT", 4, 0)
    r.icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
    r.text = r:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.text:SetText("CraftMats")
    r.tag = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    r.tag:SetPoint("RIGHT", -6, 0)
    r:SetScript("OnClick", function() Rucksack_Open("cook") end)
    -- (Rucksack lays the list out itself; "on" makes it ask ns.Has("cook"), true once this is loaded)
    r.tool = { key = "cook", icon = "Interface\\Icons\\INV_Misc_Note_01", name = "CraftMats", on = function() return true end }
    r:Hide()
    rows[#rows + 1] = r
    K.sideRow = r
  end
end

---------------------------------------------------------------------------
-- the recipe pages: Rucksack opens pages[key]; "cookr12" is recipe 12 on the one recipe page
---------------------------------------------------------------------------
do
  local pages = UI.pages
  if pages and not getmetatable(pages) then
    setmetatable(pages, { __index = function(t, k)
      local n = type(k) == "string" and k:match("^cookr(%d+)$")
      if not n then return nil end
      local p = rawget(t, "cookRecipe")
      if p then
        p.id = tonumber(n)
        if K.sideRow then C_Timer.After(0, function() K.sideRow.sel:Show() end) end
      end
      return p
    end })
  end
end

---------------------------------------------------------------------------
-- Rucksack's bag (loaded on its own, maybe after this file)
---------------------------------------------------------------------------
local function rawFood(id)
  local name = ns.GetInfo(id)
  return type(name) == "string" and (name:find("^Raw ") or name:find(" Raw ")) and true or false
end
local function hookBags()
  local B = ns.Bags
  if not B or B.cookHooked or not B.Category or not B.CATS then return end
  B.cookHooked = true
  -- the group, just above Trade goods
  local at = #B.CATS + 1
  for i, c in ipairs(B.CATS) do if c.key == "trade" then at = i break end end
  local haveM = false
  for _, c in ipairs(B.CATS) do if c.key == "craftmats" then haveM = true end end
  -- (29 Nov) he: "it makes category in our bag and category disaperes if no materials inside": one
  -- group, Materials, for what your choice marks (an empty group isn't shown). The old Cooking group is gone.
  if not haveM then
    table.insert(B.CATS, at, { key = "craftmats", name = "Materials", color = { 0.95, 0.75, 0.35 } })
    if B.RebuildCats then B.RebuildCats() end
  end
  -- (2 Dec) he: "turn on automaticaly category materials": the group is switched on once for everyone (even
  -- where its tick on the Bags page was off); after that the tick decides
  local switched = false
  local function switchOn()
    local db = B.db
    if db and not db.craftmatsOn then
      db.craftmatsOn = true
      if db.cats then db.cats.craftmats = nil end
    end
    switched = db and true or false
  end
  switchOn()
  -- which group: what Rucksack says, unless it's a cooking material it put in Trade goods, Everything
  -- else, or (raw fish) Consumables
  local category = B.Category
  B.Category = function(id, link, bag, slot, noYours)
    if not switched then switchOn() end -- (the bag's settings may load after this)
    local cat = category(id, link, bag, slot, noYours)
    -- (2 Dec) also out of New and Restock, so every marked material sits in Materials
    if (cat == "trade" or cat == "other" or cat == "consumable" or cat == "new" or cat == "restock") and K.MarkOf(id) then
      local db = B.db
      if not (db and db.cats and db.cats.craftmats == false) then return "craftmats" end
    end
    return cat
  end
  -- the icon: drawn with each slot, right after the vendor coin
  local vendor = B.VendorMark
  B.VendorMark = function(b, d, e)
    if vendor then vendor(b, d, e) end
    if ns.ProfMark then pcall(ns.ProfMark, b, d, e) end
  end
  if B.Changed then pcall(B.Changed) end
end
K.HookBags = hookBags

---------------------------------------------------------------------------
-- (29 Nov) a key for the Professions page: Shift+K (he: "add keybind shift+k to open professions").
-- Set once per character, only when Shift+K does nothing else; change it in the game's Key Bindings
-- (AddOns, Rucksack: Professions).
---------------------------------------------------------------------------
-- (29 Nov, CraftMats) the key itself lives in Rucksack's own Bindings.xml (RUCKSACK_CRAFTMATS): a module
-- loads on demand, so its own Bindings.xml would point at a function that isn't there yet.
function RucksackCraftMats_Toggle()
  local f = _G.RucksackFrame
  local page = UI.pages and rawget(UI.pages, "cook")
  if f and f:IsShown() and page and page:IsShown() then f:Hide() else Rucksack_Open("cook") end
end
local KEY = "SHIFT-K"
local function bindKey()
  local c = K.char
  if not c or c.keyBound or InCombatLockdown() or not (GetBindingAction and SetBinding) then return end
  c.keyBound = true
  local now = GetBindingAction(KEY)
  if now == "RUCKSACK_CRAFTMATS" then return end
  if now and now ~= "" and now ~= "RUCKSACK_PROFESSIONS" then -- (the old name of this key counts as free)
    ns.Print("CraftMats: Shift+K already does something else (" .. now .. "), so it wasn't changed. Pick a key in the game's Key Bindings, Rucksack, Open CraftMats.")
    return
  end
  if SetBinding(KEY, "RUCKSACK_CRAFTMATS") then
    if SaveBindings and GetCurrentBindingSet then pcall(SaveBindings, GetCurrentBindingSet()) end
    ns.Print("CraftMats: Shift+K opens it.")
  end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
-- (a module can load after login, when it's ticked while playing: Rucksack runs its login list then)
table.insert(ns.onLogin, function() C_Timer.After(2, bindKey) end)
ev:SetScript("OnEvent", function(_, e, name)
  if e == "ADDON_LOADED" and name ~= "Rucksack_Bags" then return end
  C_Timer.After(0, hookBags) -- (after Bags has set itself up)
end)
hookBags()
