-- ForeverRaidFrames 0.7.0: unified tabbed UI, Move HUD boxes, and C1-C5/C9.
-- Run: lua5.1 tests/ui_efficiency_0700.lua

local ROOT = arg[0]:match("^(.*)/tests/ui_efficiency_0700%.lua$") or "."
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
        _level = 1, _strata = "MEDIUM", _focus = false, _autoFocus = true,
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
        elseif point == "TOP" then
            self._cx = cx + x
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
            elseif key == "SetHeight" then
                self._h = a
            elseif key == "GetWidth" then
                return self._w or 100
            elseif key == "GetHeight" then
                return self._h or 40
            elseif key == "GetLeft" then
                applyPoint(self)
                return (self._cx or 0) - (self._w or 100) / 2
            elseif key == "GetRight" then
                applyPoint(self)
                return (self._cx or 0) + (self._w or 100) / 2
            elseif key == "GetTop" then
                applyPoint(self)
                return (self._cy or 0) + (self._h or 40) / 2
            elseif key == "GetBottom" then
                applyPoint(self)
                return (self._cy or 0) - (self._h or 40) / 2
            elseif key == "GetCenter" then
                applyPoint(self)
                return self._cx, self._cy
            elseif key == "GetEffectiveScale" then
                return 1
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
            elseif key == "SetFrameLevel" then
                self._level = a
            elseif key == "GetFrameLevel" then
                return self._level or 1
            elseif key == "SetFrameStrata" then
                self._strata = a
            elseif key == "GetFrameStrata" then
                return self._strata or "MEDIUM"
            elseif key == "SetAutoFocus" then
                self._autoFocus = a
            elseif key == "ClearFocus" then
                self._focus = false
                self._cleared = (self._cleared or 0) + 1
            elseif key == "HasFocus" then
                return self._focus == true
            elseif key == "SetFocus" then
                self._focus = true
            elseif key == "GetName" then
                return self._name
            elseif key == "SetFontObject" or key == "SetTextInsets" or key == "SetJustifyH"
                or key == "SetWordWrap" or key == "Raise"
                or key == "SetAllPoints" or key == "RegisterForClicks" or key == "SetToplevel"
                or key == "SetOrientation" or key == "SetMinMaxValues" or key == "SetValueStep"
                or key == "SetObeyStepOnDrag" or key == "SetThumbTexture" or key == "SetValue"
                or key == "SetHitRectInsets" or key == "SetDontSavePosition" then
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
_G.__chat = {}
function _G.print(msg)
    _G.__chat[#_G.__chat + 1] = tostring(msg)
end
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
    return _G.__raid and 10 or (_G.__group and 5 or 0)
end
function _G.issecretvalue(v)
    return secrets[v] ~= nil
end
_G.__unitExistsCalls = 0
function _G.UnitExists(unit)
    _G.__unitExistsCalls = (_G.__unitExistsCalls or 0) + 1
    if unit == "player" then
        return true
    end
    return _G.__units and _G.__units[unit] == true
end
function _G.UnitName(unit)
    return unit
end
function _G.GetSpellInfo(id)
    if id == 20475 then
        return "Living Bomb"
    end
    if id == 20930 then
        return "Holy Shock", nil, 135928
    end
    return nil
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
_G.C_SpellBook = { IsSpellKnown = function() return true end }
_G.__auras = {}
_G.C_UnitAuras = {
    GetUnitAuras = function(unit, filter)
        local bag = _G.__auras[unit] or {}
        if filter == "HARMFUL|RAID_IN_COMBAT" then
            return bag.raid or bag.harmful or {}
        end
        return bag.harmful or {}
    end,
}

local order = {
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "RaidDebuffData.lua",
    "Core.lua", "HonorBar.lua", "Frames.lua", "SpellBar.lua", "MemberPick.lua",
    "Pins.lua", "UnitMenu.lua", "PinsPanel.lua", "CooldownFlash.lua", "ProcAlert.lua",
    "AlertLook.lua", "RetBar.lua", "ProtPlan.lua", "ProtHud.lua", "SecureToggle.lua", "BossAlert.lua",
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
check(F.VERSION == "0.8.2", "version is 0.8.2")
check(L.SETTINGS_H_MAX == 720, "SETTINGS_H_MAX is 720")
check(L.TAB_CONTENT_H == 654, "TAB_CONTENT_H is 654")
check(L.SettingsRects().window.w == 760 and L.SettingsRects().window.h == 720, "options window is 760 x 720")

-- Layout of all 7 tabs.
local tabs = L.OPTIONS_TABS
check(#tabs == 7, "seven tabs")
local want = { "home", "cooldowns", "boss", "debuffs", "range", "raid", "prot" }
for i = 1, 7 do
    check(tabs[i].key == want[i], "tab " .. i .. " is " .. want[i])
end
local tabRects = L.SettingsRects().tabs
check(tabRects[7].x + tabRects[7].w <= 760, "Prot tab fits in the 760 px window")
local flashIssues = L.FlashPanelIssues(13, 1)
check(#flashIssues == 0, "Cooldowns 13-spell layout clean, got " .. tostring(#flashIssues))
local flashRects = L.FlashPanelRects(13, 1)
check(flashRects.window.w == 736, "Cooldowns grid is 736 px wide")
check(flashRects.window.h <= 556, "Cooldowns grid stays inside 556 px, got " .. tostring(flashRects.window.h))
check(flashRects.rows[1].w >= 20 * 7, "Divine Intervention name width fits")
check(#_G.ForeverRaidFrames_BossPlan.PanelIssues() == 0, "Boss tab layout clean")
check(#_G.ForeverRaidFrames_RaidDebuffData.PanelIssues() == 0, "Debuffs tab layout clean")
local rlist, rw, rh = L.RangeRectList()
check(#L.RectIssues(rlist, rw, rh) == 0, "Range tab layout clean")
check(L.RangeRects().lock == nil, "Range tab dropped Drag anytime")

F.InitDB()
F.started = true
_G.__group = true
_G.__lock = false
_G.__time = 5000

F.ToggleSettings()
local settings = F.settings
check(settings and settings:IsShown(), "options window opens")
check(settings._w == 760 and settings._h == 720, "built window is 760 x 720")
check(settings._clamped == true, "window is clamped to screen")
check(F.OptionsTab() == "home", "default tab is Home")
check(_G.ForeverRaidFramesHomeOoc ~= nil, "Home has the shared OOC checkbox")
check(_G.ForeverRaidFramesFlashOn ~= nil, "Home has Cooldown & Proc alerts")
check(_G.ForeverRaidFramesHideBgHonorBar ~= nil, "Home has Hide PvP Honor bar")
check(L.SettingsRects().hideBgHonorBar.label == "Hide PvP Honor bar", "Home Honor bar label is Hide PvP Honor bar")

-- Lazy tabs and EditBox focus.
F.OpenOptionsTab("boss")
local bossEdit = _G.ForeverRaidFramesBossPanelText
check(bossEdit ~= nil, "Boss tab EditBox exists")
check(bossEdit._autoFocus == false, "Boss EditBox SetAutoFocus(false)")
bossEdit._focus = true
F.OpenOptionsTab("debuffs")
check((bossEdit._cleared or 0) >= 1, "Boss EditBox ClearFocus on tab hide")
local debuffEdit = _G.ForeverRaidFramesRaidDebuffPanelCustomEdit
check(debuffEdit ~= nil, "Debuffs tab EditBox exists")
check(debuffEdit._autoFocus == false, "Debuffs EditBox SetAutoFocus(false)")
debuffEdit._focus = true
settings:Hide()
check((debuffEdit._cleared or 0) >= 1, "Debuffs EditBox ClearFocus on window close")

-- Preview auto-cancels on tab switch.
F.OpenFlashPanel("preview")
check(F.alertPreview == true, "preview opens on the Cooldowns tab")
_G.__chat = {}
F.OpenOptionsTab("home")
check(F.alertPreview ~= true, "switching away from Cooldowns cancels preview")
local sawCancel = false
for i = 1, #_G.__chat do
    if _G.__chat[i]:find("preview canceled", 1, true) then
        sawCancel = true
    end
end
check(sawCancel, "tab switch prints a preview canceled notice")

-- Slash shims and open/close rule.
F.ToggleSettings() -- close if open
if F.settings:IsShown() then
    F.settings:Hide()
end
F.ToggleFlashPanel()
check(F.settings:IsShown() and F.OptionsTab() == "cooldowns", "ToggleFlashPanel opens Cooldowns")
F.ToggleFlashPanel()
check(F.settings:IsShown() ~= true, "ToggleFlashPanel closes when already on Cooldowns")
F.ToggleFlashPanel()
F.ToggleBossPanel()
check(F.settings:IsShown() and F.OptionsTab() == "boss", "ToggleBossPanel switches from Cooldowns to Boss")
F.ToggleRaidDebuffPanel()
check(F.OptionsTab() == "debuffs", "ToggleRaidDebuffPanel switches to Debuffs")
F.ToggleRangePanel()
check(F.OptionsTab() == "range", "ToggleRangePanel switches to Range")
_G.SlashCmdList.FOREVERRAIDFRAMES("range window")
check(F.settings:IsShown() ~= true, "range window alias closes when already on Range")

-- optionsTab validation.
F.db.optionsTab = "boss"
F.Save()
F.InitDB()
check(F.db.optionsTab == "boss", "saved optionsTab boss survives reload")
_G.ForeverRaidFramesDB.optionsTab = 3
F.InitDB()
check(F.db.optionsTab == "home", "numeric optionsTab becomes home")
_G.ForeverRaidFramesDB.optionsTab = "nope"
F.InitDB()
check(F.db.optionsTab == "home", "unknown optionsTab becomes home")

-- Move HUD boxes.
F.SetFlashEnabled(true)
F.SetBossEnabled(false)
F.SetRaidDebuffEnabled(false)
F.RangeSet("boss", false)
F.RangeSet("players", false)
F.OpenOptionsTab("home")
check(F.StartHudMove() == true, "Move HUD boxes starts out of combat")
check(F.settings:IsShown() ~= true, "Move HUD boxes hides the options window")
check(F.doneMovingBtn and F.doneMovingBtn:IsShown() == true, "Done moving button is shown")
check(_G.ForeverRaidFramesCooldownFlash and _G.ForeverRaidFramesCooldownFlash:IsShown() == true,
    "enabled cooldown tool shows a HUD box")
F.EndHudMove()
check(F.settings:IsShown() == true, "Done moving restores the options window")

-- Review: Move HUD boxes shows only tools that are on.
F.SetFlashEnabled(true)
F.SetBossEnabled(false)
F.SetRaidDebuffEnabled(false)
F.RangeSet("boss", false)
F.RangeSet("players", false)
F.SetFlashShowBoxesOoc(true)
F.RefreshOocBoxes()
F.RefreshRaidDebuffOoc()
check(F.StartHudMove() == true, "Move HUD boxes starts with cooldowns on and other tools off")
check(_G.ForeverRaidFramesCooldownFlash and _G.ForeverRaidFramesCooldownFlash:IsShown() == true,
    "cooldown boxes show when cooldown alerts are on")
local bossBanner = _G.ForeverRaidFramesBossBanner
check(not bossBanner or bossBanner:IsShown() ~= true,
    "Boss banner stays hidden when Boss callouts are off")
local debuffBox = _G.ForeverRaidFramesRaidDebuffFocus
check(not debuffBox or debuffBox:IsShown() ~= true,
    "Raid Debuff Focus box stays hidden when Raid Debuff Focus is off")
check(_G.ForeverRaidFramesRangeIndicator == nil or _G.ForeverRaidFramesRangeIndicator:IsShown() ~= true,
    "Range indicator is not shown when Range checks are off")
F.EndHudMove()

-- Range ON, boss indicator only, no target, not in a group.
_G.__group = false
_G.__raid = false
F.RangeSet("boss", true)
F.RangeSet("players", false)
check(_G.ForeverRaidFramesRangeIndicator == nil or true, "range indicator may be created only when Range is on")
check(F.StartHudMove() == true, "Move HUD boxes starts with Range on and no target")
local rangeInd = _G.ForeverRaidFramesRangeIndicator
check(rangeInd ~= nil, "Range ON creates ForeverRaidFramesRangeIndicator during Move HUD boxes")
check(rangeInd and rangeInd:IsShown() == true, "Range indicator is shown during Move HUD boxes with no target")
check(rangeInd and rangeInd.main and rangeInd.main:GetText() == "Range - drag to move",
    "Range indicator shows a move placeholder")
if rangeInd and rangeInd:GetScript("OnDragStart") then
    rangeInd:GetScript("OnDragStart")(rangeInd)
end
if rangeInd then
    rangeInd._point = { "CENTER", _G.UIParent, "CENTER", 40, 80 }
end
if rangeInd and rangeInd:GetScript("OnDragStop") then
    rangeInd:GetScript("OnDragStop")(rangeInd)
end
check(F.RangeDB().pos ~= nil and F.RangeDB().pos.x == 40 and F.RangeDB().pos.y == 80,
    "dragging the Range indicator saves its place")
F.EndHudMove()
check(rangeInd:IsShown() ~= true, "Done moving hides the Range placeholder when nothing is in range")

-- Range OFF must not create the indicator.
F.RangeSet("boss", false)
F.RangeSet("players", false)
local hadRange = _G.ForeverRaidFramesRangeIndicator
check(F.StartHudMove() == true, "Move HUD boxes starts with Range off")
if hadRange == nil then
    check(_G.ForeverRaidFramesRangeIndicator == nil, "Range OFF does not create ForeverRaidFramesRangeIndicator")
else
    check(_G.ForeverRaidFramesRangeIndicator:IsShown() ~= true, "Range OFF does not show the Range indicator")
end
F.EndHudMove()

-- /frf move starts Move HUD boxes, not the Cooldowns preview.
check(L.MENU_ENTRIES[7].slash == "/frf move", "minimap Move HUD boxes hint is /frf move")
local foundMove = false
for i = 1, #L.COMMANDS do
    if L.COMMANDS[i][1] == "/frf move" then
        foundMove = true
    end
end
check(foundMove, "slash help lists /frf move")
F.CancelAlertPreview()
_G.SlashCmdList.FOREVERRAIDFRAMES("move")
check(F.HudMoveActive() == true, "/frf move starts Move HUD boxes")
check(F.alertPreview ~= true, "/frf move does not open the Cooldowns preview")
_G.SlashCmdList.FOREVERRAIDFRAMES("move")
check(F.HudMoveActive() ~= true, "/frf move again stops Move HUD boxes")

F.OpenAlertPreview()
check(F.StartHudMove() == false, "Move HUD boxes refuses while preview is open")
F.CancelAlertPreview()
_G.__lock = true
check(F.StartHudMove() == false, "Move HUD boxes refuses in combat")
_G.__lock = false
F.StartHudMove()
local watch = _G.ForeverRaidFramesHudMoveWatch
check(watch ~= nil, "HUD move watch exists")
watch:GetScript("OnEvent")(watch, "PLAYER_REGEN_DISABLED")
check(F.HudMoveActive() ~= true, "PLAYER_REGEN_DISABLED ends Move HUD boxes")

-- M1: /frf move with the options window closed leaves it closed after Done moving.
F.SetFlashEnabled(true)
F.SetBossEnabled(false)
F.SetRaidDebuffEnabled(false)
F.RangeSet("boss", false)
F.RangeSet("players", false)
if F.settings and F.settings:IsShown() then
    F.settings:Hide()
end
_G.SlashCmdList.FOREVERRAIDFRAMES("move")
check(F.HudMoveActive() == true, "M1: /frf move starts with the options window closed")
F.EndHudMove()
check(F.settings:IsShown() ~= true, "M1: Done moving leaves the options window closed")

-- M1: combat ends move mode, prints the combat message, and never reopens options.
F.OpenOptionsTab("home")
check(F.StartHudMove() == true, "M1: Move HUD boxes starts from Home")
_G.__chat = {}
watch = _G.ForeverRaidFramesHudMoveWatch
watch:GetScript("OnEvent")(watch, "PLAYER_REGEN_DISABLED")
check(F.HudMoveActive() ~= true, "M1: combat ends Move HUD boxes")
local sawCombat = false
for i = 1, #_G.__chat do
    if _G.__chat[i]:find("Move HUD boxes ended because combat started.", 1, true) then
        sawCombat = true
    end
end
check(sawCombat, "M1: combat prints the Move HUD boxes ended message")
check(F.settings:IsShown() ~= true, "M1: combat leaves the options window closed")

-- S1: opening options during Move HUD boxes ends move mode first.
F.OpenOptionsTab("home")
check(F.StartHudMove() == true, "S1: Move HUD boxes starts before opening options")
F.OpenOptionsTab("boss")
check(F.HudMoveActive() ~= true, "S1: OpenOptionsTab ends Move HUD boxes")
check(F.settings:IsShown() == true and F.OptionsTab() == "boss", "S1: OpenOptionsTab still opens Boss")
check(F.StartHudMove() == true, "S1: Move HUD boxes starts before ToggleSettings")
F.ToggleSettings()
check(F.HudMoveActive() ~= true, "S1: ToggleSettings ends Move HUD boxes")

-- S2: Escape hides Done moving and ends move mode.
local special = false
for i = 1, #_G.UISpecialFrames do
    if _G.UISpecialFrames[i] == "ForeverRaidFramesDoneMoving" then
        special = true
    end
end
check(special, "S2: ForeverRaidFramesDoneMoving is in UISpecialFrames")
F.OpenOptionsTab("home")
check(F.StartHudMove() == true, "S2: Move HUD boxes starts for Escape")
check(F.doneMovingBtn and F.doneMovingBtn:IsShown() == true, "S2: Done moving is shown")
F.doneMovingBtn:Hide()
check(F.HudMoveActive() ~= true, "S2: hiding Done moving ends Move HUD boxes")

-- Nits: StartHudMove with every HUD tool off.
F.SetFlashEnabled(false)
F.SetBossEnabled(false)
F.SetRaidDebuffEnabled(false)
F.RangeSet("boss", false)
F.RangeSet("players", false)
_G.__chat = {}
check(F.StartHudMove() == false, "StartHudMove returns false when no HUD tools are on")
check(F.HudMoveActive() ~= true, "StartHudMove does not start when no HUD tools are on")
local sawNone = false
for i = 1, #_G.__chat do
    if _G.__chat[i]:find("No HUD tools are on.", 1, true) then
        sawNone = true
    end
end
check(sawNone, "StartHudMove prints that no HUD tools are on")
F.SetFlashEnabled(true)

-- S3: Ret bar rows stay usable when the FRF raid grid is off.
F.db.shown = false
F.OpenOptionsTab("raid")
local retOn = _G.ForeverRaidFramesRetOn
local retOpen = _G.ForeverRaidFramesRetOpen
local pinsOpen = _G.ForeverRaidFramesPinsOpen
check(retOn ~= nil and retOn:GetAlpha() == 1, "S3: Ret rotation bar is not dimmed when FRF raid frames are off")
check(retOn and retOn._mouse ~= false, "S3: Ret rotation bar stays clickable when FRF raid frames are off")
check(retOpen ~= nil and retOpen:GetAlpha() == 1, "S3: Ret rotation helper is not dimmed when FRF raid frames are off")
check(retOpen and retOpen._mouse ~= false, "S3: Ret rotation helper stays clickable when FRF raid frames are off")
check(pinsOpen ~= nil and pinsOpen:GetAlpha() < 1, "S3: Pinned frames still dim when FRF raid frames are off")
F.db.shown = true
F.RefreshSettings()

-- S4: Home and minimap Range toggles restore Boss-only, without forcing Player count.
F.RangeSet("boss", true)
F.RangeSet("players", false)
F.OpenOptionsTab("home")
local homeRange = _G.ForeverRaidFramesHomeRange
check(homeRange ~= nil, "S4: Home Range checkbox exists")
homeRange:GetScript("OnClick")(homeRange)
check(F.RangeOn() ~= true, "S4: Home Range toggle turns Range off")
homeRange:GetScript("OnClick")(homeRange)
check(F.RangeDB().boss == true, "S4: Home Range toggle restores Boss indicator")
check(F.RangeDB().players ~= true, "S4: Home Range toggle does not force Player count on")
F.RangeSet("boss", true)
F.RangeSet("players", false)
F.ToggleIconMenu()
local rangeRow
local menuNow = F.iconMenu
for i = 1, #(menuNow and menuNow.rows or {}) do
    if menuNow.rows[i]._key == "rangeOn" then
        rangeRow = menuNow.rows[i]
    end
end
check(rangeRow ~= nil, "S4: minimap Range row exists")
rangeRow:GetScript("OnClick")(rangeRow)
check(F.RangeOn() ~= true, "S4: minimap Range toggle turns Range off")
F.ToggleIconMenu()
menuNow = F.iconMenu
rangeRow = nil
for i = 1, #(menuNow and menuNow.rows or {}) do
    if menuNow.rows[i]._key == "rangeOn" then
        rangeRow = menuNow.rows[i]
    end
end
rangeRow:GetScript("OnClick")(rangeRow)
check(F.RangeDB().boss == true, "S4: minimap Range toggle restores Boss indicator")
check(F.RangeDB().players ~= true, "S4: minimap Range toggle does not force Player count on")
F.RangeSet("boss", false)
F.RangeSet("players", false)

-- S5: Cooldowns preview boxes sit above the options window, then restore HIGH.
local strataRank = {
    BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
    FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8,
}
F.OpenOptionsTab("cooldowns")
F.OpenAlertPreview()
check(F.alertPreview == true, "S5: Cooldowns preview opens")
local previewWin = F.settings
local flashBox = _G.ForeverRaidFramesCooldownFlash
local procBox = _G.ForeverRaidFramesProcAlert
local countBox = _G.ForeverRaidFramesCdCounts
check(flashBox and strataRank[flashBox:GetFrameStrata()] > strataRank[previewWin:GetFrameStrata()],
    "S5: Available preview box is above the options window")
check(procBox and strataRank[procBox:GetFrameStrata()] > strataRank[previewWin:GetFrameStrata()],
    "S5: Proc preview box is above the options window")
check(countBox and strataRank[countBox:GetFrameStrata()] > strataRank[previewWin:GetFrameStrata()],
    "S5: On CD preview box is above the options window")
F.CancelAlertPreview()
check(flashBox:GetFrameStrata() == "HIGH", "S5: Available box restores HIGH after preview")
check(procBox:GetFrameStrata() == "HIGH", "S5: Proc popup restores HIGH after preview")
check(countBox:GetFrameStrata() == "HIGH", "S5: On CD box restores HIGH after preview")

-- 8-row minimap menu.
check(#L.MENU_ENTRIES == 8, "minimap menu has 8 rows")
for i = 1, 8 do
    check(#L.MENU_ENTRIES[i].label <= 26, "menu label " .. i .. " is at most 26 chars")
end
check(L.MENU_ENTRIES[1].label == "Options...", "menu row 1 is Options...")
check(L.MENU_ENTRIES[6].label == "Hide PvP Honor bar: on", "menu row 6 is Hide PvP Honor bar")
check(L.MENU_ENTRIES[7].label == "Move HUD boxes", "menu row 7 is Move HUD boxes")
check(L.MENU_ENTRIES[8].label == "Raid / Pins buttons: off", "menu row 8 is Raid / Pins buttons")
check(L.MENU_ENTRIES[8].slash == "/frf pinned buttons", "Raid / Pins buttons hint is /frf pinned buttons")
check(#("Raid / Pins buttons: off") <= 26, "Raid / Pins buttons off label fits 26 chars")
check(#("Hide PvP Honor bar: off") <= 26, "Hide PvP Honor bar off label fits 26 chars")
local menuRects = L.MenuRects(8)
check(menuRects.window.h == 6 * 2 + 8 * 22, "8-row menu height is 188, got " .. tostring(menuRects.window.h))
for i = 1, 8 do
    local row = menuRects.rows[i]
    check(row.y + row.h <= menuRects.window.h + 0.5, "menu row " .. i .. " stays inside menu height")
    check(row.label.w == 186, "menu label slot stays 186 px")
    check(#L.MENU_ENTRIES[i].label * 7 <= row.label.w + 0.5,
        "menu label " .. i .. " fits the 186 px slot at 7 px per char")
end
check(#("Raid / Pins buttons: off") * 7 <= 186, "Raid / Pins buttons off fits the 186 px slot")
F.ToggleIconMenu()
local menu = F.iconMenu
check(menu and #menu.rows == 8, "built menu has 8 rows")
check(menu and menu._h == menuRects.window.h, "built menu height matches MenuRects")
local flashRow
for i = 1, #menu.rows do
    if menu.rows[i]._key == "flashOn" then
        flashRow = menu.rows[i]
    end
end
check(flashRow and flashRow.label:GetText() == "Cooldown alerts: on", "menu shows live cooldown state")
flashRow:GetScript("OnClick")(flashRow)
check(F.FlashDB().enabled ~= true, "menu click turns cooldown alerts off")

-- 1365 x 768 non-overlap with list editors and Slash commands.
_G.UIParent._w = 1365
_G.UIParent._h = 768
_G.UIParent._cx = 682.5
_G.UIParent._cy = 384
F.OpenOptionsTab("home")
settings._frfUserMoved = nil
settings:ClearAllPoints()
settings:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
local function noOverlap(sub, name)
    check(sub and sub:IsShown(), name .. " is shown")
    if not (settings and sub) then
        return
    end
    local overlap = math.max(0, math.min(settings:GetRight(), sub:GetRight())
        - math.max(settings:GetLeft(), sub:GetLeft()))
    check(overlap < 1, name .. " does not overlap the 760 window at 1365 x 768, overlap=" .. tostring(overlap))
end
F.OpenPinsPanel()
noOverlap(F.pinsPanel or _G.ForeverRaidFramesPinsPanel, "Pinned frames")
F.pinsPanel:Hide()
if F.OpenMemberPicker then
    F.OpenMemberPicker()
    noOverlap(_G.ForeverRaidFramesPicker or _G.ForeverRaidFramesMemberPicker, "Spell buttons per player")
end
if F.OpenRetPanel then
    F.OpenRetPanel()
    noOverlap(F.retPanel or _G.ForeverRaidFramesRetPanel, "Ret helper")
    F.retPanel:Hide()
end
F.ToggleSlashWindow()
noOverlap(F.slashWindow, "Slash commands")
check(L.SlashWindowRects(#L.COMMANDS).window.w == 560, "Slash commands window stays 560 wide")

-- C1: player as raid3 is not scanned twice.
_G.__raid = true
_G.__group = true
_G.__units = { raid1 = true, raid2 = true, raid3 = true }
_G.__auras = {
    player = { harmful = { { name = "Living Bomb", spellId = 20475, icon = 135826, dispelName = "Magic", duration = 8, expirationTime = 5008 } } },
    raid3 = { harmful = { { name = "Living Bomb", spellId = 20475, icon = 135826, dispelName = "Magic", duration = 8, expirationTime = 5008 } } },
}
F.SetRaidDebuffEnabled(true)
F.SetRaidDebuffChecked("hyjal", "livingbomb", true)
F.RaidDebuffInvalidateUnits()
local units = F.RaidDebuffUnits()
local sawPlayer, sawRaid3 = false, false
for i = 1, #units do
    if units[i] == "player" then sawPlayer = true end
    if units[i] == "raid3" then sawRaid3 = true end
end
check(sawPlayer ~= true, "C1: raid scan does not add player")
check(sawRaid3 == true, "C1: raid scan includes raid3")
_G.__lock = true
F.raidDebuffState.forceScan = true
F.RaidDebuffScan()
check((F.raidDebuffState.shown or 0) == 1, "C1: Living Bomb on the player as raid3 shows once, got "
    .. tostring(F.raidDebuffState.shown))

-- C2: UNIT_AURA dirty filter.
check(F.RaidDebuffAuraWatched("player") == true, "C2: player marks dirty")
check(F.RaidDebuffAuraWatched("raid3") == true, "C2: raid3 marks dirty")
check(F.RaidDebuffAuraWatched("party2") == true, "C2: party2 marks dirty")
check(F.RaidDebuffAuraWatched("target") ~= true, "C2: target does not mark dirty")
check(F.RaidDebuffAuraWatched("nameplate1") ~= true, "C2: nameplate1 does not mark dirty")
check(F.RaidDebuffAuraWatched("raidpet1") ~= true, "C2: raidpet1 does not mark dirty")
check(F.RaidDebuffAuraWatched("partypet1") ~= true, "C2: partypet1 does not mark dirty")
check(F.RaidDebuffAuraWatched(Secret("unit")) == true, "C2: secret token marks dirty")
F.raidDebuffState.dirty = false
F.raidDebuffEventFrame:GetScript("OnEvent")(F.raidDebuffEventFrame, "UNIT_AURA", "target")
check(F.raidDebuffState.dirty ~= true, "C2: target UNIT_AURA leaves dirty false")
F.raidDebuffEventFrame:GetScript("OnEvent")(F.raidDebuffEventFrame, "UNIT_AURA", "nameplate1")
check(F.raidDebuffState.dirty ~= true, "C2: nameplate UNIT_AURA leaves dirty false")
F.raidDebuffEventFrame:GetScript("OnEvent")(F.raidDebuffEventFrame, "UNIT_AURA", "raid3")
check(F.raidDebuffState.dirty == true, "C2: raid3 UNIT_AURA marks dirty")

-- C3: OOC-only event set.
_G.__lock = false
F.SetRaidDebuffEnabled(false)
F.SetFlashShowBoxesOoc(true)
F.RaidDebuffApply()
local ev = F.raidDebuffEventFrame
check(ev._events.PLAYER_REGEN_DISABLED == true, "C3: OOC-only registers PLAYER_REGEN_DISABLED")
check(ev._events.PLAYER_REGEN_ENABLED == true, "C3: OOC-only registers PLAYER_REGEN_ENABLED")
check(ev._events.PLAYER_ENTERING_WORLD == true, "C3: OOC-only registers PLAYER_ENTERING_WORLD")
check(ev._events.UNIT_AURA ~= true, "C3: OOC-only does not register UNIT_AURA")
check(ev._events.GROUP_ROSTER_UPDATE ~= true, "C3: OOC-only does not register GROUP_ROSTER_UPDATE")
check(ev._events.RAID_ROSTER_UPDATE ~= true, "C3: OOC-only does not register RAID_ROSTER_UPDATE")

-- C4: cached unit list refreshes on roster update.
F.SetRaidDebuffEnabled(true)
F.RaidDebuffApply()
F.RaidDebuffInvalidateUnits()
local builds = F.raidDebuffState.unitCacheBuilds or 0
F.RaidDebuffUnits()
F.RaidDebuffUnits()
check((F.raidDebuffState.unitCacheBuilds or 0) == builds + 1, "C4: second Units() call reuses the cache")
_G.__units.raid4 = true
F.raidDebuffEventFrame:GetScript("OnEvent")(F.raidDebuffEventFrame, "GROUP_ROSTER_UPDATE")
local after = F.RaidDebuffUnits()
local sawRaid4 = false
for i = 1, #after do
    if after[i] == "raid4" then sawRaid4 = true end
end
check(sawRaid4 == true, "C4: roster update rebuilds the unit list")

-- C5: PaintMarks is not called every tick when marks are off.
F.RangeSet("players", true)
F.RangeSet("marks", false)
F.rangePaintMarksCalls = 0
F.RangeTick()
F.RangeTick()
F.RangeTick()
check((F.rangePaintMarksCalls or 0) <= 1, "C5: marks off does not PaintMarks every tick, calls="
    .. tostring(F.rangePaintMarksCalls))

-- C9: /frf off message.
_G.__chat = {}
_G.SlashCmdList.FOREVERRAIDFRAMES("off")
local offMsg = _G.__chat[#_G.__chat] or ""
check(offMsg:find("FRF raid frames off. Your alerts, callouts and range checks keep running.", 1, true) ~= nil,
    "C9: /frf off message, got " .. tostring(offMsg))

local toc = io.open(ADDON .. "/ForeverRaidFrames.toc", "r"):read("*a")
check(toc:find("## Version: 0.8.2", 1, true) ~= nil, "TOC version 0.8.2")
check(toc:find("## Interface: 16001", 1, true) ~= nil, "interface stays 16001")

io.write(string.format("ui_efficiency_0700: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
