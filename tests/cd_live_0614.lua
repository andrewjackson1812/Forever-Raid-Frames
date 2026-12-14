-- ForeverRaidFrames 0.6.14: live cooldown numbers from C_Spell.GetSpellCooldownDuration
-- and Cooldown:SetCooldownFromDurationObject, with the plain clock as fallback. Lua 5.1.
-- Run: lua5.1 tests/cd_live_0614.lua [addon-root]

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

-- Which ids the fake spellbook knows (default: Holy Shock rank 4 and Divine Favor).
_G.__known = { [20930] = true, [20216] = true }
_G.C_SpellBook.IsSpellKnown = function(id)
    return _G.__known[id] == true
end
_G.C_Spell.GetSpellInfo = function(id)
    local names = {
        [20930] = "Holy Shock", [20929] = "Holy Shock", [20473] = "Holy Shock", [1311606] = "Holy Shock",
        [20216] = "Divine Favor", [10310] = "Lay on Hands", [1044] = "Blessing of Freedom",
    }
    if type(id) == "number" and names[id] then
        return { name = names[id], spellID = id, iconID = 135928 }
    end
    return nil
end

local order2 = {
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua", "Frames.lua",
    "SpellBar.lua", "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua",
}
local function loadAddon()
    _G.ForeverRaidFrames = nil
    for i = 1, #order2 do
        local path = ADDON .. "/" .. order2[i]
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
    return _G.ForeverRaidFrames
end

local F = loadAddon()
check(F.VERSION == "0.6.15", "version is 0.6.15")

