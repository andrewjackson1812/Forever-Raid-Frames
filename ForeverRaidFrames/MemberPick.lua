-- ForeverRaidFrames 0.4.0 — per-player spell button choice.
-- Tim picks which of his spell buttons show on each player's frame. The choice
-- is keyed by the character's name and saved on this character
-- (ForeverRaidFramesDB.memberHide[name][slotKey] = true means hidden). Anyone
-- not customized gets every button. A debuff Cleanse can remove still shows
-- only Cleanse on that frame (SpellBar.lua).
--
-- Open it: Shift + right-click a player's square, "Per-player buttons..." in
-- the options window or the minimap icon menu, or /frf buttons [name].
-- Choices save at once. Moving or hiding secure buttons is not allowed in
-- combat, so a change made in combat is queued and applied when combat ends.
--
-- 0.4.0: the same window also edits a pinned frame's own buttons (mode "pin",
-- saved in db.pins[name].hide, Pins.lua). That never changes the player's
-- square in the main frames, and the main choice never changes a pinned frame.
-- A plain right-click on a square now opens the right-click menu (UnitMenu.lua).

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

local PANEL = "ForeverRaidFramesPicker"

local panel, rows, nameFS, statusFS, resetAllBtn
local armed = false
local armFrame
local Disarm
local curName
local built = false
local openRequest
local titleFS, helpFS, slashFS, resetBtn

-- 0.4.0: what the window edits. "member": the player's square in the main
-- frames (db.memberHide). "pin": that player's pinned frame (db.pins[name].hide).
local mode = "member"
local MODES = {
    member = {
        hidden = function(n) return F.MemberHidden(n) end,
        isCustom = function(n) return F.MemberIsCustom(n) end,
        set = function(n, key, shown) F.MemberSetSlot(n, key, shown) end,
        reset = function(n) F.MemberReset(n) end,
        hideAll = function(n) F.MemberHideAll(n) end,
        resetAll = function() F.MemberResetAll() end,
        names = function() return F.RosterNames() end,
        title = "Spell buttons per player",
        help = "Tick the buttons this player gets. Not customized means every button. If the player has a debuff Cleanse can remove, only Cleanse shows.",
        slash = "Opens with: /frf buttons [name]",
        resetLabel = "Reset player",
        custom = "Custom buttons for this player.",
    },
    pin = {
        hidden = function(n) return F.PinHidden and F.PinHidden(n) or nil end,
        isCustom = function(n) return F.PinIsCustom and F.PinIsCustom(n) or false end,
        set = function(n, key, shown) if F.PinSetSlot then F.PinSetSlot(n, key, shown) end end,
        reset = function(n) if F.PinResetButtons then F.PinResetButtons(n) end end,
        hideAll = function(n) if F.PinHideAll then F.PinHideAll(n) end end,
        resetAll = function() if F.PinResetAllButtons then F.PinResetAllButtons() end end,
        names = function() return F.PinNames and F.PinNames() or {} end,
        title = "Spell buttons on a pinned frame",
        help = "Tick the buttons this pinned frame gets. Only the pinned frame changes, not the player's square in the main frames. A debuff Cleanse can remove still shows only Cleanse.",
        slash = "Opens with: /frf pins buttons [name]",
        resetLabel = "Reset frame",
        custom = "Custom buttons on this pinned frame.",
    },
}
local function M()
    return MODES[mode] or MODES.member
end

local function Plain(v)
    return F.Plain(v)
end

local function SetText(fs, text)
    if not fs then
        return
    end
    if fs.GetText and fs:GetText() == text then
        return
    end
    fs:SetText(text or "")
end

-- Plain name of a unit, or nil (secret, missing).
function F.MemberName(unit)
    if type(unit) ~= "string" or not UnitName then
        return nil
    end
    local n = UnitName(unit)
    local p, tag = Plain(n)
    if tag == "ok" and type(p) == "string" and p ~= "" then
        return p
    end
    return nil
end

function F.MemberHidden(name)
    local db = F.db
    if type(name) ~= "string" or type(db) ~= "table" or type(db.memberHide) ~= "table" then
        return nil
    end
    return db.memberHide[name]
end

