-- ForeverRaidFrames 0.4.1 — pinned frames.
-- Pin a player (a tank, or anyone you watch) to their own small frame: the same
-- square (health, debuffs, the remove-a-debuff outline), the same spell buttons
-- and the Cleanse glow. Up to 10 pinned frames, each moved on its own by its
-- name bar.
--
-- Saved on this character (ForeverRaidFramesDB, db version 9):
--   pins[name] = { hide = { [slotKey] = true } or nil, fx = 0..1, fy = 0..1 }
--   pinOrder = { name, ... }   pinLock = true/false   pinScale = 0.5..2.0
-- Place: ONE unit, the frame's top-left corner as a fraction of the screen from
-- the bottom-left (LayoutPlan PinOffsets / PinFractions). Converted to the
-- frame's own units every time it is placed, and placed again after a UI scale
-- or screen change, so it stays at the same spot on screen.
-- Spell buttons: each pinned frame has its own choice. Pinning copies the
-- player's current main-frame choice once; after that the two are separate.
--
-- Pinned frames hold secure buttons, so they are created, moved, resized, shown
-- and hidden only out of combat. In combat every change is saved at once and
-- applied when combat ends; the saved settings decide, so the last change wins.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout
local MAX = (L and L.MAX_PINS) or 10

local wins = {}
F.pinWins = wins

local PREFIX = "Forever Raid Frames: "

local function Plain(v)
    return F.Plain(v)
end

local function Say(msg)
    print(PREFIX .. msg)
end

local function DB()
    return F.db or F.InitDB()
end

local function Copy(t)
    if type(t) ~= "table" then
        return nil
    end
    local out = {}
    for k, v in pairs(t) do
        if v == true then
            out[k] = true
        end
    end
    if next(out) == nil then
        return nil
    end
    return out
end

-- ---------------------------------------------------------------------------
-- Data
-- ---------------------------------------------------------------------------

function F.PinNames()
    local db = DB()
    local out = {}
    for i = 1, #(db.pinOrder or {}) do
        out[i] = db.pinOrder[i]
    end
    return out
end

function F.IsPinned(name)
    local db = DB()
    return type(name) == "string" and type(db.pins) == "table" and db.pins[name] ~= nil
end

function F.PinHidden(name)
    local db = F.db
    if type(name) ~= "string" or type(db) ~= "table" or type(db.pins) ~= "table" then
        return nil
    end
    local p = db.pins[name]
    return p and p.hide or nil
end

function F.PinIsCustom(name)
    local t = F.PinHidden(name)
    return type(t) == "table" and next(t) ~= nil
end

local function SlotKeys()
    local class = F.playerClass
    local defs = class and F.SPELL_SLOTS and F.SPELL_SLOTS[class] or nil
    local keys = {}
    for i = 1, #(defs or {}) do
        keys[i] = defs[i].key
    end
    return keys
end

local function ApplyPinChange(name)
    F.Save()
    if F.ApplyPin then
        F.ApplyPin(name)
    end
    if F.InLockdown() then
        F.pendingSecure = true
        Say(tostring(name) .. "'s pinned frame buttons change when you leave combat.")
    end
    if F.RefreshPinsPanel then
        F.RefreshPinsPanel()
    end
end

function F.PinSetSlot(name, key, shown)
    local db = DB()
    local p = type(name) == "string" and db.pins[name]
    if not p or type(key) ~= "string" then
        return
    end
    if shown then
        if p.hide then
            p.hide[key] = nil
            if next(p.hide) == nil then
                p.hide = nil
            end
        end
    else
        p.hide = p.hide or {}
        p.hide[key] = true
    end
    F.Log("pin", "buttons " .. name .. " " .. key .. (shown and " on" or " off"))
    ApplyPinChange(name)
end

-- Back to every button on this pinned frame.
function F.PinResetButtons(name)
    local p = F.IsPinned(name) and DB().pins[name]
    if not p or p.hide == nil then
        return
    end
    p.hide = nil
    F.Log("pin", "buttons reset " .. name)
    ApplyPinChange(name)
