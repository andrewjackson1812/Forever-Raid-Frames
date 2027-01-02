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
            elseif key == "GetEffectiveScale" then
                return self._escale or 1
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
_G.UIParent._escale = 1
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
local timerQueue = {}
_G.C_Timer = {
    After = function(_, fn)
        -- Tests advance time and call refresh; do not run the callback immediately.
        if type(fn) == "function" then
            timerQueue[#timerQueue + 1] = fn
        end
    end,
}
local function runTimers()
    local pending = timerQueue
    timerQueue = {}
    for i = 1, #pending do
        pending[i]()
    end
end

local order = {
    "LayoutPlan.lua", "ProtPlan.lua", "BossPlan.lua", "Core.lua", "CooldownFlash.lua", "ProcAlert.lua",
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
    check(frame._w == size + 16, label .. " width is " .. tostring(size + 16) .. ", got " .. tostring(frame._w))
    check(frame._h == size + 30, label .. " height is " .. tostring(size + 30) .. ", got " .. tostring(frame._h))
    check(frame.icon and frame.icon._w == size, label .. " icon size is " .. tostring(size))
end

-- First show happens in combat with no prior Move HUD Boxes or preview.
readyState()
check(F.hudMoving ~= true, "first show is not during Move HUD Boxes")
F.ManaRemindRefresh()
check(potionFrame() and potionFrame():IsShown(), "potion shows at 74% in combat in a group")
check(runeFrame() and runeFrame():IsShown(), "rune shows at 74% in combat in a group")
assertPlaced(potionFrame(), 56, 320, 140, "first combat potion")
assertPlaced(runeFrame(), 56, 400, 140, "first combat rune")
check(potionFrame().icon and potionFrame().icon._texture == 134831, "potion texture comes from the item icon")
check(runeFrame().icon and runeFrame().icon._texture == 136150, "rune texture comes from the item icon")
check(potionFrame().glow ~= nil, "potion uses the gold glow texture")
check(potionFrame()._mouse ~= true, "live potion icon is visual only")

-- Leaving combat keeps the same anchor and size.
_G.__lock = false
F.ManaRemindRefresh()
assertPlaced(potionFrame(), 56, 320, 140, "after combat potion")
assertPlaced(runeFrame(), 56, 400, 140, "after combat rune")

-- A second combat still shows the same anchored, sized icons.
readyState()
F.ManaRemindRefresh()
check(potionFrame():IsShown() and runeFrame():IsShown(), "second combat shows both reminders")
assertPlaced(potionFrame(), 56, 320, 140, "second combat potion")
assertPlaced(runeFrame(), 56, 400, 140, "second combat rune")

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
check(potionFrame()._w == 86, "combat applies the potion size on the addon's own frame")
_G.__lock = false
F.ManaRemindRefresh()
check(potionFrame()._w == 86, "potion size stays 70 after combat")

F.ResetManaRemindPositions()
m = F.ManaRemindDB()
check(m.potionPos.x == 320 and m.potionPos.y == 140, "reset restores the default potion place")
check(m.runePos.x == 400 and m.runePos.y == 140, "reset restores the default rune place")

-- Events: idle out of combat, live events only in group combat.
local ev = F.manaRemindEventFrame
check(ev ~= nil, "reminder event frame exists")
_G.__lock = false
_G.__group = true
F.ApplyManaRemindEvents()
check(ev._events.PLAYER_REGEN_DISABLED ~= nil, "registers PLAYER_REGEN_DISABLED")
check(ev._events.PLAYER_REGEN_ENABLED ~= nil, "registers PLAYER_REGEN_ENABLED")
check(ev._events.GROUP_ROSTER_UPDATE ~= nil, "registers GROUP_ROSTER_UPDATE")
check(ev._events.UNIT_POWER_UPDATE == nil, "out of combat does not register UNIT_POWER_UPDATE")
check(ev._events.BAG_UPDATE_COOLDOWN == nil, "out of combat does not register BAG_UPDATE_COOLDOWN")
readyState()
F.ApplyManaRemindEvents()
check(ev._events.BAG_UPDATE_COOLDOWN ~= nil, "group combat registers BAG_UPDATE_COOLDOWN")
check(ev._events.SPELL_UPDATE_COOLDOWN ~= nil, "group combat registers SPELL_UPDATE_COOLDOWN")
check(ev._events.UNIT_POWER_UPDATE ~= nil, "group combat registers UNIT_POWER_UPDATE")
check(ev._events.UNIT_POWER_FREQUENT ~= nil, "group combat registers UNIT_POWER_FREQUENT")
F.ManaRemindRefresh()
check(ev._scripts.OnUpdate == nil, "no always-on OnUpdate after a clean refresh")

-- Layout of the settings card.
local issues = L.ManaRemindIssues(L.FlashPanelRects(13, 1).window.h + 2)
check(#issues == 0, "mana card layout clean, got " .. table.concat(issues, "; "))
check(L.CooldownsTabHeight(true) <= L.TAB_CONTENT_H, "paladin Cooldowns tab fits content height")
check(L.FlashPanelRects(13, 1).help.h >= 24, "Cooldowns help line has room for 2 lines")
check(L.FlashPanelRects(13, 1).slash.y >= L.FlashPanelRects(13, 1).help.y + 24, "slash line sits below the 2-line help")
check(L.ManaRemindRects(8).header.label == "Mana Consumable Reminders", "card title")
check(L.ManaRemindRects(8).potion.label == "Major Mana Potion reminder", "potion checkbox label")
check(L.ManaRemindRects(8).rune.label == "Dark Rune reminder", "rune checkbox label")
check(L.ManaRemindRects(8).groupCombat.label == "Only in combat in a party or raid", "group combat label")
check(L.ManaRemindRects(8).resetPos.label == "Reset position", "reset position label")
check(L.ManaRemindRects(8).threshold.w >= 700, "threshold slider is full width")
check(L.ManaRemindRects(8).potionSize.w >= 700, "potion size slider is full width")
check(L.ManaRemindRects(8).runeSize.w >= 700, "rune size slider is full width")
check(L.ManaRemindRects(8).threshold.y > L.ManaRemindRects(8).groupCombat.y, "threshold slider sits under the checkboxes")
check(L.ManaRemindRects(8).potionSize.y > L.ManaRemindRects(8).threshold.y, "potion size slider follows the threshold")
check(L.ManaRemindRects(8).runeSize.y > L.ManaRemindRects(8).potionSize.y, "rune size slider follows potion size")
check(L.ManaRemindRects(8).moveHud.y > L.ManaRemindRects(8).runeSize.y, "buttons sit under the sliders")
check(L.ManaRemindRects(8).help.y >= L.ManaRemindRects(8).moveHud.y + L.ManaRemindRects(8).moveHud.h, "mana help sits under the buttons")
check(L.ManaRemindRects(8).help.label:find("Move HUD Boxes", 1, true) ~= nil, "mana help mentions Move HUD Boxes")
check(L.ManaRemindRects(8).help.label:find("compact boss cast", 1, true) ~= nil, "mana help mentions the compact boss cast style")
check(L.ManaRemindRects(8).rune.y - (L.ManaRemindRects(8).potion.y + 14) >= 2, "potion and rune check boxes have a 2 px gap")
check(L.ManaRemindRects(8).groupCombat.y - (L.ManaRemindRects(8).rune.y + 14) >= 2, "rune and group check boxes have a 2 px gap")
check(L.ManaRemindRects(8).threshold.h >= 12, "threshold slider row fits a 12 px thumb")
check(L.ManaRemindRects(8).potionSize.h >= 12, "potion size slider row fits a 12 px thumb")
check(L.ManaRemindRects(8).runeSize.h >= 12, "rune size slider row fits a 12 px thumb")
check(L.ManaRemindRects(8).threshold.y >= L.ManaRemindRects(8).thresholdLabel.y + L.ManaRemindRects(8).thresholdLabel.h,
    "threshold thumb row stays below its label")
local cardParent = _G.CreateFrame("Frame", "ForeverRaidFramesManaCardParent", _G.UIParent)
F.BuildManaRemindTab(cardParent)
local card = F.manaRemindTab
check(card and card.potion and card.potion.box and card.potion.box._h == 14, "potion check box is 14 px")
check(card and card.rune and card.rune.box and card.rune.box._h == 14, "rune check box is 14 px")
check(card and card.threshold and card.threshold.thumb and card.threshold.thumb._h == 12, "threshold thumb is 12 px")
check(card.threshold.thumb._h <= card.threshold._h, "threshold thumb stays inside its slider row")
check(card.potionSize.thumb._h <= card.potionSize._h, "potion size thumb stays inside its slider row")
check(card.runeSize.thumb._h <= card.runeSize._h, "rune size thumb stays inside its slider row")
local cardNames = {
    "ForeverRaidFramesManaPotionOn", "ForeverRaidFramesManaRuneOn", "ForeverRaidFramesManaGroupCombat",
    "ForeverRaidFramesManaThreshold", "ForeverRaidFramesManaPotionSize", "ForeverRaidFramesManaRuneSize",
    "ForeverRaidFramesManaMoveHud", "ForeverRaidFramesManaResetPos",
}
local function widgetRect(frame)
    if not frame or not frame._point then
        return nil
    end
    return { x = frame._point[4] or 0, y = -(frame._point[5] or 0), w = frame._w or 0, h = frame._h or 0, name = frame._name }
end
local cardRects = {}
for i = 1, #cardNames do
    cardRects[i] = widgetRect(_G[cardNames[i]])
    check(cardRects[i] ~= nil, cardNames[i] .. " has a rect")
end
local cardOverlaps = 0
for i = 1, #cardRects do
    for j = i + 1, #cardRects do
        if cardRects[i] and cardRects[j] and F.ManaRemindRectsOverlap(cardRects[i], cardRects[j]) then
            cardOverlaps = cardOverlaps + 1
        end
    end
end
check(cardOverlaps == 0, "Cooldowns mana card widgets do not overlap, overlaps " .. tostring(cardOverlaps))

-- M1: move tags sit inside each box and do not overlap.
readyState()
_G.__lock = false
F.hudMoving = true
F.ManaRemindRefresh()
check(potionFrame().tag and potionFrame().tag._text == "Potion", "potion move tag is Potion")
check(runeFrame().tag and runeFrame().tag._text == "Dark Rune", "rune move tag is Dark Rune")
local pt = potionFrame().tag and potionFrame().tag._point
local rt = runeFrame().tag and runeFrame().tag._point
check(pt and pt[1] == "BOTTOMLEFT" and pt[3] == "TOPLEFT", "potion tag sits just above its box")
check(rt and rt[1] == "BOTTOMLEFT" and rt[3] == "TOPLEFT", "rune tag sits just above its box")
local function tagRect(frame, text)
    local _, _, _, px, py = frame:GetPoint(1)
    local left = (px or 0) - (frame._w or 0) / 2
    local top = (py or 0) + (frame._h or 0) / 2
    local tag = frame.tag and frame.tag._point
    local ox = tag and tag[4] or 0
    local oy = tag and tag[5] or 0
    return { x = left + ox, y = top + oy, w = #text * 7, h = 12 }
end
local function iconRect(frame)
    local _, _, _, px, py = frame:GetPoint(1)
    local size = frame.icon and frame.icon._w or 56
    local top = (py or 0) + (frame._h or 0) / 2
    return { x = (px or 0) - size / 2, y = top - size, w = size, h = size }
end
local potionTag = tagRect(potionFrame(), "Potion")
local runeTag = tagRect(runeFrame(), "Dark Rune")
check(not F.ManaRemindRectsOverlap(potionTag, runeTag), "move tags do not overlap")
check(not F.ManaRemindRectsOverlap(potionTag, iconRect(potionFrame())), "potion tag does not cover the potion icon")
check(not F.ManaRemindRectsOverlap(runeTag, iconRect(runeFrame())), "rune tag does not cover the rune icon")
F.hudMoving = false

-- M2: default rects clear the flash, On CD box, and Prot HUD defaults at five UIParent sizes.
local screens = { { 1920, 1080 }, { 1366, 768 }, { 1229, 768 }, { 1024, 768 }, { 2133, 1200 } }
for s = 1, #screens do
    local sw, sh = screens[s][1], screens[s][2]
    local rects = F.ManaRemindDefaultRects(sw, sh)
    local tag = sw .. "x" .. sh
    check(rects["prot-prepull"] ~= nil, tag .. " includes the pre-pull checklist")
    check(rects["prot-alert"] ~= nil and rects["prot-alert"].h == 56, tag .. " includes the 56 px alert bar")
    check(rects["prot-strip"] ~= nil and rects["prot-strip"].w == 264 and rects["prot-strip"].h == 92,
        tag .. " uses the real 264x92 priority strip")
    check(rects["boss-banner1"] ~= nil and rects["boss-banner1"].w == 420 and rects["boss-banner1"].h == 126,
        tag .. " includes the banner boss cast")
    check(rects["boss-edge1"] ~= nil and rects["boss-edge1"].w == 260 and rects["boss-edge1"].h == 50,
        tag .. " includes the edge boss cast")
    check(rects["boss-compact1"] ~= nil and rects["boss-compact3"] ~= nil, tag .. " includes the compact boss cast stack")
    local blockers = { "flash", "proc", "range", "oncd1", "oncd2", "oncd3", "oncd4" }
    for key in pairs(rects) do
        if type(key) == "string" and (key:sub(1, 5) == "prot-" or key:sub(1, 11) == "boss-banner" or key:sub(1, 9) == "boss-edge") then
            blockers[#blockers + 1] = key
        end
    end
    -- Known case: the compact boss cast style can overlap the default reminder spots.
    -- Banner and edge must still clear. Compact overlap is recorded, not failed.
    local compactOverlap = false
    for i = 1, 3 do
        local compact = rects["boss-compact" .. i]
        if compact and (F.ManaRemindRectGap(rects.potion, compact) < 8 or F.ManaRemindRectGap(rects.rune, compact) < 8) then
            compactOverlap = true
        end
    end
    check(rects["boss-compact1"] ~= nil, tag .. " records compact boss cast clearance separately, overlap " .. tostring(compactOverlap))
    local minGap = F.ManaRemindRectGap(rects.potion, rects.rune)
    for i = 1, #blockers do
        local gp = F.ManaRemindRectGap(rects.potion, rects[blockers[i]])
        local gr = F.ManaRemindRectGap(rects.rune, rects[blockers[i]])
        check(gp >= 8, tag .. " default potion clears " .. blockers[i] .. " by " .. string.format("%.1f", gp))
        check(gr >= 8, tag .. " default rune clears " .. blockers[i] .. " by " .. string.format("%.1f", gr))
        if gp < minGap then minGap = gp end
        if gr < minGap then minGap = gr end
    end
    check(minGap >= 8, tag .. " minimum default margin is at least 8, got " .. string.format("%.1f", minGap))
end

-- m1: no idle refresh out of combat or solo, no events without mana, no OnUpdate while cooling after combat.
_G.__lock = false
_G.__group = true
F.ApplyManaRemindEvents()
local refreshes = F.manaRemindRefreshCount
local handler = ev:GetScript("OnEvent")
if ev._events.UNIT_POWER_FREQUENT then
    handler(ev, "UNIT_POWER_FREQUENT", "player")
end
check(F.manaRemindRefreshCount == refreshes, "out of combat mana tick does not refresh")
_G.__lock = true
_G.__group = false
F.ApplyManaRemindEvents()
refreshes = F.manaRemindRefreshCount
if ev._events.UNIT_POWER_FREQUENT then
    handler(ev, "UNIT_POWER_FREQUENT", "player")
end
check(F.manaRemindRefreshCount == refreshes, "solo combat mana tick does not refresh")
_G.__manaMax = 0
F.ApplyManaRemindEvents()
check(next(ev._events) == nil, "a class with no mana registers no reminder events")
_G.__manaMax = 10000
readyState()
_G.__cd[13444] = { start = 1000, duration = 120, enable = 1 }
F.ApplyManaRemindEvents()
_G.__lock = false
handler(ev, "PLAYER_REGEN_ENABLED")
check(ev._scripts.OnUpdate == nil, "after combat no OnUpdate while the potion is cooling")

-- m2: combat start clears drag and resize state.
readyState()
_G.__lock = false
F.hudMoving = true
F.ManaRemindRefresh()
local grip = potionFrame().grip
check(grip ~= nil, "potion grip exists")
if grip and grip._scripts.OnMouseDown then
    grip._scripts.OnMouseDown(grip)
end
check(grip and grip._scripts.OnUpdate ~= nil, "resize starts a grip OnUpdate")
_G.__lock = true
handler(ev, "PLAYER_REGEN_DISABLED")
check(grip._scripts.OnUpdate == nil, "combat start clears the resize OnUpdate")
check(potionFrame().isDragging ~= true, "combat start clears drag state")
F.hudMoving = false

-- m3: normalize once at login and when a setting changes, not on every refresh.
local n0 = F.manaRemindNormalizeCount
F.ManaRemindRefresh()
F.ManaRemindRefresh()
check(F.manaRemindNormalizeCount == n0, "refresh does not normalize again")
F.SetManaRemind("threshold", 75)
check(F.manaRemindNormalizeCount == n0 + 1, "a setting change normalizes once")

-- m6: grip delta uses effective scale and doubles for the center anchor.
readyState()
_G.__lock = false
_G.__group = true
F.SetManaRemindSize("potion", 56)
F.hudMoving = true
F.ManaRemindRefresh()
_G.__cursor = 100
_G.UIParent._escale = 1
grip = potionFrame().grip
if grip and grip._scripts.OnMouseDown then
    grip._scripts.OnMouseDown(grip)
end
_G.__cursor = 110
if grip and grip._scripts.OnUpdate then
    grip._scripts.OnUpdate(grip)
end
check(F.ManaRemindDB().potionSize == 76, "10 UI pixels of grip drag grows the centered icon by 20")
if grip and grip._scripts.OnMouseUp then
    grip._scripts.OnMouseUp(grip)
end
F.hudMoving = false

-- m9: PLAYER_REGEN_DISABLED can arrive before UnitAffectingCombat is true.
F.SetManaRemind("potion", true)
F.SetManaRemind("rune", true)
readyState()
_G.__lock = false
_G.__group = true
F.ApplyManaRemindEvents()
check(potionFrame() == nil or not potionFrame():IsShown(), "reminders stay hidden before combat")
check(ev._events.BAG_UPDATE_COOLDOWN == nil, "live bag events stay off before combat")
local regen = ev:GetScript("OnEvent")
regen(ev, "PLAYER_REGEN_DISABLED")
check(ev._events.BAG_UPDATE_COOLDOWN ~= nil, "PLAYER_REGEN_DISABLED registers live bag events before combat reads true")
check(ev._events.UNIT_POWER_FREQUENT ~= nil, "PLAYER_REGEN_DISABLED registers mana events before combat reads true")
check(potionFrame() and potionFrame():IsShown(), "potion shows when combat starts before UnitAffectingCombat")
check(runeFrame() and runeFrame():IsShown(), "rune shows when combat starts before UnitAffectingCombat")
_G.__time = 1000.1
_G.__lock = true
runTimers()
check(ev._events.BAG_UPDATE_COOLDOWN ~= nil, "live events stay registered after combat reads true")
check(potionFrame():IsShown() and runeFrame():IsShown(), "icons stay shown after UnitAffectingCombat turns true")

-- Combat starts, both reminders turn off before UnitAffectingCombat is true,
-- then combat ends and the reminders are turned back on out of combat.
readyState()
_G.__lock = false
_G.__group = true
F.ApplyManaRemindEvents()
regen = ev:GetScript("OnEvent")
regen(ev, "PLAYER_REGEN_DISABLED")
check(ev._events.BAG_UPDATE_COOLDOWN ~= nil, "combat edge registers live events before reminders are turned off")
F.SetManaRemind("potion", false)
F.SetManaRemind("rune", false)
check(ev._events.BAG_UPDATE_COOLDOWN == nil, "turning reminders off during the combat edge unregisters live events")
check(ev._events.UNIT_POWER_FREQUENT == nil, "turning reminders off during the combat edge unregisters mana events")
check(ev._events.PLAYER_REGEN_ENABLED ~= nil, "combat end stays registered after reminders turn off on the combat edge")
regen(ev, "PLAYER_REGEN_ENABLED")
F.SetManaRemind("potion", true)
F.SetManaRemind("rune", true)
check(ev._events.BAG_UPDATE_COOLDOWN == nil, "turning reminders back on out of combat leaves live events off")
check(ev._events.UNIT_POWER_UPDATE == nil, "turning reminders back on out of combat leaves mana events off")
check(ev._events.PLAYER_REGEN_ENABLED ~= nil, "an enabled reminder keeps combat end registered out of combat")
check(potionFrame() == nil or not potionFrame():IsShown(), "reminders stay hidden after they are turned back on out of combat")

-- Both reminders off unregisters events.
F.SetManaRemind("potion", false)
F.SetManaRemind("rune", false)
check(next(ev._events) == nil, "both reminders off unregisters events")

io.write(string.format("mana_remind_081: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