function F.MemberIsCustom(name)
    local t = F.MemberHidden(name)
    return type(t) == "table" and next(t) ~= nil
end

local function SlotDefs()
    local class = F.playerClass
    if not class and UnitClass then
        local _, file = UnitClass("player")
        local f, tag = Plain(file)
        if tag == "ok" and type(f) == "string" then
            class = f
        end
    end
    return class and F.SPELL_SLOTS and F.SPELL_SLOTS[class] or nil
end

local function ApplyChange(name)
    F.Save()
    if F.ApplyMember then
        F.ApplyMember(name)
    end
    if F.InLockdown() then
        F.pendingSecure = true
        print("Forever Raid Frames: " .. tostring(name) .. "'s buttons change when you leave combat.")
    end
end

function F.MemberSetSlot(name, key, shown)
    local db = F.db
    if type(name) ~= "string" or type(key) ~= "string" or type(db) ~= "table" then
        return
    end
    if type(db.memberHide) ~= "table" then
        db.memberHide = {}
    end
    local t = db.memberHide[name]
    if shown then
        if t then
            t[key] = nil
            if next(t) == nil then
                db.memberHide[name] = nil
            end
        end
    else
        if not t then
            t = {}
            db.memberHide[name] = t
        end
        t[key] = true
    end
    ApplyChange(name)
end

-- Back to the default (every button) for one player.
function F.MemberReset(name)
    local db = F.db
    if type(db) ~= "table" or type(db.memberHide) ~= "table" or db.memberHide[name] == nil then
        return
    end
    db.memberHide[name] = nil
    ApplyChange(name)
end

function F.MemberHideAll(name)
    local db = F.db
    local defs = SlotDefs()
    if type(name) ~= "string" or type(db) ~= "table" or not defs then
        return
    end
    if type(db.memberHide) ~= "table" then
        db.memberHide = {}
    end
    local t = {}
    for i = 1, #defs do
        t[defs[i].key] = true
    end
    db.memberHide[name] = t
    ApplyChange(name)
end

function F.MemberResetAll()
    local db = F.db
    if type(db) ~= "table" then
        return
    end
    db.memberHide = {}
    F.Save()
    if F.ApplyAllBars then
        F.ApplyAllBars()
    end
    if F.InLockdown() then
        F.pendingSecure = true
        print("Forever Raid Frames: buttons change when you leave combat.")
    end
end

-- Names in the current group, in square order (own name included).
function F.RosterNames()
    local out, seen = {}, {}
    local list = F.buttons or {}
    for i = 1, #list do
        local b = list[i]
        if b and b._unit and b._name and not seen[b._name] then
            seen[b._name] = true
            out[#out + 1] = b._name
        end
    end
    if #out == 0 then
        local me = F.MemberName("player")
        if me then
            out[1] = me
        end
    end
    return out
end

-- Second-click confirmation for "Reset all".
local ARM_SECONDS = 4

Disarm = function()
    if not armed then
        return
    end
    armed = false
    if armFrame then
        armFrame:SetScript("OnUpdate", nil)
    end
    if resetAllBtn and resetAllBtn.label then
        resetAllBtn.label:SetText("Reset all")
    end
end

local function Arm()
    armed = true
    if not armFrame then
        armFrame = CreateFrame("Frame", PANEL .. "Arm", UIParent)
    end
    local waited = 0
    armFrame:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + (tonumber(elapsed) or 0)
        if waited >= ARM_SECONDS then
            Disarm()
            if F.RefreshPicker then
                F.RefreshPicker()
            end
        end
    end)
    if resetAllBtn and resetAllBtn.label then
        resetAllBtn.label:SetText("Click again")
    end
    SetText(statusFS, "Click again to reset all")
end

