-- ForeverRaidFrames 0.7.1: optional Hide PvP Honor bar. Lua 5.1.
-- Run: lua5.1 tests/hide_bg_honor_bar_0622.lua

local ROOT = arg[0]:match("^(.*)/tests/hide_bg_honor_bar_0622%.lua$") or "."
local ADDON = ROOT .. "/ForeverRaidFrames"

local fails, checks = 0, 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then
        fails = fails + 1
        io.stderr:write("FAIL: " .. msg .. "\n")
    end
end

local function widget()
    local w = {
        _shown = true, _scripts = {}, _events = {}, _text = "",
        _w = 100, _h = 40, _mouse = false, _movable = false,
        _clamped = false, _drag = nil, _alpha = 1, _scale = 1,
        _hideCalls = 0, _showCalls = 0, _alphaCalls = 0, _getAlphaCalls = 0,
    }
    local mt = {}
    function mt.__index(_, key)
        if type(key) ~= "string" or not key:match("^[A-Z]") then
            return nil
        end
        return function(self, a, b, c, d, e)
            if key == "SetScript" then
                self._scripts[a] = b
            elseif key == "GetScript" then
                return self._scripts[a]
            elseif key == "HookScript" then
                local prev = self._scripts[a]
                self._scripts[a] = function(...)
                    if type(prev) == "function" then
                        prev(...)
                    end
                    if type(b) == "function" then
                        b(...)
                    end
                end
            elseif key == "Show" then
                self._shown = true
                self._showCalls = (self._showCalls or 0) + 1
            elseif key == "Hide" then
                self._shown = false
                self._hideCalls = (self._hideCalls or 0) + 1
                local hide = self._scripts.OnHide
                if type(hide) == "function" then
                    hide(self)
                end
            elseif key == "IsShown" or key == "IsVisible" then
                return self._shown == true
            elseif key == "SetAlpha" then
                self._alpha = a
                self._alphaCalls = (self._alphaCalls or 0) + 1
            elseif key == "GetAlpha" then
                self._getAlphaCalls = (self._getAlphaCalls or 0) + 1
                return self._alpha
            elseif key == "SetText" then
                self._text = a
            elseif key == "GetText" then
                return self._text
            elseif key == "SetPoint" then
                self._point = { a, b, c, d, e }
            elseif key == "GetPoint" then
                local p = self._point or {}
                return p[1], p[2], p[3], p[4], p[5]
            elseif key == "ClearAllPoints" then
                self._point = nil
            elseif key == "SetWidth" or key == "SetHeight" or key == "SetSize" then
                if key == "SetWidth" then
                    self._w = a
                elseif key == "SetHeight" then
                    self._h = a
                else
                    self._w, self._h = a, b
                end
            elseif key == "GetWidth" then
                return self._w or 100
            elseif key == "GetHeight" then
                return self._h or 40
            elseif key == "EnableMouse" then
                self._mouse = a
            elseif key == "CreateTexture" or key == "CreateFontString" then
                return widget()
            elseif key == "RegisterEvent" then
                self._events[a] = true
            elseif key == "UnregisterEvent" then
                self._events[a] = nil
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "GetFrameLevel" then
                return 1
            elseif key == "SetFrameLevel" then
                self._level = a
            elseif key == "SetFrameStrata" then
                self._strata = a
            elseif key == "GetName" then
                return self._name
            elseif key == "SetAllPoints" or key == "SetFontObject" or key == "SetJustifyH"
                or key == "SetJustifyV" or key == "SetWordWrap" or key == "RegisterForClicks"
                or key == "SetTextColor" or key == "SetClampedToScreen" or key == "SetMovable"
                or key == "RegisterForDrag" or key == "SetToplevel" then
                return
            end
            return nil
        end
    end
    setmetatable(w, mt)
    return w
end

function _G.CreateFrame(_, name)
    local f = widget()
    f._name = name
    if type(name) == "string" then
        _G[name] = f
    end
    return f
end

_G.UIParent = _G.CreateFrame("Frame", "UIParent")
_G.UISpecialFrames = {}
_G.SlashCmdList = {}
function _G.print() end
function _G.UnitClass()
    return "Paladin", "PALADIN"
