-- Rucksack / Quests (5 Dec): clean up the quest log.
-- He: "Find a addon for canceling quests and implement it, and we will add it to rucksack as module, a
-- button to open it, and then we can select for example gray quests then it will write how many, and on
-- left side will be written location then quests under and list like that, we can checkmark which one we
-- want to select, filter green and gray, we can set either one or both, then click select all or manualy
-- check, then delete, and with delete it will say deleting this quests will destroy and list of items
-- that will be destroyed".
-- Built on what CancelGreyQuests does (the one he has installed): select the quest, SetAbandonQuest,
-- AbandonQuest, with the modern C_QuestLog calls when there are some and the old ones otherwise. What
-- an abandon destroys comes from the game itself (GetAbandonQuestItems, the list its own abandon
-- window shows), and from the quest's item objectives when the game doesn't say.
local ns = Rucksack
if not ns or not ns.Module then return end
local Print = ns.Print

local Q = {}
ns.Quests = Q
Q.ticked = {} -- questID -> true (not saved: a fresh pick every time)

local CQ = C_QuestLog
local modern = CQ and CQ.GetNumQuestLogEntries and CQ.GetInfo and CQ.SetSelectedQuest and CQ.SetAbandonQuest and CQ.AbandonQuest and true

---------------------------------------------------------------------------
-- Grey, green, yellow, orange, red: the way the game colours quests (Classic rules)
---------------------------------------------------------------------------
local function greenRange()
  if GetQuestGreenRange then
    local ok, v = pcall(GetQuestGreenRange)
    if ok and type(v) == "number" then return v end
  end
  local l = UnitLevel("player") or 1
  if l <= 5 then return 5 elseif l <= 39 then return math.floor(l / 10) + 5 elseif l <= 59 then return math.floor(l / 5) + 1 end
  return 9
end
function Q.ColorOf(level, questID)
  local pl = UnitLevel("player") or 1
  if not level or level <= 0 then level = pl end
  if CQ and CQ.IsQuestTrivial and questID then
    local ok, t = pcall(CQ.IsQuestTrivial, questID)
    if ok and t then return "grey" end
  end
  local d = level - pl
  if d >= 5 then return "red" elseif d >= 3 then return "orange" elseif d >= -2 then return "yellow"
  elseif -d <= greenRange() then return "green" end
  return "grey"
end
Q.COLORS = { grey = "|cff9d9d9d", green = "|cff40c040", yellow = "|cffffff00", orange = "|cffff8040", red = "|cffff2020" }

---------------------------------------------------------------------------
-- Reading the quest log. Zones you folded up in the quest log are opened while it's read and folded
-- again right after, so their quests are listed too.
---------------------------------------------------------------------------
local function numEntries()
  if modern then return CQ.GetNumQuestLogEntries() or 0 end
  return GetNumQuestLogEntries and (GetNumQuestLogEntries()) or 0
end
local function entry(i)
  if modern then
    local info = CQ.GetInfo(i)
    if not info then return nil end
    return { header = info.isHeader, collapsed = info.isCollapsed, title = info.title, level = info.level,
      id = info.questID, complete = info.isComplete, hidden = info.isHidden }
  end
  local title, level, _, isHeader, isCollapsed, isComplete, _, questID = GetQuestLogTitle(i)
  if not title then return nil end
  return { header = isHeader, collapsed = isCollapsed, title = title, level = level, id = questID, complete = isComplete }
end
local function expand(i) if ExpandQuestHeader then pcall(ExpandQuestHeader, i) elseif CQ and CQ.Expand then pcall(CQ.Expand, i) end end
local function collapse(i) if CollapseQuestHeader then pcall(CollapseQuestHeader, i) elseif CQ and CQ.Collapse then pcall(CQ.Collapse, i) end end

