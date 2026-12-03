-- Rucksack / Professions: its pages. The Professions page (your professions as icons: click one to see
-- it; its recipes in one list; 30 Nov: the shopping list and pins are gone) and one recipe's
-- page (cookr<n>).
-- (29 Nov) He: "only Cooking recipes show, I want to see every profession; the learned ones load by
-- themselves; click Blacksmithing and it shows that; Open Cooking is pointless with more professions:
-- make it learn professions; and My professions should list the ones you learned".
local ns = Rucksack
if not ns or not ns.UI then return end
local UI = ns.UI
local Text, TipText, Check, Choices, List, Page, ItemHeader, tip =
  UI.Text, UI.TipText, UI.Check, UI.Choices, UI.List, UI.Page, UI.ItemHeader, UI.tip
local K = ns.Cooking
local GREY, GOLD, GREEN, RED, ORANGE = "|cff999999", "|cffffd100", "|cff66dd66", "|cffff6060", "|cffff9933"

local function D() return K.db end

K.HELP = table.concat({
  "Made by " .. GOLD .. "Pash0 Nightgale|r.",
  GOLD .. "My professions|r: the ones you've learned are found by themselves. Click an icon to see that profession. Right-click: Levelling or Off.",
  GOLD .. "Mark in bag|r, for the profession shown: " .. GOLD .. "My recipes|r (the ones you Pick), " .. GOLD .. "Levelling|r (every recipe that still gives you skill: orange, yellow, green) or " .. GOLD .. "Skill range|r (recipes from one skill to another, up to 300). Their materials get the profession's badge and go in the Materials group in your bag; the materials of parts you craft for them (bars, bolts of cloth) too. An empty Materials group isn't shown.",
  GOLD .. "The badge|r only tells you what an item is for: it can still be sold or deleted. Its tooltip lists the recipes in your choice that use it.",
  GOLD .. "Your recipes|r keep themselves up to date: open each profession's window once (spellbook), and Rucksack reads the rest by itself.",
  GOLD .. "Pick|r next to a recipe: its materials are marked while Mark in bag is My recipes. Click a recipe for its page.",
}, "\n\n")

local function ago(t)
  if not t then return nil end
  local s = time() - t
  if s < 120 then return "just now" end
  if s < 7200 then return math.floor(s / 60) .. " minutes ago" end
  if s < 172800 then return math.floor(s / 3600) .. " hours ago" end
  return math.floor(s / 86400) .. " days ago"
end

-- the profession shown: the one you clicked, else the first one you've learned, else Cooking
function K.View()
  local c = K.char
  if c and c.view and K.PROF[c.view] then return c.view end
  local l = K.Learned()
  return l[1] and l[1].key or "cook"
end
function K.SetView(key)
  if K.char then K.char.view = key end
  ns.Changed()
end