end
function _G.IsInGroup()
    return false
end
function _G.IsInRaid()
    return false
end
function _G.GetTime()
    return 1000
end
function _G.time()
    return 1000
end
function _G.InCombatLockdown()
    return _G.__lock == true
end

_G.__inInstance = false
_G.__instanceType = "none"
function _G.IsInInstance()
    return _G.__inInstance == true, _G.__instanceType
end

function _G.hooksecurefunc(tbl, method, hook)
    if type(tbl) == "string" then
        local name = tbl
        local orig = _G[name]
        _G[name] = function(...)
            local r = orig(...)
            hook(...)
            return r
        end
        return
    end
    local orig = tbl[method]
    tbl[method] = function(...)
        local r = orig(...)
        hook(...)
        return r
    end
end

_G.StatusTrackingBarInfo = {
    BarsEnum = { Experience = 1, Honor = 2, Reputation = 3 },
}

local honorBar = _G.CreateFrame("Frame", "HonorStatusBar")
honorBar._name = "HonorStatusBar"
honorBar.barIndex = 2
local overlayText = widget()
overlayText._text = "Honor 0 / 5500"
honorBar.OverlayFrame = { Text = overlayText }

local fadeAnim = widget()
fadeAnim._hookCalls = 0
fadeAnim._playing = false
fadeAnim.IsPlaying = function(self)
    return self._playing == true
end
fadeAnim.HookScript = function(self, event, fn)
    self._hookCalls = (self._hookCalls or 0) + 1
    local prev = self._scripts[event]
    self._scripts[event] = function(...)
        if type(prev) == "function" then
            prev(...)
        end
        if type(fn) == "function" then
            fn(...)
        end
    end
end

local mainBar = _G.CreateFrame("Frame", "MainStatusTrackingBarContainer")
mainBar._name = "MainStatusTrackingBarContainer"
mainBar._alpha = 1
mainBar.bars = { [2] = honorBar }
mainBar.shownBarIndex = 2
mainBar.HonorStatusBar = honorBar
mainBar.OverlayFrame = { Text = overlayText }
mainBar.FadeInAnimation = fadeAnim

_G.StatusTrackingBarManager = {
    barContainers = { mainBar },
    UpdateBarsShown = function()
        -- Blizzard may restore the bar when it refreshes Status Bar 1.
        mainBar._alpha = 1
    end,
}

_G.EditModeManagerFrame = {
    _active = false,
    IsEditModeActive = function(self)
        return self._active == true
    end,
    EnterEditMode = function(self)
        self._active = true
    end,
    ExitEditMode = function(self)
        self._active = false
    end,
}

local order = {
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "RaidDebuffData.lua",
    "Core.lua", "HonorBar.lua", "Frames.lua", "SpellBar.lua", "MemberPick.lua", "Pins.lua",
    "UnitMenu.lua", "PinsPanel.lua", "CooldownFlash.lua", "ProcAlert.lua",
    "AlertLook.lua", "RetBar.lua", "SecureToggle.lua", "BossAlert.lua",
    "RaidDebuffFocus.lua", "Range.lua", "Settings.lua", "MinimapButton.lua",
    "IconMenu.lua",
}
for i = 1, #order do
    local path = ADDON .. "/" .. order[i]
    local fn, err = loadfile(path)
    if not fn then
        io.stderr:write("LOAD FAIL " .. tostring(err) .. "\n")
        os.exit(1)
    end
    local ok, runerr = pcall(fn)
    if not ok then
        io.stderr:write("RUN FAIL " .. path .. "\n" .. tostring(runerr) .. "\n")
        os.exit(1)
    end
end

local F = _G.ForeverRaidFrames
local L = _G.ForeverRaidFrames_Layout
check(F.VERSION == "0.7.1", "version is 0.7.1")
check(type(F.HideBgHonorBarOn) == "function", "HideBgHonorBarOn exists")
check(type(F.SetHideBgHonorBar) == "function", "SetHideBgHonorBar exists")
check(type(F.ApplyBgHonorBar) == "function", "ApplyBgHonorBar exists")

