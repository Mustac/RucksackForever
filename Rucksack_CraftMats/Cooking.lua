-- Rucksack / Cooking (29 Nov): what your Cooking recipes need, and which materials in your bags your
-- professions still need, so you don't sell them.
-- · Your professions: ticked on the Cooking page (the ones your character has are ticked by itself).
-- · Every time you open a profession's window, its recipes are read (name, colour, every part) and
--   remembered per character. Recipes are never forgotten (you can't unlearn one).
-- · Cooking also knows every recipe from 1 to 375 (CookingData.lua), even ones you haven't learned,
--   so meat and fish for later levels are marked too.
-- · An item a ticked profession still needs gets that profession's icon in the bag, a tooltip line,
--   and Clean-up / selling leave it alone. "Still needs": a recipe that isn't grey for your skill yet
--   (or every material, if you pick that).
-- · Cooking's page: your recipes, what you can cook now, and a shopping list for the ones you pin.
local ns = Rucksack
if not ns then return end
local Print = ns.Print

local K = {}
ns.Cooking = K
local DB, CH -- account-wide (every character), this character's own entry in it

-- the professions you can tick (gathering ones make nothing, so they aren't here)
-- (29 Nov) badge = the round mark on a material in the bag (Icons/, his own set)
local BADGE = "Interface\\AddOns\\Rucksack_CraftMats\\Icons\\"
K.PROFS = {
  { key = "cook", spell = 2550, name = "Cooking", icon = "Interface\\Icons\\INV_Misc_Food_15", badge = BADGE .. "cooking" },
  { key = "fa", spell = 3273, name = "First Aid", icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", badge = BADGE .. "firstaid" },
  { key = "alch", spell = 2259, name = "Alchemy", icon = "Interface\\Icons\\Trade_Alchemy", badge = BADGE .. "alchemy" },
  { key = "bs", spell = 2018, name = "Blacksmithing", icon = "Interface\\Icons\\Trade_BlackSmithing", badge = BADGE .. "blacksmithing" },
  { key = "ench", spell = 7411, name = "Enchanting", icon = "Interface\\Icons\\Trade_Engraving", craft = true , badge = BADGE .. "enchanting" },
  { key = "eng", spell = 4036, name = "Engineering", icon = "Interface\\Icons\\Trade_Engineering", badge = BADGE .. "engineering" },
  { key = "lw", spell = 2108, name = "Leatherworking", icon = "Interface\\Icons\\INV_Misc_ArmorKit_17", badge = BADGE .. "leatherworking" },
  { key = "tail", spell = 3908, name = "Tailoring", icon = "Interface\\Icons\\Trade_Tailoring", badge = BADGE .. "tailoring" },
  { key = "mine", spell = 2575, name = "Mining", icon = "Interface\\Icons\\Trade_Mining", badge = BADGE .. "mining" },
}
-- (29 Nov) the game's skill line of each: WoW Forever uses the newer profession functions
-- (C_TradeSkillUI, GetProfessions), which name professions by these numbers
local LINES = { cook = 185, fa = 129, alch = 171, bs = 164, ench = 333, eng = 202, lw = 165, tail = 197, mine = 186 }
K.PROF, K.BYLINE = {}, {}
for _, p in ipairs(K.PROFS) do
  local okN, n = pcall(function() return GetSpellInfo and GetSpellInfo(p.spell) end)
  p.label = (okN and type(n) == "string" and n) or p.name
  local okT, t = pcall(function() return GetSpellTexture and GetSpellTexture(p.spell) end)
  p.icon = (okT and t) or p.icon
  p.line = LINES[p.key]
  K.PROF[p.key] = p
  K.BYLINE[p.line] = p
end
-- (newer clients can hand addons "secret" numbers they may not read: those count as unknown)
local function plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
local function profOfName(name)
  if not name then return nil end
  for _, p in ipairs(K.PROFS) do
    if name == p.label or name == p.name then return p end
  end
end

K.SPELL_ID = 2550
function K.SpellName() return K.PROF.cook.label end
K.ICON = K.PROF.cook.icon

-- the game's colours for a recipe: orange always gives skill, yellow usually, green rarely, grey never
K.DIFF = {
  optimal = { color = "|cffff8040", name = "orange", order = 1, tip = "always gives a skill point" },
  medium = { color = "|cffffff00", name = "yellow", order = 2, tip = "usually gives a skill point" },
  easy = { color = "|cff40bf40", name = "green", order = 3, tip = "sometimes gives a skill point" },
  trivial = { color = "|cff808080", name = "grey", order = 4, tip = "no more skill from it" },
}
function K.Diff(kind) return K.DIFF[kind or ""] or K.DIFF.trivial end
function K.GivesSkill(r) return r and (r.diff == "optimal" or r.diff == "medium" or r.diff == "easy") or false end
-- the colour a recipe from the list (skill lo..hi) has for a skill
function K.DiffAt(lo, hi, rank)
  rank = rank or 0
  if rank < lo then return nil end -- (not yet: needs more skill)
  if rank >= hi then return "trivial" end
  local third = (hi - lo) / 3
  if rank < lo + third then return "optimal" elseif rank < lo + 2 * third then return "medium" end
  return "easy"
end

local function meKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "") end
local function idOf(link) return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil end
K.IdOf = idOf
local function nameOf(id)
  if not id then return nil end
  local n = ns.GetInfo(id)
  if not n and C_Item and C_Item.GetItemNameByID then n = C_Item.GetItemNameByID(id) end
  return n
end

local function setChar()
  if not DB then return end
  local k = meKey()
  if k:find("^%?") or k:find("^Unknown") then return end -- (the name isn't known yet: try again at login)
  DB.chars[k] = DB.chars[k] or {}
  CH = DB.chars[k]
  CH.recipes = CH.recipes or {} -- Cooking's recipes (name -> recipe)
  CH.other = CH.other or {}     -- the other professions' recipes: key -> name -> recipe
  CH.want = CH.want or {}       -- Cooking recipe name -> how many times you want to cook it (pinned)
  CH.ids = CH.ids or {}         -- recipe name -> a number for its page (cook:<n>), never reused
  CH.names = CH.names or {}     -- that number -> recipe name
  CH.nextId = CH.nextId or 0
  CH.profs = CH.profs or {}     -- key -> true / false: ticked by you (nil: what the character has)
  CH.has = CH.has or {}         -- key -> true: the character has it (its skill line)
  CH.ranks = CH.ranks or {}     -- key -> skill
  K.char = CH
end

-- is this profession ticked (by you, or because the character has it)
function K.Has(key)
  if not CH then return false end
  local v = CH.profs[key]
  if v ~= nil then return v end
  return CH.has[key] and true or false
end
function K.SetHas(key, on)
  if not CH then return end
  CH.profs[key] = on and true or false
  K.Reindex()
  K.Changed()
end
function K.Rank(key) return CH and CH.ranks[key or "cook"] end

---------------------------------------------------------------------------
-- Reading a profession's window
---------------------------------------------------------------------------
function K.IsCookingOpen()
  if not GetTradeSkillLine then return false end
  local p = profOfName((GetTradeSkillLine()))
  return p and p.key == "cook" or false
end

function K.RecipeId(name)
  if not CH or not name then return nil end
  local n = CH.ids[name]
  if not n then
    CH.nextId = CH.nextId + 1
    n = CH.nextId
    CH.ids[name], CH.names[n] = n, name
  end
  return n
end
function K.RecipeById(n)
  local name = CH and n and CH.names[n]
  if not name then return nil end
  return K.FindRecipe(name)
end

-- read every recipe the open window shows. api: the game's functions for that window
local TRADE = {
  line = function() return GetTradeSkillLine() end,
  num = function() return GetNumTradeSkills and GetNumTradeSkills() or 0 end,
  info = function(i) local n, kind = GetTradeSkillInfo(i) return n, kind end,
  link = function(i) return GetTradeSkillItemLink and GetTradeSkillItemLink(i) end,
  icon = function(i) return GetTradeSkillIcon and GetTradeSkillIcon(i) end,
  made = function(i) return GetTradeSkillNumMade and GetTradeSkillNumMade(i) end,
  nreag = function(i) return GetTradeSkillNumReagents and GetTradeSkillNumReagents(i) or 0 end,
  reag = function(i, j) return GetTradeSkillReagentInfo(i, j) end,
  reaglink = function(i, j) return GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, j) end,
}
-- (Enchanting is a "craft" window in this game, with its own functions)
local CRAFT = {
  line = function() if GetCraftDisplaySkillLine then return GetCraftDisplaySkillLine() end end,
  num = function() return GetNumCrafts and GetNumCrafts() or 0 end,
  info = function(i) local n, _, kind = GetCraftInfo(i) return n, kind end,
  link = function(i) return GetCraftItemLink and GetCraftItemLink(i) end,
  icon = function(i) return GetCraftIcon and GetCraftIcon(i) end,
  made = function() return 1 end,
  nreag = function(i) return GetCraftNumReagents and GetCraftNumReagents(i) or 0 end,
  reag = function(i, j) return GetCraftReagentInfo(i, j) end,
  reaglink = function(i, j) return GetCraftReagentItemLink and GetCraftReagentItemLink(i, j) end,
}

local function scanWith(api)
  if not CH then return false end
  local okLine, pname, rank, max = pcall(api.line)
  local p = okLine and profOfName(pname)
  if not p then return false end
  if rank then
    CH.ranks[p.key] = rank CH.has[p.key] = true
    CH.maxes = CH.maxes or {}
    CH.maxes[p.key] = max
  end
  if p.key == "cook" and rank then CH.rank, CH.max = rank, max end
  local store
  if p.key == "cook" then store = CH.recipes else CH.other[p.key] = CH.other[p.key] or {} store = CH.other[p.key] end
  local found = 0
  for i = 1, api.num() do
    local name, kind = api.info(i)
    if name and kind and kind ~= "header" and kind ~= "subheader" then
      local r = store[name] or {}
      r.name, r.diff = name, kind
      r.product = idOf(api.link(i)) or r.product
      r.icon = api.icon(i) or r.icon
      local lo = api.made(i)
      r.made = (lo and lo > 0) and lo or 1
      local parts, complete = {}, true
      for j = 1, api.nreag(i) do
        local rn, tex, count = api.reag(i, j)
        local rid = idOf(api.reaglink(i, j))
        if not rn or not rid then complete = false end
        parts[#parts + 1] = { id = rid, name = rn, count = count or 1, icon = tex }
      end
      -- (the game sometimes doesn't know a part's details yet: then the last full read stays)
      if complete or not r.reagents or #r.reagents == 0 then r.reagents = parts end
      store[name] = r
      K.RecipeId(name)
      found = found + 1
    end
  end
  if found > 0 then
    if p.key == "cook" then CH.scanned = time() end
    CH.scannedAt = CH.scannedAt or {}
    CH.scannedAt[p.key] = time()
  end
  K.Reindex()
  return true, found, p
end
-- (29 Nov) WoW Forever's profession window: the newer functions (C_TradeSkillUI), the same way
-- GoldScout and Rucksack's Faire read it. He: "it doesn't load my recipes".
local function diffName(rd)
  if type(rd) == "string" then return rd end
  local E = Enum and Enum.TradeskillRelativeDifficulty
  if E then
    if rd == E.Optimal then return "optimal" elseif rd == E.Medium then return "medium"
    elseif rd == E.Easy then return "easy" elseif rd == E.Trivial then return "trivial" end
  end
  if rd == 0 then return "optimal" elseif rd == 1 then return "medium" elseif rd == 2 then return "easy" end
  return "trivial"
end
-- one recipe into a profession's store: its name, colour, what it makes, every material. withDiff:
-- the colour is the game's for your skill now (only while that profession's window is open).
-- Returns the recipe, or nil (not learned, or not a real recipe).
function K.ReadRecipe(rid, store, withDiff)
  local T = C_TradeSkillUI
  if not (T and T.GetRecipeInfo and rid and store) then return nil end
  local ok, info = pcall(T.GetRecipeInfo, rid)
  if not (ok and type(info) == "table" and info.learned and type(info.name) == "string") then return nil end
  if info.isDummyRecipe or info.isGatheringRecipe or info.isSalvageRecipe or info.isRecraft then return nil end
  local r = store[info.name] or {}
  r.name, r.recipeID = info.name, rid
  local rd = info.relativeDifficulty or info.difficulty
  if withDiff or not r.diff then
    -- (read without the window, a new recipe's colour is a guess: orange, until you open it)
    r.diff = (withDiff or rd ~= nil) and diffName(rd) or "optimal"
  end
  r.icon = info.icon or r.icon
  local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
  local okS, sch = false, nil
  if T.GetRecipeSchematic then okS, sch = pcall(T.GetRecipeSchematic, rid, false) end
  if okS and type(sch) == "table" then
    r.product = sch.outputItemID or r.product
    r.made = (sch.quantityMin and sch.quantityMin > 0) and sch.quantityMin or 1
    local parts, complete = {}, true
    for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
      local first = slot.reagents and slot.reagents[1]
      local isBasic = basic == nil or slot.reagentType == nil or slot.reagentType == basic
      if isBasic and first and first.itemID and (slot.quantityRequired or 0) > 0 then
        local nm = nameOf(first.itemID)
        if not nm then complete = false end
        parts[#parts + 1] = { id = first.itemID, name = nm, count = slot.quantityRequired, icon = ns.GetIcon(first.itemID) }
      end
    end
    -- (the game sometimes doesn't know a material's name yet: then the last full read stays)
    if complete or not r.reagents or #r.reagents == 0 then r.reagents = parts end
  end
  if not r.product and T.GetRecipeOutputItemData then
    local okO, out = pcall(T.GetRecipeOutputItemData, rid)
    if okO and type(out) == "table" then r.product = out.itemID end
  end
  store[info.name] = r
  K.RecipeId(info.name)
  return r
end

-- (29 Nov) He: "auto load recipes on each recipe learned, keep it in sync". A recipe you learn (trainer,
-- recipe book) is added at once, window or not; its colour is right the next time you open that
-- profession (crafting there keeps everything in sync too).
function K.LearnRecipe(rid)
  local T = C_TradeSkillUI
  if not CH or not rid or not T then return end
  local p
  if T.GetTradeSkillLineForRecipe then
    local ok, line, _, parent = pcall(T.GetTradeSkillLineForRecipe, rid)
    if ok then p = K.BYLINE[plain(parent)] or K.BYLINE[plain(line)] end
  end
  if not p then
    -- (else: the profession whose window is open)
    for _, q in ipairs(K.PROFS) do if K.WindowOpenFor and K.WindowOpenFor(q.key) then p = q break end end
  end
  if not p then return end
  local r = K.ReadRecipe(rid, K.Store(p.key), K.WindowOpenFor and K.WindowOpenFor(p.key))
  if r then
    CH.has[p.key] = true
    K.Reindex()
    Print(("%s: new recipe %s added to your list."):format(p.label, r.name))
    K.Changed()
  end
end

function K.ScanModern()
  local T = C_TradeSkillUI
  if not CH or not (T and T.GetAllRecipeIDs and T.GetRecipeInfo and T.GetBaseProfessionInfo) then return false end
  -- (only your own window: not someone's linked one, the guild's, or an NPC's)
  if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return false end
  if T.IsTradeSkillGuild and T.IsTradeSkillGuild() then return false end
  if T.IsNPCCrafting and T.IsNPCCrafting() then return false end
  if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return false end
  local okB, base = pcall(T.GetBaseProfessionInfo)
  if not okB or type(base) ~= "table" then return false end
  local p = K.BYLINE[plain(base.professionID)] or profOfName(base.professionName)
  if not p then return false end
  local rank, max = plain(base.skillLevel), plain(base.maxSkillLevel)
  if rank and rank > 0 then
    CH.ranks[p.key], CH.has[p.key] = rank, true
    CH.maxes = CH.maxes or {}
    CH.maxes[p.key] = max
    if p.key == "cook" then CH.rank, CH.max = rank, max end
  end
  local okR, ids = pcall(T.GetAllRecipeIDs)
  if not okR or type(ids) ~= "table" then return false end
  local store = K.Store(p.key)
  local found = 0
  for _, rid in ipairs(ids) do
    if K.ReadRecipe(rid, store, true) then found = found + 1 end
  end
  if found > 0 then
    if p.key == "cook" then CH.scanned = time() end
    CH.scannedAt = CH.scannedAt or {}
    CH.scannedAt[p.key] = time()
  end
  K.Reindex()
  return true, found, p
end
-- opens a profession's window (from a click only: the game allows it then)
function K.OpenWindow(key)
  local p = K.PROF[key]
  local T = C_TradeSkillUI
  if p and T and T.OpenTradeSkill then
    local ok, res = pcall(T.OpenTradeSkill, p.line)
    if ok and res ~= false then return true end
  end
  return false
end
-- is this profession's own window open (and ready) right now
function K.WindowOpenFor(key)
  local T = C_TradeSkillUI
  if not (T and T.GetBaseProfessionInfo) then return false end
  if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return false end
  if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return false end
  local ok, b = pcall(T.GetBaseProfessionInfo)
  local p = ok and type(b) == "table" and (K.BYLINE[plain(b.professionID)] or profOfName(b.professionName))
  return p and p.key == key or false
end
-- (29 Nov) He: "when I click make it should make it". Makes a recipe count times (from a click only).
-- The game makes items only while that profession's window is open: if it isn't, it's opened and you
-- click again. Returns true, or false and why: "noid", "api", "opening", "mats", or the game's error.
function K.Make(r, key, count)
  local T = C_TradeSkillUI
  if not r then return false, "noid" end
  if not r.recipeID then return false, "noid" end
  if not (T and T.CraftRecipe) then return false, "api" end
  local can = K.CanMake(r)
  if can < 1 then return false, "mats" end
  if not K.WindowOpenFor(key) then
    K.OpenWindow(key)
    return false, "opening"
  end
  count = math.max(1, math.min(count or 1, can))
  local ok, err = pcall(T.CraftRecipe, r.recipeID, count)
  if not ok then return false, tostring(err) end
  return true, count
end
function K.Scan()
  local ok, n, p = K.ScanModern()
  if ok then return ok, n, p end
  return scanWith(TRADE)
end
function K.ScanCraft() return scanWith(CRAFT) end

-- your skills without any window open: the skill list. (29 Nov) The list hides a folded header's
-- skills ("Professions", "Secondary Skills"), which is why learned professions weren't found: folded
-- headers are opened for the look and folded again (like Scrolls does), at most every few seconds.
local readAt = -10
local function readLines(seen)
  local changed = false
  for i = 1, GetNumSkillLines() do
    local name, header, _, rank, _, _, max = GetSkillLineInfo(i)
    local p = not header and profOfName(name)
    if p then
      seen[p.key] = true
      if CH.ranks[p.key] ~= rank or not CH.has[p.key] then changed = true end
      CH.ranks[p.key], CH.has[p.key] = rank, true
      CH.maxes = CH.maxes or {}
      CH.maxes[p.key] = max
      if p.key == "cook" then CH.rank, CH.max = rank, max end
    end
  end
  return changed
end
-- (29 Nov) WoW Forever: GetProfessions() hands the professions you've learned (prof1, prof2, first
-- aid, fishing, cooking), GetProfessionInfo() their name, skill and skill line
local function readProfessions(seen)
  if not (GetProfessions and GetProfessionInfo) then return nil end
  local res = { pcall(GetProfessions) }
  if not res[1] then return nil end
  local changed = false
  for i = 2, 8 do
    local idx = res[i]
    if idx then
      local ok, name, _, rank, max, _, _, line = pcall(GetProfessionInfo, idx)
      local p = ok and (K.BYLINE[plain(line)] or profOfName(name))
      if p then
        seen[p.key] = true
        rank, max = plain(rank), plain(max)
        if not CH.has[p.key] or (rank and CH.ranks[p.key] ~= rank) then changed = true end
        CH.has[p.key] = true
        if rank then
          CH.ranks[p.key] = rank
          CH.maxes = CH.maxes or {}
          CH.maxes[p.key] = max
          if p.key == "cook" then CH.rank, CH.max = rank, max end
        end
      end
    end
  end
  return changed
end
function K.ReadSkill()
  if not CH then return end
  local seen = {}
  local modern = readProfessions(seen)
  if modern ~= nil then
    local changed = modern
    -- (a profession you've dropped; only when the game answered at all, not early in the login)
    if next(seen) then
      for _, p in ipairs(K.PROFS) do
        if CH.has[p.key] and not seen[p.key] then CH.has[p.key], CH.ranks[p.key] = nil, nil changed = true end
      end
    end
    return changed
  end
  if not (GetNumSkillLines and GetSkillLineInfo) then return end
  local changed = readLines(seen)
  local folded = {}
  for i = GetNumSkillLines(), 1, -1 do
    local name, header, expanded = GetSkillLineInfo(i)
    if header and not expanded then folded[#folded + 1] = name end
  end
  local full = #folded == 0 -- (every skill was in sight: a profession not seen is really gone)
  if ExpandSkillHeader and GetTime() - readAt > 3 then
    if #folded > 0 then
      full = true
      readAt = GetTime()
      K.expandedAt = readAt
      local want = {}
      for _, n in ipairs(folded) do want[n] = true end
      for i = GetNumSkillLines(), 1, -1 do
        local name, header, expanded = GetSkillLineInfo(i)
        if header and not expanded and want[name] then ExpandSkillHeader(i) end
      end
      changed = readLines(seen) or changed
      for i = GetNumSkillLines(), 1, -1 do
        local name, header = GetSkillLineInfo(i)
        if header and want[name] and CollapseSkillHeader then CollapseSkillHeader(i) end
      end
    end
  end
  -- (a profession you've dropped: no longer learned)
  for _, p in ipairs(K.PROFS) do
    if full and CH.has[p.key] and not seen[p.key] and GetNumSkillLines() > 0 then
      CH.has[p.key], CH.ranks[p.key] = nil, nil
      changed = true
    end
  end
  return changed
end
-- the professions this character has learned, in the list's order
function K.Learned()
  local out = {}
  for _, p in ipairs(K.PROFS) do if CH and CH.has[p.key] then out[#out + 1] = p end end
  return out
end
-- the spell that opens a profession's window (Mining's is Smelting)
function K.OpenSpell(key)
  if key == "mine" then return (GetSpellInfo and GetSpellInfo(2656)) or "Smelting" end
  local p = K.PROF[key]
  return p and p.label
end

-- a profession's recipes read from its window (name -> recipe)
function K.Store(key)
  if not CH then return {} end
  if key == "cook" then return CH.recipes end
  CH.other[key] = CH.other[key] or {}
  return CH.other[key]
end
-- a recipe of yours by name, any profession (and which one)
function K.FindRecipe(name)
  if not CH or not name then return nil end
  if CH.recipes[name] then return CH.recipes[name], "cook" end
  for key, list in pairs(CH.other) do
    if list[name] then return list[name], key end
  end
end

---------------------------------------------------------------------------
-- What each item is used for, and the mark
---------------------------------------------------------------------------
K.uses = {}     -- item id -> { { prof, recipe, trivial } } from the recipes read (every character)
K.byName = {}   -- part name -> item id
K.dataMat = {}  -- material name -> { list entries } from Cooking's 1-375 list
local markCache = {}

function K.Reindex()
  wipe(K.uses) wipe(K.byName) wipe(K.dataMat) wipe(markCache)
  local function add(key, rname, r)
    for _, rg in ipairs(r.reagents or {}) do
      if rg.id then
        if rg.name then K.byName[rg.name] = rg.id end
        local u = K.uses[rg.id]
        if not u then u = {} K.uses[rg.id] = u end
        local dup = false
        for _, e in ipairs(u) do if e.prof == key and e.recipe == rname then dup = true break end end
        if not dup then u[#u + 1] = { prof = key, recipe = rname, trivial = r.diff == "trivial", diff = r.diff, mine = r.mine } end
      end
    end
  end
  for ck, c in pairs(DB and DB.chars or {}) do
    local mine = c == CH
    for rname, r in pairs(c.recipes or {}) do r.mine = mine add("cook", rname, r) end
    for key, list in pairs(c.other or {}) do
      for rname, r in pairs(list) do r.mine = mine add(key, rname, r) end
    end
  end
  for _, u in pairs(K.uses) do table.sort(u, function(a, b) return a.recipe < b.recipe end) end
  for _, d in ipairs(K.DATA or {}) do
    for _, m in ipairs(d[4]) do
      local l = K.dataMat[m]
      if not l then l = {} K.dataMat[m] = l end
      l[#l + 1] = d
    end
  end
  -- (29 Nov) every profession's materials 1-375 (ProfData.lua): name -> { { prof, lo, hi } }
  wipe(K.matIndex)
  for key, list in pairs(K.MATS or {}) do
    for _, m in ipairs(list) do
      local l = K.matIndex[m[1]]
      if not l then l = {} K.matIndex[m[1]] = l end
      l[#l + 1] = { prof = key, lo = m[2], hi = m[3] }
    end
  end
  if K.RebuildImportant then K.RebuildImportant() end
end
K.matIndex = {}
-- one profession's materials up to 375: { prof, name, lo, hi, grey, have }. (Cooking's come from its
-- recipe list: each material from its first recipe to its last one's grey.)
function K.Materials(key)
  local out = {}
  if not CH or not key then return out end
  local rank = CH.ranks[key] or 0
  local list = K.MATS and K.MATS[key]
  if key == "cook" then
    local span, order = {}, {}
    for _, d in ipairs(K.DATA or {}) do
      for _, m in ipairs(d[4]) do
        local s = span[m]
        if not s then s = { m, d[2], d[3] } span[m] = s order[#order + 1] = s
        else s[2], s[3] = math.min(s[2], d[2]), math.max(s[3], d[3]) end
      end
    end
    list = order
  end
  for _, m in ipairs(list or {}) do
    if m[2] < (K.MAXSKILL or 300) then -- (WoW Forever: up to 300)
    local ok, n = pcall(ns.GetCount, m[1], true)
    out[#out + 1] = { prof = key, name = m[1], lo = m[2], hi = m[3], grey = m[3] <= rank, have = (ok and n) or 0 }
    end
  end
  table.sort(out, function(a, b)
    if a.grey ~= b.grey then return not a.grey end
    if a.prof ~= b.prof then return a.prof < b.prof end
    if a.lo ~= b.lo then return a.lo < b.lo end
    return a.name < b.name
  end)
  return out
end

---------------------------------------------------------------------------
-- (29 Nov) He: "mark items that are red, yellow, green in skill point and have those rules apply only
-- on those items". Which recipe colours count: a material is "still needed" (marked, kept) only for
-- recipes in a colour you ticked. "later": recipes your skill isn't high enough for yet.
---------------------------------------------------------------------------
K.COLORS = {
  { key = "later", name = "Later", color = "|cffff6060", tip = "Recipes your skill isn't high enough for yet (Cooking's list up to 375, and the other professions' materials for later levels)." },
  { key = "optimal", name = "Orange", color = "|cffff8040", tip = "Recipes that always give a skill point." },
  { key = "medium", name = "Yellow", color = "|cffffff00", tip = "Recipes that usually give a skill point." },
  { key = "easy", name = "Green", color = "|cff40bf40", tip = "Recipes that sometimes give a skill point." },
  { key = "trivial", name = "Grey", color = "|cff808080", tip = "Recipes that give no more skill. Ticked: their materials are kept too (and never count as outgrown)." },
}
function K.ColorOn(diff)
  local c = DB and DB.colors
  if not c then return diff ~= "trivial" end
  local v = c[diff or "later"]
  if v == nil then return diff ~= "trivial" end
  return v
end
function K.SetColor(key, on)
  DB.colors = DB.colors or {}
  DB.colors[key] = on and true or false
  K.Changed()
end

---------------------------------------------------------------------------
-- (29 Nov) He: "add an item to always keep track of, have a list with those, my important recipes".
-- Important recipes (yours or from Cooking's list): their materials are always marked and kept,
-- whatever their colour. Tracked items: the same, for one material.
-- CH.important[recipe name] = profession key; CH.tracked[item name] = profession key
---------------------------------------------------------------------------
K.impMats = {} -- material name -> profession key (from the important recipes)
local function rebuildImportant()
  wipe(K.impMats)
  if not CH then return end
  for rname, key in pairs(CH.important or {}) do
    local r = K.FindRecipe(rname)
    for _, rg in ipairs(r and r.reagents or {}) do
      local n = rg.name or (rg.id and nameOf(rg.id))
      if n then K.impMats[n] = K.impMats[n] or key end
    end
    if not r then
      for _, d in ipairs(K.DATA or {}) do
        if d[1] == rname then for _, m in ipairs(d[4]) do K.impMats[m] = K.impMats[m] or key end end
      end
    end
  end
end
K.RebuildImportant = rebuildImportant
function K.IsImportant(rname) return CH and CH.important and CH.important[rname] ~= nil or false end
function K.SetImportant(rname, key, on)
  if not CH or not rname then return end
  CH.important = CH.important or {}
  CH.important[rname] = on and (key or "cook") or nil
  rebuildImportant()
  K.Changed()
end
function K.IsTracked(name) return CH and CH.tracked and name and CH.tracked[name] ~= nil or false end
function K.SetTracked(name, key, on)
  if not CH or not name then return end
  CH.tracked = CH.tracked or {}
  CH.tracked[name] = on and (key or "cook") or nil
  K.Changed()
end
-- the important recipes and tracked items, for the Important list
function K.ImportantList()
  local out = {}
  for rname, key in pairs(CH and CH.important or {}) do
    local r = K.FindRecipe(rname)
    local mats = {}
    if r then
      for _, rg in ipairs(r.reagents or {}) do mats[#mats + 1] = rg.name or (rg.id and nameOf(rg.id)) or "?" end
    else
      for _, d in ipairs(K.DATA or {}) do if d[1] == rname then mats = d[4] end end
    end
    out[#out + 1] = { kind = "recipe", name = rname, prof = key, r = r, mats = mats }
  end
  for iname, key in pairs(CH and CH.tracked or {}) do
    local ok, n = pcall(ns.GetCount, iname, true)
    out[#out + 1] = { kind = "item", name = iname, prof = key, have = (ok and n) or 0 }
  end
  table.sort(out, function(a, b)
    if a.kind ~= b.kind then return a.kind == "recipe" end
    return a.name < b.name
  end)
  return out
end

-- why a ticked profession still needs this item: the profession's key, or nil
-- (false: the game doesn't know the item's name yet, so no answer)
local function neededBy(id, all)
  local name = nameOf(id)
  -- (29 Nov) "Mark for": both (default), "mine" = only your starred recipes and tracked items,
  -- "level" = only recipes in the colours you light
  local markFor = DB and DB.markFor or "both"
  -- tracked items and important recipes' materials: always (unless levelling only)
  if markFor ~= "level" then
    if name and CH.tracked and CH.tracked[name] then return CH.tracked[name] end
    if name and K.impMats[name] then return K.impMats[name] end
  end
  if markFor == "mine" then return nil end
  local found
  for _, p in ipairs(K.PROFS) do
    if K.Has(p.key) then
      local rank = CH.ranks[p.key] or 0
      -- a recipe you (or another character) know, in a colour you ticked
      for _, u in ipairs(K.uses[id] or {}) do
        if u.prof == p.key and (all or not u.mine or K.ColorOn(u.diff)) then found = p.key break end
      end
      -- Cooking's list: a recipe in a colour you ticked (not learned yet: its colour for your skill)
      if not found and p.key == "cook" then
        if not name then return false end -- (the game doesn't know the item yet: no answer, ask again)
        for _, d in ipairs(K.dataMat[name] or {}) do
          local known = CH.recipes[d[1]]
          local diff = known and known.diff or K.DiffAt(d[2], d[3], rank)
          if all or K.ColorOn(diff) then found = "cook" break end
        end
      end
      -- (29 Nov) the other professions' 1-375 lists: the material's colour for your skill
      if not found and p.key ~= "cook" then
        if not name then return false end
        for _, m in ipairs(K.matIndex[name] or {}) do
          if m.prof == p.key and (all or K.ColorOn(K.DiffAt(m.lo, m.hi, rank))) then found = p.key break end
        end
      end
      if found then break end
    end
  end
  return found
end
function K.MarkOf(id)
  if not id or not DB or DB.mark == "off" or not CH then return nil end
  local c = markCache[id]
  if c ~= nil then return c or nil end
  local found = neededBy(id, DB.mark == "all")
  if found == false then return nil end
  markCache[id] = found or false
  return found
end

-- (29 Nov) He: "every item below my profession level: put it on delete, unless it sells at the
-- auction house for more than 5 silver". Outgrown: a material of a profession you've learned whose
-- last recipe is grey for your skill now, that no profession you marked still needs and no pinned
-- recipe uses. Returns the profession's key, or nil.
function K.Outgrown(id)
  if not id or not CH then return nil end
  local need = neededBy(id, false)
  if need ~= nil then return nil end -- (still needed, or name not known yet)
  if K.NeedFor(id) > 0 then return nil end
  local name = nameOf(id)
  if not name then return nil end
  local function learned(key) return K.Has(key) and CH.has[key] and CH.ranks[key] end
  -- (every use must be past: one recipe that isn't grey yet, whatever colours you count, keeps it)
  local prof
  for _, u in ipairs(K.uses[id] or {}) do
    if K.Has(u.prof) then
      if not (u.mine and u.trivial and learned(u.prof)) then return nil end
      prof = prof or u.prof
    end
  end
  for _, m in ipairs(K.matIndex[name] or {}) do
    if K.Has(m.prof) then
      if not (learned(m.prof) and CH.ranks[m.prof] >= m.hi) then return nil end
      prof = prof or m.prof
    end
  end
  local list = K.dataMat[name]
  if list and K.Has("cook") then
    if not learned("cook") then return nil end
    for _, d in ipairs(list) do
      local known = CH.recipes[d[1]]
      if (known and known.diff ~= "trivial") or (not known and d[3] > CH.ranks.cook) then return nil end
    end
    prof = prof or "cook"
  end
  return prof
end
-- its auction house price for one (Haul's price addons), or nil when none is known
function K.AHPrice(id, link)
  local H = ns.Haul
  if not (H and H.AHPrice) then return nil end
  local ok, p = pcall(H.AHPrice, id, link)
  return ok and type(p) == "number" and p > 0 and p or nil
end
-- outgrown and cheap: { id, link, prof, price } for every such stack's item in your bags
function K.OutgrownCheap()
  local out, seen = {}, {}
  local max = DB and DB.outgrownMax
  if not CH or not max or max <= 0 then return out end
  for bag = 0, ns.LAST_BAG or 4 do
    for slot = 1, (ns.GetNumSlots(bag) or 0) do
      local id, _, link = ns.SlotInfo(bag, slot)
      if id and not seen[id] then
        seen[id] = true
        local prof = K.Outgrown(id)
        if prof then
          local price = K.AHPrice(id, link)
          if price and price <= max then out[#out + 1] = { id = id, link = link, prof = prof, price = price } end
        end
      end
    end
  end
  return out
end
-- put them on Clean-up's delete list (never one you took off it again, never one you keep)
function K.SweepOutgrown(quiet)
  local Del, cd = ns.Del, ns.del
  if not (CH and DB.outgrownMax and DB.outgrownMax > 0) then return 0 end
  if not (Del and Del.Add and cd and cd.items) or not (ns.Haul and ns.Haul.AHPrice) then
    if not CH.toldNoHaul then
      CH.toldNoHaul = true
      ns.Print("CraftMats: to put outgrown materials on the delete list, Rucksack needs its Bags and Haul modules on (Settings > Modules): Haul knows the auction prices.")
    end
    return 0
  end
  CH.outgrownAdded = CH.outgrownAdded or {}
  local names = {}
  for _, e in ipairs(K.OutgrownCheap()) do
    local id = e.id
    if not cd.items[id] and not (cd.keep and cd.keep[id]) and not (cd.sell and cd.sell[id]) and not CH.outgrownAdded[id] then
      if Del.Add(id, e.link) then
        CH.outgrownAdded[id] = true
        names[#names + 1] = (e.link or ns.NameOf(id)) .. " (" .. K.PROF[e.prof].label .. ")"
      end
    end
  end
  if #names > 0 and not quiet then
    ns.Print("CraftMats: outgrown and worth " .. K.MoneyText(DB.outgrownMax) .. " or less at the auction house, now on Clean-up's delete list: "
      .. table.concat(names, ", ") .. ". Take one off the list and it isn't put back.")
  end
  return #names
end
function K.MoneyText(c)
  c = c or 0
  if c >= 10000 then return math.floor(c / 10000) .. "g" end
  if c >= 100 then return math.floor(c / 100) .. "s" end
  return c .. "c"
end
-- a material for Cooking (known recipe or the list), for the bag's Cooking group
function K.IsReagent(id)
  if not id then return false end
  for _, u in ipairs(K.uses[id] or {}) do if u.prof == "cook" then return true end end
  local name = nameOf(id)
  return name ~= nil and K.dataMat[name] ~= nil
end
function K.UsesOf(id)
  local out = {}
  for _, u in ipairs(id and K.uses[id] or {}) do if u.prof == "cook" then out[#out + 1] = u.recipe end end
  return #out > 0 and out or nil
end

local function partId(rg) return rg.id or (rg.name and K.byName[rg.name]) end
K.PartId = partId
-- in your bags, and bags + bank
function K.InBags(rg)
  local id = partId(rg)
  if not id then return 0 end
  return ns.GetCount(id) or 0
end
function K.WithBank(rg)
  local id = partId(rg)
  if not id then return 0 end
  local ok, n = pcall(ns.GetCount, id, true)
  return (ok and n) or ns.GetCount(id) or 0
end
-- how many times you can cook it from what's in your bags
function K.CanMake(r)
  if not r or not r.reagents or #r.reagents == 0 then return 0 end
  local best
  for _, rg in ipairs(r.reagents) do
    local n = math.floor(K.InBags(rg) / math.max(1, rg.count or 1))
    if not best or n < best then best = n end
  end
  return best or 0
end

-- this character's recipes of one profession, sorted: orange, yellow, green, grey, then by name.
-- filter: "all", "skill" (still gives skill), "make" (you can make it now), "pinned"
function K.List(filter, key)
  local out = {}
  for name, r in pairs(K.Store(key or "cook")) do
    local ok = true
    if filter == "skill" then ok = K.GivesSkill(r)
    elseif filter == "make" then ok = K.CanMake(r) > 0
    elseif filter == "pinned" then ok = (CH.want[name] or 0) > 0 end
    if ok then out[#out + 1] = r end
  end
  table.sort(out, function(a, b)
    local da, db = K.Diff(a.diff).order, K.Diff(b.diff).order
    if da ~= db then return da < db end
    return a.name < b.name
  end)
  return out
end
-- recipes from the 1-375 list you don't know yet, by skill (those not grey for you first)
function K.ToLearn()
  local out = {}
  local rank = CH and CH.ranks.cook or 0
  for _, d in ipairs(K.DATA or {}) do
    if d[2] < (K.MAXSKILL or 300) and not (CH and CH.recipes[d[1]]) then -- (WoW Forever: up to 300)
      out[#out + 1] = { name = d[1], lo = d[2], hi = d[3], mats = d[4], grey = d[3] <= rank }
    end
  end
  table.sort(out, function(a, b)
    if a.grey ~= b.grey then return not a.grey end
    if a.lo ~= b.lo then return a.lo < b.lo end
    return a.name < b.name
  end)
  return out
end
function K.Count(key)
  local n = 0
  for _ in pairs(K.Store(key or "cook")) do n = n + 1 end
  return n
end

---------------------------------------------------------------------------
-- Pins and the shopping list
---------------------------------------------------------------------------
function K.Wanted(name) return CH and CH.want[name] or 0 end
function K.SetWanted(name, n)
  if not CH or not name then return end
  n = math.max(0, math.min(999, math.floor(n or 0)))
  CH.want[name] = n > 0 and n or nil
  K.Changed()
end
function K.ClearPins()
  if not CH then return end
  wipe(CH.want)
  K.Changed()
end
-- every part the pinned recipes need: { id, name, icon, need, bags, total, missing }, missing first
function K.Shopping()
  local sum, order = {}, {}
  for name, times in pairs(CH and CH.want or {}) do
    local r = K.FindRecipe(name)
    if r and times > 0 then
      for _, rg in ipairs(r.reagents or {}) do
        local key = partId(rg) or rg.name or "?"
        local e = sum[key]
        if not e then
          e = { id = partId(rg), name = rg.name, icon = rg.icon, need = 0, rg = rg }
          sum[key] = e
          order[#order + 1] = e
        end
        e.need = e.need + (rg.count or 1) * times
      end
    end
  end
  for _, e in ipairs(order) do
    e.bags, e.total = K.InBags(e.rg), K.WithBank(e.rg)
    e.missing = math.max(0, e.need - e.total)
  end
  table.sort(order, function(a, b)
    if (a.missing > 0) ~= (b.missing > 0) then return a.missing > 0 end
    return (a.name or "") < (b.name or "")
  end)
  return order
end
-- how many of this item the pinned recipes need
function K.NeedFor(id)
  if not id or not CH then return 0 end
  local need = 0
  for name, times in pairs(CH.want) do
    local r = K.FindRecipe(name)
    for _, rg in ipairs(r and r.reagents or {}) do
      if partId(rg) == id then need = need + (rg.count or 1) * times end
    end
  end
  return need
end

function K.Changed()
  wipe(markCache)
  local B = ns.Bags
  if B and B.Changed then pcall(B.Changed) end
  if ns.Del and ns.Del.Refresh then pcall(ns.Del.Refresh) end
  ns.Changed()
end

---------------------------------------------------------------------------
-- (29 Nov, the rules rebuilt) He: "forget what we done to this addon, rules, I want this: professions that
-- we have to select which recipe I want to mark items of, and also items that can be crafted to create
-- materials needed to craft that recipes, we can select mode leveling, then we can select mode recipe
-- level range from number to number, it makes category in our bag and category disaperes if no
-- materials inside". And "make it for wow forever": skill goes to 300.
-- Each profession has a mode (this character's own):
--   off    nothing marked
--   pick   the recipes you pick (CH.picked[key][recipe name])
--   level  every recipe that still gives you skill (the game's colours: orange, yellow, green)
--   range  every recipe whose skill (from Rucksack's lists) is from..to (CH.range[key] = { lo, hi })
-- A material those recipes need is marked; when it's made by a recipe Rucksack has read (any profession,
-- any character), that recipe's materials are marked too, all the way down.
-- marks: material name -> { prof = badge profession, uses = { "Recipe" or "Recipe (via Part)" } }
---------------------------------------------------------------------------
K.MAXSKILL = 300
local MODES = { off = true, pick = true, level = true, range = true }
local marks, marksBuilt = {}, false
local function dirty() marksBuilt = false end
K.MarksDirty = dirty
function K.Mode(key)
  if not CH then return "off" end
  local m = CH.mode and CH.mode[key]
  if MODES[m] then return m end
  return CH.has[key] and "level" or "off" -- (to start: the professions you have, levelling)
end
function K.SetMode(key, m)
  if not CH or not MODES[m] then return end
  CH.mode = CH.mode or {}
  CH.mode[key] = m
  K.Changed()
end
function K.Range(key)
  local r = CH and CH.range and CH.range[key]
  return (r and r[1]) or 1, (r and r[2]) or K.MAXSKILL
end
function K.SetRange(key, lo, hi)
  if not CH then return end
  lo = math.max(1, math.min(K.MAXSKILL, math.floor(tonumber(lo) or 1)))
  hi = math.max(1, math.min(K.MAXSKILL, math.floor(tonumber(hi) or K.MAXSKILL)))
  if lo > hi then lo, hi = hi, lo end
  CH.range = CH.range or {}
  CH.range[key] = { lo, hi }
  K.Changed()
end
function K.IsPicked(key, rname) return (CH and CH.picked and CH.picked[key] and CH.picked[key][rname]) and true or false end
function K.SetPicked(key, rname, on)
  if not CH or not key or not rname then return end
  CH.picked = CH.picked or {}
  CH.picked[key] = CH.picked[key] or {}
  CH.picked[key][rname] = on and true or nil
  if on and K.Mode(key) ~= "pick" then
    CH.mode = CH.mode or {}
    CH.mode[key] = "pick"
    Print("CraftMats: " .. K.PROF[key].label .. " now marks the recipes you pick.")
  end
  K.Changed()
end
function K.PickedList(key)
  local out = {}
  for rname in pairs(CH and CH.picked and CH.picked[key] or {}) do out[#out + 1] = rname end
  table.sort(out)
  return out
end
-- (the old switch: on = levelling, off = off)
function K.Has(key) return K.Mode(key) ~= "off" end
function K.SetHas(key, on) K.SetMode(key, on and "level" or "off") end

-- a recipe's materials by name: read from a window (this character first, then the others), else
-- Cooking's list. nil when Rucksack doesn't know it.
local function partsOf(key, rname)
  local function fromStore(store)
    local r = store and store[rname]
    if not (r and r.reagents and #r.reagents > 0) then return nil end
    local out = {}
    for _, rg in ipairs(r.reagents) do
      local n = rg.name or nameOf(rg.id)
      if n then out[#out + 1] = n end
    end
    return out
  end
  local mine = fromStore(K.Store(key))
  if mine then return mine end
  for _, c in pairs(DB and DB.chars or {}) do
    local l = fromStore(key == "cook" and c.recipes or (c.other and c.other[key]))
    if l then return l end
  end
  if key == "cook" then
    for _, d in ipairs(K.DATA or {}) do if d[1] == rname then return d[4] end end
  end
end
K.PartsOf = partsOf

local function rebuild()
  wipe(marks)
  if not CH then marksBuilt = true return end
  -- what Rucksack knows is made by a recipe: product name -> { key, recipe }
  local makes = {}
  for _, c in pairs(DB and DB.chars or {}) do
    local function add(key, store)
      for rname, r in pairs(store or {}) do
        local pn = r.product and nameOf(r.product)
        if pn and not makes[pn] then makes[pn] = { key = key, rname = rname } end
      end
    end
    add("cook", c.recipes)
    for key, st in pairs(c.other or {}) do add(key, st) end
  end
  local function mark(mname, badge, use)
    local e = marks[mname]
    if not e then e = { prof = badge, uses = {}, seen = {} } marks[mname] = e end
    if use and not e.seen[use] then e.seen[use] = true e.uses[#e.uses + 1] = use end
  end
  local function addRecipe(key, rname, badge, top, via, depth, seen)
    local parts = partsOf(key, rname)
    if not parts then return end
    for _, mname in ipairs(parts) do
      mark(mname, badge, via and (top .. " (via " .. via .. ")") or top)
      local m = makes[mname]
      if m and depth < 4 and not seen[mname] then
        seen[mname] = true
        addRecipe(m.key, m.rname, badge, top, mname, depth + 1, seen)
      end
    end
  end
  local function count(key, rname) addRecipe(key, rname, key, rname, nil, 0, {}) end
  for _, p in ipairs(K.PROFS) do
    local key, mode = p.key, K.Mode(p.key)
    local rank = CH.ranks[key] or 0
    if mode == "pick" then
      for rname in pairs(CH.picked and CH.picked[key] or {}) do count(key, rname) end
    elseif mode == "level" then
      local store, any = K.Store(key), false
      for rname, r in pairs(store) do
        any = true
        if K.GivesSkill(r) then count(key, rname) end
      end
      if key == "cook" then
        -- recipes from the list you don't know yet that would give you skill now
        for _, d in ipairs(K.DATA or {}) do
          if d[2] < K.MAXSKILL and not store[d[1]] then
            local diff = K.DiffAt(d[2], math.min(d[3], K.MAXSKILL), rank)
            if diff and diff ~= "trivial" then count(key, d[1]) end
          end
        end
      elseif not any then
        -- no recipe read yet: the materials list (skill it's used from .. to)
        for _, m in ipairs(K.MATS and K.MATS[key] or {}) do
          if m[2] < K.MAXSKILL and rank >= m[2] and rank < math.min(m[3], K.MAXSKILL) then
            mark(m[1], key, p.label .. " " .. m[2] .. "-" .. math.min(m[3], K.MAXSKILL))
          end
        end
      end
    elseif mode == "range" then
      local lo, hi = K.Range(key)
      if key == "cook" then
        for _, d in ipairs(K.DATA or {}) do
          if d[2] >= lo and d[2] <= hi and d[2] < K.MAXSKILL then count(key, d[1]) end
        end
      else
        for _, m in ipairs(K.MATS and K.MATS[key] or {}) do
          if m[2] < K.MAXSKILL and m[2] <= hi and math.min(m[3], K.MAXSKILL) > lo then
            mark(m[1], key, p.label .. " " .. m[2] .. "-" .. math.min(m[3], K.MAXSKILL))
            local mk = makes[m[1]]
            if mk then addRecipe(mk.key, mk.rname, key, p.label .. " " .. m[2] .. "-" .. math.min(m[3], K.MAXSKILL), m[1], 1, {}) end
          end
        end
      end
    end
  end
  for _, e in pairs(marks) do e.seen = nil table.sort(e.uses) end
  marksBuilt = true
end
function K.MarkInfo(id)
  if not id or not CH then return nil end
  if not marksBuilt then rebuild() end
  local n = nameOf(id)
  return n and marks[n] or nil
end
function K.MarkOf(id)
  local e = K.MarkInfo(id)
  return e and e.prof or nil
end
-- (30 Nov) he: "no recipes, I just want to show materials": what a profession's choice marks, sorted by name
function K.MarkList(key)
  if not marksBuilt then rebuild() end
  local out = {}
  for name, e in pairs(marks) do
    if e.prof == key then out[#out + 1] = { name = name, uses = e.uses } end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end
-- (every change of recipes, skills or choices: built again when next asked)
do
  local changed, reindex = K.Changed, K.Reindex
  function K.Changed(...) dirty() return changed(...) end
  function K.Reindex(...) dirty() return reindex(...) end
  local f = CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "GET_ITEM_INFO_RECEIVED")
  f:SetScript("OnEvent", dirty)
end

---------------------------------------------------------------------------
-- Rucksack: Clean-up and selling keep marked items, deleting one by hand warns you
---------------------------------------------------------------------------
local function keeper(id)
  if not DB or DB.keep == "off" then return false end
  if K.NeedFor(id) > 0 then return true end
  if DB.keep == "pinned" then return false end
  return K.MarkOf(id) ~= nil
end
-- (29 Nov) he: "materials can be sold, as well even marked": the keeper is no longer registered, so
-- Clean-up and selling treat materials like anything else (the badge and tooltip only inform)
K.Keeper = keeper
table.insert(ns.uses, function(id)
  local key = K.MarkOf(id)
  if not key then return end
  return K.PROF[key].label .. ": your profession still needs it"
end)

---------------------------------------------------------------------------
-- The bag: a profession's icon on items it still needs (Rucksack_Bags calls this for every slot)
---------------------------------------------------------------------------
function ns.ProfMark(b, d, e)
  local key = e and not e.empty and e.id and K.MarkOf(e.id)
  if not key then
    if d.prof then d.prof:Hide() d.profBg:Hide() end
    if d.profMoved then -- (the button is reused: the quest badge and the coin go back to the corner)
      d.profMoved = nil
      if d.needed then d.needed:ClearAllPoints() d.needed:SetPoint("TOPRIGHT", -1, -1) end
      if d.coin then d.coin:ClearAllPoints() d.coin:SetPoint("TOPRIGHT", -2, -2) end
    end
    return
  end
  if not d.prof then
    -- (29 Nov) his round badges: the badge is the whole mark (profBg only places it now)
    d.profBg = b:CreateTexture(nil, "OVERLAY", nil, 5)
    d.profBg:SetSize(13, 13)
    d.profBg:SetColorTexture(0, 0, 0, 0)
    d.prof = b:CreateTexture(nil, "OVERLAY", nil, 6)
    d.prof:SetSize(13, 13)
    d.prof:SetPoint("CENTER", d.profBg, "CENTER")
  end
  d.prof:SetTexture(K.PROF[key].badge or K.PROF[key].icon)
  -- (29 Nov) he: "put icons side by side on top", then "single icon on top right side": the profession
  -- badge has the top right corner; a quest badge or a coin moves just left of it (put back below)
  d.profBg:ClearAllPoints()
  d.profBg:SetPoint("TOPRIGHT", -1, -1)
  if d.needed then d.needed:ClearAllPoints() d.needed:SetPoint("TOPRIGHT", -15, -1) end
  if d.coin then d.coin:ClearAllPoints() d.coin:SetPoint("TOPRIGHT", -16, -2) end
  d.profMoved = true
  d.profBg:Show()
  d.prof:Show()
end

---------------------------------------------------------------------------
-- The item tooltip
---------------------------------------------------------------------------
local function rangeText(d, rank)
  local diff = K.DiffAt(d[2], d[3], rank)
  local col = diff and K.Diff(diff).color or "|cffff6060"
  return col .. d[1] .. "|r |cff999999(" .. d[2] .. "-" .. d[3] .. ")|r"
end
local function addTip(tt, id)
  if not DB or DB.tip == false or not id or not tt or not CH then return end
  local added = false
  -- (29 Nov, rebuilt) the recipes in your choice that need it (and through which crafted part)
  local e = K.MarkInfo(id)
  if e then
    local p = K.PROF[e.prof]
    local l = {}
    for i = 1, math.min(12, #e.uses) do l[i] = e.uses[i] end
    tt:AddLine("|T" .. (p.badge or p.icon) .. ":0|t CraftMats, " .. p.label .. ": " .. table.concat(l, ", ")
      .. (#e.uses > 12 and (" |cff999999+" .. (#e.uses - 12) .. " more|r") or ""), 1, 0.6, 0.25, true)
    added = true
  end
  if added then tt:Show() end
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
    if tt == GameTooltip or tt == ItemRefTooltip then addTip(tt, data and data.id) end
  end)
else
  for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
    if tt and tt.HookScript then
      tt:HookScript("OnTooltipSetItem", function(self)
        local _, link = self:GetItem()
        addTip(self, idOf(link))
      end)
    end
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local queued = {}
local function queueScan(craft)
  local k = craft and "craft" or "trade"
  if queued[k] then return end
  queued[k] = true
  C_Timer.After(0.3, function()
    queued[k] = false
    local ok, n, p = (craft and K.ScanCraft or K.Scan)()
    if ok and p then
      CH.toldScanP = CH.toldScanP or {}
      if n and n > 0 and not CH.toldScanP[p.key] then
        CH.toldScanP[p.key] = true
        Print(("%s: read your %d recipes and what they need (/ruck, CraftMats)."):format(p.label, n))
      end
      K.Changed()
      K.QueueSweep(1)
    end
  end)
end

-- (29 Nov) outgrown cheap materials go on Clean-up's delete list: a few seconds after your bags or
-- skills change, never in a fight
local sweepQueued = false
function K.QueueSweep(delay)
  if sweepQueued then return end
  sweepQueued = true
  C_Timer.After(delay or 3, function()
    sweepQueued = false
    if InCombatLockdown() then K.QueueSweep(5) return end
    -- (29 Nov: Delete outgrown removed, he: "remove ... delete outgrown")
  end)
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, e, a1)
  if e == "NEW_RECIPE_LEARNED" then
    -- (a moment later: the game fills in the recipe's details first)
    C_Timer.After(0.5, function() pcall(K.LearnRecipe, a1) end)
    return
  end
  if e == "BAG_UPDATE_DELAYED" or e == "SKILL_LINES_CHANGED" or e == "CHAT_MSG_SKILL" then K.QueueSweep() end
  if e == "TRADE_SKILL_SHOW" or e == "TRADE_SKILL_UPDATE" or e == "TRADE_SKILL_LIST_UPDATE" or e == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
    queueScan(false)
  elseif e == "SKILL_LINE_SPECS_RANKS_CHANGED" or e == "CHAT_MSG_SKILL" or e == "LEARNED_SPELL_IN_TAB" or e == "SPELLS_CHANGED" then
    if K.ReadSkill() then K.Changed() end
  elseif e == "CRAFT_SHOW" or e == "CRAFT_UPDATE" then
    queueScan(true)
  elseif e == "SKILL_LINES_CHANGED" then
    -- (our own peek at folded headers fires this too: ignore those)
    if K.expandedAt and GetTime() - K.expandedAt < 1 then return end
    if K.ReadSkill() then K.Changed() else ns.Changed() end
  elseif e == "BAG_UPDATE_DELAYED" then
    ns.Changed()
  elseif e == "GET_ITEM_INFO_RECEIVED" then
    wipe(markCache) -- (an item's name came in: it can be marked now)
  end
end)

ns.Module("cook", (...), function()
  RucksackCookDB = RucksackCookDB or {}
  DB = RucksackCookDB
  K.db = DB
  DB.chars = DB.chars or {}
  if DB.tip == nil then DB.tip = true end
  -- (29 Nov) keep what your professions still need, not only the pinned recipes' parts
  if DB.keepV ~= 2 then DB.keep, DB.keepV = "marked", 2 end
  DB.mark = DB.mark or "useful"
  if DB.outgrownMax == nil then DB.outgrownMax = 0 end -- (0 = off; 29 Nov: off to start, he picks it himself. Was 5 silver)
  DB.pinAmount = DB.pinAmount or 1
  DB.filter = DB.filter or "all"
  setChar()
  K.Reindex()
end)
table.insert(ns.onLogin, function()
  setChar()
  K.ReadSkill()
  K.Reindex()
  for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "CRAFT_SHOW", "CRAFT_UPDATE", "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "CHAT_MSG_SKILL", "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED",
    "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED" }) do
    pcall(ev.RegisterEvent, ev, e)
  end
  -- once per character: you cook, but Rucksack hasn't seen your recipes yet
  if CH and CH.has.cook and K.Count() == 0 and not CH.toldOpen then
    CH.toldOpen = true
    Print("CraftMats: open your Cooking window once, so Rucksack learns the recipes you know.")
  end
  if K.IsCookingOpen() then queueScan(false) end
  -- (newer clients answer GetProfessions a moment after login)
  C_Timer.After(3, function() if K.ReadSkill() then K.Changed() end end)
  K.QueueSweep(8) -- (after the price addons have loaded their prices)
  K.Changed()
end)
