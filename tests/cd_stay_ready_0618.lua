-- ForeverRaidFrames 0.6.19: ready flash stays until the spell is used. Lua 5.1.
-- Run: lua5.1 tests/cd_stay_ready_0618.lua

local ROOT = arg[0]:match("^(.*)/tests/cd_stay_ready_0618%.lua$") or "."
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
        _shown = false, _scripts = {}, _events = {}, _text = "",
        _w = 100, _h = 40, _mouse = false, _movable = false,
        _clamped = false, _drag = nil, _cx = 960, _cy = 540, _alpha = 1,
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
            elseif key == "Show" then
                self._shown = true
            elseif key == "Hide" then
                self._shown = false
                local hide = self._scripts.OnHide
                if type(hide) == "function" then
                    hide(self)
                end
            elseif key == "IsShown" or key == "IsVisible" then
                return self._shown == true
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
            elseif key == "SetScale" then
                self._scale = a
            elseif key == "GetScale" then
                return self._scale or 1
            elseif key == "SetAlpha" then
                self._alpha = a
            elseif key == "GetAlpha" then
                return self._alpha
            elseif key == "SetSize" then
                self._w, self._h = a, b
            elseif key == "SetWidth" then
                self._w = a
            elseif key == "SetHeight" then
                self._h = a
            elseif key == "GetWidth" then
                return self._w or 100
            elseif key == "GetHeight" then
                return self._h or 40
            elseif key == "GetEffectiveScale" then
                return 1
            elseif key == "GetCenter" then
                return self._cx, self._cy
            elseif key == "CreateTexture" or key == "CreateFontString" then
                return widget()
            elseif key == "RegisterEvent" or key == "RegisterUnitEvent" then
                self._events[a] = true
            elseif key == "UnregisterEvent" then
                self._events[a] = nil
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "SetTexture" then
                self._texture = a
            elseif key == "EnableMouse" then
                self._mouse = a ~= false
            elseif key == "SetMovable" then
                self._movable = a ~= false
            elseif key == "SetClampedToScreen" then
                self._clamped = a ~= false
            elseif key == "RegisterForDrag" then
                self._drag = a
            elseif key == "StartMoving" then
                self._moving = true
            elseif key == "StopMovingOrSizing" then
                self._moving = false
            elseif key == "SetDontSavePosition" then
                self._dontSave = a
            elseif key == "GetFrameLevel" then
                return 1
            elseif key == "SetFrameLevel" then
                self._level = a
            elseif key == "SetCooldown" then
                self._swipe = { a, b }
            elseif key == "SetHideCountdownNumbers" then
                self._hideNumbers = a
            elseif key == "SetHitRectInsets" then
                self._hitInsets = { a, b, c, d }
            elseif key == "GetHitRectInsets" then
                local h = self._hitInsets or {}
                return h[1], h[2], h[3], h[4]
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
_G.UIParent._w = 1920
_G.UIParent._h = 1080
_G.UISpecialFrames = {}
_G.SlashCmdList = {}
function _G.print() end
function _G.UnitClass()
    return "Paladin", "PALADIN"
end
function _G.IsInGroup()
    return _G.__group == true
end
function _G.InCombatLockdown()
    return _G.__lock == true
end
function _G.UnitAffectingCombat()
    return _G.__lock == true
end
function _G.GetTime()
    return _G.__time or 1000
end
function _G.time()
    return 1000
end
function _G.GetNumGroupMembers()
    return _G.__group and 5 or 0
end