local function resetBar()
    mainBar._alpha = 1
    mainBar._shown = true
    mainBar._hideCalls = 0
    mainBar._showCalls = 0
    mainBar._alphaCalls = 0
    mainBar._getAlphaCalls = 0
    honorBar._hideCalls = 0
    honorBar._showCalls = 0
    fadeAnim._playing = false
end

local function blizzardUntouched()
    return (mainBar._hideCalls or 0) == 0 and (mainBar._showCalls or 0) == 0
        and (honorBar._hideCalls or 0) == 0 and (honorBar._showCalls or 0) == 0
end

-- Default off: even in a battleground, do not touch Status Bar 1.
_G.ForeverRaidFramesDB = nil
F.InitDB()
check(F.db.hideBgHonorBar == false, "hideBgHonorBar defaults to false")
check(F.HideBgHonorBarOn() == false, "HideBgHonorBarOn is false by default")
resetBar()
_G.__inInstance = true
_G.__instanceType = "pvp"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "default off leaves MainStatusTrackingBarContainer alpha at 1 in a BG")
check(mainBar._alphaCalls == 0, "default off never calls SetAlpha on Status Bar 1")
check(blizzardUntouched(), "default off never Hide/Show Blizzard status bars")

-- Turning on outside a BG hides the Honor bar everywhere.
resetBar()
_G.__inInstance = false
_G.__instanceType = "none"
F.SetHideBgHonorBar(true)
check(F.db.hideBgHonorBar == true, "SetHideBgHonorBar(true) saves the setting")
check(mainBar:GetAlpha() == 0, "toggle on outside a BG (none / Stormwind) hides the Honor bar")
check(blizzardUntouched(), "hiding outside a BG never Hide/Show Blizzard frames")
_G.__instanceType = "raid"
_G.__inInstance = true
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "toggle on in a raid hides the Honor bar")

-- Entering a BG with the toggle on sets alpha to 0, including after UpdateBarsShown.
resetBar()
_G.__inInstance = true
_G.__instanceType = "pvp"
local ev = F.bgHonorEventFrame
check(ev ~= nil, "enabling the toggle creates the honor-bar event frame")
if ev and ev:GetScript("OnEvent") then
    ev:GetScript("OnEvent")(ev, "PLAYER_ENTERING_WORLD")
end
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "entering a BG with toggle on sets Status Bar 1 alpha to 0")
check(blizzardUntouched(), "hiding in a BG never Hide/Show Blizzard frames")
_G.StatusTrackingBarManager:UpdateBarsShown()
check(mainBar:GetAlpha() == 0, "UpdateBarsShown re-hides Status Bar 1 in a BG")
if ev and ev:GetScript("OnEvent") then
    ev:GetScript("OnEvent")(ev, "ZONE_CHANGED_NEW_AREA")
end
check(mainBar:GetAlpha() == 0, "ZONE_CHANGED_NEW_AREA keeps Status Bar 1 hidden in a BG")

-- Leaving the BG keeps the Honor bar hidden while the toggle stays on.
_G.__inInstance = false
_G.__instanceType = "none"
if ev and ev:GetScript("OnEvent") then
    ev:GetScript("OnEvent")(ev, "ZONE_CHANGED_NEW_AREA")
else
    F.ApplyBgHonorBar()
end
check(mainBar:GetAlpha() == 0, "leaving the BG keeps Status Bar 1 hidden while the toggle is on")

-- Turning the toggle off mid-BG restores alpha to 1.
resetBar()
_G.__inInstance = true
_G.__instanceType = "pvp"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "mid-BG hide before turning the toggle off")
F.SetHideBgHonorBar(false)
check(F.db.hideBgHonorBar == false, "SetHideBgHonorBar(false) saves off")
check(mainBar:GetAlpha() == 1, "turning the toggle off mid-BG restores alpha to 1")
check(blizzardUntouched(), "toggle off restore never Hide/Show Blizzard frames")

