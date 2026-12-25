-- ForeverRaidFrames 0.6.12: cooldown and proc alerts are independent of the
-- raid frames. Lua 5.1.
-- Run: lua5.1 tests/cd_independent_0612.lua

local ROOT = arg[0]:match("^(.*)/tests/cd_independent_0612%.lua$") or "."
local ADDON = ROOT .. "/ForeverRaidFrames"

local fails = 0
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then
        fails = fails + 1
        io.stderr:write("FAIL: " .. msg .. "\n")
    end
end

local function widget(kind)
    local w = { _kind = kind, _shown = false, _scripts = {}, _events = {} }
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
            elseif key == "IsShown" or key == "IsVisible" then
                return self._shown == true
            elseif key == "SetText" then
                self._text = a
            elseif key == "GetText" then
                return self._text
            elseif key == "SetSize" then
                self._w, self._h = a, b
            elseif key == "SetWidth" then
                self._w = a
            elseif key == "GetWidth" then
                return self._w or 1920
            elseif key == "GetHeight" then
                return self._h or 1080
            elseif key == "GetEffectiveScale" then
                return 1
            elseif key == "CreateTexture" or key == "CreateFontString" then
                return widget(key)
            elseif key == "RegisterEvent" or key == "RegisterUnitEvent" then
                self._events[a] = true
            elseif key == "UnregisterEvent" then
                self._events[a] = nil
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "GetName" then
                return self._name
            elseif key == "EnableMouse" then
                self._mouse = a ~= false
            elseif key == "IsMouseOver" then
                return false
            elseif key == "GetFrameLevel" then
                return self._level or 1
            elseif key == "SetFrameLevel" then
                self._level = a
            end
            return nil
        end
    end
    setmetatable(w, mt)
    return w
end

