-- ForeverRaidFrames 0.6.21: opaque config windows, click-to-front, and
-- sub-window placement beside /frf. Lua 5.1.
-- Run: lua5.1 tests/opaque_options_0621.lua

local ROOT = arg[0]:match("^(.*)/tests/opaque_options_0621%.lua$") or "."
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
        _clamped = false, _drag = nil, _alpha = 1, _scale = 1,
        _level = 1, _strata = "MEDIUM", _toplevel = false, _textures = {},
    }
    local mt = {}
    local function parentBox(rel)
        if rel == _G.UIParent or rel == nil then
            local ui = _G.UIParent
            local uw = (ui and ui._w) or 1920
            local uh = (ui and ui._h) or 1080
            return 0, uw, uh, 0, uw / 2, uh / 2
        end
        local left = rel.GetLeft and rel:GetLeft() or 0
        local right = rel.GetRight and rel:GetRight() or (left + (rel._w or 100))
        local bottom = rel.GetBottom and rel:GetBottom() or 0
        local top = rel.GetTop and rel:GetTop() or (bottom + (rel._h or 40))
        return left, right, top, bottom, (left + right) / 2, (bottom + top) / 2
    end
    local function applyPoint(self)
        local p = self._point
        if not p then
            return
        end
        local point, rel, relPoint, x, y = p[1], p[2], p[3], p[4] or 0, p[5] or 0
        local left, right, top, _, cx, cy = parentBox(rel)
        local wdt, hgt = self._w or 100, self._h or 40
        if point == "CENTER" and (relPoint == "CENTER" or relPoint == nil) then
            self._cx, self._cy = cx + x, cy + y
        elseif point == "TOPLEFT" and relPoint == "TOPRIGHT" then
            self._cx = right + x + wdt / 2
            self._cy = top + y - hgt / 2
        elseif point == "TOPRIGHT" and relPoint == "TOPLEFT" then
            self._cx = left + x - wdt / 2
            self._cy = top + y - hgt / 2
        elseif point == "TOPLEFT" and relPoint == "TOPLEFT" then
            self._cx = left + x + wdt / 2
            self._cy = top + y - hgt / 2
        else
            self._cx, self._cy = cx + x, cy + y
        end
    end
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
                applyPoint(self)
            elseif key == "GetPoint" then
                local p = self._point or { "CENTER", _G.UIParent, "CENTER", 0, 0 }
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
                applyPoint(self)
            elseif key == "SetWidth" then
                self._w = a
                applyPoint(self)
            elseif key == "SetHeight" then
                self._h = a
                applyPoint(self)
            elseif key == "GetWidth" then
                return self._w or 100
            elseif key == "GetHeight" then
                return self._h or 40
            elseif key == "GetEffectiveScale" then
                return 1
            elseif key == "GetCenter" then
                applyPoint(self)
                return self._cx, self._cy
            elseif key == "GetLeft" then
                applyPoint(self)
                return (self._cx or ((self._w or 100) / 2)) - ((self._w or 100) / 2)
            elseif key == "GetRight" then
                applyPoint(self)
                return (self._cx or ((self._w or 100) / 2)) + ((self._w or 100) / 2)
            elseif key == "GetTop" then
                applyPoint(self)
                return (self._cy or ((self._h or 40) / 2)) + ((self._h or 40) / 2)
            elseif key == "GetBottom" then
                applyPoint(self)
                return (self._cy or ((self._h or 40) / 2)) - ((self._h or 40) / 2)
            elseif key == "CreateTexture" or key == "CreateFontString" then
                local child = widget()
                child._parent = self
                self._textures[#self._textures + 1] = child
                return child
            elseif key == "RegisterEvent" or key == "RegisterUnitEvent" then
                self._events[a] = true
            elseif key == "UnregisterEvent" then
                self._events[a] = nil
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "SetTexture" then
                self._texture = a
            elseif key == "SetColorTexture" then
                self._color = { a, b, c, d }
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
            elseif key == "SetParent" then
                self._parent = a
            elseif key == "GetParent" then
                return self._parent
            elseif key == "SetDontSavePosition" then
                self._dontSave = a
            elseif key == "GetFrameLevel" then
                return self._level or 1
            elseif key == "SetFrameLevel" then
                self._level = a
            elseif key == "GetFrameStrata" then
                return self._strata
            elseif key == "SetFrameStrata" then
                self._strata = a
            elseif key == "SetToplevel" then
                self._toplevel = a and true or false
            elseif key == "IsToplevel" then
                return self._toplevel == true
            elseif key == "Raise" then
                self._raised = (self._raised or 0) + 1
                self._level = (self._level or 1) + 1
            elseif key == "GetName" then
                return self._name
            elseif key == "SetAllPoints" then
                return
            elseif key == "SetFontObject" or key == "SetTextInsets" or key == "SetJustifyH"
                or key == "SetJustifyV" or key == "SetWordWrap" or key == "RegisterForClicks"
                or key == "SetTextColor" or key == "SetHitRectInsets" then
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
_G.UIParent._w = 1920
_G.UIParent._h = 1080
_G.UIParent._cx = 960
_G.UIParent._cy = 540
_G.UISpecialFrames = {}
_G.SlashCmdList = {}
function _G.print() end
function _G.UnitClass()
    return "Paladin", "PALADIN"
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
function _G.GetNumGroupMembers()
    return _G.__group and 5 or 0
end
function _G.issecretvalue()
    return false
end
function _G.UnitExists(unit)
    return unit == "player"
end
function _G.UnitName(unit)
    return unit
end
_G.C_Spell = {
    GetSpellCooldown = function()
        return { startTime = 0, duration = 0, isEnabled = true, isActive = false, isOnGCD = false }
    end,
    GetSpellInfo = function(id)
        if id == 20930 or id == "Holy Shock" then
            return { name = "Holy Shock", spellID = 20930, iconID = 135928 }
        end
        return nil
    end,
}
_G.C_SpellBook = {
    IsSpellKnown = function()
        return true
    end,
}
function _G.GetSpellInfo(id)
    if id == 20930 then
        return "Holy Shock", nil, 135928
    end
    return nil
end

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
check(F.VERSION == "0.6.22", "version is 0.6.22")
check(type(F.PaintOptionsChrome) == "function", "PaintOptionsChrome exists")
check(type(F.PlaceConfigSubWindow) == "function", "PlaceConfigSubWindow exists")
check(type(F.ArmOptionsWindow) == "function", "ArmOptionsWindow exists")

F.InitDB()
F.started = true
_G.__group = true
_G.__lock = false

local function bgAlpha(frame)
    local bg = frame and frame._frfBg
    if bg and bg._color then
        return bg._color[4]
    end
    return nil
end

local function opaque(frame, name)
    check(frame ~= nil, name .. " exists")
    if not frame then
        return
    end
    local a = bgAlpha(frame)
    check(type(a) == "number" and a >= 0.99, name .. " background alpha >= 0.99, got " .. tostring(a))
    check(frame._frfToplevel == true or (frame.IsToplevel and frame:IsToplevel()),
        name .. " has SetToplevel(true)")
    check(frame._frfBorder ~= nil or (frame._textures and #frame._textures > 0),
        name .. " has chrome textures")
end

local function besideOrStacked(main, sub, name)
    check(sub ~= nil and sub:IsShown(), name .. " is shown")
    if not (main and sub) then
        return
    end
    local mL, mR = main:GetLeft(), main:GetRight()
    local sL, sR = sub:GetLeft(), sub:GetRight()
    local overlapW = math.max(0, math.min(mR, sR) - math.max(mL, sL))
    local minW = math.min(mR - mL, sR - sL)
    local noFullOverlap = overlapW < (minW * 0.5)
    check(noFullOverlap, name .. " sits beside /frf (no full overlap), overlap="
        .. tostring(overlapW) .. " minW=" .. tostring(minW))
end

local function stackedOnTop(main, sub, name)
    check(sub ~= nil and sub:IsShown(), name .. " is shown on a narrow screen")
    if not (main and sub) then
        return
    end
    local raised = (sub._raised or 0) > 0 or (sub._level or 1) > (main._level or 1)
        or sub._frfRaisedOnTop == true
    check(raised, name .. " is raised on top when the screen is narrow")
end

-- Open every config panel.
F.ToggleSettings()
local settings = F.settings or _G.ForeverRaidFramesSettings
check(settings and settings:IsShown(), "/frf options window is shown")
opaque(settings, "/frf")

F.ToggleFlashPanel()
local flashPanel = F.flashPanel or _G.ForeverRaidFramesFlashPanel
opaque(flashPanel, "/frf flash")
besideOrStacked(settings, flashPanel, "/frf flash")

F.OpenBossPanel()
local bossPanel = F.bossPanel or _G.ForeverRaidFramesBossPanel
opaque(bossPanel, "/frf boss")
besideOrStacked(settings, bossPanel, "/frf boss")

F.OpenRaidDebuffPanel()
local debuffPanel = F.raidDebuffPanel or _G.ForeverRaidFramesRaidDebuffPanel
opaque(debuffPanel, "/frf debuffs")
besideOrStacked(settings, debuffPanel, "/frf debuffs")

F.OpenPinsPanel()
local pinsPanel = F.pinsPanel or _G.ForeverRaidFramesPinsPanel
opaque(pinsPanel, "/frf pins")
besideOrStacked(settings, pinsPanel, "/frf pins")

F.ToggleSlashWindow()
local slashWin = F.slashWindow or _G.ForeverRaidFramesSlashWindow
opaque(slashWin, "slash commands")
besideOrStacked(settings, slashWin, "slash commands")

F.ToggleRangePanel()
local rangePanel = F.rangePanel or _G.ForeverRaidFramesRangePanel
opaque(rangePanel, "range checks")

F.OpenRetPanel()
opaque(F.retPanel or _G.ForeverRaidFramesRetPanel, "ret rotation")

if F.ToggleMemberPicker then
    F.ToggleMemberPicker()
    opaque(_G.ForeverRaidFramesMemberPicker or _G.ForeverRaidFramesPicker, "spell picker")
end

if F.ToggleIconMenu then
    F.ToggleIconMenu()
    local iconMenu = F.iconMenu or _G.ForeverRaidFramesIconMenu
    if iconMenu then
        local a = bgAlpha(iconMenu)
        check(type(a) == "number" and a >= 0.99, "icon menu background alpha >= 0.99, got " .. tostring(a))
        check(iconMenu._frfToplevel == true, "icon menu has SetToplevel(true)")
    end
end

if F.OpenUnitMenu then
    F.OpenUnitMenu({ name = "Tim", unit = "player" })
    local unitMenu = F.unitMenu or _G.ForeverRaidFramesUnitMenu
    check(unitMenu ~= nil, "unit right-click menu exists")
    if unitMenu then
        local a = bgAlpha(unitMenu)
        check(type(a) == "number" and a >= 0.99, "unit menu background alpha >= 0.99, got " .. tostring(a))
        check(unitMenu._frfToplevel == true, "unit menu has SetToplevel(true)")
        check(unitMenu._frfBg ~= nil, "unit menu has an opaque background texture")
    end
end

-- Live HUD frames keep the user's opacity slider.
local look = F.AlertLook and F.AlertLook("flash")
check(look ~= nil, "flash look table exists")
if look then
    look.alpha = 0.45
end
local countLook = F.AlertLook and F.AlertLook("countdown")
if countLook then
    countLook.alpha = 0.40
end
F.db.bossAlert = F.db.bossAlert or {}
F.db.bossAlert.opacity = 0.55
F.SetFlashShowBoxesOoc(true)
F.ShowOocBoxes()
local flashHud = _G.ForeverRaidFramesCooldownFlash
check(flashHud ~= nil, "Available / flash HUD frame exists")
if flashHud then
    local a = flashHud:GetAlpha()
    check(type(a) == "number" and a < 0.99, "Available box keeps configured opacity, got " .. tostring(a))
    check(math.abs((a or 0) - 0.45) < 0.02, "Available box opacity is the slider value 0.45")
end
local cdHud = _G.ForeverRaidFramesCdCounts
if cdHud then
    local a = cdHud:GetAlpha()
    check(type(a) == "number" and a < 0.99, "On CD box keeps configured opacity, got " .. tostring(a))
end

F.SetRaidDebuffEnabled(true)
F.ShowRaidDebuffOocBox()
local focus = _G.ForeverRaidFramesRaidDebuffFocus
check(focus ~= nil, "Raid Debuff Focus HUD exists")
if focus and focus.bg and focus.bg._color then
    check(focus.bg._color[4] < 0.99, "Raid Debuff Focus HUD stays user-facing translucent, got "
        .. tostring(focus.bg._color[4]))
end

local function hideSubs()
    local frames = {
        flashPanel, bossPanel, debuffPanel, pinsPanel, slashWin, rangePanel, F.retPanel,
        _G.ForeverRaidFramesPicker,
    }
    for i = 1, #frames do
        if frames[i] and frames[i]:IsShown() then
            frames[i]:Hide()
        end
    end
end

-- 1365 x 768: slide /frf left so flash sits beside it with only a small overlap.
hideSubs()
_G.UIParent._w = 1365
_G.UIParent._h = 768
_G.UIParent._cx = 682.5
_G.UIParent._cy = 384
settings._frfUserMoved = nil
settings._frfAutoShifted = nil
settings:ClearAllPoints()
settings:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
settings:Show()
flashPanel._frfUserMoved = nil
F.OpenFlashPanel()
check(flashPanel:IsShown() == true, "flash opens at 1365 x 768")
check(settings:GetLeft() < 20, "1365-wide screen slides /frf toward the left edge, left="
    .. tostring(settings:GetLeft()))
local overlap1365 = math.max(0, math.min(settings:GetRight(), flashPanel:GetRight())
    - math.max(settings:GetLeft(), flashPanel:GetLeft()))
check(overlap1365 <= 50, "flash overlap at 1365 x 768 stays small, got " .. tostring(overlap1365))
check(flashPanel:GetLeft() > settings:GetLeft() + 100, "flash sits to the right of the slid /frf window")
flashPanel:Hide()
check(math.abs((settings:GetLeft() or 0) - ((1365 - settings:GetWidth()) / 2)) < 2,
    "closing flash restores undragged /frf to center")

settings:ClearAllPoints()
settings:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
F.OpenPinsPanel()
local pinsOverlap = math.max(0, math.min(settings:GetRight(), pinsPanel:GetRight())
    - math.max(settings:GetLeft(), pinsPanel:GetLeft()))
check(pinsOverlap < 1, "pins sit beside /frf with 0 overlap at 1365 x 768, got " .. tostring(pinsOverlap))
pinsPanel:Hide()

-- Narrow screen: flash stacks on top of /frf and is raised.
hideSubs()
_G.UIParent._w = 800
_G.UIParent._h = 600
_G.UIParent._cx = 400
_G.UIParent._cy = 300
settings._frfUserMoved = nil
settings._frfAutoShifted = nil
settings:ClearAllPoints()
settings:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
settings:Show()
flashPanel._frfUserMoved = nil
flashPanel._raised = 0
flashPanel._frfRaisedOnTop = nil
F.OpenFlashPanel()
stackedOnTop(settings, flashPanel, "/frf flash")
check(flashPanel._frfRaisedOnTop == true, "narrow screen uses the stack fallback")
check((flashPanel._level or 1) > (settings._level or 1),
    "stacked flash has a higher frame level than /frf")
local sx, sy = settings:GetCenter()
local fx, fy = flashPanel:GetCenter()
check(math.abs((fx or 0) - ((sx or 0) + 28)) < 2, "stack fallback offsets X from /frf, not UIParent")
check(math.abs((fy or 0) - ((sy or 0) - 28)) < 2, "stack fallback offsets Y from /frf, not UIParent")

-- Layout lint stays clean and under the 820 ceiling.
local flashIssues = L.FlashPanelIssues(13, 3)
check(#flashIssues == 0, "flash panel layout stays clean, got " .. tostring(#flashIssues))
local rects = L.FlashPanelRects(13, 3)
check(rects.window.h <= 820, "flash panel height stays under 820, got " .. tostring(rects.window.h))
check(flashPanel.colDivider ~= nil, "flash panel has a column divider")

local toc = io.open(ADDON .. "/ForeverRaidFrames.toc", "r"):read("*a")
check(toc:find("## Version: 0.6.22", 1, true) ~= nil, "TOC version 0.6.22")

io.write(string.format("opaque_options_0621: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
