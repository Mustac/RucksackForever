-- Rucksack / Search (7 Dec): a search box at the top of the window for every setting.
-- He: "have a search inside the settings somewhere on the top so we can search all settings inside
-- rucksack". Every setting with a name and a hover text is in ns.SEARCH (filled by UI.lua's tip,
-- HoverLabel and Check, which the modules' pages use too). Typing lists the matches as
-- "Page > Setting"; clicking one (or Enter for the first) opens that page and flashes the setting.
-- The Guide's sections are searched too.
local ADDON, ns = ...
local f = RucksackFrame
if not f or not ns.UI then return end
local UI = ns.UI

local MAXR = 10
local NAMES = { general = "Settings", home = "Home", guide = "Guide" }
local SKIP = { food = true, delItem = true, missing = true }

local function plain(s)
  return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("\n", " "))
end
local function pageName(key)
  if NAMES[key] then return NAMES[key] end
  for _, r in ipairs(UI.sideRows or {}) do if r.tool and r.tool.key == key then return r.tool.name end end
  for _, m in ipairs(ns.MODULES or {}) do if m.key == key then return m.name end end
  return key
end

-- which page a widget sits on (its parents, up to the page)
local function pageOf(frame, byFrame)
  local fr, n = frame, 0
  while fr and n < 14 do
    if byFrame[fr] then return byFrame[fr] end
    fr = fr.GetParent and fr:GetParent()
    n = n + 1
  end
end

-- the matches: settings first (name matches before text matches), then the Guide
function ns.SearchSettings(query)
  local q = plain(query):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if #q < 2 then return {} end
  local byFrame = {}
  for k, p in pairs(UI.pages) do if not SKIP[k] then byFrame[p] = k end end
  local hits, seen = {}, {}
  for frame, e in pairs(ns.SEARCH or {}) do
    local key = pageOf(frame, byFrame)
    if key and frame.IsShown and frame:IsShown() then
      local title, text = plain(e.title), plain(e.text)
      local inTitle = title:lower():find(q, 1, true)
      local inText = not inTitle and text:lower():find(q, 1, true)
      local id = key .. "|" .. title
      if (inTitle or inText) and title ~= "" and not seen[id] then
        seen[id] = true
        hits[#hits + 1] = { key = key, frame = frame, label = pageName(key) .. "  >  " .. title, text = text,
          rank = inTitle and 1 or 2, sort = pageName(key) .. title }
      end
    end
  end
  for _, s in ipairs(ns.GUIDE or {}) do
    local title, text = plain(s.title), plain(s.text)
    local inTitle = title:lower():find(q, 1, true)
    if inTitle or text:lower():find(q, 1, true) then
      hits[#hits + 1] = { guide = s.key, label = "Guide  >  " .. (title:match("^(.-)%s+[·%-]") or title), text = text:sub(1, 200),
        rank = 3, sort = title }
    end
  end
  table.sort(hits, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.sort < b.sort
  end)
  return hits
end

---------------------------------------------------------------------------
-- The box, top left of the window
---------------------------------------------------------------------------
local box = CreateFrame("EditBox", "RucksackSearchBox", f, "InputBoxTemplate")
box:SetSize(200, 20)
box:SetPoint("TOPLEFT", 30, -17)
box:SetAutoFocus(false)
box:SetMaxLetters(40)
box:SetFontObject("ChatFontNormal")
local hint = box:CreateFontString(nil, "ARTWORK", "GameFontDisable")
hint:SetPoint("LEFT", 2, 0)
hint:SetText("Search settings")
local mag = box:CreateTexture(nil, "OVERLAY")
mag:SetSize(14, 14)
mag:SetPoint("RIGHT", -4, 0)
mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
mag:SetVertexColor(0.7, 0.7, 0.7)
UI.tip(box, "Search settings", "Type a word (sell, potion, sort, bank...) to find every setting about it, on every page. Click a result to go there. Enter opens the first one, Escape clears.")
ns.SEARCH[box] = nil -- (the box itself isn't a setting)

-- the results, under the box
local list = CreateFrame("Frame", nil, f, ns.BACKDROP_TMPL)
list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -2)
list:SetWidth(380)
list:SetFrameStrata("DIALOG")
if list.SetBackdrop then
  list:SetBackdrop(ns.SLOT_BACKDROP)
  list:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
  list:SetBackdropBorderColor(0.8, 0.65, 0.2)
