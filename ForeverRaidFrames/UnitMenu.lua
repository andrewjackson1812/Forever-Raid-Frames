-- ForeverRaidFrames 0.6.4 — the right-click menu on a square or a pinned frame.
-- Opens from a plain right-click (a post-hook of the secure click, one frame
-- later: MemberPick.lua F.OnSquareClick) or a right-click on a pinned frame's
-- name bar. Our own insecure frame, so it opens and works in combat.
-- Closes on a click anywhere else (GLOBAL_MOUSE_DOWN is registered only while
-- it is shown), on Escape (UISpecialFrames), and when a row is used.
--
-- Set focus: the addon cannot set focus itself (the client only lets its own
-- secure code do that). The "Set focus" row is a separate secure button
-- (SecureActionButtonTemplate, type "focus") laid over the row while the menu
-- is open out of combat; your click on it is what sets focus. It is not a child
-- of the menu, so the menu stays insecure. Secure buttons cannot be shown or
-- moved in combat, so in combat the row points to Ctrl + right-click, which
-- every square has as a secure focus click.
--
-- 0.6.4 (Claude's 0.6.3 review, should-fix): the secure Set focus button is made
-- once out of combat (PLAYER_LOGIN via F.UnitMenuPrebuild, or the first
-- PLAYER_REGEN_ENABLED after a login in combat), never inside a click in
-- combat. A first right-click in combat builds only the insecure menu; its
-- Set focus row shows the Ctrl + right-click hint, as any in-combat menu does.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

local NAME = "ForeverRaidFramesUnitMenu"
local FOCUS = "ForeverRaidFramesFocusButton"
local MAX_ROWS = 6
local menu, header, watcher, focusBtn
local built = false
local overlayHideLater = false
local current

local function Plain(v)
    return F.Plain(v)
end

-- True from PLAYER_REGEN_DISABLED (which fires just before the lockdown) to
-- PLAYER_REGEN_ENABLED, or whenever the client says lockdown.
local combatFlag = false
local function InCombat()
    if F.InLockdown() then
        return true
    end
    if not combatFlag then
        return false
    end
    -- A flag left over (the addon was off when combat ended) must not stick.
    if UnitAffectingCombat then
        local c, tag = Plain(UnitAffectingCombat("player"))
        if tag == "ok" and not c then
            combatFlag = false
            return false
        end
    end
    return true
end

local function MouseOver(frame)
    return frame and frame.IsMouseOver and frame:IsMouseOver() == true
end

local function AddSpecial(name)
    if type(_G.UISpecialFrames) ~= "table" then
        return
    end
    local frames = _G.UISpecialFrames
    for i = 1, #frames do
        if frames[i] == name then
            return
        end
    end
    frames[#frames + 1] = name
end

local function HideOverlay()
    if not focusBtn or not focusBtn:IsShown() then
        return
    end
    if F.InLockdown() then
        -- Should not happen (it is hidden as combat starts); make it invisible
        -- and hide it when combat ends.
        focusBtn:SetAlpha(0)
        overlayHideLater = true
        return
    end
    focusBtn:Hide()
    focusBtn:SetAlpha(1)
end

local function HasSpellButtons()
    local class = F.playerClass
    return class ~= nil and F.SPELL_SLOTS ~= nil and F.SPELL_SLOTS[class] ~= nil
end

-- The rows for one request, top to bottom.
function F.UnitMenuRows(req)
    local rows = {}
    local pinned = F.IsPinned and F.IsPinned(req.name)
    if req.pin then
        rows[#rows + 1] = { key = "pin", label = "Unpin (remove this frame)" }
    elseif pinned then
        rows[#rows + 1] = { key = "pin", label = "Unpin (remove pinned frame)" }
    else
        rows[#rows + 1] = { key = "pin", label = "Pin to own frame" }
    end
    local focusLabel, focusOn = "Set focus", true
    if not req.unit then
        focusLabel, focusOn = "Set focus (not in group)", false
    elseif InCombat() then
        focusLabel, focusOn = "Set focus: Ctrl + right-click (in combat)", false
    elseif not focusBtn then
        -- Not made yet (logged in during combat) or the template failed.
        focusLabel, focusOn = "Set focus: Ctrl + right-click", false
    end
    rows[#rows + 1] = { key = "focus", label = focusLabel, secure = focusOn, disabled = not focusOn }
    if HasSpellButtons() then
        rows[#rows + 1] = { key = "buttons", label = req.pin and "Spell buttons on this frame..." or "Spell buttons for this player..." }
    end
    if req.pin then
        local locked = F.db and F.db.pinLock
        rows[#rows + 1] = { key = "lock", label = locked and "Unlock pinned frames" or "Lock pinned frames" }
        rows[#rows + 1] = { key = "place", label = "Reset this frame's place" }
    end
    rows[#rows + 1] = { key = "pins", label = "Pinned frames..." }
    return rows
end

local ACTIONS = {
    pin = function(req)
        if F.TogglePin then
            F.TogglePin(req.pin or req.name)
        end
    end,
    focus = function(req)
        if not req.unit then
            print("Forever Raid Frames: " .. tostring(req.name) .. " is not in your group.")
        else
            print("Forever Raid Frames: in combat, Ctrl + right-click a square to set focus.")
        end
    end,
    buttons = function(req)
        if req.pin then
            F.OpenPinPicker(req.pin)
        else
            F.OpenMemberPicker(req.name)
        end
    end,
    lock = function()
        F.SetPinLock(not (F.db and F.db.pinLock))
    end,
    place = function(req)
        F.ResetPinPlace(req.pin)
    end,
    pins = function()
        if F.OpenPinsPanel then
            F.OpenPinsPanel()
        end
    end,
}

-- 0.4.1: secure combat backstop for the Set focus button (see Build). Set up out
-- of combat only; if the menu is first built in combat, it waits for
-- PLAYER_REGEN_ENABLED (F.UnitMenuCombatEnd).
local backstopDone = false
local function InstallCombatBackstop()
    if backstopDone or not focusBtn or not RegisterStateDriver or F.InLockdown() then
        return
    end
    local ok1 = pcall(focusBtn.SetAttribute, focusBtn, "_onstate-incombat", 'if newstate == "1" or newstate == 1 then self:Hide() end')
    local ok2 = pcall(RegisterStateDriver, focusBtn, "incombat", "[combat] 1; 0")
    backstopDone = ok1 and ok2
end

-- The insecure menu frame and its rows. Safe in combat (plain frames only).
local function Build()
    if built then
        return
    end
    local r = L.UnitMenuRects(MAX_ROWS)
    menu = CreateFrame("Frame", NAME, UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(menu, { strata = "FULLSCREEN_DIALOG" })
    end
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:SetSize(r.window.w, r.window.h)
    menu:Hide()
    AddSpecial(NAME)
    local bg = menu:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.07, 0.08, 0.11, 1)
    menu._frfBg = bg
    local border = menu:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", menu, "TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.78, 0.70, 0.39, 1)

    header = menu:CreateFontString(nil, "OVERLAY")
    header:SetFontObject(GameFontNormal)
    header:SetJustifyH("LEFT")
    header:SetWordWrap(false)
    header:SetPoint("TOPLEFT", menu, "TOPLEFT", r.header.x, -r.header.y)
    header:SetSize(r.header.w, r.header.h)

    menu.rows = {}
    for i = 1, MAX_ROWS do
        local rect = r.rows[i]
        local row = CreateFrame("Button", NAME .. "Row" .. i, menu)
        row:EnableMouse(true)
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", rect.x, -rect.y)
        row:SetSize(rect.w, rect.h)
        local hi = row:CreateTexture(nil, "HIGHLIGHT")
        hi:SetAllPoints()
        hi:SetColorTexture(1, 0.85, 0.4, 0.18)
        local label = row:CreateFontString(nil, "OVERLAY")
        label:SetFontObject(GameFontHighlightSmall)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        label:SetPoint("LEFT", row, "LEFT", 6, 0)
        label:SetWidth(rect.w - 12)
        row.label = label
        row:SetScript("OnClick", function(self)
            local req, key = current, self._key
            menu:Hide()
            local fn = key and ACTIONS[key]
            if fn and req and not self._secure then
                fn(req)
            end
        end)
        row:Hide()
        menu.rows[i] = row
    end

    watcher = CreateFrame("Frame", NAME .. "Watch", UIParent)
    watcher:SetScript("OnEvent", function(_, event)
        if event ~= "GLOBAL_MOUSE_DOWN" or not menu:IsShown() then
            return
        end
        if MouseOver(menu) or MouseOver(focusBtn) then
            return
        end
        menu:Hide()
    end)
    menu:SetScript("OnShow", function()
        pcall(watcher.RegisterEvent, watcher, "GLOBAL_MOUSE_DOWN")
    end)
    menu:SetScript("OnHide", function()
        pcall(watcher.UnregisterEvent, watcher, "GLOBAL_MOUSE_DOWN")
        HideOverlay()
        current = nil
    end)
    F.unitMenu = menu
    built = true
end

-- 0.6.4: the secure Set focus button, made once and only out of combat
-- (CreateFrame from a secure template, SetFrameStrata, SetAttribute and Hide on
-- a protected frame are refused to addon code in combat). Returns the button
-- or nil (in combat, or the template is missing).
local function EnsureFocusButton()
    if focusBtn then
        return focusBtn
    end
    if InCombat() then
        return nil
    end
    -- The secure Set focus button. Parent UIParent (not the menu).
    -- 0.4.1 (Claude review of 0.4.0, design point 1, optional backstop): the button
    -- also inherits SecureHandlerStateTemplate, whose OnAttributeChanged runs the
    -- "_onstate-<id>" snippet when a state driver changes "state-<id>". The driver
    -- sets state-incombat to "1" in combat (made the number 1 by the driver) and
    -- "0" otherwise; the snippet hides the button on "1". Restricted code may hide
    -- a protected frame in combat, so if the PLAYER_REGEN_DISABLED path ever missed
    -- it, the invisible secure button cannot stay over the game for the fight.
    -- Both are set once here, out of combat only.
    local ok, b = pcall(CreateFrame, "Button", FOCUS, UIParent, "SecureActionButtonTemplate,SecureHandlerStateTemplate")
    if not ok or not b then
        return nil
    end
    focusBtn = b
    focusBtn:SetFrameStrata("FULLSCREEN_DIALOG")
    focusBtn:RegisterForClicks("LeftButtonUp")
    -- 0.6.3: run on mouse-up whatever ActionButtonUseKeyDown says (see SpellBar.lua).
    focusBtn:SetAttribute("useOnKeyDown", false)
    focusBtn:SetAttribute("type1", "focus")
    focusBtn:SetAttribute("unit", nil)
    InstallCombatBackstop()
    local fhi = focusBtn:CreateTexture(nil, "HIGHLIGHT")
    fhi:SetAllPoints()
    fhi:SetColorTexture(1, 0.85, 0.4, 0.18)
    local flabel = focusBtn:CreateFontString(nil, "OVERLAY")
    flabel:SetFontObject(GameFontHighlightSmall)
    flabel:SetJustifyH("LEFT")
    flabel:SetWordWrap(false)
    flabel:SetPoint("LEFT", focusBtn, "LEFT", 6, 0)
    flabel:SetText("Set focus")
    focusBtn.label = flabel
    focusBtn:HookScript("OnClick", function()
        F.Log("focus", "menu " .. tostring(current and current.name))
        if menu and menu:IsShown() then
            menu:Hide()
        end
    end)
    focusBtn:Hide()
    F.unitMenuFocus = focusBtn
    return focusBtn
end

-- Cursor position in UIParent units, or the screen center.
local function CursorSpot()
    local W = Plain(UIParent:GetWidth()) or 1024
    local H = Plain(UIParent:GetHeight()) or 768
    local pe = Plain(UIParent:GetEffectiveScale()) or 1
    local x, y = W / 2, H / 2
    if GetCursorPosition then
        local cx, cy = GetCursorPosition()
        cx, cy = Plain(cx), Plain(cy)
        if type(cx) == "number" and type(cy) == "number" and pe > 0 then
            x, y = cx / pe, cy / pe
        end
    end
    return x, y, W, H
end

-- req = { name = player, pin = pinned name or nil, unit = unit token or nil }
function F.OpenUnitMenu(req)
    if type(req) ~= "table" or type(req.name) ~= "string" then
        return
    end
    Build()
    -- 0.6.4: out of combat only; in combat this returns nil and makes nothing.
    EnsureFocusButton()
    if menu:IsShown() then
        menu:Hide()
    end
    current = req
    local rows = F.UnitMenuRows(req)
    local r = L.UnitMenuRects(#rows)
    menu:SetSize(r.window.w, r.window.h)
    header:SetText(req.pin and (req.name .. " (pinned)") or req.name)
    local focusRect
    for i = 1, MAX_ROWS do
        local row, e = menu.rows[i], rows[i]
        if e then
            row._key = e.key
            row._secure = e.secure
            row.label:SetText(e.secure and "" or e.label)
            if e.disabled then
                row.label:SetTextColor(0.55, 0.55, 0.55, 1)
            else
                row.label:SetTextColor(0.92, 0.92, 0.88, 1)
            end
            row:Show()
            if e.secure then
                focusRect = r.rows[i]
            end
        else
            row._key = nil
            row:Hide()
        end
    end
    local x, y, W, H = CursorSpot()
    local mw, mh = r.window.w, r.window.h
    x = math.max(0, math.min(x, W - mw))
    y = math.max(mh, math.min(y, H))
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    menu:Show()
    if menu.Raise then
        menu:Raise()
    end
    if focusRect and focusBtn and not InCombat() then
        focusBtn:SetAttribute("unit", req.unit)
        focusBtn:ClearAllPoints()
        focusBtn:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x + focusRect.x, y - focusRect.y)
        focusBtn:SetSize(focusRect.w, focusRect.h)
        focusBtn:SetAlpha(1)
        focusBtn:Show()
    end
    F.Log("menu", (req.pin and "pin " or "square ") .. req.name)
end

function F.CloseUnitMenu()
    if menu and menu:IsShown() then
        menu:Hide()
    end
end

-- PLAYER_REGEN_DISABLED (fires as combat starts, before the lockdown).
function F.UnitMenuCombatStart()
    combatFlag = true
    if F.StopPinDrags then
        F.StopPinDrags()
    end
    if menu and menu:IsShown() then
        -- The secure row goes; the menu stays, showing the in-combat focus hint.
        local req = current
        HideOverlay()
        if req then
            F.OpenUnitMenu(req)
        end
    end
end

-- PLAYER_REGEN_ENABLED.
function F.UnitMenuCombatEnd()
    combatFlag = false
    -- 0.6.4: a login in combat could not make the Set focus button; make it now.
    EnsureFocusButton()
    InstallCombatBackstop()
    if overlayHideLater and focusBtn and not F.InLockdown() then
        overlayHideLater = false
        focusBtn:Hide()
        focusBtn:SetAlpha(1)
    end
end

-- 0.6.4: PLAYER_LOGIN (Core.lua). Make the menu and the secure Set focus button
-- now, out of combat, so the first right-click of a session (even in combat)
-- never creates a secure frame. Nothing is shown and no events are registered.
function F.UnitMenuPrebuild()
    Build()
    EnsureFocusButton()
end