-- Edit Mode active restores alpha to 1 even in a BG.
F.SetHideBgHonorBar(true)
resetBar()
_G.__inInstance = true
_G.__instanceType = "pvp"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "BG hide before opening Edit Mode")
_G.EditModeManagerFrame._active = true
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "Edit Mode active restores alpha to 1 even in a BG")
_G.EditModeManagerFrame:EnterEditMode()
check(mainBar:GetAlpha() == 1, "EnterEditMode hook keeps Status Bar 1 visible")
_G.EditModeManagerFrame._active = false
_G.EditModeManagerFrame:ExitEditMode()
check(mainBar:GetAlpha() == 0, "leaving Edit Mode hides Status Bar 1 again")

-- Combat: SetAlpha only, never Hide() or Show() on Blizzard frames.
resetBar()
_G.__lock = true
_G.__inInstance = true
_G.__instanceType = "pvp"
_G.EditModeManagerFrame._active = false
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "combat hide uses alpha 0")
check(blizzardUntouched(), "combat hide never calls Hide() or Show() on Blizzard frames")
_G.StatusTrackingBarManager:UpdateBarsShown()
check(mainBar:GetAlpha() == 0, "combat UpdateBarsShown still hides with alpha")
check(blizzardUntouched(), "combat UpdateBarsShown never Hide/Show Blizzard frames")
_G.__lock = false

-- Slash command and Settings checkbox stay in sync.
local slash = _G.SlashCmdList.FOREVERRAIDFRAMES
check(type(slash) == "function", "slash handler is registered")
F.ToggleSettings()
local honorBtn = _G.ForeverRaidFramesHideBgHonorBar
check(honorBtn ~= nil, "Hide PvP Honor bar checkbox exists")
slash("honorbar off")
check(F.db.hideBgHonorBar == false, "/frf honorbar off turns the setting off")
check(honorBtn and honorBtn.check and honorBtn.check:GetText() == "", "checkbox clears after /frf honorbar off")
slash("honorbar on")
check(F.db.hideBgHonorBar == true, "/frf honorbar on turns the setting on")
check(honorBtn and honorBtn.check and honorBtn.check:GetText() == "X", "checkbox marks after /frf honorbar on")
slash("honorbar")
check(F.db.hideBgHonorBar == false, "/frf honorbar toggles the setting")
if honorBtn and honorBtn._scripts.OnClick then
    honorBtn._scripts.OnClick(honorBtn)
end
check(F.db.hideBgHonorBar == true, "clicking the checkbox turns Hide PvP Honor bar on")
check(honorBtn and honorBtn.check and honorBtn.check:GetText() == "X", "checkbox shows X after click")
if honorBtn and honorBtn._scripts.OnClick then
    honorBtn._scripts.OnClick(honorBtn)
end
check(F.db.hideBgHonorBar == false, "clicking the checkbox turns Hide PvP Honor bar off")

-- Reputation on Status Bar 1 is left alone.
resetBar()
local savedHonorGlobal = _G.HonorStatusBar
local repBar = widget()
repBar._name = "ReputationStatusBar"
local repText = widget()
repText._text = "Stormwind 1200 / 3000"
repBar.OverlayFrame = { Text = repText }
_G.HonorStatusBar = nil
mainBar.HonorStatusBar = nil
repBar.barIndex = 3
mainBar.bars = { [3] = repBar }
mainBar.shownBarIndex = 3
mainBar.OverlayFrame = { Text = repText }
F.SetHideBgHonorBar(true)
_G.__inInstance = true
_G.__instanceType = "pvp"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "Reputation on Status Bar 1 is not hidden in a BG")
_G.HonorStatusBar = savedHonorGlobal
mainBar.HonorStatusBar = honorBar
mainBar.bars = { [2] = honorBar }
mainBar.shownBarIndex = 2
mainBar.OverlayFrame = { Text = overlayText }
overlayText._text = "Honor 0 / 5500"
honorBar._name = "HonorStatusBar"
F.SetHideBgHonorBar(false)