local function Refresh()
    Disarm()
    if not built then
        return
    end
    local defs = SlotDefs() or {}
    SetText(nameFS, curName or "(no player)")
    local hidden = curName and M().hidden(curName) or nil
    for i = 1, #rows do
        local row = rows[i]
        local def = defs[i]
        if def and curName then
            local r = F.resolvedSlots and F.resolvedSlots[i]
            local known = not r or r.known
            local on = not (hidden and hidden[def.key])
            row.check:SetText(on and "X" or "")
            local label = (r and r.name) or def.name
            if def.greater then
                label = label .. "  (Shift: Greater)"
            elseif def.shiftOnly then
                label = label .. "  (Shift + click)"
            end
            if not known then
                label = label .. "  (not known)"
            end
            row.label:SetText(label)
            if known then
                row.label:SetTextColor(0.92, 0.92, 0.88, 1)
            else
                row.label:SetTextColor(0.50, 0.50, 0.50, 1)
            end
            row:Show()
        else
            row:Hide()
        end
    end
    local custom = curName and M().isCustom(curName)
    local line = custom and M().custom or "Default: every button."
    if F.InLockdown() then
        line = line .. " In combat: changes apply when combat ends."
    else
        line = line .. " Changes apply right away."
    end
    SetText(statusFS, line)
    SetText(titleFS, M().title)
    SetText(helpFS, M().help)
    SetText(slashFS, M().slash)
    if resetBtn and resetBtn.label then
        SetText(resetBtn.label, M().resetLabel)
    end
end

F.RefreshPicker = function()
    Refresh()
end

local function Cycle(dir)
    local names = M().names()
    if #names == 0 then
        return
    end
    local idx
    for i = 1, #names do
        if names[i] == curName then
            idx = i
        end
    end
    if not idx then
        idx = (dir > 0) and 0 or 1
    end
    idx = idx + dir
    if idx < 1 then
        idx = #names
    elseif idx > #names then
        idx = 1
    end
    curName = names[idx]
    Refresh()
end

local function MakeButton(parent, name, rect, text, onClick)
    local b = CreateFrame("Button", name, parent)
    b:EnableMouse(true)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    b:SetSize(rect.w, rect.h)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.18, 0.21, 0.27, 1)
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlightSmall)
    fs:SetPoint("CENTER")
    fs:SetText(text)
    b.label = fs
    b:SetScript("OnClick", onClick)
    return b
end

