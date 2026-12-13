-- ForeverRaidFrames 0.6.13: countdown after you cast a ticked spell. Lua 5.1.
-- Run: lua5.1 tests/cd_countdown_0613.lua

local ROOT = arg[0]:match("^(.*)/tests/cd_countdown_0613%.lua$") or "."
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
    local w = { _shown = false, _scripts = {}, _events = {}, _text = "" }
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
            elseif key == "SetScale" then
                self._scale = a
            elseif key == "SetAlpha" then
                self._alpha = a
            elseif key == "SetSize" or key == "SetWidth" or key == "SetHeight" then
                self._w, self._h = a, b or self._h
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
            elseif key == "SetCooldown" then
                self._swipe = { a, b }
            elseif key == "SetHideCountdownNumbers" then
                self._hideNumbers = a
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
function _G.GetTime()
    return _G.__time or 1000
end
function _G.time()
    return 1000
end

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

local SECRET = {}
function _G.issecretvalue(v)
    return v == SECRET
end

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
local BP = _G.ForeverRaidFrames_BossPlan
check(F.VERSION == "0.6.13", "version is 0.6.13")
local issues = BP.LayoutIssues()
check(#issues == 0, "boss layout has zero issues, got " .. tostring(#issues))
local panelIssues = L.FlashPanelIssues(13, 1)
if #panelIssues > 0 then
    for i = 1, #panelIssues do
        io.stderr:write("PANEL: " .. panelIssues[i] .. "\n")
    end
end
check(#panelIssues == 0, "flash panel layout has zero issues, got " .. tostring(#panelIssues))
local panelRects = L.FlashPanelRects(13, 1)
check(panelRects.window.h <= 700, "flash panel stays under 700 px, got " .. tostring(panelRects.window.h))

local function overlaps(a, b)
    return not (a.x + a.w <= b.x + 0.5 or b.x + b.w <= a.x + 0.5
        or a.y + a.h <= b.y + 0.5 or b.y + b.h <= a.y + 0.5)
end
local slots = F.CountdownSlotRects(2)
check(not overlaps(slots[1], slots[2]), "two countdown slots do not overlap")

F.InitDB()
F.started = true
_G.__time = 5000
_G.__group = true
_G.__lock = true
F.db.shown = false
_G.__cd[20930] = { duration = 0, startTime = 5000, isActive = false, isOnGCD = false }
F.SetFlashEnabled(true)
F.RefreshFlashSpells()
F.ScanCooldowns(true)
check(F.db.flash.countdown == nil, "countdown defaults on when the key is missing")
check(F.FlashCountdownOn() == true, "missing countdown key is on")

_G.__cd[20930] = { duration = 15, startTime = 5000, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "countdown appears after Holy Shock goes on cooldown")
local slot = _G.ForeverRaidFramesCdCount1
check(slot and slot.text:GetText() == "15", "countdown shows whole seconds, got " .. tostring(slot and slot.text:GetText()))
check(F.db.shown == false, "countdown works with the frames hidden")
check(slot:GetScript("OnUpdate") == nil, "the slot itself is not polling")
local holder = _G.ForeverRaidFramesCdCounts
check(holder and holder:GetScript("OnUpdate") ~= nil, "one ticker runs while a countdown is showing")

-- second spell sits beside the first
_G.__cd[20216] = { duration = 45, startTime = 5000, isActive = true, isOnGCD = false }
F.db.flash.spells = F.db.flash.spells or {}
F.db.flash.spells.divinefavor = true
F.ScanCooldowns()
check(F.CountdownShown("divinefavor") == true, "a second ticked spell gets its own countdown")
local second = _G.ForeverRaidFramesCdCount2
check(second and second:IsShown() == true, "the second countdown is shown")
local firstText = slot.text:GetText()
local secondText = second.text:GetText()
check((firstText == "15" and secondText == "45") or (firstText == "45" and secondText == "15"),
    "the two countdowns read 15 and 45, got " .. tostring(firstText) .. " and " .. tostring(secondText))
check(slot.cd and slot.cd._hideNumbers == true, "the cooldown swipe hides the widget numbers")
local kept = slot.cd._swipe
_G.__cd[20216] = { duration = 0, startTime = 5000, isActive = false, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("divinefavor") ~= true, "ending one countdown drops only that spell")
check(F.CountdownShown("holyshock") == true, "the other countdown stays")
check(slot.cd._swipe[1] == kept[1] and slot.cd._swipe[2] == kept[2], "the spell still counting keeps its swipe")
check(second.cd._swipe[1] == 0 and second.cd._swipe[2] == 0, "the spell that ended clears its swipe")

-- global cooldown is ignored
_G.__cd[20930] = { duration = 1.2, startTime = 5000, isActive = true, isOnGCD = true }
_G.__cd[20216] = { duration = 0, startTime = 5000, isActive = false, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "the global cooldown does not show a countdown")

-- unticked spell
F.db.flash.spells.holyshock = false
_G.__cd[20930] = { duration = 12, startTime = 5000, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "an unticked spell does not get a countdown")

-- not out of combat
F.db.flash.spells.holyshock = true
_G.__lock = false
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "no countdown out of combat")

-- not solo
_G.__lock = true
_G.__group = false
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "no countdown when solo")