function _G.CreateFrame(kind, name)
    local f = widget(kind or "Frame")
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
_G.__lines = {}
function _G.print(...)
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do
        parts[i] = tostring(select(i, ...))
    end
    _G.__lines[#_G.__lines + 1] = table.concat(parts, "\t")
end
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
    return 1000
end
function _G.time()
    return 1000
end

local order = {
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua", "Frames.lua",
    "CooldownFlash.lua", "ProcAlert.lua", "IconMenu.lua", "Settings.lua",
}
for i = 1, #order do
    local path = ADDON .. "/" .. order[i]
    local fn, err = loadfile(path)
    if not fn then
        io.stderr:write("LOAD FAIL " .. path .. " " .. tostring(err) .. "\n")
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
check(type(F.VERSION) == "string" and F.VERSION:match("^%d+%.%d+%.%d+$") ~= nil, "version is a three-part version, got " .. tostring(F.VERSION))

local toc = assert(io.open(ADDON .. "/ForeverRaidFrames.toc", "r")):read("*a")
check(toc:find("## Version: " .. tostring(F.VERSION), 1, true) ~= nil, "toc version matches F.VERSION " .. tostring(F.VERSION))
check(toc:find("## Interface: 16001", 1, true) ~= nil, "interface stays 16001")

local issues = BP.LayoutIssues()
if #issues > 0 then
    for i = 1, #issues do
        io.stderr:write("LAYOUT: " .. issues[i] .. "\n")
    end
end
check(#issues == 0, "boss layout still has zero issues, got " .. tostring(#issues))

-- Options checkbox sits inside the window and clear of the other controls.
local settings = L.SettingsRects()
local flashOn = settings.homeFlash
local function overlaps(a, b)
    return not (a.x + a.w <= b.x + 0.5 or b.x + b.w <= a.x + 0.5
        or a.y + a.h <= b.y + 0.5 or b.y + b.h <= a.y + 0.5)
end
local settingsIssues = {}
if flashOn.x < -0.5 or flashOn.y < -0.5 or flashOn.x + flashOn.w > settings.content.w + 0.5
    or flashOn.y + flashOn.h > settings.content.h + 0.5 then
    settingsIssues[#settingsIssues + 1] = "outside"
end
for k, rect in pairs(settings) do
    if type(rect) == "table" and rect ~= flashOn and type(rect.x) == "number" and type(rect.w) == "number"
        and k ~= "window" and k ~= "titleBar" and k ~= "title" and k ~= "slash" and k ~= "close" and k ~= "content" then
        if overlaps(flashOn, rect) then
            settingsIssues[#settingsIssues + 1] = "overlap " .. tostring(rect.name)
        end
    end
end
if #settingsIssues > 0 then
    for i = 1, #settingsIssues do
        io.stderr:write("SETTINGS: " .. settingsIssues[i] .. "\n")
    end
end
check(#settingsIssues == 0, "options checkbox overlaps nothing, got " .. tostring(#settingsIssues))
local flashLabel = settings.homeFlash.label
check(flashLabel == "Cooldown & Proc alerts", "options checkbox label")
check(settings.homeFlash.x == 8 and settings.homeFlash.y == 12, "checkbox sits on the Home tab")
check(#flashLabel * 7 <= (settings.homeFlash.w - 28) + 0.5, "label fits at 7 px per character, width " .. tostring(settings.homeFlash.w - 28))

local menuHas = false
for i = 1, #L.MENU_ENTRIES do
    if L.MENU_ENTRIES[i].key == "flashOn" then
        menuHas = true
        check(L.MENU_ENTRIES[i].label:find("Cooldown alerts", 1, true) ~= nil, "menu row names cooldown alerts")
    end
end
check(menuHas, "minimap menu has a cooldown alerts row")

F.InitDB()
F.started = true
F.db.version = 9
check(F.db.version == 9, "saved data version stays 9")

local function events_of(frame)
    local n = 0
    local names = {}
    for k in pairs(frame._events) do
        n = n + 1
        names[k] = true
    end
    return n, names
end

-- frames hidden, alerts on, in a group and in combat
F.db.shown = false
F.SetFlashEnabled(true)
_G.__group = true
_G.__lock = true
check(F.IsOn() == false, "frames are off")
check(F.FlashActive() == true, "alerts run in a group and in combat with the frames off")
check(F.ProcActive() == true, "proc alerts follow the same rule")
local _, alertEvents = events_of(F.cooldownEventFrame)
check(alertEvents.SPELL_UPDATE_COOLDOWN == true, "cooldown event is registered")
check(alertEvents.UNIT_AURA == true, "player aura event is registered for procs")
check(F.cooldownEventFrame:GetScript("OnUpdate") == nil, "the alert event frame has no OnUpdate")
F.ApplyEventState()
local mainN, mainEvents = events_of(F.eventFrame)
check(mainEvents.UNIT_HEALTH == nil, "frames off does not register health events")
check(mainEvents.UNIT_AURA == nil, "frames off does not register raid aura events")
check(mainEvents.SPELL_UPDATE_COOLDOWN == nil, "the frame event list does not own the cooldown event")
check(mainN == 0, "frames off registers no frame events, got " .. tostring(mainN))

-- turning the frames on does not change the alert switch
local enabled = F.db.flash.enabled
F.ToggleWindow(true)
check(F.db.shown == true, "frames turned on")
check(F.db.flash.enabled == enabled, "showing the frames leaves the alert switch alone")
check(F.FlashActive() == true, "alerts stay on after the frames are shown")
_, alertEvents = events_of(F.cooldownEventFrame)
check(alertEvents.SPELL_UPDATE_COOLDOWN == true, "showing the frames does not drop alert events")
_, mainEvents = events_of(F.eventFrame)
check(mainEvents.SPELL_UPDATE_COOLDOWN == nil, "frame events still do not include the cooldown scan")

-- frames on, alerts off
local shown = F.db.shown
F.SetFlashEnabled(false)
check(F.db.shown == shown, "turning alerts off does not change the frames")
check(F.db.flash.enabled == false, "alerts are off")
check(F.FlashActive() == false, "frames on and alerts off means the flash is idle")
check(F.ProcActive() == false, "proc alerts are idle when the master is off")
local alertN = events_of(F.cooldownEventFrame)
check(alertN == 0, "alerts off registers no events, got " .. tostring(alertN))

-- turning the frames off does not turn the alerts back on, and does not
-- register alert events while they are off
F.ToggleWindow(false)
check(F.db.shown == false, "frames turned off")
check(F.db.flash.enabled == false, "hiding the frames leaves alerts off")
check(events_of(F.cooldownEventFrame) == 0, "hidden frames do not register alert events")
check(F.FlashActive() == false, "alerts stay off with the frames hidden")

-- alerts on again while hidden: the panel still opens
F.SetFlashEnabled(true)
check(F.db.shown == false, "opening the panel does not show the frames")
local opened = F.OpenFlashPanel()
check(opened == true, "the cooldown panel opens with the frames off")
local panel = _G.ForeverRaidFramesFlashPanel
check(panel and panel:IsShown() == true, "the cooldown panel is shown")

F.ToggleIconMenu()
local menu = F.iconMenu
check(menu and menu:IsShown() == true, "the minimap menu opens with the frames off")
local rowText
for i = 1, #menu.rows do
    if menu.rows[i]._key == "flashOn" then
        rowText = menu.rows[i].label:GetText()
    end
end
check(rowText == "Cooldown alerts: on", "menu row shows Cooldown alerts: on, got " .. tostring(rowText))
_G.__lines = {}
for i = 1, #menu.rows do
    if menu.rows[i]._key == "flashOn" then
        menu.rows[i]:GetScript("OnClick")(menu.rows[i])
    end
end
check(F.db.flash.enabled == false, "the menu row turns alerts off")
check(_G.__lines[#_G.__lines] == "Forever Raid Frames: cooldown and proc alerts off.", "menu off line is only the off sentence, got " .. tostring(_G.__lines[#_G.__lines]))
check(F.db.shown == false, "the menu row does not show the frames")
F.ToggleIconMenu()
for i = 1, #menu.rows do
    if menu.rows[i]._key == "flashOn" then
        rowText = menu.rows[i].label:GetText()
    end
end
check(rowText == "Cooldown alerts: off", "menu row shows Cooldown alerts: off")

-- not in a group, or not in combat: still no flash, even with the switch on
F.SetFlashEnabled(true)
_G.__group = false
check(F.FlashActive() == false, "never solo")
_G.__group = true
_G.__lock = false
check(F.ProcActive() == false, "procs stay quiet out of combat")
check(F.FlashActive() == true, "the master can be on out of combat; pops wait for combat")

-- /frf flash on|off through the slash handler
_G.__lines = {}
_G.SlashCmdList.FOREVERRAIDFRAMES("flash on")
check(F.db.flash.enabled == true, "slash flash on turns alerts on")
check(_G.__lines[#_G.__lines] == "Forever Raid Frames: cooldown and proc alerts on. They keep running when the frames are hidden.", "slash on mentions frames hidden")
_G.__lines = {}
_G.SlashCmdList.FOREVERRAIDFRAMES("flash off")
check(F.db.flash.enabled == false, "slash flash off turns alerts off")
check(_G.__lines[#_G.__lines] == "Forever Raid Frames: cooldown and proc alerts off.", "slash off does not add the hidden-frames sentence, got " .. tostring(_G.__lines[#_G.__lines]))

-- Options checkbox click
F.db.shown = false
F.SetFlashEnabled(true)
F.ToggleSettings()
local opt = _G.ForeverRaidFramesFlashOn
check(opt ~= nil, "options checkbox exists")
opt:GetScript("OnClick")(opt)
check(F.db.flash.enabled == false, "options checkbox turns alerts off")
check(F.db.shown == false, "options checkbox does not show the frames")
opt:GetScript("OnClick")(opt)
check(F.db.flash.enabled == true, "options checkbox turns alerts on")

-- frames off: a refused buff read clears on combat end and on a loading screen
F.db.shown = false
F.SetFlashEnabled(true)
_G.__group = true
_G.__lock = true
F.ApplyEventState()
check(F.IsOn() == false, "aura test keeps the frames off")
_G.C_UnitAuras = _G.C_UnitAuras or {}
_G.C_UnitAuras.GetBuffDataByIndex = function()
    error("Auras cannot be accessed when secret while tainted")
end
F.ReadPlayerBuff(1)
check(F.auraBlocked == true, "a raised buff read blocks further aura reads")
local flashHandler = F.cooldownEventFrame:GetScript("OnEvent")
_G.__lock = false
flashHandler(F.cooldownEventFrame, "PLAYER_REGEN_ENABLED")
check(F.auraBlocked == false, "combat end clears the aura block while the frames are off")
F.auraBlocked = true
flashHandler(F.cooldownEventFrame, "PLAYER_ENTERING_WORLD")
check(F.auraBlocked == false, "a loading screen clears the aura block while the frames are off")

-- next combat: Infusion of Light shows
_G.__lock = true
_G.__group = true
_G.C_UnitAuras.GetBuffDataByIndex = function(_, index)
    if index == 1 then
        return { name = "Infusion of Light", icon = 135928 }
    end
    return nil
end
F.procShown = nil
flashHandler(F.cooldownEventFrame, "PLAYER_REGEN_DISABLED")
check(F.procShown == "Infusion of Light", "the next combat shows the proc, got " .. tostring(F.procShown))
local popup = _G.ForeverRaidFramesProcAlert
check(popup and popup:IsShown() == true, "the proc popup is shown")

-- a class with no cooldown or proc list registers nothing
_G.UnitClass = function()
    return "Mage", "MAGE"
end
F.db.flash.enabled = true
F.db.shown = false
F.ApplyFlashEvents()
check(F.db.flash.enabled == true, "a mage keeps the saved alert switch")
check(events_of(F.cooldownEventFrame) == 0, "a mage with the frames hidden registers no alert events")
check(F.FlashList() == nil and F.ProcList() == nil, "a mage has no cooldown or proc list")

io.write(string.format("cd_independent_0612: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