-- R2 S1: Honor hidden, then Status Bar 1 switches to Reputation in the BG.
local function showHonorBar()
    _G.HonorStatusBar = honorBar
    honorBar._name = "HonorStatusBar"
    honorBar.barIndex = 2
    overlayText._text = "Honor 0 / 5500"
    honorBar.OverlayFrame = { Text = overlayText }
    mainBar.HonorStatusBar = honorBar
    mainBar.bars = { [2] = honorBar }
    mainBar.shownBarIndex = 2
    mainBar.OverlayFrame = { Text = overlayText }
end

local function showOtherBar(name, text, index)
    _G.HonorStatusBar = nil
    local other = widget()
    other._name = name
    other.barIndex = index or 1
    local otherText = widget()
    otherText._text = text
    other.OverlayFrame = { Text = otherText }
    mainBar.HonorStatusBar = nil
    mainBar.bars = { [other.barIndex] = other }
    mainBar.shownBarIndex = other.barIndex
    mainBar.OverlayFrame = { Text = otherText }
    return other, otherText
end

F.SetHideBgHonorBar(true)
resetBar()
showHonorBar()
_G.__inInstance = true
_G.__instanceType = "pvp"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "R2 S1: Honor is hidden in a BG before the switch")
showOtherBar("ReputationStatusBar", "Stormwind 1200 / 3000", 3)
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "R2 S1: switching from Honor to Reputation in a BG restores alpha to 1")

-- R2 S1: nothing shown (unknown) hides, then XP appears and restores.
resetBar()
_G.HonorStatusBar = nil
mainBar.HonorStatusBar = nil
mainBar.bars = {}
mainBar.shownBarIndex = nil
mainBar.OverlayFrame = nil
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "R2 S1: unknown Status Bar 1 is hidden in a BG")
showOtherBar("ExpStatusBar", "XP 1200 / 5500", 1)
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "R2 S1: switching from unknown to XP in a BG restores alpha to 1")

-- R2 N1: Honor Hold reputation is not the Honor bar.
resetBar()
showOtherBar("ReputationStatusBar", "Honor Hold 3000 / 6000", 3)
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "R2 N1: Honor Hold reputation in a BG is not hidden")

-- R2 N2: empty text is unset / unknown, so Status Bar 1 hides in a BG.
resetBar()
_G.HonorStatusBar = nil
local emptyBar = widget()
emptyBar._name = nil
local emptyText = widget()
emptyText._text = ""
emptyBar.OverlayFrame = { Text = emptyText }
mainBar.HonorStatusBar = nil
mainBar.bars = { emptyBar }
mainBar.shownBarIndex = nil
mainBar.OverlayFrame = { Text = emptyText }
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "R2 N2: empty text is treated as unknown and hidden in a BG")

-- R2 S2: hiding writes no _frf field on Blizzard's container.
resetBar()
showHonorBar()
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "R2 S2: Honor is hidden before the field scan")
local frfField = nil
for key in pairs(mainBar) do
    if type(key) == "string" and string.sub(key, 1, 4) == "_frf" then
        frfField = key
        break
    end
end
check(frfField == nil, "R2 S2: no _frf field exists on Blizzard's container after hiding, got " .. tostring(frfField))
check(mainBar._frfHonorSavedAlpha == nil, "R2 S2: saved alpha is not stored on the Blizzard frame")

-- R2 N5: arenas hide the Honor bar and restore on exit.
resetBar()
showHonorBar()
_G.__inInstance = true
_G.__instanceType = "arena"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "R2 N5: arena hides the Honor bar")
_G.__inInstance = false
_G.__instanceType = "none"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "R2 N5: leaving the arena keeps the Honor bar hidden while the toggle is on")
F.SetHideBgHonorBar(false)
check(mainBar:GetAlpha() == 1, "R2 N5: turning the toggle off after leaving the arena restores alpha to 1")

