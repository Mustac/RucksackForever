-- Rucksack / Bags: Rucksack Delivery (22 Dec, a friend's idea; his "click a send automatic mail icon and then
-- bag appears, we write to who and then we can place stuff inside ... and we can click send button on that
-- post bag to send mail to that person, Rucksack delivery").
-- A small post bag beside the bag: a name, and the stacks that go to them. The items stay in your real bags
-- (a small letter on the icon) and are never sold, thrown away or banked while they wait. At a mailbox, Send
-- mails them, 12 to a letter, one letter after the other. Never gold, never COD.
-- What's waiting is kept per character by the item's own GUID (ns.LockKey), so moving it changes nothing:
-- RucksackCharDB.mail = { to = "Name", n = 3, items = { [key] = { id = itemID, t = order } } }
-- Sending: SendMail may need a real click on some clients. If the game blocks a letter, Rucksack remembers it
-- (B.db.mailByClick) and every letter then waits for its own click on Send.
local ns = Rucksack
if not ns or not ns.Bags or not ns.Bags.MAIN then return end
local B = ns.Bags
local Print = ns.Print
local C = C_Container
local f = B.MAIN.frame
local M = {}
B.Mail = M

local PER_LETTER = ATTACHMENTS_MAX_SEND or 12
local POSTAGE = 30 -- copper for each item in a letter (only for the "about" line; the game says the real price)
local MAXNAMES = 8

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function money(c) return ns.Sell and ns.Sell.Money and ns.Sell.Money(c) or (GetCoinTextureString and GetCoinTextureString(c)) or tostring(c) end
local function stacks(n) return n .. (n == 1 and " stack" or " stacks") end
local function shown(id, link) return link or ns.NameOf(id) or "That item" end

---------------------------------------------------------------------------
-- What's waiting
---------------------------------------------------------------------------
local function rec(make)
  local c = ns.char
  if not c then return nil end
  if not c.mail and make then c.mail = {} end
  if c.mail and make then c.mail.items = c.mail.items or {} end
  return c.mail
end
local function any() local m = rec() return m and m.items and next(m.items) ~= nil or false end
-- is this stack waiting to be mailed?
function M.Slot(bag, slot, id)
  if not bag or not slot or not any() then return false end
  local key = ns.LockKey(bag, slot)
  local r = key and rec().items[key]
  if not r then return false end
  if id == nil then id = ns.SlotInfo(bag, slot) end
  return r.id == id
end
function B.MailSlot(bag, slot, id) return M.Slot(bag, slot, id) end
-- every waiting stack you carry, in the order you put them in
function M.List()
  local out = {}
  if not any() then return out end
  local items = rec().items
  for bag in pairs(B.IS_BAG) do
    for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
      local it = C.GetContainerItemInfo(bag, slot)
      if it and it.itemID then
        local key = ns.LockKey(bag, slot)
        local r = key and items[key]
        if r and r.id == it.itemID then
          out[#out + 1] = { key = key, bag = bag, slot = slot, id = it.itemID, link = it.hyperlink, count = it.stackCount or 1,
            icon = it.iconFileID, quality = it.quality, busy = it.isLocked, t = r.t or 0 }
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.t ~= b.t then return a.t < b.t end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
  end)
  return out