_G.__sounds = {}
function _G.PlaySound(kit, channel)
    _G.__sounds[#_G.__sounds + 1] = { kit = kit, channel = channel }
end
_G.SOUNDKIT = {
    READY_CHECK = 8960,
    RAID_WARNING = 8959,
    ALARM_CLOCK_WARNING_3 = 12889,
    MAP_PING = 3175,
    LEVELUP = 888,
    AUCTION_WINDOW_OPEN = 5274,
    TELL_MESSAGE = 3081,
}

_G.__cd = {}
_G.C_Spell = {
    GetSpellCooldown = function(id)
        return _G.__cd[id]
    end,
    GetSpellInfo = function(id)
        if id == 20930 or id == "Holy Shock" then
            return { name = "Holy Shock", spellID = 20930, iconID = 135928 }
        end
        if id == 20216 or id == "Divine Favor" then
            return { name = "Divine Favor", spellID = 20216, iconID = 135915 }
        end
        return nil
    end,
}
_G.C_SpellBook = {
    IsSpellKnown = function(id)
        return id == 20930 or id == 20216
    end,
}

local order = {
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua", "Frames.lua",
    "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua",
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
check(F.VERSION == "0.6.21", "version is 0.6.21")

local function ready(id)
    _G.__cd[id] = { duration = 0, startTime = _G.__time or 1000, isActive = false, isOnGCD = false }
end

local function cooling(id, dur)
    _G.__cd[id] = { duration = dur or 10, startTime = _G.__time or 1000, isActive = true, isOnGCD = false }
end

local function flashFrame()
    return _G.ForeverRaidFramesCooldownFlash
end

local function flashShown()
    local f = flashFrame()
    return f ~= nil and f:IsShown() == true
end

local function flashText()
    local f = flashFrame()
    return f and f.text and f.text:GetText() or nil
end

local function soundCount()
    return #_G.__sounds
end

local function resetSounds()
    _G.__sounds = {}
end

local function fire(event, a, b, c, d, e)
    local ev = F.cooldownEventFrame
    local handler = ev and ev:GetScript("OnEvent")
    check(type(handler) == "function", "cooldown event handler exists for " .. tostring(event))
    if type(handler) == "function" then
        handler(ev, event, a, b, c, d, e)
    end
end

local function runFade(dt)
    local f = flashFrame()
    local fade = f and f:GetScript("OnUpdate")
    if type(fade) == "function" then
        fade(f, dt)
    end
end

-- Layout: Stay until used fits in 1-column and 2-column panels.
for n = 0, 16 do
    local issues = L.FlashPanelIssues(n, 1)
    if #issues > 0 then
        for i = 1, #issues do
            io.stderr:write("PANEL " .. n .. ": " .. issues[i] .. "\n")
        end
    end
    check(#issues == 0, "flash panel layout clean at " .. n .. " spells, got " .. tostring(#issues))
    local rects = L.FlashPanelRects(n, 1)
    check(rects.stayUntilUsed ~= nil, "Stay until used rect exists at " .. n .. " spells")
    check(rects.stayUntilUsed and rects.stayUntilUsed.label == "Stay until used",
        "Stay until used label is American English")
    check(rects.window.h <= 820,
        "flash panel stays under 820 px at " .. n .. " spells, got " .. tostring(rects.window.h))
end
-- S3: 0-16 spells and 0-3 procs, 1-column and 2-column, no overlap or clip.
for n = 0, 16 do
    for p = 0, 3 do
        local issues = L.FlashPanelIssues(n, p)
        local bad = 0
        for i = 1, #issues do
            if issues[i]:find("overlap", 1, true) or issues[i]:find("outside", 1, true)
                or issues[i]:find("clip", 1, true) then
                bad = bad + 1
                io.stderr:write("PANEL " .. n .. "/" .. p .. ": " .. issues[i] .. "\n")
            end
        end
        check(bad == 0, "flash panel has no overlap or clip at " .. n .. " spells, " .. p .. " procs")
        local rects = L.FlashPanelRects(n, p)
        if n <= 7 then
            check(rects.window.w == 440, n .. " spells use the 1-column panel")
        else
            check(rects.window.w == 640, n .. " spells use the 2-column panel")
        end
    end
end
local oneCol = L.FlashPanelRects(7, 1)
local twoCol = L.FlashPanelRects(13, 1)
check(oneCol.window.w == 440, "7 spells stay in the 1-column panel")
check(twoCol.window.w == 640, "13 spells stay in the 2-column panel")
check(oneCol.stayUntilUsed.y > oneCol.countdown.y, "Stay until used sits under the countdown checkbox")
check(twoCol.window.h < 820, "13-spell panel stays well under 820 px, got " .. tostring(twoCol.window.h))
check(twoCol.lookRows[2].label.y - (twoCol.lookRows[1].label.y + twoCol.lookRows[1].label.h) >= 2,
    "Look rows keep 2 px between the 22 px controls")
check(twoCol.savePreview.y - (twoCol.preview.y + twoCol.preview.h) >= 6,
    "Preview and Save rows keep breathing room")
check(twoCol.resetLook.y - (twoCol.savePreview.y + twoCol.savePreview.h) >= 6,
    "Save and Reset rows keep breathing room")
check(twoCol.help.y - (twoCol.resetLook.y + twoCol.resetLook.h) >= 4,
    "help text keeps breathing room under Reset/Test")

F.InitDB()
F.started = true
_G.__time = 5000
_G.__group = true
_G.__lock = true
F.db.shown = false
ready(20930)
ready(20216)
F.SetFlashEnabled(true)
F.RefreshFlashSpells()
F.ScanCooldowns(true)

-- Default On, persists across /reload.
check(F.FlashStayUntilUsed() == true, "stayUntilUsed defaults to true")
check(F.db.flash.stayUntilUsed == true, "InitDB writes stayUntilUsed true")
F.SetFlashStayUntilUsed(false)
check(F.db.flash.stayUntilUsed == false, "stayUntilUsed false is saved")
check(_G.ForeverRaidFramesDB.flash.stayUntilUsed == false, "SavedVariables keep stayUntilUsed false")
F.InitDB()
check(F.FlashStayUntilUsed() == false, "stayUntilUsed false survives reload")
F.SetFlashStayUntilUsed(true)
F.InitDB()
check(F.FlashStayUntilUsed() == true, "stayUntilUsed true survives reload")
_G.ForeverRaidFramesDB.flash.stayUntilUsed = nil
F.InitDB()
check(F.FlashStayUntilUsed() == true, "missing stayUntilUsed normalizes to true")

F.SetFlashEnabled(true)
F.RefreshFlashSpells()
F.db.flash.spells.divinefavor = true
ready(20930)
ready(20216)
F.ScanCooldowns(true)

-- stayUntilUsed false keeps the 1.2 s fade, including S2 drag pause.
F.SetFlashStayUntilUsed(false)
_G.__time = 6000
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.flashCount = 0
F.ScanCooldowns()
check((F.flashCount or 0) >= 1, "ready flash still fires when stayUntilUsed is off")
check(flashShown() == true, "fade flash is shown")
local fade = flashFrame() and flashFrame():GetScript("OnUpdate")
check(type(fade) == "function", "stayUntilUsed false keeps the 1.2 s fade OnUpdate")
flashFrame():GetScript("OnDragStart")(flashFrame())
fade(flashFrame(), 2.0)
check(flashShown() == true, "fade flash stays shown while dragging past 1.2 s")
check((flashFrame().elapsed or 0) == 0, "fade does not advance while dragging")
flashFrame():GetScript("OnDragStop")(flashFrame())
fade(flashFrame(), 2.0)
check(flashShown() ~= true, "fade flash hides after 1.2 s once the drag ends")

-- Stay until used: full alpha past 1.2 s, sound once.
F.SetFlashStayUntilUsed(true)
F.SetFlashSpellSound("holyshock", "readycheck")
ready(20930)
ready(20216)
F.ScanCooldowns(true)
resetSounds()
_G.__time = 7000
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.flashCount = 0
F.ScanCooldowns()
check((F.flashCount or 0) >= 1, "stay-until-used ready flash fires")
check(flashShown() == true, "stay-until-used flash is shown")
check(flashText() == "Holy Shock ready", "stay flash names Holy Shock, got " .. tostring(flashText()))
check(flashFrame():GetScript("OnUpdate") == nil, "stay-until-used flash has no 1.2 s fade OnUpdate")
local insets = flashFrame()._hitInsets or {}
check(insets[1] == 82 and insets[2] == 82 and insets[3] == 0 and insets[4] == 40,
    "stay flash hit rect is inset to the icon, got "
        .. tostring(insets[1]) .. "," .. tostring(insets[2]) .. ","
        .. tostring(insets[3]) .. "," .. tostring(insets[4]))
check(math.abs((flashFrame():GetAlpha() or 0) - 1) < 0.001, "stay flash is at full look alpha")
check(F.ReadyPendingHas("holyshock") == true, "Holy Shock is in readyPending")
check(soundCount() == 1, "ready sound plays once on the stay transition, got " .. tostring(soundCount()))
_G.__time = 7002
F.ScanCooldowns()
check(flashShown() == true, "stay flash is still shown past 1.2 s")
check(math.abs((flashFrame():GetAlpha() or 0) - 1) < 0.001, "stay flash stays at full alpha past 1.2 s")
check(soundCount() == 1, "stay flash does not replay the ready sound, got " .. tostring(soundCount()))

-- Casting via cooldown hides immediately.
cooling(20930, 10)
F.ScanCooldowns()
check(F.ReadyPendingHas("holyshock") ~= true, "returning to cooldown clears Holy Shock from readyPending")
check(flashShown() ~= true, "casting hides the stay flash immediately")

-- UNIT_SPELLCAST_SUCCEEDED hides immediately, before the cooldown read.
ready(20930)
F.ScanCooldowns(true)
_G.__time = 8000
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(flashShown() == true, "stay flash is up before the cast event")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Holy Shock", nil, nil, 20930)
check(flashShown() ~= true, "UNIT_SPELLCAST_SUCCEEDED hides the stay flash immediately")
check(F.ReadyPendingHas("holyshock") ~= true, "cast event clears Holy Shock from readyPending")

-- Two spells ready together: casting A shows B without replaying B's sound.
F.SetFlashSpellSound("divinefavor", "raidwarning")
ready(20930)
ready(20216)
F.ScanCooldowns(true)
resetSounds()
_G.__time = 9000
cooling(20930, 10)
cooling(20216, 20)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(flashText() == "Holy Shock ready", "first ready spell is Holy Shock")
check(soundCount() == 1, "Holy Shock ready sound plays once")
_G.__time = 9002
ready(20216)
F.ScanCooldowns()
check(flashText() == "Divine Favor ready", "most recent ready spell is Divine Favor, got " .. tostring(flashText()))
check(soundCount() == 2, "Divine Favor ready sound plays once, got " .. tostring(soundCount()))
check(F.ReadyPendingHas("holyshock") == true and F.ReadyPendingHas("divinefavor") == true,
    "both ready spells stay in readyPending")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Holy Shock", nil, nil, 20930)
check(flashShown() == true, "casting Holy Shock leaves Divine Favor on screen")
check(flashText() == "Divine Favor ready", "remaining pending spell is shown, got " .. tostring(flashText()))
check(soundCount() == 2, "re-showing Divine Favor does not replay its sound, got " .. tostring(soundCount()))
fire("UNIT_SPELLCAST_SUCCEEDED", "player", 20216)
check(flashShown() ~= true, "casting Divine Favor hides the flash")
check(#F.readyPending == 0, "readyPending is empty after both spells are used")

-- Leaving combat clears and hides.
ready(20930)
F.ScanCooldowns(true)
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(flashShown() == true, "stay flash is up before combat ends")
_G.__lock = false
fire("PLAYER_REGEN_ENABLED")
check(flashShown() ~= true, "leaving combat hides the stay flash")
check(#F.readyPending == 0, "leaving combat clears readyPending")

-- Leaving the group clears and hides.
_G.__lock = true
ready(20930)
F.ScanCooldowns(true)
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(flashShown() == true, "stay flash is up before leaving the group")
_G.__group = false
F.ScanCooldowns()
check(flashShown() ~= true, "leaving the group hides the stay flash")
check(#F.readyPending == 0, "leaving the group clears readyPending")
_G.__group = true

-- Disabling the spell clears and hides.
ready(20930)
F.ScanCooldowns(true)
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(flashShown() == true, "stay flash is up before the spell is disabled")
F.SetFlashSpell("holyshock", false)
check(flashShown() ~= true, "disabling the spell hides the stay flash")
check(F.ReadyPendingHas("holyshock") ~= true, "disabling the spell clears it from readyPending")
F.SetFlashSpell("holyshock", true)

-- Login / reload with an already-ready spell does not show a stay flash.
ready(20930)
ready(20216)
fire("PLAYER_ENTERING_WORLD")
check(flashShown() ~= true, "login with an already-ready spell does not show a stay flash")
check(#F.readyPending == 0, "login does not fill readyPending")

-- Preview clears a live stay flash.
_G.__lock = true
ready(20930)
F.ScanCooldowns(true)
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(flashShown() == true, "stay flash is up before preview")
_G.__lock = false
F.OpenAlertPreview()
check(#F.readyPending == 0, "opening preview clears readyPending")
F.CancelAlertPreview()

-- Out-of-combat Test still fades after 1.2 s.
_G.__lock = false
_G.__group = true
F.OpenFlashPanel()
local testBtn = _G.ForeverRaidFramesFlashTest
check(testBtn ~= nil, "Cooldowns Test button exists")
testBtn:GetScript("OnClick")(testBtn)
check(flashShown() == true, "out-of-combat Test shows the flash")
check(type(flashFrame():GetScript("OnUpdate")) == "function", "out-of-combat Test keeps the 1.2 s fade")
runFade(1.3)
check(flashShown() ~= true, "out-of-combat Test fades out after 1.2 s")

-- S1: Test in combat must not drop a ready flash that is still waiting.
_G.__lock = true
_G.__group = true
ready(20930)
F.ScanCooldowns(true)
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(flashShown() == true, "stay flash is up before the in-combat Test")
check(flashText() == "Holy Shock ready", "in-combat stay flash names Holy Shock")
check(F.ReadyPendingHas("holyshock") == true, "Holy Shock is pending before the in-combat Test")
testBtn = _G.ForeverRaidFramesFlashTest
check(testBtn ~= nil, "Cooldowns Test button exists for the in-combat Test")
testBtn:GetScript("OnClick")(testBtn)
check(type(flashFrame():GetScript("OnUpdate")) == "function", "in-combat Test starts the 1.2 s fade")
runFade(1.3)
check(flashShown() == true, "in-combat Test restores the waiting ready flash after 1.2 s")
check(flashText() == "Holy Shock ready",
    "restored flash still reads Holy Shock ready, got " .. tostring(flashText()))
check(F.ReadyPendingHas("holyshock") == true, "in-combat Test leaves Holy Shock in readyPending")
check(#F.readyPending == 1, "readyPending stays intact after the in-combat Test, got " .. tostring(#F.readyPending))
check(flashFrame():GetScript("OnUpdate") == nil, "restored stay flash has no fade OnUpdate")

-- Stay checkbox is on the panel.
local stayBtn = _G.ForeverRaidFramesFlashStay
check(stayBtn ~= nil, "Stay until used checkbox exists")
check(stayBtn.label and stayBtn.label:GetText() == "Stay until used",
    "checkbox label is Stay until used, got " .. tostring(stayBtn.label and stayBtn.label:GetText()))
check(stayBtn.check and stayBtn.check:GetText() == "X", "Stay until used starts checked")
stayBtn:GetScript("OnClick")(stayBtn)
check(F.FlashStayUntilUsed() == false, "clicking Stay until used turns it off")
stayBtn:GetScript("OnClick")(stayBtn)
check(F.FlashStayUntilUsed() == true, "clicking Stay until used turns it back on")

-- Dragging the staying flash saves its place.
_G.__lock = true
ready(20930)
F.ScanCooldowns(true)
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(flashShown() == true, "stay flash is shown for the drag test")
local flash = flashFrame()
check(flash._drag == "LeftButton" or flash._mouse == true, "stay flash stays movable with LeftButton")
flash:GetScript("OnDragStart")(flash)
check(flash.isDragging == true, "stay flash drag sets isDragging")
flash:SetPoint("CENTER", _G.UIParent, "CENTER", 36, 72)
flash._cx, flash._cy = 996, 612
flash:GetScript("OnDragStop")(flash)
check(flash.isDragging ~= true, "stay flash drag stop clears isDragging")
check(F.SavedAlertLook("flash").x == 36 and F.SavedAlertLook("flash").y == 72,
    "dragging the stay flash saves the place")
check(flashShown() == true, "stay flash remains shown after the drag")
check(flash:GetScript("OnUpdate") == nil, "stay flash still has no fade after the drag")

local src = io.open(ADDON .. "/CooldownFlash.lua", "r"):read("*a")
local code = src:gsub("%-%-[^\n]*", "")
check(code:find("SetPropagateKeyboardInput", 1, true) == nil, "CooldownFlash does not call SetPropagateKeyboardInput")
check(code:find("stayUntilUsed", 1, true) ~= nil, "CooldownFlash stores stayUntilUsed")
check(code:find("UNIT_SPELLCAST_SUCCEEDED", 1, true) ~= nil, "CooldownFlash listens for UNIT_SPELLCAST_SUCCEEDED")

io.write(string.format("cd_stay_ready_0618: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