-- 0.7.1: Honor bar shown in Stormwind / open world is hidden by bar index,
-- even when the child bar is unnamed and overlay text is empty.
F.SetHideBgHonorBar(true)
resetBar()
_G.HonorStatusBar = nil
honorBar._name = nil
honorBar.barIndex = 2
overlayText._text = ""
honorBar.OverlayFrame = { Text = overlayText }
mainBar.HonorStatusBar = nil
mainBar.bars = { [2] = honorBar }
mainBar.shownBarIndex = 2
mainBar.OverlayFrame = { Text = overlayText }
_G.__inInstance = false
_G.__instanceType = "none"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "0.7.1: unnamed Honor bar (shownBarIndex 2) is hidden in Stormwind")
check(blizzardUntouched(), "0.7.1: Stormwind hide never Hide/Show Blizzard frames")

-- 0.7.1: name/text fallback still identifies Honor when index is missing.
resetBar()
_G.HonorStatusBar = honorBar
honorBar._name = "HonorStatusBar"
honorBar.barIndex = nil
overlayText._text = "Honor 0 / 5500"
honorBar.OverlayFrame = { Text = overlayText }
mainBar.HonorStatusBar = honorBar
mainBar.bars = { honorBar }
mainBar.shownBarIndex = 1
mainBar.OverlayFrame = { Text = overlayText }
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "0.7.1: name/text fallback still hides the Honor bar")

-- 0.7.1: XP or reputation on Status Bar 1 outside a BG stays visible.
resetBar()
showOtherBar("ExpStatusBar", "XP 1200 / 5500", 1)
_G.__inInstance = false
_G.__instanceType = "none"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "0.7.1: XP on Status Bar 1 outside a BG stays visible")
showOtherBar("ReputationStatusBar", "Stormwind 1200 / 3000", 3)
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "0.7.1: reputation on Status Bar 1 outside a BG stays visible")

-- 0.7.1: unidentified Status Bar 1 outside a BG is not hidden.
resetBar()
_G.HonorStatusBar = nil
mainBar.HonorStatusBar = nil
mainBar.bars = {}
mainBar.shownBarIndex = nil
mainBar.OverlayFrame = nil
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "0.7.1: unknown Status Bar 1 outside a BG is left visible")

-- 0.7.1: switching a hidden Honor container to XP or reputation restores alpha.
resetBar()
showHonorBar()
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "0.7.1: Honor is hidden in Stormwind before the switch")
showOtherBar("ExpStatusBar", "XP 1200 / 5500", 1)
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "0.7.1: switching from Honor to XP outside a BG restores alpha to 1")
showHonorBar()
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "0.7.1: Honor is hidden again after switching back")
showOtherBar("ReputationStatusBar", "Stormwind 1200 / 3000", 3)
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "0.7.1: switching from Honor to reputation outside a BG restores alpha to 1")

-- 0.7.1: FadeInAnimation OnFinished re-hides Honor without writing Blizzard fields.
resetBar()
showHonorBar()
_G.__inInstance = false
_G.__instanceType = "none"
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "0.7.1: Honor is hidden before FadeInAnimation finishes")
local hooksAfterHide = fadeAnim._hookCalls
check(hooksAfterHide >= 1, "0.7.1: FadeInAnimation is hooked once Honor hide runs")
F.ApplyBgHonorBar()
check(fadeAnim._hookCalls == hooksAfterHide, "0.7.1: FadeInAnimation is not double-hooked")
mainBar._alpha = 1
local fadeFinished = fadeAnim._scripts.OnFinished
check(type(fadeFinished) == "function", "0.7.1: FadeInAnimation OnFinished hook exists")
if type(fadeFinished) == "function" then
    fadeFinished(fadeAnim)
end
check(mainBar:GetAlpha() == 0, "0.7.1: FadeInAnimation OnFinished re-applies alpha 0")
check(blizzardUntouched(), "0.7.1: FadeIn re-hide never Hide/Show Blizzard frames")
local fadeFrfField = nil
for key in pairs(mainBar) do
    if type(key) == "string" and string.sub(key, 1, 4) == "_frf" then
        fadeFrfField = key
        break
    end
end
check(fadeFrfField == nil, "0.7.1: FadeIn hook writes no _frf field on the container, got " .. tostring(fadeFrfField))
local fadeAnimFrf = nil
for key in pairs(fadeAnim) do
    if type(key) == "string" and string.sub(key, 1, 4) == "_frf" then
        fadeAnimFrf = key
        break
    end