end
function M.Letters(n) return math.ceil((n or #M.List()) / PER_LETTER) end

-- why a stack can't be mailed, or nil
local function whyNot(bag, slot, id, link)
  local it = C.GetContainerItemInfo(bag, slot)
  if it and it.isBound then return "it's soulbound" end
  local bind = select(14, ns.GetInfo(link or id))
  if bind == 4 then return "it's a quest item" end
end
-- returns true when the stack is in the delivery now. quiet: several at once, the caller says it
function M.Add(bag, slot, quiet)
  local id, _, link = ns.SlotInfo(bag, slot)
  local m = rec(true)
  if not id or not m or not B.IS_BAG[bag] then return false end
  if B.Sets and B.Sets.Kept and B.Sets.Kept(id, bag, slot) and B.SetRefuse then B.SetRefuse(id, link) return false end
  if ns.ItemLocked and ns.ItemLocked(bag, slot, id) then ns.LockRefuse(link, "it can't be mailed") return false end
  local why = whyNot(bag, slot, id, link)
  if why then Print(shown(id, link) .. " can't be mailed: " .. why .. ".") return false end
  local key = ns.LockKey(bag, slot)
  if not key then return false end
  if B.UnmarkBank then B.UnmarkBank(bag, slot) end
  if not m.items[key] then
    m.n = (m.n or 0) + 1
    m.items[key] = { id = id, t = m.n }
    -- (what you no longer carry is forgotten)
    local here = {}
    for _, e in ipairs(M.List()) do here[e.key] = true end
    for k in pairs(m.items) do if not here[k] then m.items[k] = nil end end
  end
  if not quiet then B.Changed() M.Paint() end
  return true
end
function M.Remove(bag, slot, quiet)
  local m = rec()
  local key = m and m.items and ns.LockKey(bag, slot)
  if not key or not m.items[key] then return false end
  m.items[key] = nil
  if not quiet then B.Changed() M.Paint() end
  return true
end
function M.Clear()
  local m = rec()
  if m then m.items = {} end
  B.Changed()
  M.Paint()
end

---------------------------------------------------------------------------
-- Who
---------------------------------------------------------------------------
function M.To() local m = rec() return m and m.to or "" end
function M.SetTo(name)
  local m = rec(true)
  if m then m.to = trim(name) end
  M.Paint()
end
local function same(a, b) return trim(a):lower() == trim(b):lower() end
-- people to pick from: your other characters on this realm, then who you sent to before
function M.People()
  local out, seen = {}, {}
  local me, realm = UnitName("player") or "", GetRealmName and GetRealmName() or ""
  local alts = {}
  for _, r in pairs(B.db and B.db.chars or {}) do
    if r.name and r.realm == realm and not same(r.name, me) then alts[#alts + 1] = r end
  end
  table.sort(alts, function(a, b) return a.name < b.name end)
  for _, r in ipairs(alts) do out[#out + 1] = { name = r.name, class = r.class, kind = "alt" } seen[r.name:lower()] = true end
  for _, n in ipairs(B.db and B.db.mailTo or {}) do
    if not seen[n:lower()] and not same(n, me) then out[#out + 1] = { name = n, kind = "sent" } seen[n:lower()] = true end
  end
  return out
end
-- do we know that name? "alt", "sent", "friend", "guild" or nil
function M.Known(name)
  if trim(name) == "" then return nil end
  for _, w in ipairs(M.People()) do if same(w.name, name) then return w.kind end end
  local function short(n) return n and (n:match("^([^%-]+)") or n) end
  local ok, hit = pcall(function()
    if C_FriendList and C_FriendList.GetNumFriends then
      for i = 1, C_FriendList.GetNumFriends() or 0 do
        local fr = C_FriendList.GetFriendInfoByIndex(i)
        if fr and fr.name and same(short(fr.name), name) then return "friend" end
      end
    end
    if IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
      for i = 1, GetNumGuildMembers() or 0 do
        local n = GetGuildRosterInfo(i)
        if n and same(short(n), name) then return "guild" end
      end
    end
  end)
  return ok and hit or nil
end
local function remember(name)
  local db = B.db
  if not db then return end
  local t = { name }
  for _, n in ipairs(db.mailTo or {}) do if not same(n, name) and #t < MAXNAMES then t[#t + 1] = n end end
  db.mailTo = t
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------
local atBox = false
local run -- { to, letters, sent, stacks, batch, phase = "attach" / "ready" / "sent", id }
function M.AtMailbox() return atBox end
function M.Busy() return run ~= nil and run.phase ~= "ready" end
function M.Ready() return run ~= nil and run.phase == "ready" end

local function finish(say)
  run = nil
  if say then Print(say) end
  B.Changed()
  M.Paint()
end
-- give back what's attached and stop
local function abort(say)
  if ClearSendMail then pcall(ClearSendMail) end
  finish(say)
end
local function attached()
  for i = 1, PER_LETTER do if HasSendMailItem and HasSendMailItem(i) then return true end end
  return false
end
local function waitFor(r, sec, fn) -- fn runs later, only if nothing else happened in between
  r.id = (r.id or 0) + 1
  local id = r.id
  C_Timer.After(sec, function() if run == r and r.id == id then fn() end end)
end

-- (26 Dec, a friend's "the mailbox didn't answer") a letter sent by the game's own window or another mail addon
-- (Postal mails an item on Alt + click by itself) is on its way: the game ignores ours until that one is done
local mine, other = false, nil
if hooksecurefunc and SendMail then
  hooksecurefunc("SendMail", function()
    if not mine and not (run and run.phase == "sent") then other = GetTime() end
  end)
end
local function otherOnItsWay() return other ~= nil and GetTime() - other < 10 end

local step
-- this letter went: off the list, on to the next
local function delivered(r)
  local m = rec()
  for _, it in ipairs(r.batch) do if m and m.items then m.items[it.key] = nil end end
  if r.quiet and r.noClick and B.db then B.db.mailByClick = true end -- (ignored by itself, fine on a click)
  r.sent, r.stacks = r.sent + 1, r.stacks + #r.batch
  r.phase, r.batch, r.quiet = "attach", {}, nil
  if r.sent == 1 then remember(r.to) end
  waitFor(r, 0.5, step)
  M.Paint()
end
-- no answer yet: look at what really happened instead of guessing
local function look()
  local r = run
  local left = 0
  for _, it in ipairs(r.batch) do
    if ns.LockKey(it.bag, it.slot) == it.key then left = left + 1 end
  end
  local waiting = attached()
  if left == 0 and not waiting then return delivered(r) end -- (out of your bags: it went)
  r.looks = (r.looks or 0) + 1
  if r.looks < 4 then return waitFor(r, 2, look) end
  if waiting and r.tries < 2 then
    -- the game ignored it: the letter is still there, ready for a real click
    r.phase, r.quiet = "ready", true
    r.id = (r.id or 0) + 1
    Print("the game didn't take that letter. Click Send once more.")
    return M.Paint()
  end
  abort("the game doesn't answer. Your items are still in your bags and in the delivery: open the mailbox again and try Send.")
end

local function sendNow()
  local r = run
  r.phase, r.sentAt, r.looks = "sent", GetTime(), 0
  r.tries = (r.tries or 0) + 1
  if r.tries == 1 then r.noClick = not r.click end
  waitFor(r, 3, look)
  local n, first = #r.batch, r.batch[1]
  local subject = "Rucksack Delivery"
  if n == 1 and first then
    subject = (ns.NameOf(first.id) or subject) .. (first.count > 1 and (" x" .. first.count) or "")
  end
  mine = true
  SendMail(r.to, subject, "")
  mine = false
  M.Paint()
end

local function check() -- are they all attached yet?
  local r = run
  for i = 1, #r.batch do
    if not HasSendMailItem(i) then
      r.waits = r.waits + 1
      if r.waits > 30 then return abort("the game didn't let Rucksack attach your items. Nothing was sent.") end
      return waitFor(r, 0.1, check)
    end
  end
  local price = GetSendMailPrice and GetSendMailPrice() or 0
  if GetMoney and price > GetMoney() then
    return abort("not enough gold for the postage (" .. money(price) .. "). What's left is still in your delivery.")
  end
  -- (a client that wants a click for each letter: this one waits for it, unless we're in that click now)
  if B.db and B.db.mailByClick and not r.click then
    r.phase = "ready"
    r.id = (r.id or 0) + 1
    return M.Paint()
  end
  sendNow()
end
step = function()
  local r = run
  if not r then return end
  if not atBox then return finish() end
  if otherOnItsWay() then return waitFor(r, 0.3, step) end
  if not r.began then
    if attached() then return finish("there are already items in the game's own mail window: send that letter or take them out first.") end
    r.began = true
  end
  if CursorHasItem and CursorHasItem() then
    r.held = (r.held or 0) + 1
    if r.held > 40 then return finish("put down the item you're holding, then click Send again.") end
    return waitFor(r, 0.5, step)
  end
  local list = M.List()
  if #list == 0 then
    if r.sent == 0 then return finish() end
    return finish(("sent %s to %s in %d letter%s."):format(stacks(r.stacks), r.to, r.sent, r.sent == 1 and "" or "s"))
  end
  r.phase, r.batch, r.waits, r.tries = "attach", {}, 0, 0
  if ClearSendMail then ClearSendMail() end
  if SetSendMailMoney then SetSendMailMoney(0) end
  if SetSendMailCOD then SetSendMailCOD(0) end
  local skipped = 0
  for _, e in ipairs(list) do
    if #r.batch >= PER_LETTER then break end
    if e.busy then
      skipped = skipped + 1
    else
      C.PickupContainerItem(e.bag, e.slot)
      ClickSendMailItemButton(#r.batch + 1)
      if CursorHasItem and CursorHasItem() then
        -- (still in your hand: the game won't mail it)
        ClearCursor()
        M.Remove(e.bag, e.slot, true)
        Print(shown(e.id, e.link) .. ": the game won't mail this one. It's out of your delivery.")
      else
        r.batch[#r.batch + 1] = e
      end
    end
  end
  if #r.batch == 0 then
    if skipped > 0 and (r.stuck or 0) < 10 then r.stuck = (r.stuck or 0) + 1 return waitFor(r, 0.5, step) end
    if r.sent > 0 and skipped == 0 then return waitFor(r, 0, step) end
    return abort(skipped > 0 and "the game is busy with those items. Try Send again in a moment." or nil)
  end
  r.stuck = nil
  M.Paint()
  check()
end

function M.Send()
  if run then
    if run.phase ~= "ready" then return end
    run.click = true
    sendNow()
    if run then run.click = nil end
    return
  end
  local to = M.To()
  if to == "" then Print("who is the delivery for? Type a name in the Rucksack Delivery window.") return end
  if same(to, UnitName("player") or "") then Print("that's you: the game doesn't let you mail yourself.") return end
  if #M.List() == 0 then Print("your delivery is empty: Alt + click items in your bag to put them in.") return end
  if not atBox then Print("go to a mailbox first, then click Send.") return end
  run = { to = to, sent = 0, stacks = 0, letters = M.Letters(), click = true }
  step()
  if run then run.click = nil end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "BAG_UPDATE_DELAYED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, a1)
  if e == "MAIL_SHOW" then
    atBox, other = true, nil
    if SendMailFrame and SendMailFrame.HookScript and not M.pageHook then -- (the hint about Postal follows the page)
      M.pageHook = true
      SendMailFrame:HookScript("OnShow", function() M.Paint() end)
      SendMailFrame:HookScript("OnHide", function() M.Paint() end)
    end
    C_Timer.After(0.1, function() -- (a moment later: Bags opens the bag on the same event)
      if atBox and #M.List() > 0 then M.Toggle(true) else M.Paint() end
    end)
  elseif e == "MAIL_CLOSED" then
    atBox, other = false, nil
    if run then -- (the game gives attached items back by itself)
      local r = run
      finish(r.sent > 0 and ("the mailbox closed: " .. stacks(r.stacks) .. " went to " .. r.to .. ", the rest is still in your delivery.") or nil)
    else M.Paint() end
  elseif e == "MAIL_SEND_SUCCESS" then
    if other then other = nil return end -- (not our letter)
    local r = run
    if not r or not (r.phase == "sent" or (r.phase == "ready" and r.quiet)) then return end -- (or a very late answer)
    delivered(r)
  elseif e == "MAIL_FAILED" then
    if other then other = nil return end
    local r = run
    if not r or r.phase ~= "sent" then return end
    abort("the game didn't send it to " .. r.to .. ". Check the name (and that their mailbox isn't full). " ..
      (r.sent > 0 and (stacks(r.stacks) .. " went already, the rest") or "Everything") .. " is still in your delivery.")
  elseif e == "BAG_UPDATE_DELAYED" then
    M.Paint()
  elseif run and run.phase == "sent" and type(a1) == "string" and a1:find("^Rucksack") and GetTime() - (run.sentAt or 0) < 1 then
    -- the game stopped our letter: it wants a real click for each one
    local r = run
    if r.tries >= 2 then return abort("the game doesn't let Rucksack send mail here. Nothing is lost: your items are still in your bags.") end
    if B.db and not B.db.mailByClick then
      B.db.mailByClick = true
      Print("the game wants a click for each letter: click Send again for the next one.")
    end
    r.phase = "ready"
    r.id = (r.id or 0) + 1
    C_Timer.After(0, M.Paint)
  end
end)

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local CELL, PITCH, COLS, ROWS = 37, 40, 6, 8
local W = COLS * PITCH - 3
local win = CreateFrame("Frame", "RucksackDelivery", f, ns.BACKDROP_TMPL)
win:SetSize(W + 20, 150)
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
win:SetScript("OnDragStart", function(self) self:StartMoving() end)
win:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local a, _, b, x, y = self:GetPoint()
  if B.db and a then B.db.mailPos = { a, b, x, y } end
end)
-- beside the bag, on its left (on the right when there's no room), or where you dragged it
local function place()
  win:ClearAllPoints()
  local p = B.db and B.db.mailPos
  if p then win:SetPoint(p[1], UIParent, p[2], p[3], p[4]) return end
  local left = f:GetLeft()
  local off = (B.sideLeftW or 0) + 3
  if left and left < win:GetWidth() + off then win:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", (B.sideRightW or 0) + 3, 0)
  else win:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", -off, 0) end
end

local letter = win:CreateTexture(nil, "ARTWORK")
letter:SetSize(16, 16)
letter:SetPoint("TOPLEFT", 10, -8)
letter:SetTexture("Interface\\AddOns\\Rucksack_Bags\\Icons\\mail.tga")
letter:SetVertexColor(1, 0.82, 0.25)
local title = win:CreateFontString(nil, "ARTWORK", "GameFontNormal")
title:SetPoint("LEFT", letter, "RIGHT", 5, 0)
title:SetText("Rucksack Delivery")
local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
close:SetSize(18, 18)
close:SetPoint("TOPRIGHT", -6, -6)
close:SetScript("OnClick", function() M.Toggle(false) end)
local help = CreateFrame("Button", nil, win)
help:SetSize(15, 15)
help:SetPoint("RIGHT", close, "LEFT", -3, 0)
help.text = help:CreateFontString(nil, "ARTWORK", "GameFontNormal")
help.text:SetPoint("CENTER")
help.text:SetText("|cffffd100?|r")
help:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine("Rucksack Delivery")
  GameTooltip:AddLine("Send things to a friend or another of your characters. Type a name, then Alt + click items in your bag (or drop them here). You can fill it anywhere.", 1, 1, 1, true)
  GameTooltip:AddLine("At a mailbox, click Send. A letter holds " .. PER_LETTER .. " stacks; more than that goes in several letters by itself.", 1, 1, 1, true)
  GameTooltip:AddLine("Until then the items stay in your bags with a small letter on them. Rucksack doesn't sell, delete or bank them. It never sends gold or COD.", 0.7, 0.7, 0.7, true)
  GameTooltip:Show()
end)
help:SetScript("OnLeave", function() GameTooltip:Hide() end)

local toLabel = win:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
toLabel:SetPoint("TOPLEFT", 11, -36)
toLabel:SetText("To")
local pickBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
pickBtn:SetSize(58, 20)
pickBtn:SetPoint("TOPRIGHT", -10, -31)
pickBtn:SetText("Pick")
local box = CreateFrame("EditBox", "RucksackDeliveryTo", win, "InputBoxTemplate")
box:SetAutoFocus(false)
box:SetHeight(20)
box:SetMaxLetters(60)
box:SetPoint("LEFT", toLabel, "RIGHT", 12, 0)
box:SetPoint("RIGHT", pickBtn, "LEFT", -6, 0)
box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
box:SetScript("OnTextChanged", function(self, byUser) if byUser then M.SetTo(self:GetText()) end end)
pickBtn:SetScript("OnClick", function(self)
  local entries = {}
  for _, w in ipairs(M.People()) do
    entries[#entries + 1] = { text = (w.class and B.ClassColor and B.ClassColor(w.class) or "|cffffffff") .. w.name .. "|r",
      sub = w.kind == "alt" and "yours" or "sent before", onClick = function() M.SetTo(w.name) box:ClearFocus() end }
  end
  if #entries == 0 then entries[1] = { text = "|cff8a8a8aNobody yet. Log in with your other characters once, or type a name.|r" } end
  B.ShowMenu(self, entries)
end)
local who = win:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
who:SetPoint("TOPLEFT", 11, -55)
who:SetPoint("RIGHT", -10, 0)
who:SetJustifyH("LEFT")

local body = CreateFrame("Button", nil, win) -- (the whole area takes a drop)
body:SetPoint("TOPLEFT", 10, -72)
body:SetSize(W, CELL)
body:RegisterForClicks("LeftButtonUp")
local hint = body:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
hint:SetPoint("TOPLEFT", CELL + 8, -4)
hint:SetWidth(W - CELL - 10)
hint:SetJustifyH("LEFT")
hint:SetText("Alt + click items in your bag, or drop them here.")
local more = win:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
local cells = {}
local function cell(i)
  local c = cells[i]
  if c then return c end
  c = CreateFrame("Button", nil, body, ns.BACKDROP_TMPL)
  c:SetSize(CELL, CELL)
  c:SetPoint("TOPLEFT", ((i - 1) % COLS) * PITCH, -math.floor((i - 1) / COLS) * PITCH)
  if c.SetBackdrop then c:SetBackdrop(ns.SLOT_BACKDROP) c:SetBackdropColor(0.06, 0.06, 0.06, 0.95) end
  c.icon = c:CreateTexture(nil, "ARTWORK")
  c.icon:SetPoint("TOPLEFT", 2, -2)
  c.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  c.count = c:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  c.count:SetPoint("BOTTOMRIGHT", -3, 3)
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c:SetScript("OnReceiveDrag", function() M.Drop() end)
  c:SetScript("OnClick", function(self)
    if ns.CursorItem() then return M.Drop() end
    local e = self.e
    if e and not M.Busy() and not M.Ready() then M.Remove(e.bag, e.slot) GameTooltip:Hide() end
  end)
  c:SetScript("OnEnter", function(self)
    local e = self.e
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not pcall(GameTooltip.SetBagItem, GameTooltip, e.bag, e.slot) then GameTooltip:AddLine(shown(e.id, e.link)) end
    GameTooltip:AddLine("Click: take it out of the delivery.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  cells[i] = c
  return c
end
body:SetScript("OnReceiveDrag", function() M.Drop() end)
body:SetScript("OnClick", function() M.Drop() end)
win:SetScript("OnReceiveDrag", function() M.Drop() end)
win:SetScript("OnMouseUp", function() if ns.CursorItem() then M.Drop() end end)

local sum = win:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
sum:SetPoint("BOTTOMLEFT", 11, 36)
sum:SetPoint("RIGHT", -10, 0)
sum:SetJustifyH("LEFT")
local sendBtn = CreateFrame("Button", "RucksackDeliverySend", win, "UIPanelButtonTemplate")
sendBtn:SetSize(W - 78, 22)
sendBtn:SetPoint("BOTTOMLEFT", 10, 9)
sendBtn:SetScript("OnClick", function() box:ClearFocus() M.Send() end)
local emptyBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
emptyBtn:SetSize(74, 22)
emptyBtn:SetPoint("BOTTOMRIGHT", -10, 9)
emptyBtn:SetText("Empty")
emptyBtn:SetScript("OnClick", function() if not run then M.Clear() end end)
emptyBtn:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine("Empty")
  GameTooltip:AddLine("Takes everything out of the delivery. The items just stay in your bags.", 1, 1, 1, true)
  GameTooltip:Show()
end)
emptyBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local KNOWN = { alt = "|cff66dd66one of your characters|r", sent = "|cff66dd66you sent to them before|r", friend = "|cff66dd66on your friends list|r", guild = "|cff66dd66in your guild|r" }
function M.Paint()
  if B.PaintTools then pcall(B.PaintTools) end
  if not win:IsShown() then return end
  local list = M.List()
  local to = M.To()
  if not (box.HasFocus and box:HasFocus()) and box:GetText() ~= to then box:SetText(to) end
  if to == "" then who:SetText("Type a name, or pick one.")
  elseif same(to, UnitName("player") or "") then who:SetText("|cffff8a8athat's you|r")
  else who:SetText(KNOWN[M.Known(to) or ""] or "|cffffd100new name: check the spelling before you send|r") end
  local n = math.min(#list, COLS * ROWS)
  for i = 1, math.max(n + (n < COLS * ROWS and 1 or 0), #cells) do
    local e, c = i <= n and list[i] or nil, cell(i)
    c.e = e
    c:SetShown(i <= n + 1 and i <= COLS * ROWS)
    c.icon:SetShown(e and true or false)
    c.count:SetText(e and e.count > 1 and e.count or "")
    if e then
      c.icon:SetTexture(e.icon or ns.GetIcon(e.id))
      if c.icon.SetDesaturated then c.icon:SetDesaturated(e.busy and true or false) end
    end
    if c.SetBackdropBorderColor then
      local q = e and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
      if q and (e.quality or 1) > 1 then c:SetBackdropBorderColor(q.r, q.g, q.b) else c:SetBackdropBorderColor(0.4, 0.36, 0.28) end
    end
  end
  hint:SetShown(#list == 0)
  hint:SetText("Alt + click items in your bag, or drop them here." .. (atBox and Postal and SendMailFrame and SendMailFrame:IsVisible() and " |cffffd100Postal uses Alt + click too: go to the Inbox page first.|r" or ""))
  local rows = math.ceil(math.min(n + 1, COLS * ROWS) / COLS)
  body:SetHeight(rows * PITCH - 3)
  local over = #list - n
  more:ClearAllPoints()
  more:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 1, -3)
  more:SetText(over > 0 and ("and " .. over .. " more") or "")
  win:SetHeight(72 + rows * PITCH + (over > 0 and 14 or 0) + 54)
  local letters = M.Letters(#list)
  sum:SetText(#list == 0 and "" or ("%s, %d letter%s, postage about %s"):format(stacks(#list), letters, letters == 1 and "" or "s", money(#list * POSTAGE)))
  local on, label = false, nil
  if run and run.phase == "ready" then on, label = true, ("Send letter %d of %d"):format(run.sent + 1, math.max(run.letters, run.sent + 1))
  elseif run then label = ("Sending %d of %d..."):format(math.min(run.sent + 1, run.letters), run.letters)
  elseif #list == 0 then label = "Send"
  elseif to == "" then label = "Who is it for?"
  elseif not atBox then label = "Go to a mailbox"
  else on, label = true, "Send" end
  sendBtn:SetText(label)
  sendBtn:SetEnabled(on)
  emptyBtn:SetEnabled(not run and #list > 0)
end
function M.Shown() return win:IsShown() and f:IsShown() and true or false end
function M.Toggle(want)
  if want == nil then want = not win:IsShown() end
  if want then
    if not f:IsShown() and B.Open then B.Open() end
    place()
    win:Show()
    M.Paint()
  else
    box:ClearFocus()
    win:Hide()
    if B.PaintTools then pcall(B.PaintTools) end
  end
end
win:SetScript("OnShow", function() M.Paint() end)

---------------------------------------------------------------------------
-- Putting things in: a drop, or Alt + click while the window is open
---------------------------------------------------------------------------
function M.Drop()
  local id = ns.CursorItem()
  if not id then return end
  local bag, slot = B.HeldSlot(id) -- (noted before the cursor lets go of it)
  local nb, ns2 = B.LetGo and B.LetGo(id) -- (a split part lands in a free slot: that one goes in)
  if nb then bag, slot = nb, ns2 elseif not B.LetGo then ClearCursor() end
  if not bag then Print("pick it up from your bag and drop it here.") return end
  if run then Print("wait until this delivery is sent.") return end
  M.Add(bag, slot)
end
-- the stacks one icon stands for (Merged shows all stacks of an item as one)
local function slotsOf(e)
  local t = {}
  if e.side or not e.total or not e.count or e.total <= e.count then return { { e.bag, e.slot } } end
  for bag in pairs(B.IS_BAG) do
    for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
      if ns.SlotInfo(bag, slot) == e.id and not (B.Sets and B.Sets.Kept(e.id, bag, slot)) and not B.BankSlot(bag, slot, e.id) and not (ns.ItemLocked and ns.ItemLocked(bag, slot, e.id))
        and not (ns.Del and ns.Del.SlotJunk and ns.Del.SlotJunk(bag, slot, e.id)) then t[#t + 1] = { bag, slot } end
    end
  end
  if #t == 0 then t[1] = { e.bag, e.slot } end
  return t
end
-- true = it was for the delivery (Side.lua's B.AltClick does nothing more then)
function B.MailAlt(e, button)
  local isIn = M.Slot(e.bag, e.slot, e.id)
  if button == "RightButton" then
    if not isIn then return false end
  elseif button ~= "LeftButton" or not M.Shown() then return false end
  if run then Print("wait until this delivery is sent.") return true end
  -- (26 Dec) another mail addon with the same click (Postal) has just put it in the game's own letter
  if not isIn and atBox then
    local it = C.GetContainerItemInfo(e.bag, e.slot)
    if it and it.isLocked then
      Print(shown(e.id, e.link) .. ": another addon took this one for the game's own letter (Postal uses Alt + click too). Go to the Inbox page and Alt + click works for the delivery only.")
      return true
    end
  end
  for _, s in ipairs(slotsOf(e)) do
    if isIn then M.Remove(s[1], s[2], true) elseif not M.Add(s[1], s[2], true) then break end
  end
  B.Changed()
  M.Paint()
  return true
end
-- a small gold letter on a waiting item's icon (called for every button the bag draws)
function B.MailMark(b, d, e)
  local on = e.id and not e.empty and e.bag and M.Slot(e.bag, e.slot, e.id) or false
  if on and not d.mailIcon then
    d.mailIcon = b:CreateTexture(nil, "OVERLAY", nil, 6)
    d.mailIcon:SetTexture("Interface\\AddOns\\Rucksack_Bags\\Icons\\mail.tga")
    d.mailIcon:SetVertexColor(1, 0.82, 0.25)
    d.mailIcon:SetSize(16, 16)
    d.mailIcon:SetPoint("BOTTOMLEFT", 1, 0)
  end
  if d.mailIcon then d.mailIcon:SetShown(on) end
end