local function Build()
    if built then
        return
    end
    local defs = SlotDefs() or {}
    local n = math.max(#defs, 1)
    local r = L.PickerRects(n)
    panel = CreateFrame("Frame", PANEL, UIParent)
    panel:SetFrameStrata("DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(panel)
    end
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetSize(r.window.w, r.window.h)
    panel:SetPoint("CENTER", UIParent, "CENTER", -260, 0)
    panel:Hide()
    if type(_G.UISpecialFrames) == "table" then
        local frames = _G.UISpecialFrames
        local found = false
        for i = 1, #frames do
            if frames[i] == PANEL then
                found = true
                break
            end
        end
        if not found then
            frames[#frames + 1] = PANEL
        end
    end
    local titleBar = CreateFrame("Frame", PANEL .. "Title", panel)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        panel:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        panel:StopMovingOrSizing()
        if F.MarkOptionsMoved then
            F.MarkOptionsMoved(panel)
        end
    end)
    titleBar:SetPoint("TOPLEFT", panel, "TOPLEFT", r.titleBar.x, -r.titleBar.y)
    titleBar:SetSize(r.titleBar.w, r.titleBar.h)
    if F.PaintOptionsChrome then
        F.PaintOptionsChrome(panel, titleBar)
    else
        local bg = panel:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.07, 0.08, 0.11, 1)
        local tbg = titleBar:CreateTexture(nil, "ARTWORK")
        tbg:SetAllPoints()
        tbg:SetColorTexture(0.11, 0.13, 0.16, 1)
    end
    local title = titleBar:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(GameFontNormal)
    title:SetPoint("LEFT", titleBar, "LEFT", 12, 0)
    title:SetText("Spell buttons per player")
    titleFS = title
    -- Close button: child of the title bar with a higher frame level so the
    -- drag bar cannot eat the click (same rule as the options window).
    local closeBtn = CreateFrame("Button", PANEL .. "Close", titleBar)
    closeBtn:EnableMouse(true)
    if type(closeBtn.RegisterForClicks) == "function" then
        closeBtn:RegisterForClicks("LeftButtonUp")
    end
    if type(closeBtn.SetFrameLevel) == "function" and type(titleBar.GetFrameLevel) == "function" then
        closeBtn:SetFrameLevel((titleBar:GetFrameLevel() or 1) + 5)
    end
    closeBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", r.close.x, -r.close.y)
    closeBtn:SetSize(r.close.w, r.close.h)
    local cfs = closeBtn:CreateFontString(nil, "OVERLAY")
    cfs:SetFontObject(GameFontHighlight)
    cfs:SetPoint("CENTER")
    cfs:SetText("X")
    closeBtn:SetScript("OnClick", function()
        panel:Hide()
    end)
    F.pickerClose = closeBtn

    MakeButton(panel, PANEL .. "Prev", r.prev, "<", function()
        Cycle(-1)
    end)
    MakeButton(panel, PANEL .. "Next", r.next, ">", function()
        Cycle(1)
    end)
    nameFS = panel:CreateFontString(nil, "OVERLAY")
    nameFS:SetFontObject(GameFontNormal)
    nameFS:SetJustifyH("CENTER")
    nameFS:SetWordWrap(false)
    nameFS:SetPoint("TOPLEFT", panel, "TOPLEFT", r.player.x, -r.player.y)
    nameFS:SetSize(r.player.w, r.player.h)

    rows = {}
    for i = 1, n do
        local rect = r.rows[i]
        local btn = CreateFrame("Button", PANEL .. "Row" .. i, panel)
        btn:EnableMouse(true)
        btn:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
        btn:SetSize(rect.w, rect.h)
        local box = btn:CreateTexture(nil, "ARTWORK")
        box:SetSize(16, 16)
        box:SetPoint("LEFT", btn, "LEFT", 0, 0)
        box:SetColorTexture(0.18, 0.20, 0.24, 1)
        local check = btn:CreateFontString(nil, "OVERLAY")
        check:SetFontObject(GameFontHighlight)
        check:SetPoint("CENTER", box, "CENTER", 0, 0)
        btn.check = check
        local fs = btn:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontNormal)
        fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
        fs:SetJustifyH("LEFT")
        btn.label = fs
        local idx = i
        btn:SetScript("OnClick", function()
            local d = (SlotDefs() or {})[idx]
            if not d or not curName then
                return
            end
            local hidden = M().hidden(curName)
            local isOn = not (hidden and hidden[d.key])
            M().set(curName, d.key, not isOn)
            Refresh()
        end)
        rows[i] = btn
    end

    MakeButton(panel, PANEL .. "HideAll", r.hideAll, "Hide all", function()
        if curName then
            M().hideAll(curName)
            Refresh()
        end
    end)
    resetBtn = MakeButton(panel, PANEL .. "Reset", r.reset, "Reset player", function()
        if curName then
            M().reset(curName)
            Refresh()
        end
    end)
    -- Reset all wipes every player's picks, so it needs a second click: the first
    -- click arms it ("Click again to reset all" shows in the status line and the
    -- button says "Click again"); any other action, closing the window, or about
    -- four seconds disarm it.
    resetAllBtn = MakeButton(panel, PANEL .. "ResetAll", r.resetAll, "Reset all", function()
        if not armed then
            Arm()
            return
        end
        Disarm()
        M().resetAll()
        Refresh()
    end)
    panel:HookScript("OnHide", function()
        Disarm()
    end)

    local help = panel:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(GameFontDisableSmall)
    help:SetJustifyH("LEFT")
    help:SetWordWrap(true)
    help:SetPoint("TOPLEFT", panel, "TOPLEFT", r.help.x, -r.help.y)
    help:SetSize(r.help.w, r.help.h)
    help:SetText(MODES.member.help)
    helpFS = help

    statusFS = panel:CreateFontString(nil, "OVERLAY")
    statusFS:SetFontObject(GameFontHighlightSmall)
    statusFS:SetJustifyH("LEFT")
    statusFS:SetWordWrap(true)
    statusFS:SetPoint("TOPLEFT", panel, "TOPLEFT", r.status.x, -r.status.y)
    statusFS:SetSize(r.status.w, r.status.h)

    local slash = panel:CreateFontString(nil, "OVERLAY")
    slash:SetFontObject(GameFontDisableSmall)
    slash:SetJustifyH("LEFT")
    slash:SetPoint("TOPLEFT", panel, "TOPLEFT", r.slash.x, -r.slash.y)
    slash:SetSize(r.slash.w, r.slash.h)
    slash:SetText(MODES.member.slash)
    slashFS = slash

    built = true