end
check(fadeAnimFrf == nil, "0.7.1: FadeIn hook writes no _frf field on the animation, got " .. tostring(fadeAnimFrf))

-- FadeIn while Status Bar 1 is XP must not hide the bar.
showOtherBar("ExpStatusBar", "XP 1200 / 5500", 1)
mainBar._alpha = 1
if type(fadeFinished) == "function" then
    fadeFinished(fadeAnim)
end
check(mainBar:GetAlpha() == 1, "0.7.1: FadeInAnimation OnFinished leaves an XP bar visible")

-- Toggle OFF and Edit Mode still restore alpha outside a BG.
resetBar()
showHonorBar()
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "0.7.1: Honor is hidden in Stormwind before toggle off")
F.SetHideBgHonorBar(false)
check(mainBar:GetAlpha() == 1, "0.7.1: toggle OFF outside a BG restores alpha to 1")
F.SetHideBgHonorBar(true)
resetBar()
showHonorBar()
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "0.7.1: Honor is hidden in Stormwind before Edit Mode")
_G.EditModeManagerFrame._active = true
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "0.7.1: Edit Mode active restores alpha outside a BG")
_G.EditModeManagerFrame._active = false
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "0.7.1: leaving Edit Mode outside a BG hides Honor again")
F.SetHideBgHonorBar(false)

-- S1: first hide during FadeInAnimation must not save alpha 0.
F.SetHideBgHonorBar(false)
resetBar()
showHonorBar()
_G.__inInstance = false
_G.__instanceType = "none"
_G.EditModeManagerFrame._active = false
mainBar._alpha = 0
fadeAnim._playing = true
F.SetHideBgHonorBar(true)
check(mainBar:GetAlpha() == 0, "S1: first hide during fade-in still sets alpha 0")
F.SetHideBgHonorBar(false)
check(mainBar:GetAlpha() == 1, "S1: turning the option off after a fade-in hide restores alpha to 1")

F.SetHideBgHonorBar(false)
resetBar()
showHonorBar()
mainBar._alpha = 0
fadeAnim._playing = true
F.SetHideBgHonorBar(true)
check(mainBar:GetAlpha() == 0, "S1: first hide during fade-in before Edit Mode sets alpha 0")
_G.EditModeManagerFrame._active = true
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "S1: entering Edit Mode after a fade-in hide restores alpha to 1")
_G.EditModeManagerFrame._active = false
F.SetHideBgHonorBar(false)

-- S1: GetAlpha() == 0 on first hide, even if FadeInAnimation is not playing.
resetBar()
showHonorBar()
mainBar._alpha = 0
fadeAnim._playing = false
F.SetHideBgHonorBar(true)
check(mainBar:GetAlpha() == 0, "S1: first hide with GetAlpha 0 still sets alpha 0")
F.SetHideBgHonorBar(false)
check(mainBar:GetAlpha() == 1, "S1: turning the option off after GetAlpha 0 restores alpha to 1")

resetBar()
showHonorBar()
mainBar._alpha = 0
fadeAnim._playing = false
F.SetHideBgHonorBar(true)
_G.EditModeManagerFrame._active = true
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 1, "S1: entering Edit Mode after GetAlpha 0 restores alpha to 1")
_G.EditModeManagerFrame._active = false
F.SetHideBgHonorBar(false)

-- N1: FadeIn OnFinished re-applies the full pass if Honor switched to XP.
F.SetHideBgHonorBar(true)
resetBar()
showHonorBar()
F.ApplyBgHonorBar()
check(mainBar:GetAlpha() == 0, "N1: Honor is hidden before fade-in finishes")
showOtherBar("ExpStatusBar", "XP 1200 / 5500", 1)
mainBar._alpha = 1
local n1FadeFinished = fadeAnim._scripts.OnFinished
if type(n1FadeFinished) == "function" then
    n1FadeFinished(fadeAnim)
end
check(mainBar:GetAlpha() == 1, "N1: FadeIn OnFinished restores alpha after Honor switched to XP")
F.SetHideBgHonorBar(false)