end

function F.PinHideAll(name)
    local p = F.IsPinned(name) and DB().pins[name]
    local keys = SlotKeys()
    if not p or #keys == 0 then
        return
    end
    local t = {}
    for i = 1, #keys do
        t[keys[i]] = true
    end
    p.hide = t
    F.Log("pin", "buttons none " .. name)
    ApplyPinChange(name)
end

function F.PinResetAllButtons()
    local db = DB()
    for _, p in pairs(db.pins) do
        p.hide = nil
    end
    F.Save()
    if F.ApplyAllBars then
        F.ApplyAllBars()
    end
    if F.InLockdown() then
        F.pendingSecure = true
        Say("pinned frame buttons change when you leave combat.")
    end
    if F.RefreshPinsPanel then
        F.RefreshPinsPanel()
    end
end

-- A typed name -> the stored name. Group members match without regard to
-- capitals; anyone else gets a capital first letter (WoW names are stored so).
function F.NormalizePinName(raw)
    if type(raw) ~= "string" then
        return nil
    end
    local n = raw:match("^%s*(.-)%s*$")
    if not n or n == "" or n:find("%s") then
        return nil
    end
    local lower = string.lower(n)
    local pool = {}
    local roster = F.RosterNames and F.RosterNames() or {}
    for i = 1, #roster do
        pool[#pool + 1] = roster[i]
    end
    local order = DB().pinOrder or {}
    for i = 1, #order do
        pool[#pool + 1] = order[i]
    end
    for i = 1, #pool do
        if string.lower(pool[i]) == lower then
            return pool[i]
        end
    end
    local first = n:sub(1, 1)
    if first:match("%a") then
        n = string.upper(first) .. n:sub(2)
    end
    return n
end

local function AfterCombatNote(what)
    if F.InLockdown() then
        F.pendingSecure = true
        Say(what .. " when you leave combat.")
        return true
    end
    return false
end

function F.Pin(name)
    local db = DB()
    if type(name) ~= "string" or name == "" then
        return false
    end
    if db.pins[name] then
        Say(name .. " is already pinned.")
        return false
    end
    if #db.pinOrder >= MAX then
        Say("you can pin up to " .. MAX .. " players. Unpin one first.")
        return false
    end
    db.pins[name] = { hide = Copy(F.MemberHidden and F.MemberHidden(name) or nil) }
    db.pinOrder[#db.pinOrder + 1] = name
    F.Save()
    F.Log("pin", "pin " .. name)
    Say("pinned " .. name .. ". Drag the name bar to move the frame.")
    if not AfterCombatNote(name .. "'s pinned frame appears") then
        F.LayoutPins()
        if F.UpdatePins then
            F.UpdatePins()
        end
    else
        F.PaintPinsPending()
    end
    if F.RefreshPinsPanel then
        F.RefreshPinsPanel()
    end
    return true
end

function F.Unpin(name)
    local db = DB()
    if type(name) ~= "string" or not db.pins[name] then
        Say(tostring(name) .. " is not pinned.")
        return false
    end
    db.pins[name] = nil
    for i = #db.pinOrder, 1, -1 do
        if db.pinOrder[i] == name then
            table.remove(db.pinOrder, i)
        end
    end
    F.Save()
    F.Log("pin", "unpin " .. name)
    Say("unpinned " .. name .. ".")
    if not AfterCombatNote(name .. "'s pinned frame goes away") then
        F.LayoutPins()
        if F.UpdatePins then
            F.UpdatePins()
        end
    else
        F.PaintPinsPending()
    end
    if F.RefreshPinsPanel then
        F.RefreshPinsPanel()
    end
    return true
end

function F.TogglePin(name)
    if F.IsPinned(name) then
        return F.Unpin(name)
    end
    return F.Pin(name)
end

local function TargetName()
    if UnitExists then
        local e = Plain(UnitExists("target"))
        if e ~= true then
            return nil, "no target"
        end
    end
    if UnitIsPlayer then
        local p = Plain(UnitIsPlayer("target"))
        if p ~= true then
            return nil, "your target is not a player"
        end
    end
    local n = F.MemberName and F.MemberName("target") or nil
    if not n then
        return nil, "cannot read your target's name right now"
    end
    return n
end

-- /frf pin [name], /frf unpin [name]. No name: your target.
function F.PinCommand(verb, who)
    local name
    if who and who ~= "" then
        name = F.NormalizePinName(who)
        if not name then
            Say("type one name, for example /frf " .. verb .. " Tanky")
            return
        end
    else
        local why
        name, why = TargetName()
        if not name then
            Say(why .. ". Target a player or type /frf " .. verb .. " <name>.")
            return
        end
    end
    if verb == "unpin" then
        F.Unpin(name)
    else
        if F.IsPinned(name) then
            Say(name .. " is already pinned. /frf unpin " .. name .. " removes it.")
            return
        end
        F.Pin(name)
    end
end

function F.SetPinLock(on)
    local db = DB()
    db.pinLock = on and true or false
    F.Save()
    F.Log("pin", db.pinLock and "lock" or "unlock")
    Say("pinned frames " .. (db.pinLock and "locked." or "unlocked. Drag a name bar to move one."))
    if F.RefreshPinLabels then
        F.RefreshPinLabels()
    end
    if F.RefreshPinsPanel then
        F.RefreshPinsPanel()
    end
end

function F.ResetPinPlace(name)
    local p = F.IsPinned(name) and DB().pins[name]
    if not p then
        return
    end
    p.fx, p.fy = nil, nil
    F.Save()
    F.Log("pin", "place reset " .. name)
    Say(name .. "'s pinned frame goes back to its first spot.")
    if not AfterCombatNote("it moves") then
        F.PlacePins()
    end
end

function F.ResetAllPinPlaces()
    local db = DB()
    for _, p in pairs(db.pins) do
        p.fx, p.fy = nil, nil
    end
    F.Save()
    F.Log("pin", "place reset all")
    Say("every pinned frame goes back to its first spot.")
    if not AfterCombatNote("they move") then
        F.PlacePins()
    end
end

function F.SetPinScale(v)
    local db = DB()
    local nextScale = L.ClampPinScale(v)
    if db.pinScale == nextScale then
        return
    end
    db.pinScale = nextScale
    F.Save()
    F.Log("pin", "size " .. tostring(nextScale))
    Say("pinned frame size " .. math.floor(nextScale * 100 + 0.5) .. "%.")
    if not AfterCombatNote("the size changes") then
        F.LayoutPins()
        if F.UpdatePins then
            F.UpdatePins()
        end
    end
    if F.RefreshPinsPanel then
        F.RefreshPinsPanel()
    end
end

-- /frf pins [lock | unlock | reset | size N | buttons [name]]
function F.PinsCommand(rest)
    local raw = rest and rest:match("^%s*(.-)%s*$") or ""
    local lower = string.lower(raw)
    if lower == "" then
        if F.TogglePinsPanel then
            F.TogglePinsPanel()
        end
        return
    end
    if lower == "lock" then
        F.SetPinLock(true)
        return
    end
    if lower == "unlock" then
        F.SetPinLock(false)
        return
    end
    if lower == "reset" then
        F.ResetAllPinPlaces()
        return
    end
    local pct = lower:match("^size%s+(%d+)%%?$")
    if pct then
        local n = tonumber(pct)
        if n < 50 or n > 200 then
            Say("size is 50 to 200 (percent).")
            return
        end
        F.SetPinScale(n / 100)
        return
    end
    if lower == "buttons" or lower:sub(1, 8) == "buttons " then
        local who = raw:match("^%S+%s+(.+)$")
        local name = who and F.NormalizePinName(who) or nil
        if F.OpenPinPicker then
            F.OpenPinPicker(name)
        end
        return
    end
    Say("/frf pins, /frf pins lock, unlock, reset, /frf pins size 50-200, /frf pins buttons [name]")
end

-- ---------------------------------------------------------------------------
-- Frames
-- ---------------------------------------------------------------------------

local function Key(slot)
    return "pin" .. slot
end

local function ParentMetrics()
    local W = UIParent.GetWidth and Plain(UIParent:GetWidth())
    local H = UIParent.GetHeight and Plain(UIParent:GetHeight())
    local pe = UIParent.GetEffectiveScale and Plain(UIParent:GetEffectiveScale())
    return W, H, pe
end

local function SavePlace(win)
    local name = win.name
    local p = name and DB().pins[name]
    if not p then
        return
    end
    local f = win.frame
    local left = Plain(f:GetLeft())
    local top = Plain(f:GetTop())
    local e = Plain(f:GetEffectiveScale())
    local W, H, pe = ParentMetrics()
    local fx, fy = L.PinFractions(left, top, e, W, H, pe)
    if fx then
        p.fx, p.fy = fx, fy
        F.Save()
        F.Log("pin", string.format("place %s %.4f %.4f", name, fx, fy))
    end
end

local function PlaceWin(win)
    if F.InLockdown() then
        F.pendingSecure = true
        return
    end
    local p = win.name and DB().pins[win.name]
    if not p then
        return
    end
    local fx, fy = p.fx, p.fy
    if not fx then
        fx, fy = L.PinDefaultSpot(win.slot)
    end
    local W, H, pe = ParentMetrics()
    local e = Plain(win.frame:GetEffectiveScale())
    local x, y = L.PinOffsets(fx, fy, W, H, pe, e)
    if not x then
        return
    end
    win.frame:ClearAllPoints()
    win.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

local function EnsureWin(slot)
    if wins[slot] then
        return wins[slot]
    end
    local win = { slot = slot, key = Key(slot) }
    local f = CreateFrame("Frame", "ForeverRaidFramesPin" .. slot, UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    -- Do not RegisterForDrag the whole frame (lesson 31). Name bar only.
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.06, 0.07, 0.92)
    f.bg = bg
    f:Hide()
    win.frame = f

    local handle = CreateFrame("Button", "ForeverRaidFramesPin" .. slot .. "Handle", f)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    if handle.RegisterForClicks then
        handle:RegisterForClicks("RightButtonUp")
    end
    local hbg = handle:CreateTexture(nil, "ARTWORK")
    hbg:SetAllPoints()
    hbg:SetColorTexture(0.16, 0.19, 0.24, 1)
    handle.bg = hbg
    local nameFS = handle:CreateFontString(nil, "OVERLAY")
    nameFS:SetFontObject(GameFontHighlightSmall)
    nameFS:SetJustifyH("LEFT")
    nameFS:SetWordWrap(false)
    nameFS:SetPoint("LEFT", handle, "LEFT", 4, 0)
    handle.nameText = nameFS
    local tagFS = handle:CreateFontString(nil, "OVERLAY")
    tagFS:SetFontObject(GameFontDisableSmall)
    tagFS:SetJustifyH("RIGHT")
    tagFS:SetWordWrap(false)
    tagFS:SetPoint("RIGHT", handle, "RIGHT", -4, 0)
    handle.tagText = tagFS
    handle:SetScript("OnDragStart", function()
        if F.InLockdown() then
            Say("pinned frames move only out of combat.")
            return
        end
        if F.db and F.db.pinLock then
            Say("pinned frames are locked. /frf pins unlock")
            return
        end
        f:StartMoving()
        win.moving = true
    end)
    handle:SetScript("OnDragStop", function()
        if not win.moving then
            return
        end
        win.moving = nil
        if F.InLockdown() then
            return
        end
        f:StopMovingOrSizing()
        SavePlace(win)
        PlaceWin(win)
    end)
    handle:SetScript("OnClick", function(_, mouseButton)
        if Plain(mouseButton) ~= "RightButton" or not win.name then
            return
        end
        if F.OpenUnitMenu then
            F.OpenUnitMenu({ kind = "menu", name = win.name, pin = win.name, unit = win.square._unit })
        end
    end)
    handle:SetScript("OnEnter", function(self)
        if not F.ShowOwnTip or not win.name then
            return
        end
        local lines = { win.name .. " (pinned)" }
        if F.db and F.db.pinLock then
            lines[#lines + 1] = { "Locked. /frf pins unlock", 0.6, 0.6, 0.6 }
        else
            lines[#lines + 1] = { "Drag to move.", 0.6, 0.75, 1 }
        end
        lines[#lines + 1] = { "Right-click: menu", 0.6, 0.75, 1 }
        F.ShowOwnTip(self, lines)
    end)
    handle:SetScript("OnLeave", function()
        if F.HideOwnTip then
            F.HideOwnTip()
        end
    end)
    win.handle = handle

    win.square = F.MakeUnitButton(win.key, f, "ForeverRaidFramesPinUnit" .. slot)
    -- Insecure click catcher, made with the pin (out of combat). Shown only
    -- while the unit token no longer matches the pinned player, so a click
    -- cannot heal whoever moved into that slot. It is not a secure frame.
    local catcher = CreateFrame("Frame", "ForeverRaidFramesPinCatch" .. slot, f)
    catcher:EnableMouse(true)
    -- MEDIUM, same as the pin. HIGH would paint the shade over bags and other
    -- MEDIUM windows. The catcher still sits above the square by frame level.
    catcher:SetFrameStrata("MEDIUM")
    local shade = catcher:CreateTexture(nil, "OVERLAY")
    shade:SetAllPoints()
    shade:SetColorTexture(0.02, 0.02, 0.02, 0.35)
    catcher:Hide()
    win.catcher = catcher
    win.square._catcher = catcher
    -- 0.4.1 (Claude review of 0.4.0, smaller note 2): the name bar already names
    -- the player, so the square's own name is hidden on pinned frames. The
    -- health percent, bar and debuffs stay; the text itself is still set (the
    -- stale check reads it) but never drawn.
    if win.square.nameText and win.square.nameText.Hide then
        win.square.nameText:Hide()
    end
    wins[slot] = win
    return win
end

-- Name -> unit for everyone in the group now (out of combat), from the main
-- squares that were just laid out; solo or before the main squares: yourself.
local function RosterUnits()
    local map = {}
    local list = F.buttons or {}
    for i = 1, #list do
        local b = list[i]
        if b and b._unit and b._name and not map[b._name] then
            map[b._name] = b._unit
        end
    end
    local me = F.MemberName and F.MemberName("player") or nil
    if me and not map[me] then
        map[me] = "player"
    end
    return map
end

local function ClearWin(win)
    local sq = win.square
    sq:SetAttribute("unit", nil)
    sq._unit = nil
    sq._pinName = nil
    sq._pinGUID = nil
    sq._name = nil
    sq._stale = nil
    if win.catcher then
        win.catcher:Hide()
    end
    sq:Hide()
    if F.HideSpellBar then
        F.HideSpellBar(win.key)
    end
    win.frame:Hide()
    win.name = nil
    win.pending = nil
end

function F.HidePins()
    if F.InLockdown() then
        return
    end
    for slot = 1, #wins do
        local win = wins[slot]
        if win then
            -- 0.5.0 review MF3: hide only. The name and the unit on the square stay
            -- so a secure toggle click can bring the frame back in combat (the
            -- unit cannot be set in combat). The next layout binds it afresh, and
            -- a pin removed while off is cleared by LayoutPins when it is on again.
            if F.HideSpellBar then
                F.HideSpellBar(win.key)
            end
            win.frame:Hide()
        end
    end
end

local function SetTag(win)
    local h = win.handle
    local parts = {}
    if win.pending then
        parts[#parts + 1] = win.pending
    else
        local focus = F.MemberName and F.MemberName("focus") or nil
        if focus and focus == win.name then
            parts[#parts + 1] = "Focus"
        end
        if F.db and F.db.pinLock then
            parts[#parts + 1] = "Locked"
        end
    end
    local text = table.concat(parts, ", ")
    if h.tagText:GetText() ~= text then
        h.tagText:SetText(text)
    end
    local n = win.name or ""
    if h.nameText:GetText() ~= n then
        h.nameText:SetText(n)
    end
end

function F.RefreshPinLabels()
    for slot = 1, #wins do
        local win = wins[slot]
        if win and win.name then
            SetTag(win)
        end
    end
end

-- Out of combat: create, place, size and point every pinned frame.
function F.LayoutPins()
    if F.InLockdown() then
        F.pendingSecure = true
        F.Log("lockdown", "queued pins")
        return
    end
    local db = DB()
    if not F.IsOn() and not F.prebuilding then
        F.HidePins()
        return
    end
    local size = L.NormalizeSize(db.frameSize)
    local strip = F.stripShown and true or false
    local rects, w, h = L.PinRects(size, strip)
    local roster = RosterUnits()
    local order = db.pinOrder or {}
    for slot = 1, MAX do
        local name = order[slot]
        if name then
            local win = EnsureWin(slot)
            local changed = win.name ~= name
            win.name = name
            win.pending = nil
            local f = win.frame
            f:SetScale(db.pinScale or 1)
            f:SetSize(w, h)
            local hr = rects.handle
            win.handle:ClearAllPoints()
            win.handle:SetPoint("TOPLEFT", f, "TOPLEFT", hr.x, -hr.y)
            win.handle:SetSize(hr.w, hr.h)
            win.handle.nameText:SetWidth(math.max(hr.w - 60, 20))
            local cr = rects.cell
            local sq = win.square
            sq:ClearAllPoints()
            sq:SetPoint("TOPLEFT", f, "TOPLEFT", cr.x, -cr.y)
            sq:SetSize(cr.w, cr.h)
            if F.LayoutUnitButtonChildren then
                F.LayoutUnitButtonChildren(sq, size, "raid", nil)
            end
            local unit = roster[name]
            sq:SetAttribute("unit", unit)
            sq:SetAttribute("*type1", "target")
            sq:SetAttribute("ctrl-type2", "focus")
            sq._unit = unit
            sq._pinName = name
            sq._pinGUID = nil
            if unit and type(UnitGUID) == "function" then
                local g, gTag = Plain(UnitGUID(unit))
                if gTag == "ok" and type(g) == "string" and g ~= "" then
                    sq._pinGUID = g
                end
            end
            sq._name = name
            sq._stale = nil
            if win.catcher and rects and rects.cell then
                local cell = rects.cell
                local bottom = cell.y + cell.h
                if rects.strip then
                    local edge = rects.strip.y + rects.strip.h
                    if edge > bottom then
                        bottom = edge
                    end
                end
                win.catcher:ClearAllPoints()
                win.catcher:SetPoint("TOPLEFT", f, "TOPLEFT", cell.x, -cell.y)
                win.catcher:SetSize(cell.w, bottom - cell.y)
                win.catcher:Hide()
            end
            sq:Show()
            if strip and unit and F.LayoutSpellBar then
                F.LayoutSpellBar(win.key, f, size, rects.strip, unit, { name = name, pin = name, parent = f })
            elseif F.HideSpellBar then
                F.HideSpellBar(win.key)
            end
            if changed or not f:IsShown() then
                f:Show()
            end
            f:SetAlpha(1)
            PlaceWin(win)
            SetTag(win)
        elseif wins[slot] then
            ClearWin(wins[slot])
        end
    end
    F.Log("pins", "n=" .. tostring(#order) .. (strip and " spells" or ""))
end

-- After a UI scale or screen change: same spot on screen.
function F.PlacePins()
    if F.InLockdown() then
        F.pendingSecure = true
        return
    end
    for slot = 1, #wins do
        local win = wins[slot]
        if win and win.name then
            PlaceWin(win)
        end
    end
end

-- In combat after a pin or unpin: show what is waiting (looks only).
function F.PaintPinsPending()
    local db = DB()
    for slot = 1, #wins do
        local win = wins[slot]
        if win and win.name then
            if not db.pins[win.name] then
                win.pending = "Removed after combat"
                win.frame:SetAlpha(0.45)
            elseif db.pinOrder[slot] ~= win.name then
                win.pending = "Moves after combat"
            end
            SetTag(win)
        end
    end
end

local function Gray(win, text)
    local sq = win.square
    F.SetUnitButtonText(sq.nameText, win.name or "")
    F.SetUnitButtonText(sq.pctText, text)
    F.SetUnitButtonBar(sq.healthBar, 0, 1)
    if sq.healthBar.fill and sq.healthBar.fill.SetColorTexture then
        sq.healthBar.fill:SetColorTexture(0.27, 0.29, 0.31, 1)
    end
    F.HideUnitButtonDebuffs(sq)
    if F.SetMemberCure then
        F.SetMemberCure(win.key, nil)
    end
end

local function UpdateWin(win, debuffs)
    local sq = win.square
    local unit = sq._unit
    if not unit then
        Gray(win, "Not in group")
        win.frame:SetAlpha(win.pending and 0.45 or 0.6)
        return
    end
    local exists = true
    if UnitExists then
        local e, tag = Plain(UnitExists(unit))
        if tag == "ok" then
            exists = e and true or false
        end
    end
    if not exists then
        -- Left the group: gray now; out of combat the next layout shows "Not in group".
        if F.InLockdown() then
            sq._stale = true
            if F.SetBarStale then
                F.SetBarStale(win.key, true)
            end
            if F.SetPinCatcher then
                F.SetPinCatcher(sq, true)
            end
            Gray(win, "After combat")
        else
            if F.SetPinCatcher then
                F.SetPinCatcher(sq, false)
            end
            Gray(win, "Not in group")
        end
        win.frame:SetAlpha(0.6)
        F.pendingSecure = true
        return
    end
    F.UpdateUnitButton(sq, debuffs)
    local offline = false
    if UnitIsConnected then
        local c, tag = Plain(UnitIsConnected(unit))
        if tag == "ok" and not c then
            offline = true
        end
    end
    if win.pending then
        win.frame:SetAlpha(0.45)
    elseif offline or sq._stale then
        win.frame:SetAlpha(0.6)
    else
        win.frame:SetAlpha(1)
    end
end

function F.UpdatePins()
    if not F.IsOn() then
        return
    end
    for slot = 1, #wins do
        local win = wins[slot]
        if win and win.name then
            UpdateWin(win)
            SetTag(win)
        end
    end
end

function F.UpdatePinUnit(unit, debuffs)
    for slot = 1, #wins do
        local win = wins[slot]
        if win and win.name and win.square._unit == unit then
            UpdateWin(win, debuffs)
        end
    end
end

-- Stop a drag when combat starts (moving a frame that holds secure buttons is
-- not allowed in combat). Called on PLAYER_REGEN_DISABLED.
function F.StopPinDrags()
    for slot = 1, #wins do
        local win = wins[slot]
        if win and win.moving then
            win.moving = nil
            if not F.InLockdown() then
                win.frame:StopMovingOrSizing()
                SavePlace(win)
            end
        end
    end
end

-- For /frf log and the sim: what a pinned frame shows and where it is saved.
function F.PinState(name)
    local db = DB()
    local p = db.pins[name]
    if not p then
        return nil
    end
    local st = { fx = p.fx, fy = p.fy, hide = p.hide }
    for slot = 1, #wins do
        local win = wins[slot]
        if win and win.name == name then
            st.slot = slot
            st.unit = win.square._unit
            st.shown = win.frame:IsShown()
            st.alpha = win.frame.GetAlpha and win.frame:GetAlpha() or nil
            st.pct = win.square.pctText and win.square.pctText:GetText() or nil
            st.stale = win.square._stale
            st.tag = win.handle.tagText:GetText()
        end
    end
    return st
end