-- checkbox off: no countdown, ready flash still fires
_G.__group = true
_G.__lock = true
F.SetFlashCountdown(true)
_G.__cd[20930] = { duration = 0, startTime = 5000, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
F.flashCount = 0
F.SetFlashCountdown(false)
_G.__cd[20930] = { duration = 10, startTime = 5000, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "checkbox off shows no countdown")
_G.__cd[20930] = { duration = 0, startTime = 5010, isActive = false, isOnGCD = false }
F.ScanCooldowns()
check((F.flashCount or 0) >= 1, "ready flash still fires when the countdown is off")
local ready = _G.ForeverRaidFramesCooldownFlash
check(ready and ready.text:GetText() == "Holy Shock ready", "ready flash text")

-- master off
F.SetFlashCountdown(true)
F.SetFlashEnabled(false)
check(F.db.shown == false, "master off does not show the frames")
local n = 0
for _ in pairs(F.cooldownEventFrame._events) do
    n = n + 1
end
check(n == 0, "master off registers no events")
check(F.CountdownShown("holyshock") ~= true, "master off shows no countdown")
check(holder:GetScript("OnUpdate") == nil, "master off leaves no countdown ticker")

-- countdown comes back with time left when the next fight starts
F.SetFlashEnabled(true)
_G.__group = true
_G.__lock = false
_G.__cd[20930] = { duration = 8, startTime = 5000, isActive = true, isOnGCD = false }
F.ScanCooldowns(true)
check(F.CountdownShown("holyshock") ~= true, "still hidden out of combat")
_G.__time = 5003
_G.__lock = true
F.ScanCooldowns(true)
check(F.CountdownShown("holyshock") == true, "the next fight shows the time still left")
check(slot.text:GetText() == "5", "three seconds later the countdown reads 5, got " .. tostring(slot.text:GetText()))

-- ends, then the ready flash fires
F.flashCount = 0
_G.__time = 5008
_G.__cd[20930] = { duration = 0, startTime = 5008, isActive = false, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "the countdown is gone when the cooldown ends")
check((F.flashCount or 0) >= 1, "the ready flash fires when the countdown ends")

-- Test shows a sample even out of combat
_G.__lock = false
F.ShowTestCountdown()
check(F.CountdownShown("__test") == true, "Test shows a sample countdown")
check(_G.ForeverRaidFramesCdCount1.text:GetText() == "4", "sample countdown reads 4")
_G.__time = (_G.__time or 0) + 1
F.TickCountdowns()
F.ShowTestCountdown()
check(F.CountdownShown("__test") == true, "a second Test press keeps the sample shown")
check(_G.ForeverRaidFramesCdCount1.text:GetText() == "4", "a second Test press one second later shows 4 again, got " .. tostring(_G.ForeverRaidFramesCdCount1.text:GetText()))

-- Secret duration and start in combat still count, from the cached plain length.
F.HideAllCountdowns()
_G.__lock = false
_G.__group = true
_G.__time = 10000
_G.__cd[20930] = { duration = 18, startTime = 10000, isActive = true, isOnGCD = false }
F.ScanCooldowns(true)
check(F.flashResolved.holyshock.plainDuration == 18, "a plain duration out of combat is cached")
check(F.CountdownShown("holyshock") ~= true, "the cached cooldown stays hidden out of combat")
_G.__cd[20930] = { duration = 0, startTime = 10018, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
_G.__lock = true
_G.__time = 11000
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "a secret cooldown in combat still shows")
check(slot.text:GetText() == "18", "the secret cooldown uses the cached 18, got " .. tostring(slot.text:GetText()))
check(type(slot.cd._swipe[1]) == "number" and type(slot.cd._swipe[2]) == "number", "the swipe is driven by plain numbers")
_G.__time = 11005
F.TickCountdowns()
check(slot.text:GetText() == "13", "the secret cooldown counts down, got " .. tostring(slot.text:GetText()))
_G.__cd[20930].isActive = false
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "the secret cooldown ends when it reads ready")

-- No cached length: the Holy Shock base of 30.
F.flashResolved.holyshock.plainDuration = nil
_G.__time = 12000
_G.__cd[20930] = { duration = 0, startTime = 12000, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(slot.text:GetText() == "30", "with no cached length Holy Shock uses 30, got " .. tostring(slot.text:GetText()))
_G.__time = 12004
F.TickCountdowns()
check(slot.text:GetText() == "26", "the base cooldown counts down, got " .. tostring(slot.text:GetText()))
_G.__cd[20930].isActive = false
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "the base cooldown ends when it reads ready")

io.write(string.format("cd_countdown_0613: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