-- Layout: checkbox sits on /frf with no overlap; slash list stays short.
local settings = L.SettingsRects()
check(settings.hideBgHonorBar ~= nil, "options rects include Hide PvP Honor bar")
check(settings.hideBgHonorBar.label == "Hide PvP Honor bar", "checkbox label")
check(settings.window.h <= 620, "/frf height stays at most 620, got " .. tostring(settings.window.h))
check(L.SETTINGS_H_MAX == 620, "SETTINGS_H_MAX is 620")
local slist = {}
for k, v in pairs(settings) do
    if type(v) == "table" and type(v.x) == "number" and k ~= "window" and k ~= "titleBar" and k ~= "title" and k ~= "slash" and k ~= "close" and k ~= "content" then
        slist[#slist + 1] = v
    end
end
local issues = L.RectIssues(slist, settings.content.w, settings.content.h)
check(#issues == 0, "Home tab rects stay clean: " .. table.concat(issues, "; "))
local found = false
for i = 1, #L.COMMANDS do
    if L.COMMANDS[i][1]:find("honorbar", 1, true) then
        found = true
    end
end
check(found, "/frf help lists honorbar")
local honorHelp = nil
for i = 1, #L.COMMANDS do
    if L.COMMANDS[i][1]:find("honorbar", 1, true) then
        honorHelp = L.COMMANDS[i][2]
    end
end
check(honorHelp == "hide Honor bar everywhere (default off)", "slash help says hide Honor bar everywhere")
check(L.SlashWindowRects(#L.COMMANDS).window.h < 620, "Slash commands window stays under 620 px")

local toc = io.open(ADDON .. "/ForeverRaidFrames.toc", "r"):read("*a")
check(toc:find("## Version: 0.7.1", 1, true) ~= nil, "TOC version 0.7.1")
check(toc:find("## Interface: 16001", 1, true) ~= nil, "interface stays 16001")

-- Source never Hide/Show Blizzard status bar containers.
local src = io.open(ADDON .. "/HonorBar.lua", "r"):read("*a")
check(src ~= nil, "HonorBar.lua exists")
if src then
    local code = src:gsub("%-%-[^\n]*", "")
    check(not code:find(":Hide%(%)"), "honor-bar helpers never call Hide()")
    check(not code:find(":Show%(%)"), "honor-bar helpers never call Show()")
    check(code:find("SetAlpha", 1, true) ~= nil, "honor-bar helpers hide with SetAlpha")
    check(code:find("hooksecurefunc", 1, true) ~= nil, "honor-bar helpers hook UpdateBarsShown")
    check(code:find("_frfHonorSavedAlpha", 1, true) == nil, "honor-bar helpers never write _frfHonorSavedAlpha")
    check(code:find("__mode", 1, true) ~= nil, "saved alpha lives in a weak-keyed table")
    check(code:find("FadeInAnimation", 1, true) ~= nil, "honor-bar helpers hook FadeInAnimation")
    check(code:find("HookScript", 1, true) ~= nil, "honor-bar helpers use HookScript")
    check(code:find("OnFinished", 1, true) ~= nil, "honor-bar helpers hook FadeIn OnFinished")
    check(code:find("shownBarIndex", 1, true) ~= nil, "honor-bar helpers read shownBarIndex")
    check(code:find("barIndex", 1, true) ~= nil, "honor-bar helpers read barIndex")
end
local settingsSrc = io.open(ADDON .. "/Settings.lua", "r"):read("*a")
check(settingsSrc:find("everywhere", 1, true) ~= nil, "Honor bar tooltip says everywhere")
check(settingsSrc:find("inside battlegrounds and arenas", 1, true) == nil, "Honor bar tooltip no longer limits hide to battlegrounds and arenas")
local coreSrc = io.open(ADDON .. "/Core.lua", "r"):read("*a")
check(coreSrc:find("hooksecurefunc", 1, true) == nil, "Core.lua still does not call hooksecurefunc")

io.write(string.format("hide_bg_honor_bar_0622: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