end

-- name: the player to show first (nil = target, then yourself).
function F.OpenMemberPicker(name)
    if not SlotDefs() then
        print("Forever Raid Frames: spell buttons are for paladins only.")
        return
    end
    Build()
    mode = "member"
    local pick = name
    if not pick then
        local t = F.MemberName("target")
        local names = F.RosterNames()
        for i = 1, #names do
            if names[i] == t then
                pick = t
            end
        end
        pick = pick or names[1] or F.MemberName("player")
    end
    curName = pick
    Refresh()
    if F.PlaceConfigSubWindow then
        local placed = F.PlaceConfigSubWindow(panel)
        if placed == "default" and not panel._frfUserMoved then
            panel:ClearAllPoints()
            panel:SetPoint("CENTER", UIParent, "CENTER", -260, 0)
        end
    end
    panel:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(panel)
    elseif panel.Raise then
        panel:Raise()
    end
end

-- 0.4.0: the same window for one pinned frame's own buttons.
-- name: a pinned player (nil = the first pinned frame).
function F.OpenPinPicker(name)
    if not SlotDefs() then
        print("Forever Raid Frames: spell buttons are for paladins only.")
        return
    end
    local names = F.PinNames and F.PinNames() or {}
    if #names == 0 then
        print("Forever Raid Frames: no pinned frames. Right-click a player's square and choose Pin to own frame.")
        return
    end
    local pick
    for i = 1, #names do
        if names[i] == name then
            pick = names[i]
        end
    end
    if name and not pick then
        print("Forever Raid Frames: " .. tostring(name) .. " is not pinned.")
        return
    end
    Build()
    mode = "pin"
    curName = pick or names[1]
    Refresh()
    if F.PlaceConfigSubWindow then
        local placed = F.PlaceConfigSubWindow(panel)
        if placed == "default" and not panel._frfUserMoved then
            panel:ClearAllPoints()
            panel:SetPoint("CENTER", UIParent, "CENTER", -260, 0)
        end
    end
    panel:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(panel)
    elseif panel.Raise then
        panel:Raise()
    end
end

-- Which list the window is showing (for the sim and /frf log).
function F.PickerMode()
    return mode, curName, panel and panel:IsShown() or false
end

function F.ToggleMemberPicker()
    if panel and panel:IsShown() and mode == "member" then
        panel:Hide()
        return
    end
    F.OpenMemberPicker()
end

-- Right-click on a square (post-hook of the secure click). Our windows open one
-- frame later from our own OnUpdate, never inside the click hook.
--   Shift + right-click: spell buttons (the player's, or the pinned frame's).
--   Right-click (no modifier): the right-click menu (UnitMenu.lua).
--   Ctrl + right-click: nothing here; the secure template sets focus.
local opener
function F.OnSquareClick(btn, mouseButton)
    local mb = Plain(mouseButton)
    if mb ~= "RightButton" then
        return
    end
    local shift = IsShiftKeyDown and Plain(IsShiftKeyDown())
    local ctrl = IsControlKeyDown and Plain(IsControlKeyDown())
    local alt = IsAltKeyDown and Plain(IsAltKeyDown())
    if ctrl == true or alt == true then
        return
    end
    local name = btn and (btn._pinName or btn._name) or nil
    openRequest = {
        kind = (shift == true) and "buttons" or "menu",
        name = name,
        none = not name,
        pin = btn and btn._pinName or nil,
        unit = btn and btn._unit or nil,
    }
    if not opener then
        opener = CreateFrame("Frame", "ForeverRaidFramesPickerOpener", UIParent)
    end
    opener:SetScript("OnUpdate", function(self)
        self:SetScript("OnUpdate", nil)
        local req = openRequest
        openRequest = nil
        if not req then
            return
        end
        if req.none then
            print("Forever Raid Frames: cannot read this player's name right now.")
            return
        end
        if req.kind == "menu" then
            if F.OpenUnitMenu then
                F.OpenUnitMenu(req)
            end
        elseif req.pin then
            F.OpenPinPicker(req.pin)
        else
            F.OpenMemberPicker(req.name)
        end
    end)
end