---------------------------------------------------------------------------
-- The Professions page
---------------------------------------------------------------------------
do
  local p = Page()
  UI.pages.cook = p
  local help = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  help:SetSize(24, 22)
  help:SetPoint("TOPRIGHT", 0, 0)
  help:SetText("?")
  tip(help, "CraftMats", K.HELP)
  Text(p, 0, -2, "GameFontNormalLarge"):SetText(ORANGE .. "CraftMats|r")
  local skill = Text(p, 130, -6, "GameFontHighlight", 200)

  -- (29 Nov) He: "drop the Refresh recipe list button, put a keybind there: everyone sets their own,
  -- Shift+K to start". Recipes keep themselves in sync (learned ones are added, an open profession
  -- window reads everything), so no button is needed. The key opens and closes this page.
  if UI.KeyButton then
    -- (its own label sits 240 px left of its button, over the skill text: hidden, and a short one
    -- right next to the button instead)
    local kb = UI.KeyButton(p, 0, -1, "Open key", "RUCKSACK_CRAFTMATS",
      "The key that opens and closes this CraftMats page (Shift+K to start). Also in the game's Key Bindings, Rucksack, Open CraftMats.")
    p:Add(kb)
    local fs = kb:GetRegions()
    if fs and fs.Hide then fs:Hide() end
    -- (children: the hover area of that label, then the button, then Undo)
    local hover, btn = kb:GetChildren()
    if btn == nil then btn, hover = hover, nil end
    if hover and hover.Hide and hover:GetObjectType() == "Frame" then hover:Hide() end
    kb:ClearAllPoints()
    kb:SetPoint("TOPRIGHT", p, "TOPRIGHT", -30 + (420 - 400), -1) -- (button's right edge 30 px from the page's)
    if btn then
      local lbl = p:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
      lbl:SetPoint("RIGHT", btn, "LEFT", -6, 0)
      lbl:SetText("Open key")
    end
  end
  local function setOpen() end

  local intro = Text(p, 0, -28, "GameFontHighlightSmall", 690)

  -- my professions: one icon each. Click: see it. Right-click: mark its materials or not.
  local y = -50
  TipText(p, 4, y - 5, "GameFontHighlight", "My professions",
    "The ones you've learned are found by themselves (bright). Click an icon to see that profession here. Right-click: Levelling or Off (a small tick shows which ones mark materials).")
  local profBtns = {}
  for i, pr in ipairs(K.PROFS) do
    local b = CreateFrame("Button", nil, p, ns.BACKDROP_TMPL)
    b:SetSize(26, 26)
    b:SetPoint("TOPLEFT", 150 + (i - 1) * 30, y + 2)
    b:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetPoint("TOPLEFT", 2, -2)
    b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.tex:SetTexture(pr.icon)
    b.tick = b:CreateTexture(nil, "OVERLAY")
    b.tick:SetSize(14, 14)
    b.tick:SetPoint("BOTTOMRIGHT", 4, -4)
    b.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b.tex)
    hl:SetColorTexture(1, 1, 1, 0.2)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, mouse)
      if mouse == "RightButton" then K.SetHas(pr.key, not K.Has(pr.key)) else K.SetView(pr.key) end
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(pr.label)
      local c = K.char
      local rank = c and c.ranks[pr.key]
      if c and c.has[pr.key] then
        GameTooltip:AddLine("Learned" .. (rank and ("  ·  skill " .. rank .. (c.maxes and c.maxes[pr.key] and (" / " .. c.maxes[pr.key]) or "")) or ""), 0.4, 0.85, 0.4)
      else
        GameTooltip:AddLine("Not learned", 0.7, 0.7, 0.7)
      end
      local MODE = { off = "Off: nothing marked.", pick = "Marks: the recipes you picked.", level = "Marks: recipes that still give you skill.", range = "Marks: recipes in your skill range." }
      GameTooltip:AddLine(MODE[K.Mode(pr.key)] or "", 1, 1, 1, true)
      local n = K.Count(pr.key)
      GameTooltip:AddLine(n > 0 and (n .. " of your recipes read.") or ("Open its window once (spellbook) so Rucksack reads your recipes."), 0.7, 0.7, 0.7, true)
      GameTooltip:AddLine("Click: show it.  Right-click: Levelling or Off.", 0.6, 0.6, 0.6, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    profBtns[#profBtns + 1] = { b = b, key = pr.key }
  end
  local learnedText = Text(p, 150 + #K.PROFS * 30 + 6, y - 5, "GameFontHighlightSmall", 240)
  p.updates[#p.updates + 1] = function()
    local view = K.View()
    local c = K.char
    for _, e in ipairs(profBtns) do
      local learned = c and c.has[e.key]
      local sel = e.key == view
      e.b.tex:SetDesaturated(not learned)
      e.b.tex:SetAlpha((learned or sel) and 1 or 0.4)
      if sel then e.b:SetBackdropBorderColor(1, 0.82, 0, 1)
      elseif learned then e.b:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
      else e.b:SetBackdropBorderColor(0.15, 0.15, 0.15, 1) end
      e.b.tick:SetShown(K.Has(e.key))
    end
    local parts = {}
    for _, pr in ipairs(K.Learned()) do
      local r = c.ranks[pr.key]
      parts[#parts + 1] = pr.label .. (r and (" " .. GOLD .. r .. "|r") or "")
    end
    learnedText:SetText(#parts > 0 and table.concat(parts, "  ·  ") or (GREY .. "no profession learned yet|r"))
  end
  y = y - 30

  -- (30 Nov) he: "no recipes, I just want to show materials": the list shows materials. Recipes only to pick
  -- them (My recipes).
  local showRow = Choices(p, 0, y, "Show", {
    { "marked", "Marked materials", 120, "What your choice below marks for this profession: the materials with its badge in your bag, how many you have, and what they're for." },
    { "mats", "All materials", 96, "Every material this profession uses up to 300, the skills that use it, and how many you have." },
    { "all", "Pick recipes", 96, "Your recipes of this profession, to pick the ones whose materials you want marked (Mark in bag: My recipes)." },
  }, function() local f = D().filter return (f == "mats" or f == "all") and f or "marked" end, function(v) D().filter = v ns.Changed() end, "Show",
    "Which list shows for the profession you clicked above.")
  p:Add(showRow)
  y = y - 26
  -- (29 Nov, rules rebuilt) per profession, one mode: Off, My recipes, Levelling, Skill range from..to
  local modeRow = Choices(p, 0, y, "Mark in bag", {
    { "off", "Off", 44, "Nothing of this profession is marked." },
    { "pick", "My recipes", 84, "Only the recipes you pick: click Pick next to a recipe in the list (Show: To learn lists Cooking's others). Their materials are marked, and the materials of the parts you craft for them too." },
    { "level", "Levelling", 76, "Every recipe that still gives you skill (orange, yellow and green), and what you craft for them. It follows your skill: recipes that turn grey drop out by themselves." },
    { "range", "Skill range", 84, "Every recipe whose skill is in the range you type on the right (for example 150 to 200), whatever your skill is now." },
  }, function() return K.Mode(K.View()) end, function(v) K.SetMode(K.View(), v) end, "Mark in bag",
    "For the profession shown above: which recipes' materials get its badge in your bag and go in the Materials group. The materials of parts you craft for them (a bar, a bolt of cloth) are marked too.\n\nThe badge only tells you what it's for: the item can still be sold or deleted.")
  p:Add(modeRow)
  local function numBox(x, get, set, label)
    local fs = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", x, y - 4)
    fs:SetText(label)
    local e = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
    e:SetSize(34, 18)
    e:SetPoint("LEFT", fs, "RIGHT", 8, 0)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(3)
    local function save(self) set(self:GetNumber()) self:ClearFocus() end
    e:SetScript("OnEnterPressed", save)
    e:SetScript("OnEditFocusLost", function(self) set(self:GetNumber()) end)
    e:SetScript("OnEscapePressed", function(self) self:SetText(tostring(get())) self:ClearFocus() end)
    tip(e, "Skill range", "Type a skill from 1 to " .. K.MAXSKILL .. " and press Enter. Recipes whose skill is in the range count.")
    return fs, e
  end
  local fromFs, fromBox = numBox(452, function() return (K.Range(K.View())) end,
    function(v) local _, hi = K.Range(K.View()) K.SetRange(K.View(), v, hi) end, "from")
  local toFs, toBox = numBox(530, function() local _, hi = K.Range(K.View()) return hi end,
    function(v) local lo = K.Range(K.View()) K.SetRange(K.View(), lo, v) end, "to")
  p.updates[#p.updates + 1] = function()
    modeRow.Update()
    local on = K.Mode(K.View()) == "range"
    local lo, hi = K.Range(K.View())
    for _, w in ipairs({ fromFs, fromBox, toFs, toBox }) do w:SetShown(on) end
    if not fromBox:HasFocus() then fromBox:SetText(tostring(lo)) end
    if not toBox:HasFocus() then toBox:SetText(tostring(hi)) end
  end
  y = y - 26
  p:Add(Check(p, 0, y, "Tooltips: what it's for",
    "Adds a line to the tooltip of every marked material: the recipes in your choice that use it (and the part you craft from it).",
    function() return D().tip ~= false end, function(v) D().tip = v and true or false end))
  y = y - 30

  -- (30 Nov) he: "remove shoping pins": one list, full width, no shopping list
  local listHead = TipText(p, 0, y, "GameFontNormal", "Your recipes",
    "Click one for what it needs. Pick marks its materials in your bag (while Mark in bag is My recipes). The tag says how many you can make from your bags, or what's missing.")
  local recipes = List(p, y - 18)
  recipes:ClearAllPoints()
  recipes:SetPoint("TOPLEFT", 0, y - 18)
  recipes:SetPoint("BOTTOMRIGHT", 0, 0)

  p.updates[#p.updates + 1] = function()
    local c = K.char
    if not c then intro:SetText(GREY .. "Waiting for your character to load...|r") return end
    local view = K.View()
    local pr = K.PROF[view]
    setOpen()
    local rank = c.ranks[view]
    skill:SetText(c.has[view] and (pr.label .. "  |cffffffff" .. (rank or "?") .. "|r / " .. (c.maxes and c.maxes[view] or "?"))
      or (GREY .. "you haven't learned " .. pr.label .. "|r"))
    local n = K.Count(view)
    local when = c.scannedAt and c.scannedAt[view]
    if n == 0 then
      intro:SetText(GOLD .. "Open your " .. pr.label .. " window once|r (spellbook): Rucksack reads the recipes you know, and keeps them up to date from then on. "
        .. "Until then Levelling marks by the materials list (Show: Materials).")
    else
      intro:SetText(("%d %s recipes, read %s. New recipes are added by themselves; colours update whenever the window is open."):format(n, pr.label, ago(when or c.scanned) or "earlier"))
    end

    local filter = D().filter
    if filter ~= "mats" and filter ~= "all" then filter = "marked" end -- (30 Nov: the other lists are gone)
    local entries = {}
    if filter == "marked" then
      local mode = K.Mode(view)
      local lo, hi = K.Range(view)
      local how = ({ off = "Off", pick = "your picked recipes", level = "levelling (skill " .. (rank or 0) .. ")", range = "skill " .. lo .. " to " .. hi })[mode]
      listHead:SetText(pr.label .. ": marked materials" .. GREY .. "  (" .. how .. ")|r")
      for _, m in ipairs(K.MarkList(view)) do
        local id = K.byName[m.name]
        local ok, have = pcall(ns.GetCount, id or m.name, true)
        have = ok and have or 0
        local l = {}
        for i2 = 1, math.min(3, #m.uses) do l[i2] = m.uses[i2] end
        entries[#entries + 1] = {
          icon = (id and ns.GetIcon(id)) or pr.badge or pr.icon,
          text = "|cffffffff" .. m.name .. "|r" .. GREY .. "  ·  you have " .. have .. "|r",
          tag = GREY .. table.concat(l, ", ") .. (#m.uses > 3 and (" +" .. (#m.uses - 3)) or "") .. "|r",
          itemID = id,
        }
      end
    elseif filter == "mats" then
      listHead:SetText(pr.label .. ": materials up to 300")
      for _, m in ipairs(K.Materials(view)) do
        local r = rank or 0
        local col = m.grey and GREY or (r >= m.lo and ORANGE or GOLD)
        local mname = m.name
        local marked = K.MarkOf(K.byName[mname]) ~= nil
        entries[#entries + 1] = {
          icon = pr.badge or pr.icon,
          text = (m.grey and GREY or "|cffffffff") .. mname .. "|r" .. GREY .. "  ·  you have " .. m.have .. "|r",
          tag = (marked and (GREEN .. "marked|r  ") or "") .. col .. "skill " .. m.lo .. "-" .. math.min(m.hi, K.MAXSKILL) .. "|r",
          dim = m.grey,
        }
      end
    elseif filter == "learn" then
      listHead:SetText("Cooking recipes to learn (up to 300)")
      for _, d in ipairs(K.ToLearn()) do
        local diff = K.DiffAt(d.lo, d.hi, rank or 0)
        local col = diff and K.Diff(diff).color or RED
        local rname = d.name
        local picked = K.IsPicked("cook", rname)
        entries[#entries + 1] = {
          icon = K.ICON,
          text = (picked and (GREEN .. "+ |r") or "") .. col .. rname .. "|r" .. GREY .. "  " .. table.concat(d.mats, ", ") .. "|r",
          tag = (d.grey and GREY or GOLD) .. "skill " .. d.lo .. "-" .. math.min(d.hi, K.MAXSKILL) .. "|r",
          dim = d.grey and not picked,
          removeLabel = picked and "Unpick" or "Pick",
          onRemove = function() K.SetPicked("cook", rname, not K.IsPicked("cook", rname)) end,
        }
      end
    elseif filter == "picked" then
      listHead:SetText("Picked " .. pr.label .. " recipes" .. (K.Mode(view) ~= "pick" and (GREY .. "  (count while Mark in bag is My recipes)|r") or ""))
      for _, rname in ipairs(K.PickedList(view)) do
        local r = K.Store(view)[rname]
        local d = r and K.Diff(r.diff)
        local parts = K.PartsOf(view, rname) or {}
        entries[#entries + 1] = {
          key = r and ("cookr" .. K.RecipeId(rname)) or nil,
          icon = (r and r.icon) or pr.icon,
          text = (d and d.color or GOLD) .. rname .. "|r" .. GREY .. "  " .. table.concat(parts, ", ") .. "|r",
          tag = r and (K.CanMake(r) > 0 and (GREEN .. "make " .. K.CanMake(r) .. "|r") or "") or (GREY .. "not learned|r"),
          itemID = r and r.product,
          removeLabel = "Unpick",
          onRemove = function() K.SetPicked(view, rname, false) end,
        }
      end
    else
      listHead:SetText("Your " .. pr.label .. " recipes")
      for _, r in ipairs(K.List(filter, view)) do
        local d = K.Diff(r.diff)
        local can = K.CanMake(r)
        local tag
        if can > 0 then tag = GREEN .. "make " .. can .. "|r"
        else
          local miss = 0
          for _, rg in ipairs(r.reagents or {}) do if K.InBags(rg) < (rg.count or 1) then miss = miss + 1 end end
          tag = RED .. "missing " .. miss .. "|r"
        end
        local name = r.name
        entries[#entries + 1] = {
          key = "cookr" .. K.RecipeId(name),
          icon = r.icon or (r.product and ns.GetIcon(r.product)),
          text = (K.IsPicked(view, name) and (GREEN .. "+ |r") or "") .. d.color .. name .. "|r" .. ((r.made or 1) > 1 and (GREY .. "  makes " .. r.made .. "|r") or ""),
          tag = tag, itemID = r.product, dim = r.diff == "trivial",
          -- (29 Nov, rebuilt) pick the recipes whose materials you want marked (30 Nov: Pin removed)
          removeLabel = K.IsPicked(view, name) and "Unpick" or "Pick",
          onRemove = function() K.SetPicked(view, name, not K.IsPicked(view, name)) end,
        }
      end
    end
    local emptyText = (filter == "marked" and (K.Mode(view) == "off" and ("Mark in bag is Off for " .. pr.label .. ".")
        or (K.Mode(view) == "pick" and "Nothing picked yet: Show: Pick recipes, then Pick the ones you want.")
        or "Nothing to mark for this choice."))
      or (filter == "picked" and "Nothing picked yet. Click Pick next to a recipe (Show: My recipes, or To learn for Cooking).")
      or (filter == "mats" and "Rucksack has no material list for this profession.")
      or (filter == "learn" and "You know every recipe on the list.")
      or (n == 0 and ("No recipes read yet: open this profession's window once (spellbook). Show: Materials lists what to keep meanwhile."))
      or (filter == "make" and "Nothing you can make from your bags right now.")
      or (filter == "skill" and "No recipe you know gives skill any more: time for new ones from a trainer.")
      or "No recipes."
    recipes:Set(entries, emptyText)
  end
end

---------------------------------------------------------------------------
-- One recipe (cookr<n>)
---------------------------------------------------------------------------
do
  local p = Page()
  UI.pages.cookRecipe = p
  ItemHeader(p, "cook", "CraftMats")
  -- (the icon shows what it makes; p.id is the recipe's number here, not an item)
  p.icon:SetScript("OnEnter", function(self)
    local r = K.RecipeById(p.id)
    if r and r.product then ns.ShowItemTooltip(self, r.product) end
  end)
  local diff = Text(p, 0, -54, "GameFontHighlight", 480)
  local can = Text(p, 0, -76, "GameFontHighlight", 480)

  -- (29 Nov) Make: really makes it (the game does it while that profession's window is open)
  local WHY = {
    noid = "Rucksack doesn't know this recipe's number yet: open this profession's window once, then try again.",
    api = "this game doesn't let addons make items.",
    mats = "not enough materials in your bags.",
  }
  local function make(all)
    local r, key = K.RecipeById(p.id)
    if not r then return end
    local n = all and K.CanMake(r) or 1
    local ok, why = K.Make(r, key or "cook", n)
    local label = K.PROF[key or "cook"].label
    if ok then
      ns.Print("making " .. r.name .. (why and why > 1 and (" x" .. why) or "") .. ".")
    elseif why == "opening" then
      ns.Print("opening " .. label .. ": click Make again once its window is open.")
    else
      ns.Print("can't make " .. r.name .. ": " .. (WHY[why] or tostring(why)))
    end
  end
  local makeAll = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  makeAll:SetSize(110, 24)
  makeAll:SetPoint("TOPRIGHT", 0, -52)
  makeAll:SetScript("OnClick", function() make(true) end)
  tip(makeAll, "Make all", "Makes it as many times as your bags allow. The game makes items only while this profession's window is open: if it isn't, the first click opens it, click again.")
  local makeOne = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  makeOne:SetSize(80, 24)
  makeOne:SetPoint("RIGHT", makeAll, "LEFT", -6, 0)
  makeOne:SetText("Make 1")
  makeOne:SetScript("OnClick", function() make(false) end)
  -- (29 Nov) important: its materials are always marked and kept
  local starBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  starBtn:SetSize(196, 22)
  starBtn:SetPoint("TOPRIGHT", 0, -80)
  starBtn:SetScript("OnClick", function()
    local r, key = K.RecipeById(p.id)
    if r then K.SetPicked(key or "cook", r.name, not K.IsPicked(key or "cook", r.name)) end
  end)
  tip(starBtn, "Pick", "A picked recipe's materials (and what you craft for them) are marked in your bag while its profession's Mark in bag is My recipes.")
  p.starBtn = starBtn
  tip(makeOne, "Make 1","Makes it once. The game makes items only while this profession's window is open: if it isn't, the first click opens it, click again.")

  Text(p, 0, -112, "GameFontNormal"):SetText("What it needs")
  Text(p, 120, -113, "GameFontDisableSmall", 500):SetText("each time  ·  in your bags  ·  with your bank")
  local parts = List(p, -130)

  p.updates[#p.updates + 1] = function()
    local r, key = K.RecipeById(p.id)
    if not r then
      p.name:SetText(GREY .. "Unknown recipe|r")
      p.sub:SetText("")
      diff:SetText("") can:SetText("")
      parts:Set({}, "")
      return
    end
    local prof = K.PROF[key or "cook"]
    local d = K.Diff(r.diff)
    p.icon.tex:SetTexture(r.icon or (r.product and ns.GetIcon(r.product)) or prof.icon)
    p.name:SetText(d.color .. r.name .. "|r")
    p.sub:SetText(prof.label .. "  ·  " .. ((r.made or 1) > 1 and ("makes " .. r.made .. " each time") or "makes 1 each time")
      .. (r.product and ("  ·  you have " .. (ns.GetCount(r.product) or 0)) or ""))
    diff:SetText("Colour: " .. d.color .. d.name .. "|r  " .. GREY .. "(" .. d.tip .. ", for your skill when you last opened " .. prof.label .. ")|r")
    local n = K.CanMake(r)
    can:SetText(n > 0 and (GREEN .. "You can make it " .. n .. " times from your bags.|r") or (RED .. "You can't make it from your bags right now.|r"))
    makeAll:SetText("Make all" .. (n > 0 and (" (" .. n .. ")") or ""))
    makeAll:SetEnabled(n > 0)
    makeOne:SetEnabled(n > 0)
    do local _, rk = K.RecipeById(p.id) p.starBtn:SetText(K.IsPicked(rk or "cook", r.name) and "Picked (click: unpick)" or "Pick: mark its materials") end
    local entries = {}
    for _, rg in ipairs(r.reagents or {}) do
      local bags, total = K.InBags(rg), K.WithBank(rg)
      local each = rg.count or 1
      local col = bags >= each and GREEN or (total >= each and GOLD or RED)
      entries[#entries + 1] = {
        icon = rg.icon or (K.PartId(rg) and ns.GetIcon(K.PartId(rg))),
        text = each .. "x  " .. (rg.name or (K.PartId(rg) and ns.NameOf(K.PartId(rg))) or "?") .. GREY .. "    bags " .. col .. bags .. "|r" .. GREY .. "  ·  with bank " .. total .. "|r",
        itemID = K.PartId(rg),
      }
    end
    parts:Set(entries, "This recipe needs nothing (or the game hadn't told Rucksack its materials yet: open its window again).")
  end
end
