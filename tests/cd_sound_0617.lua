-- ForeverRaidFrames 0.6.17: optional per-spell ready sounds. Lua 5.1.
-- Run: lua5.1 tests/cd_sound_0617.lua

local ROOT = arg[0]:match("^(.*)/tests/cd_sound_0617%.lua$") or "."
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
        _w = 100, _h = 40, _mouse = false,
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
            elseif key == "IsShown" then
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
            elseif key == "SetAlpha" then
                self._alpha = a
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
            elseif key == "SetCooldown" then
                self._swipe = { a, b }
            elseif key == "SetHideCountdownNumbers" then
                self._hideNumbers = a
            elseif key == "GetFrameLevel" then
                return 1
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
    "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua", "Settings.lua",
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

local function soundCount()
    return #_G.__sounds
end

local function lastSound()
    return _G.__sounds[#_G.__sounds]
end

local function resetSounds()
    _G.__sounds = {}
end

local function ready(id)
    _G.__cd[id] = { duration = 0, startTime = _G.__time or 1000, isActive = false, isOnGCD = false }
end

local function cooling(id, dur)
    _G.__cd[id] = { duration = dur or 10, startTime = _G.__time or 1000, isActive = true, isOnGCD = false }
end

local function gcd(id)
    _G.__cd[id] = { duration = 1.2, startTime = _G.__time or 1000, isActive = true, isOnGCD = true }
end

-- Sound list is the curated Classic-safe set.
check(type(F.FLASH_SOUNDS) == "table" and #F.FLASH_SOUNDS == 8, "eight curated sound choices")
check(F.FLASH_SOUNDS[1].key == "none" and F.FLASH_SOUNDS[1].name == "Off", "first choice is Off")
check(F.FlashSoundKit("readycheck") == 8960, "Ready Check kit")
check(F.FlashSoundKit("raidwarning") == 8959, "Raid Warning kit")
check(F.FlashSoundKit("alarm") == 12889, "Alarm Clock kit")
check(F.FlashSoundKit("mapping") == 3175, "Map Ping kit")
check(F.FlashSoundKit("levelup") == 888, "Level Up kit")
check(F.FlashSoundKit("bell") == 5274, "Bell / Auction kit")
check(F.FlashSoundKit("tell") == 3081, "Tell / Whisper kit")
check(F.FlashSoundKit("none") == nil, "Off has no kit")

_G.SOUNDKIT = nil
check(F.FlashSoundKit("readycheck") == 8960, "Ready Check numeric fallback")
check(F.FlashSoundKit("raidwarning") == 8959, "Raid Warning numeric fallback")
check(F.FlashSoundKit("alarm") == 12889, "Alarm Clock numeric fallback")
_G.SOUNDKIT = {
    READY_CHECK = 8960,
    RAID_WARNING = 8959,
    ALARM_CLOCK_WARNING_3 = 12889,
    MAP_PING = 3175,
    LEVELUP = 888,
    AUCTION_WINDOW_OPEN = 5274,
    TELL_MESSAGE = 3081,
}

-- Layout: no overlap or clip at paladin row counts.
for n = 0, 16 do
    local issues = L.FlashPanelIssues(n, 1)
    if #issues > 0 then
        for i = 1, #issues do
            io.stderr:write("PANEL " .. n .. ": " .. issues[i] .. "\n")
        end
    end
    check(#issues == 0, "flash panel layout clean at " .. n .. " spells, got " .. tostring(#issues))
    local rects = L.FlashPanelRects(n, 1)
    check(rects.window.h <= 608,
        "flash panel stays under 608 px at " .. n .. " spells, got " .. tostring(rects.window.h))
end
local panelRects = L.FlashPanelRects(13, 1)
check(panelRects.soundBtns and panelRects.soundBtns[1] ~= nil, "each spell row has a sound button rect")
check(panelRects.soundTests and panelRects.soundTests[1] ~= nil, "each spell row has a Test button rect")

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

-- Default Off: a ready flash plays no sound.
check(F.FlashSpellSound("holyshock") == "none", "Holy Shock sound defaults to Off")
check(F.FlashSpellSound("divinefavor") == "none", "Divine Favor sound defaults to Off")
resetSounds()
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.flashCount = 0
F.ScanCooldowns()
check((F.flashCount or 0) >= 1, "ready flash still fires with sound Off")
check(soundCount() == 0, "default Off plays 0 sounds, got " .. tostring(soundCount()))

-- Persist across reload / InitDB. Invalid keys become Off.
F.SetFlashSpellSound("holyshock", "readycheck")
F.SetFlashSpellSound("divinefavor", "raidwarning")
check(F.db.flash.sounds.holyshock == "readycheck", "Holy Shock sound is saved")
check(_G.ForeverRaidFramesDB.flash.sounds.holyshock == "readycheck", "SavedVariables keep the Holy Shock sound")
_G.ForeverRaidFramesDB.flash.sounds.layonhands = "not-a-sound"
_G.ForeverRaidFramesDB.flash.sounds.bop = 12
F.InitDB()
check(F.FlashSpellSound("holyshock") == "readycheck", "Holy Shock sound survives reload")
check(F.FlashSpellSound("divinefavor") == "raidwarning", "Divine Favor sound survives reload")
check(F.FlashSpellSound("layonhands") == "none", "invalid sound key normalizes to Off")
check(F.FlashSpellSound("bop") == "none", "non-string sound key normalizes to Off")
check(F.db.flash.sounds.layonhands == nil, "invalid key is dropped from SavedVariables")

-- Chosen sound plays on ready; another spell set to Off stays silent.
F.SetFlashEnabled(true)
F.RefreshFlashSpells()
F.db.flash.spells.divinefavor = true
ready(20930)
ready(20216)
F.ScanCooldowns(true)
resetSounds()
_G.__time = 6000
cooling(20930, 10)
cooling(20216, 20)
F.ScanCooldowns()
_G.__time = 6010
ready(20930)
ready(20216)
F.SetFlashSpellSound("divinefavor", "none")
F.ScanCooldowns()
check(soundCount() == 1, "only the spell with a sound plays, got " .. tostring(soundCount()))
check(lastSound() and lastSound().kit == 8960, "Holy Shock plays Ready Check, got " .. tostring(lastSound() and lastSound().kit))
check(lastSound() and lastSound().channel == "Master", "ready sound uses the Master channel")

-- Anti-spam: a second ready within the gap does not play again.
resetSounds()
_G.__time = 7000
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(soundCount() == 1, "first ready after the gap plays once")
cooling(20930, 10)
F.ScanCooldowns()
_G.__time = 7001
ready(20930)
F.ScanCooldowns()
check(soundCount() == 1, "ready sound is throttled inside 1.75 s, got " .. tostring(soundCount()))
cooling(20930, 10)
F.ScanCooldowns()
_G.__time = 7003
ready(20930)
F.ScanCooldowns()
check(soundCount() == 2, "ready sound plays again after the gap, got " .. tostring(soundCount()))

-- Login / reload with an already-ready spell does not fire a ready sound.
resetSounds()
ready(20930)
ready(20216)
F.StartCooldownFlash()
check(soundCount() == 0, "login with an already-ready spell plays no sound, got " .. tostring(soundCount()))
F.ScanCooldowns(true)
check(soundCount() == 0, "silent scan of a ready spell plays no sound")

-- GCD-only does not fire a ready sound.
resetSounds()
_G.__time = 8000
ready(20930)
F.ScanCooldowns()
gcd(20930)
F.ScanCooldowns()
check(soundCount() == 0, "GCD-only trigger plays no sound, got " .. tostring(soundCount()))

-- Sound preview / Test button.
F.OpenFlashPanel()
local panel = _G.ForeverRaidFramesFlashPanel
check(panel and panel:IsShown() == true, "flash panel opens")
local soundBtn = _G.ForeverRaidFramesFlashSound1
local testBtn = _G.ForeverRaidFramesFlashSoundTest1
check(soundBtn ~= nil, "Holy Shock row has a sound selector")
check(testBtn ~= nil, "Holy Shock row has a Play button")
check(testBtn.label and testBtn.label:GetText() == "Play",
    "per-row preview button reads Play, got " .. tostring(testBtn.label and testBtn.label:GetText()))
local soundLabel = soundBtn.label and soundBtn.label:GetText()
check(soundLabel == "Sound: Ready Check",
    "sound selector shows Sound: Ready Check, got " .. tostring(soundLabel))

resetSounds()
testBtn:GetScript("OnClick")(testBtn)
check(soundCount() == 1, "Play button plays the selected sound, got " .. tostring(soundCount()))
check(lastSound() and lastSound().kit == 8960, "Play button plays Ready Check")

F.SetFlashSpellSound("holyshock", "none")
F.RefreshFlashPanel()
check(soundBtn.label:GetText() == "Sound: Off", "selector reads Sound: Off after clearing")
resetSounds()
testBtn:GetScript("OnClick")(testBtn)
check(soundCount() == 0, "Play button plays nothing when Off, got " .. tostring(soundCount()))

resetSounds()
soundBtn:GetScript("OnClick")(soundBtn)
check(F.FlashSpellSound("holyshock") == "readycheck", "cycling from Off selects Ready Check")
check(soundCount() == 1 and lastSound().kit == 8960, "cycling a sound plays a preview")
check(soundBtn.label:GetText() == "Sound: Ready Check", "selector updates after cycling")

-- Panel Test and alert preview play Holy Shock's sound when one is set.
resetSounds()
F.AlertsCommand("test")
check(soundCount() == 1 and lastSound().kit == 8960, "alerts test plays Holy Shock's ready sound")
resetSounds()
_G.__lock = false
F.OpenAlertPreview()
check(soundCount() == 1 and lastSound().kit == 8960, "alert preview plays Holy Shock's ready sound")
F.CancelAlertPreview()

-- Built panel controls stay inside the window and do not overlap.
local function frameRect(frame)
    if not frame or not frame._point then
        return nil
    end
    local x = frame._point[4] or 0
    local y = -(frame._point[5] or 0)
    return { x = x, y = y, w = frame._w or 0, h = frame._h or 0, name = frame._name }
end
local function overlaps(a, b)
    return not (a.x + a.w <= b.x + 0.5 or b.x + b.w <= a.x + 0.5
        or a.y + a.h <= b.y + 0.5 or b.y + b.h <= a.y + 0.5)
end
local controls = {}
local names = {
    "ForeverRaidFramesFlashCountdown",
    "ForeverRaidFramesFlashStay",
    "ForeverRaidFramesLookMove",
}
for i = 1, #names do
    controls[#controls + 1] = frameRect(_G[names[i]])
end
for i = 1, 13 do
    controls[#controls + 1] = frameRect(_G["ForeverRaidFramesFlashSpell" .. i])
    controls[#controls + 1] = frameRect(_G["ForeverRaidFramesFlashSound" .. i])
    controls[#controls + 1] = frameRect(_G["ForeverRaidFramesFlashSoundTest" .. i])
end
local winW, winH = panel._w, panel._h
check(winW == 736, "Cooldowns tab content is 736 px wide, got " .. tostring(winW))
check(winH >= panelRects.window.h, "Cooldowns tab content fits the layout height")
for i = 1, #controls do
    local a = controls[i]
    check(a ~= nil, "control " .. i .. " has a rect")
    if a then
        check(a.x >= -0.5 and a.y >= -0.5 and a.x + a.w <= winW + 0.5 and a.y + a.h <= winH + 0.5,
            (a.name or "?") .. " stays inside the panel")
        check(a.w > 0 and a.h > 0, (a.name or "?") .. " has a size")
    end
    for j = i + 1, #controls do
        local b = controls[j]
        if a and b then
            check(not overlaps(a, b), (a.name or "?") .. " does not overlap " .. (b.name or "?"))
        end
    end
end

local src = io.open(ADDON .. "/CooldownFlash.lua", "r"):read("*a")
local code = src:gsub("%-%-[^\n]*", "")
check(code:find("SetPropagateKeyboardInput", 1, true) == nil, "CooldownFlash does not call SetPropagateKeyboardInput")
check(code:find("PlaySound", 1, true) ~= nil, "CooldownFlash plays sounds")
check(code:find('"Master"', 1, true) ~= nil, "CooldownFlash plays on Master")

io.write(string.format("cd_sound_0617: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