-- Record duration objects handed to Cooldown widgets.
local made = {}
local baseCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent)
    local f = baseCreate(kind, name, parent)
    f._kind = kind
    made[#made + 1] = f
    local mt = getmetatable(f)
    local idx = mt.__index
    mt.__index = function(t, key)
        if key == "SetCooldownFromDurationObject" then
            if _G.__noDurMethod then return nil end
            return function(self, d, clear)
                if _G.__durMethodFails then error("mock failure") end
                self._durObj = d
                self._clearIfZero = clear
            end
        end
        if key == "Clear" then
            return function(self) self._durObj = nil end
        end
        return idx(t, key)
    end
    return f
end

_G.__cvar = true
_G.GetCVarBool = function(name)
    if _G.__cvarFails then error("mock failure") end
    if name == "countdownForCooldowns" then return _G.__cvar end
    return false
end

local SECRET = {}
local DUR = { tag = "duration-object" }
local durCalls = {}
_G.C_Spell.GetSpellCooldownDuration = function(id, ignoreGCD)
    durCalls[#durCalls + 1] = { id = id, ignoreGCD = ignoreGCD }
    if _G.__durFails then error("mock failure") end
    return DUR
end

_G.__known = { [20930] = true, [20216] = true }
_G.__group = true
_G.__lock = false
F.InitDB()
F.started = true
F.SetFlashEnabled(true)
F.RefreshFlashSpells()
F.FlashDB().learned = nil
for k in pairs(F.flashResolved) do F.flashResolved[k].plainDuration = nil end
local hsId = F.flashResolved.holyshock.id

local function startHS(t)
    F.HideAllCountdowns()
    _G.__lock = false
    _G.__cd[hsId] = { duration = 0, startTime = t, isActive = false, isOnGCD = false }
    F.ScanCooldowns(true)
    _G.__lock = true
    _G.__time = t
    _G.__cd[hsId] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
    F.ScanCooldowns()
end

-- Live numbers from the duration object.
startHS(5000)
local row = F.CountdownRowFrame("holyshock")
check(row ~= nil, "Holy Shock countdown row shows in combat")
check(#durCalls >= 1 and durCalls[#durCalls].id == hsId, "GetSpellCooldownDuration is called with the Holy Shock id")
check(durCalls[#durCalls].ignoreGCD == true, "GetSpellCooldownDuration is called with ignoreGCD true")
check(row and row.live ~= nil, "the row has a live cooldown widget")
check(row and row.live and row.live._durObj == DUR, "the duration object is passed straight to SetCooldownFromDurationObject")
check(row and row.live and row.live._clearIfZero == true, "clearIfZero is true")
check(row and row.live and row.live:IsShown() == true, "the live cooldown widget is shown")
check(row and row.text:IsShown() == false, "the plain clock text is hidden while the live numbers show")

-- The live row stays while the spell is on cooldown even after the plain clock ends.
_G.__time = 5000 + 30
F.TickCountdowns()
check(F.CountdownShown("holyshock") == true, "a live row stays after the plain clock runs out while the spell is still on cooldown")
_G.__cd[hsId] = { duration = 0, startTime = 0, isActive = false, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "a live row ends when the spell reads ready")
row = row
check(row.live == nil or row.live:IsShown() == false, "the live widget hides when the row ends")

-- R2 S4: the icon swipe gets the same duration object. N3: the live widget is icon sized or larger.
check(row.cd ~= nil and row.cd._durObj == DUR, "R2 S4: the icon swipe gets the same duration object")
check(row.live ~= nil and row.live._w ~= nil and row.live._w >= 24 and row.live._w == row.live._h, "R2 N3: the live widget is square and at least 24, got " .. tostring(row.live and row.live._w))

-- R2 M2: ScanCooldowns after the clock ran out (both of Claude's probes).
startHS(5100)
_G.__time = 5100 + 40
_G.__cd[hsId] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
F.TickCountdowns()
check(F.CountdownShown("holyshock") == true, "R2 M2: ScanCooldowns past the clock end keeps a live row while the state is cooldown")
local rowM2 = F.CountdownRowFrame("holyshock")
check(rowM2 ~= nil and rowM2.live ~= nil and rowM2.live:IsShown() == true, "R2 M2: and its live widget stays shown")
_G.__cd[hsId] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "R2 M2: a second scan still keeps it")
_G.__cd[hsId] = { duration = 0, startTime = 0, isActive = false, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "R2 M2: the row ends when the spell reads ready")
-- Clock past its end and the state unreadable (not cooldown): the row ends.
startHS(5200)
_G.__time = 5200 + 40
_G.__cd[hsId] = { duration = SECRET, startTime = SECRET }
F.TickCountdowns()
check(F.CountdownShown("holyshock") ~= true, "R2 M2: past its end with the state not cooldown, a live row ends")

-- R3 M1 (Claude's probe): live row past its clock end, a GCD read, TickCountdowns.
startHS(5250)
_G.__time = 5250 + 12
_G.__cd[hsId] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = true }
F.TickCountdowns()
check(F.CountdownShown("holyshock") == true, "R3 M1: a GCD read past the clock end keeps a live row on the tick")
local rowR3 = F.CountdownRowFrame("holyshock")
check(rowR3 ~= nil and rowR3.live ~= nil and rowR3.live:IsShown() == true, "R3 M1: and its live widget stays shown")
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "R3 M1: the scan path with the same GCD read also keeps it")
_G.__cd[hsId] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = true }
F.TickCountdowns()
check(F.CountdownShown("holyshock") == true, "R3 M1: a second GCD tick still keeps it")
_G.__cd[hsId] = { duration = 0, startTime = 0, isActive = false, isOnGCD = false }
F.TickCountdowns()
check(F.CountdownShown("holyshock") ~= true, "R3 M1: then a ready read ends it")

-- R2 M1: with the game's number option off, the addon text stays and no live number shows.
_G.__cvar = false
startHS(5300)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.text:IsShown() == true and row.text:GetText() == "10", "R2 M1: countdownForCooldowns off keeps the addon text, got " .. tostring(row and row.text:GetText()))
check(row ~= nil and (row.live == nil or row.live:IsShown() == false), "R2 M1: and the live widget is not shown")
check(row ~= nil and row.cd ~= nil and row.cd._durObj == DUR, "R2 M1/S4: the swipe still uses the duration object")
_G.__time = 5300 + 11
_G.__cd[hsId] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.TickCountdowns()
check(F.CountdownShown("holyshock") ~= true, "R2 M1: with the number option off the plain clock ends the row")
_G.__cvar = true
-- GetCVarBool missing or failing: treated as off.
_G.__cvarFails = true
startHS(5400)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.text:IsShown() == true, "R2 M1: an error from GetCVarBool keeps the addon text")
_G.__cvarFails = false
local savedCVar = _G.GetCVarBool
_G.GetCVarBool = nil
startHS(5500)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.text:IsShown() == true, "R2 M1: no GetCVarBool keeps the addon text")
_G.GetCVarBool = savedCVar
-- Turning the option back on shows the live number again.
startHS(5600)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.live ~= nil and row.live:IsShown() == true and row.text:IsShown() == false, "R2 M1: option on again: live number shows, addon text hides")