Q.quietUntil = 0 -- (our own folding and unfolding fires QUEST_LOG_UPDATE: the page doesn't re-read for that)
-- runs fn() with every zone unfolded; folds back the ones that were folded
local function withAllOpen(fn)
  local folded, idx = {}, {}
  for i = 1, numEntries() do
    local e = entry(i)
    if e and e.header and e.collapsed then folded[e.title] = true idx[#idx + 1] = i end
  end
  if #idx > 0 then
    Q.quietUntil = GetTime() + 1
    for k = #idx, 1, -1 do expand(idx[k]) end -- (bottom up: opening one doesn't move the ones above)
  end
  local ok, r = pcall(fn)
  if #idx > 0 then
    for i = numEntries(), 1, -1 do
      local e = entry(i)
      if e and e.header and folded[e.title] then collapse(i) end
    end
  end
  if not ok then error(r) end
  return r
end

-- every quest: { id, index, title, level, zone, color, complete }; zones in quest log order
function Q.Read()
  return withAllOpen(function()
    local list, zones, byZone = {}, {}, {}
    local zone = "Other"
    for i = 1, numEntries() do
      local e = entry(i)
      if e and e.header then
        zone = e.title or "Other"
      elseif e and e.id and e.id > 0 and not e.hidden then
        local q = { id = e.id, index = i, title = e.title or ("Quest " .. e.id), level = e.level or 0, zone = zone,
          color = Q.ColorOf(e.level, e.id), complete = e.complete == 1 or e.complete == true }
        list[#list + 1] = q
        if not byZone[zone] then byZone[zone] = {} zones[#zones + 1] = zone end
        table.insert(byZone[zone], q)
      end
    end
    return { list = list, zones = zones, byZone = byZone }
  end)
end

-- how many grey and green quests you have
function Q.Counts(log)
  log = log or Q.Read()
  local n = { grey = 0, green = 0, all = #log.list }
  for _, q in ipairs(log.list) do if n[q.color] then n[q.color] = n[q.color] + 1 end end
  return n
end

-- the filter: grey, green, either or both (neither: every quest)
function Q.Shows(q)
  local s = Q.db and Q.db.show or {}
  if not s.grey and not s.green then return true end
  return (s.grey and q.color == "grey") or (s.green and q.color == "green") or false
end

---------------------------------------------------------------------------
-- What abandoning destroys
---------------------------------------------------------------------------
local function selectQuest(q)
  if modern then CQ.SetSelectedQuest(q.id) elseif SelectQuestLogEntry then SelectQuestLogEntry(q.index) end
end
local function setAbandon()
  if modern then CQ.SetAbandonQuest() elseif SetAbandonQuest then SetAbandonQuest() end
end
local function selected()
  if modern then return CQ.GetSelectedQuest and CQ.GetSelectedQuest() end
  return GetQuestLogSelection and GetQuestLogSelection()
end
local function reselect(prev)
  if not prev or prev == 0 then return end
  if modern then pcall(CQ.SetSelectedQuest, prev) elseif SelectQuestLogEntry then pcall(SelectQuestLogEntry, prev) end
end

local function itemName(id)
  local n = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (ns.NameOf and ns.NameOf(id))
  return n or ("item " .. id)
end
-- the quest items in your bags named in a quest's objectives ("Wolf Fang: 3/8")
local function objectiveItems(q)
  local names = {}
  if CQ and CQ.GetQuestObjectives then
    local ok, objs = pcall(CQ.GetQuestObjectives, q.id)
    if ok and type(objs) == "table" then
      for _, o in ipairs(objs) do
        if o.type == "item" and o.text then names[#names + 1] = (o.text:match("^(.-):") or o.text) end
      end
    end
  elseif GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
    for k = 1, (GetNumQuestLeaderBoards(q.index) or 0) do
      local text, kind = GetQuestLogLeaderBoard(k, q.index)
      if kind == "item" and text then names[#names + 1] = (text:match("^(.-):") or text) end
    end
  end
  local out = {}
  if #names == 0 then return out end
  local want = {}
  for _, n in ipairs(names) do want[n] = true end
  local seen = {}
  for bag = 0, (ns.NUM_BAGS or 4) do
    for slot = 1, (ns.GetNumSlots and ns.GetNumSlots(bag) or 0) do
      local id = ns.SlotInfo and ns.SlotInfo(bag, slot)
      if id and not seen[id] then
        seen[id] = true
        local name, _, _, _, _, _, _, _, _, _, _, classID = ns.GetInfo(id)
        if name and want[name] and classID == 12 then out[#out + 1] = id end -- (quest items only: cloth and the like stay)
      end
    end
  end
  return out
end

-- where an item sits in your bags (the first slot): for the bag's own tooltip
local function findInBags(id, name)
  for bag = 0, (ns.NUM_BAGS or 4) do
    for slot = 1, (ns.GetNumSlots and ns.GetNumSlots(bag) or 0) do
      local sid = ns.SlotInfo and ns.SlotInfo(bag, slot)
      if sid and ((id and sid == id) or (not id and name and ns.NameOf(sid) == name)) then return sid, bag, slot end
    end
  end
end

-- the items one quest takes with it: { { id, name, count, bag, slot }, ... } (id is nil when the game only
-- gave a name that isn't in your bags)
function Q.ItemsOf(q)
  local out = {}
  local prev = selected()
  selectQuest(q)
  setAbandon()
  local f = (CQ and CQ.GetAbandonQuestItems) or GetAbandonQuestItems
  local r
  if f then local ok, v = pcall(f) if ok then r = v end end
  reselect(prev)
  local ids, names = {}, {}
  if type(r) == "table" then
    for _, id in ipairs(r) do if type(id) == "number" then ids[#ids + 1] = id end end
  elseif type(r) == "string" and r ~= "" then
    for n in (r .. ","):gmatch("%s*(.-)%s*,") do if n ~= "" then names[#names + 1] = n end end
  end
  if #ids == 0 and #names == 0 and not f then ids = objectiveItems(q) end
  for _, id in ipairs(ids) do
    local _, bag, slot = findInBags(id)
    out[#out + 1] = { id = id, name = itemName(id), count = GetItemCount and GetItemCount(id) or 0, bag = bag, slot = slot }
  end
  for _, n in ipairs(names) do
    local id, bag, slot = findInBags(nil, n)
    out[#out + 1] = { id = id, name = n, count = id and GetItemCount and GetItemCount(id) or 0, bag = bag, slot = slot }
  end
  return out
end

---------------------------------------------------------------------------
-- Abandon
---------------------------------------------------------------------------
-- the ticked quests that are still in your log and shown by the filter
function Q.TickedList(log)
  log = log or Q.Read()
  local out = {}
  for _, q in ipairs(log.list) do if Q.ticked[q.id] and Q.Shows(q) then out[#out + 1] = q end end
  return out
end

function Q.Abandon(list)
  if not modern and not (SelectQuestLogEntry and SetAbandonQuest and AbandonQuest) then
    Print("this game can't abandon quests from an addon.")
    return 0
  end
  local want = {}
  for _, q in ipairs(list) do want[q.id] = true end
  local done = 0
  withAllOpen(function()
    local prev = selected()
    if modern then
      for _, q in ipairs(list) do
        CQ.SetSelectedQuest(q.id)
        CQ.SetAbandonQuest()
        CQ.AbandonQuest()
        done = done + 1
      end
    else
      for i = numEntries(), 1, -1 do -- (bottom up: removing one doesn't move the ones above)
        local e = entry(i)
        if e and not e.header and e.id and want[e.id] then
          SelectQuestLogEntry(i)
          SetAbandonQuest()
          AbandonQuest()
          done = done + 1
        end
      end
    end
    if not modern then prev = nil end -- (the old way's numbers changed; leave the selection to the game)
    reselect(prev)
  end)
  for _, q in ipairs(list) do Q.ticked[q.id] = nil end
  Print(("abandoned %d quest%s."):format(done, done == 1 and "" or "s"))
  return done
end

---------------------------------------------------------------------------
-- Saved settings, events
---------------------------------------------------------------------------
-- (its saved settings are in once the game has loaded this module)
ns.Module("quests", (...), function()
  RucksackQuestsDB = RucksackQuestsDB or {}
  Q.db = RucksackQuestsDB
  Q.db.show = Q.db.show or { grey = true, green = false }
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:SetScript("OnEvent", function()
  if GetTime() < Q.quietUntil then return end
  if Q.OnChange then Q.OnChange() end
end)