end
list:Hide()
local rows = {}
local results = {}

-- the gold frame that shows where the setting is
local flash = CreateFrame("Frame", nil, f, ns.BACKDROP_TMPL)
flash:SetFrameStrata("DIALOG")
if flash.SetBackdrop then
  flash:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
  flash:SetBackdropBorderColor(1, 0.82, 0, 1)
end
flash:Hide()
flash:SetScript("OnUpdate", function(self, el)
  self.t = (self.t or 0) + el
  self:SetAlpha(0.55 + 0.45 * math.abs(math.sin(self.t * 5)))
  if self.t > 2.6 then self:Hide() end
end)
local function show(frame)
  if not frame then return end
  flash:ClearAllPoints()
  flash:SetPoint("TOPLEFT", frame, "TOPLEFT", -4, 4)
  -- (a tick box: take its label in too)
  local w = frame.label and frame.label.GetStringWidth and frame.label:GetStringWidth()
  flash:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", (w and frame:GetObjectType() == "CheckButton") and (w + 8) or 4, -4)
  flash.t = 0
  flash:Show()
end

local function go(r)
  if not r then return end
  list:Hide()
  box:ClearFocus()
  if r.guide then Rucksack_Open("guide", r.guide) return end
  Rucksack_Open(r.key)
  C_Timer.After(0.05, function() show(r.frame) end)
end

local function row(i)
  if rows[i] then return rows[i] end
  local b = CreateFrame("Button", nil, list)
  b:SetHeight(20)
  b:SetPoint("TOPLEFT", 6, -5 - (i - 1) * 20)
  b:SetPoint("RIGHT", -6, 0)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.82, 0, 0.15)
  b.text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  b.text:SetPoint("LEFT", 4, 0)
  b.text:SetPoint("RIGHT", -4, 0)
  b.text:SetJustifyH("LEFT")
  b.text:SetWordWrap(false)
  b:SetScript("OnClick", function(self) go(self.r) end)
  b:SetScript("OnEnter", function(self)
    if not self.r or not self.r.text or self.r.text == "" then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine((self.r.label:gsub("^.-  >  ", "")))
    GameTooltip:AddLine(self.r.text, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = b
  return b
end

local function update()
  local text = box:GetText() or ""
  hint:SetShown(text == "" and not box:HasFocus())
  results = ns.SearchSettings(text)
  if #plain(text) < 2 then list:Hide() return end
  local n = math.min(#results, MAXR)
  for i = 1, n do
    local b = row(i)
    b.r = results[i]
    local label = results[i].label
    b.text:SetText((label:gsub("^(.-)  >  ", "|cff999999%1  >|r  ")))
    b:Show()
  end
  for i = n + 1, #rows do rows[i]:Hide() end
  if n == 0 then
    local b = row(1)
    b.r = nil
    b.text:SetText("|cff999999Nothing found.|r")
    b:Show()
    n = 1
  end
  list:SetHeight(10 + n * 20 + ((#results > MAXR) and 16 or 0))
  if not list.more then
    list.more = list:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    list.more:SetPoint("BOTTOMLEFT", 10, 5)
  end
  list.more:SetText(#results > MAXR and ("... and " .. (#results - MAXR) .. " more: type a bit more") or "")
  list:Show()
end
box:SetScript("OnTextChanged", update)
box:SetScript("OnEditFocusGained", function() hint:Hide() if (box:GetText() or "") ~= "" then update() end end)
box:SetScript("OnEditFocusLost", function()
  hint:SetShown((box:GetText() or "") == "")
  -- (a click on a result lands after the focus goes: hide a moment later)
  C_Timer.After(0.2, function() if not box:HasFocus() then list:Hide() end end)
end)
box:SetScript("OnEnterPressed", function() go(results[1]) end)
box:SetScript("OnEscapePressed", function() box:SetText("") box:ClearFocus() list:Hide() end)
f:HookScript("OnHide", function() list:Hide() flash:Hide() end)
ns.SearchBox = box