-- R2 N1: a non-object return (string or nil) is not passed on; the clock is used.
local savedDur = _G.C_Spell.GetSpellCooldownDuration
_G.C_Spell.GetSpellCooldownDuration = function() return "nope" end
startHS(5700)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.text:IsShown() == true and (row.live == nil or row.live:IsShown() == false), "R2 N1: a string return falls back to the clock")
_G.C_Spell.GetSpellCooldownDuration = function() return nil end
startHS(5800)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.text:IsShown() == true, "R2 N1: a nil return falls back to the clock")
_G.C_Spell.GetSpellCooldownDuration = savedDur

-- R2 S4: a failing swipe call does not stop the live number; plain swipe still set.
startHS(5900)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.live ~= nil and row.live:IsShown() == true, "R2 S4: live number shows after the earlier cases")

-- Fallback: API missing.
local saved = _G.C_Spell.GetSpellCooldownDuration
_G.C_Spell.GetSpellCooldownDuration = nil
startHS(6000)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.text:IsShown() == true, "without GetSpellCooldownDuration the plain clock text shows")
check(row ~= nil and row.text:GetText() == "10", "fallback clock starts at 10, got " .. tostring(row and row.text:GetText()))
check(row ~= nil and (row.live == nil or row.live:IsShown() == false), "fallback: no live widget shown")
_G.__time = 6011
F.TickCountdowns()
check(F.CountdownShown("holyshock") ~= true, "fallback clock still ends the row when it runs out")
_G.C_Spell.GetSpellCooldownDuration = saved

-- Fallback: GetSpellCooldownDuration errors.
_G.__durFails = true
startHS(7000)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.text:IsShown() == true and row.text:GetText() == "10", "an error from GetSpellCooldownDuration falls back to the clock")
_G.__durFails = false

-- Fallback: the widget method errors.
_G.__durMethodFails = true
startHS(8000)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.text:IsShown() == true and row.text:GetText() == "10", "an error from SetCooldownFromDurationObject falls back to the clock")
_G.__durMethodFails = false

-- Fallback: widget without the method.
_G.__noDurMethod = true
startHS(9000)
row = F.CountdownRowFrame("holyshock")
check(row ~= nil and row.text:IsShown() == true and row.text:GetText() == "10", "a client without SetCooldownFromDurationObject falls back to the clock")
_G.__noDurMethod = false

-- R2 N4: a stale activeSince (an old GCD of another spell) is replaced, not kept.
do
    local res = F.flashResolved.holyshock
    _G.__lock = false
    _G.__time = 12000
    res.activeSince = 11990
    F.NoteSpellClock("holyshock", hsId, "ready", "ready", "gcd")
    check(res.activeSince == 12000, "R2 N4: an activeSince older than the backdate window is replaced, got " .. tostring(res.activeSince))
    res.activeSince = 11999.5
    F.NoteSpellClock("holyshock", hsId, "ready", "ready", "gcd")
    check(res.activeSince == 11999.5, "R2 N4: a recent activeSince is kept")
    res.activeSince = nil
end

-- M1 still holds with live numbers: a GCD read does not end a running live row.
startHS(10000)
_G.__cd[hsId] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = true }
F.ScanCooldowns()
F.TickCountdowns()
check(F.CountdownShown("holyshock") == true, "M1: a GCD read keeps a running live row")

io.stdout:write(string.format("cd_live_0614: %d checks, %d failed", checks, fails) .. "\n")
if fails > 0 then os.exit(1) end
