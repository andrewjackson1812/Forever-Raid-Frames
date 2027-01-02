-- ForeverRaidFrames 0.8.1: mana consumable reminders.
-- Run: lua5.1 tests/mana_remind_081.lua

local ROOT = arg[0]:match("^(.*)/tests/mana_remind_081%.lua$") or "."
local ADDON = ROOT .. "/ForeverRaidFrames"

local fails, checks = 0, 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then
        fails = fails + 1
        io.stderr:write("FAIL: " .. msg .. "\n")
    end
end

local secrets = {}
local secret_mt = {
    __eq = function() error("secret compare", 2) end,
    __lt = function() error("secret compare", 2) end,
    __le = function() error("secret compare", 2) end,
    __add = function() error("secret arithmetic", 2) end,
    __sub = function() error("secret arithmetic", 2) end,
    __mul = function() error("secret arithmetic", 2) end,
    __div = function() error("secret arithmetic", 2) end,
    __concat = function() error("secret concat", 2) end,
    __tostring = function() error("secret tostring", 2) end,
}
local function Secret(label)
    local s = setmetatable({}, secret_mt)
    secrets[s] = label or "secret"
    return s
end

local function widget()
    local w = {
        _shown = false, _scripts = {}, _events = {}, _text = "",
        _w = 100, _h = 40, _mouse = false, _movable = false,
        _clamped = false, _cx = 960, _cy = 540, _alpha = 1, _scale = 1,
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
            elseif key == "RegisterEvent" or key == "RegisterUnitEvent" then
                self._events[a] = b or true
            elseif key == "UnregisterEvent" then
                self._events[a] = nil
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "IsEventRegistered" then
                return self._events[a] ~= nil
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
                local p = self._point
                if not p then
                    return nil
                end
                return p[1], p[2], p[3], p[4], p[5]
            elseif key == "ClearAllPoints" then
                self._point = nil
            elseif key == "SetSize" then
                self._w, self._h = a, b
                self._sizeCalls = (self._sizeCalls or 0) + 1
            elseif key == "SetWidth" then
                self._w = a
            elseif key == "SetHeight" then
                self._h = a
            elseif key == "GetWidth" then
                return self._w
            elseif key == "GetHeight" then
                return self._h
            elseif key == "CreateTexture" or key == "CreateFontString" then
                local t = widget()
                t._owner = self
                return t
            elseif key == "SetTexture" then
                self._texture = a
            elseif key == "GetTexture" then
                return self._texture
            elseif key == "SetColorTexture" then
                self._color = { a, b, c, d }
            elseif key == "EnableMouse" then
                self._mouse = a and true or false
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
            elseif key == "SetFrameStrata" then
                self._strata = a
            elseif key == "SetMinMaxValues" then
                self._min, self._max = a, b
            elseif key == "SetValue" then
                self._value = a
            elseif key == "GetValue" then
                return self._value
            elseif key == "SetAllPoints" then
                self._all = a or true
            elseif key == "GetName" then
                return self._name
            elseif key == "SetFontObject" or key == "SetJustifyH" or key == "SetWordWrap"
                or key == "SetTextColor" or key == "SetOrientation" or key == "SetValueStep"
                or key == "SetObeyStepOnDrag" or key == "SetThumbTexture" then
                return
            end
            return nil
        end
    end
    setmetatable(w, mt)
    return w
end

function _G.CreateFrame(_, name, parent)
    local f = widget()
    f._name = name
    f._parent = parent
    if type(name) == "string" then
        _G[name] = f
    end
    return f
end

_G.UIParent = _G.CreateFrame("Frame", "UIParent")
_G.UIParent._w, _G.UIParent._h = 1920, 1080
_G.UISpecialFrames = {}
_G.SlashCmdList = {}
_G.GameFontNormal = {}
_G.GameFontNormalSmall = {}
_G.GameFontHighlight = {}
_G.GameFontHighlightSmall = {}
function _G.print() end
function _G.UnitClass()
    return "Mage", "MAGE"
end
function _G.IsInGroup()
    return _G.__group == true
end
function _G.IsInRaid()
    return _G.__raid == true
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
function _G.issecretvalue(v)
    return secrets[v] ~= nil
end
function _G.GetNumGroupMembers()
    return _G.__group and 5 or 0
end
function _G.UnitPower(_, powerType)
    if powerType ~= nil and powerType ~= 0 then
        return 0
    end
    if _G.__manaSecret then
        return Secret("mana")
    end
    return _G.__mana or 8000
end
function _G.UnitPowerMax(_, powerType)
    if powerType ~= nil and powerType ~= 0 then
        return 0
    end
    if _G.__manaMaxSecret then
        return Secret("manamax")
    end
    return _G.__manaMax or 10000
end
_G.__counts = { [13444] = 2, [20520] = 1 }
function _G.GetItemCount(id)
    if _G.__countSecret then
        return Secret("count")
    end
    return _G.__counts[id] or 0
end
_G.__icons = { [13444] = 134831, [20520] = 136150 }
function _G.GetItemIcon(id)
    return _G.__icons[id]
end
_G.C_Item = {
    GetItemIconByID = function(id)
        return _G.__icons[id]
    end,
    GetItemCount = function(id)
        return _G.GetItemCount(id)
    end,
    RequestLoadItemDataByID = function() end,
}
_G.__cd = {
    [13444] = { start = 0, duration = 0, enable = 1 },
    [20520] = { start = 0, duration = 0, enable = 1 },
}
function _G.GetItemCooldown(id)
    if _G.__cdSecret then
        return Secret("start"), Secret("dur"), 1
    end
    local c = _G.__cd[id] or { start = 0, duration = 0, enable = 1 }
    return c.start, c.duration, c.enable
end
function _G.GetCursorPosition()
    return _G.__cursor or 100, 100
end
_G.C_Timer = {
    After = function()
        -- Tests advance time and call refresh; do not run the callback immediately.
    end,
}

local order = {
    "LayoutPlan.lua", "Core.lua", "CooldownFlash.lua", "ProcAlert.lua",
    "AlertLook.lua", "ManaRemind.lua",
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
check(F.VERSION == "0.8.1", "version is 0.8.1")

local toc = io.open(ADDON .. "/ForeverRaidFrames.toc", "r"):read("*a")
check(toc:find("## Version: 0.8.1", 1, true) ~= nil, "TOC version 0.8.1")
check(toc:find("ManaRemind.lua", 1, true) ~= nil, "TOC loads ManaRemind.lua")

-- No hardcoded item texture paths in the reminder file.
do
    local src = io.open(ADDON .. "/ManaRemind.lua", "r"):read("*a")
    check(src:find("Interface\\Icons", 1, true) == nil, "no hardcoded Interface\\\\Icons path")
    check(src:find("GetItemIconByID", 1, true) ~= nil, "reads C_Item.GetItemIconByID")
    check(src:find("GetItemIcon", 1, true) ~= nil, "falls back to GetItemIcon")
    check(src:find("issecretvalue", 1, true) ~= nil or src:find("F.Plain", 1, true) ~= nil, "secret values go through Plain")
end

_G.ForeverRaidFramesDB = nil
F.InitDB()
local m = F.ManaRemindDB()
check(m.potion == true, "missing potion key defaults on")
check(m.rune == true, "missing rune key defaults on")
check(m.groupCombat == true, "missing groupCombat defaults on")
check(m.threshold == 80, "missing threshold defaults to 80")
check(m.potionSize == 56, "missing potion size defaults to 56")
check(m.runeSize == 56, "missing rune size defaults to 56")

_G.ForeverRaidFramesDB = { manaRemind = { potion = false, threshold = 70, potionSize = 40 } }
F.db = nil
F.InitDB()
m = F.ManaRemindDB()
check(m.potion == false, "saved potion false stays off")
check(m.rune == true, "missing rune still defaults on")
check(m.threshold == 70, "saved threshold 70 kept")
check(m.potionSize == 40, "saved potion size 40 kept")
check(m.runeSize == 56, "missing rune size defaults to 56")

-- Fresh defaults for behavior tests.
_G.ForeverRaidFramesDB = {}
F.db = nil
F.InitDB()
F.ManaRemindStart()

local function potionFrame()
    return _G.ForeverRaidFramesManaPotion
end
local function runeFrame()
    return _G.ForeverRaidFramesManaRune
end

local function readyState()
    _G.__lock = true
    _G.__group = true
    _G.__mana = 7400
    _G.__manaMax = 10000
    _G.__counts[13444] = 2
    _G.__counts[20520] = 1
    _G.__cd[13444] = { start = 0, duration = 0, enable = 1 }
    _G.__cd[20520] = { start = 0, duration = 0, enable = 1 }
    _G.__manaSecret = false
    _G.__manaMaxSecret = false
    _G.__cdSecret = false
    _G.__countSecret = false
    _G.__time = 1000
end

local function assertPlaced(frame, size, x, y, label)
    check(frame ~= nil, label .. " frame exists")
    if not frame then
        return
    end
    local point, _, relPoint, px, py = frame:GetPoint(1)
    check(point == "CENTER" and relPoint == "CENTER", label .. " has a CENTER anchor")
    check(px == x and py == y, label .. " place is " .. tostring(x) .. ", " .. tostring(y))
    check(frame._w == size, label .. " width is " .. tostring(size) .. ", got " .. tostring(frame._w))
    check(frame.icon and frame.icon._w == size, label .. " icon size is " .. tostring(size))
end

-- First show happens in combat with no prior Move HUD Boxes or preview.
readyState()
check(F.hudMoving ~= true, "first show is not during Move HUD Boxes")
F.ManaRemindRefresh()
check(potionFrame() and potionFrame():IsShown(), "potion shows at 74% in combat in a group")
check(runeFrame() and runeFrame():IsShown(), "rune shows at 74% in combat in a group")
assertPlaced(potionFrame(), 56, -40, 48, "first combat potion")
assertPlaced(runeFrame(), 56, 40, 48, "first combat rune")
check(potionFrame().icon and potionFrame().icon._texture == 134831, "potion texture comes from the item icon")
check(runeFrame().icon and runeFrame().icon._texture == 136150, "rune texture comes from the item icon")
check(potionFrame().glow ~= nil, "potion uses the gold glow texture")
check(potionFrame()._mouse ~= true, "live potion icon is visual only")

-- Leaving combat keeps the same anchor and size.
_G.__lock = false
F.ManaRemindRefresh()
assertPlaced(potionFrame(), 56, -40, 48, "after combat potion")
assertPlaced(runeFrame(), 56, 40, 48, "after combat rune")

-- A second combat still shows the same anchored, sized icons.
readyState()
F.ManaRemindRefresh()
check(potionFrame():IsShown() and runeFrame():IsShown(), "second combat shows both reminders")
assertPlaced(potionFrame(), 56, -40, 48, "second combat potion")
assertPlaced(runeFrame(), 56, 40, 48, "second combat rune")

-- Thresholds 79 / 80 / 81.
_G.__mana = 7900
F.ManaRemindRefresh()
check(potionFrame():IsShown(), "79% is at or below 80, potion shows")
_G.__mana = 8000
F.ManaRemindRefresh()
check(potionFrame():IsShown(), "80% is at or below 80, potion shows")
_G.__mana = 8100
F.ManaRemindRefresh()
check(not potionFrame():IsShown(), "81% is above 80, potion hides")
check(not runeFrame():IsShown(), "81% hides the rune too")

-- Item missing.
readyState()
_G.__counts[13444] = 0
F.ManaRemindRefresh()
check(not potionFrame():IsShown(), "missing potion hides the potion icon")
check(runeFrame():IsShown(), "rune stays up when only the potion is missing")

-- On cooldown vs ready. Potion and rune are independent.
readyState()
_G.__cd[13444] = { start = 1000, duration = 120, enable = 1 }
F.ManaRemindRefresh()
check(not potionFrame():IsShown(), "potion on cooldown hides")
check(runeFrame():IsShown(), "rune stays up while the potion is cooling down")
_G.__cd[13444] = { start = 0, duration = 0, enable = 1 }
_G.__cd[20520] = { start = 1000, duration = 120, enable = 1 }
F.ManaRemindRefresh()
check(potionFrame():IsShown(), "potion returns when its cooldown ends")
check(not runeFrame():IsShown(), "rune hides on its own cooldown")

-- Secret values hide rather than error.
readyState()
_G.__manaSecret = true
local okSecret = pcall(F.ManaRemindRefresh)
check(okSecret, "secret mana does not error")
check(not potionFrame():IsShown() and not runeFrame():IsShown(), "secret mana hides both icons")

readyState()
_G.__cdSecret = true
okSecret = pcall(F.ManaRemindRefresh)
check(okSecret, "secret cooldown does not error")
check(not potionFrame():IsShown() and not runeFrame():IsShown(), "secret cooldown hides both icons")

readyState()
_G.__countSecret = true
okSecret = pcall(F.ManaRemindRefresh)
check(okSecret, "secret item count does not error")
check(not potionFrame():IsShown(), "secret item count hides the potion")

-- Out of combat / solo hiding with the default group-combat option.
readyState()
_G.__lock = false
F.ManaRemindRefresh()
check(not potionFrame():IsShown() and not runeFrame():IsShown(), "out of combat hides reminders")
readyState()
_G.__group = false
F.ManaRemindRefresh()
check(not potionFrame():IsShown() and not runeFrame():IsShown(), "solo hides reminders")

F.SetManaRemind("groupCombat", false)
readyState()
_G.__lock = false
_G.__group = false
F.ManaRemindRefresh()
check(potionFrame():IsShown(), "groupCombat off shows the potion solo out of combat")

F.SetManaRemind("groupCombat", true)
F.SetManaRemind("potion", false)
readyState()
F.ManaRemindRefresh()
check(not potionFrame():IsShown(), "potion toggle off hides the potion")
check(runeFrame():IsShown(), "rune toggle stays independent")
F.SetManaRemind("potion", true)

-- Move / resize saving.
readyState()
_G.__lock = false
F.hudMoving = true
F.ManaRemindRefresh()
check(potionFrame():IsShown() and runeFrame():IsShown(), "Move HUD boxes shows both reminder boxes")
check(potionFrame()._mouse == true, "move mode lets the potion box take the mouse")
potionFrame():SetPoint("CENTER", _G.UIParent, "CENTER", 120, -30)
check(F.SaveManaRemindPlace("potion", potionFrame()), "potion place saves")
m = F.ManaRemindDB()
check(m.potionPos.x == 120 and m.potionPos.y == -30, "saved potion place is 120, -30")
runeFrame():SetPoint("CENTER", _G.UIParent, "CENTER", -80, 15)
check(F.SaveManaRemindPlace("rune", runeFrame()), "rune place saves")
check(m.runePos.x == -80 and m.runePos.y == 15, "saved rune place is -80, 15")

F.SetManaRemindSize("potion", 64)
check(F.ManaRemindDB().potionSize == 64, "potion size saves 64")
check(F.ManaRemindDB().runeSize == 56, "rune size stays independent")
F.SetManaRemindSize("rune", 48)
check(F.ManaRemindDB().runeSize == 48, "rune size saves 48")

-- Own UIParent frames can change size in combat.
_G.__lock = true
F.hudMoving = false
F.SetManaRemindSize("potion", 70)
check(F.ManaRemindDB().potionSize == 70, "combat saves the requested potion size")
check(potionFrame()._w == 70, "combat applies the potion size on the addon's own frame")
_G.__lock = false
F.ManaRemindRefresh()
check(potionFrame()._w == 70, "potion size stays 70 after combat")

F.ResetManaRemindPositions()
m = F.ManaRemindDB()
check(m.potionPos.x == -40 and m.potionPos.y == 48, "reset restores the default potion place")
check(m.runePos.x == 40 and m.runePos.y == 48, "reset restores the default rune place")

-- Events: player power, bags, cooldown, combat, roster. No idle OnUpdate.
local ev = F.manaRemindEventFrame
check(ev ~= nil, "reminder event frame exists")
check(ev._events.BAG_UPDATE_COOLDOWN ~= nil, "registers BAG_UPDATE_COOLDOWN")
check(ev._events.BAG_UPDATE_DELAYED ~= nil, "registers BAG_UPDATE_DELAYED")
check(ev._events.SPELL_UPDATE_COOLDOWN ~= nil, "registers SPELL_UPDATE_COOLDOWN")
check(ev._events.PLAYER_REGEN_DISABLED ~= nil, "registers PLAYER_REGEN_DISABLED")
check(ev._events.PLAYER_REGEN_ENABLED ~= nil, "registers PLAYER_REGEN_ENABLED")
check(ev._events.GROUP_ROSTER_UPDATE ~= nil, "registers GROUP_ROSTER_UPDATE")
check(ev._events.UNIT_POWER_UPDATE ~= nil, "registers UNIT_POWER_UPDATE")
check(ev._events.UNIT_POWER_FREQUENT ~= nil, "registers UNIT_POWER_FREQUENT")
F.ManaRemindRefresh()
check(ev._scripts.OnUpdate == nil, "no always-on OnUpdate after a clean refresh")

-- Layout of the settings card.
local issues = L.ManaRemindIssues(L.FlashPanelRects(13, 1).window.h + 8)
check(#issues == 0, "mana card layout clean, got " .. table.concat(issues, "; "))
check(L.CooldownsTabHeight(true) <= L.TAB_CONTENT_H, "paladin Cooldowns tab fits content height")
check(L.ManaRemindRects(8).header.label == "Mana Consumable Reminders", "card title")
check(L.ManaRemindRects(8).potion.label == "Major Mana Potion reminder", "potion checkbox label")
check(L.ManaRemindRects(8).rune.label == "Dark Rune reminder", "rune checkbox label")
check(L.ManaRemindRects(8).groupCombat.label == "Only in combat in a party or raid", "group combat label")
check(L.ManaRemindRects(8).resetPos.label == "Reset position", "reset position label")

-- Both reminders off unregisters events.
F.SetManaRemind("potion", false)
F.SetManaRemind("rune", false)
check(next(ev._events) == nil, "both reminders off unregisters events")

io.write(string.format("mana_remind_081: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
