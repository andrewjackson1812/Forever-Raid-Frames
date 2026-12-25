-- ForeverRaidFrames 0.6.20: Raid Debuff Focus window. Lua 5.1.
-- Run: lua5.1 tests/raid_debuff_focus_0620.lua

local ROOT = arg[0]:match("^(.*)/tests/raid_debuff_focus_0620%.lua$") or "."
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
    __concat = function() error("secret concat", 2) end,
    __tostring = function() error("secret tostring", 2) end,
    __index = function() error("secret index", 2) end,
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
        _clamped = false, _drag = nil, _cx = 960, _cy = 540, _alpha = 1,
        _scale = 1,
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
                return 1
            elseif key == "SetFrameLevel" then
                self._level = a
            elseif key == "GetName" then
                return self._name
            elseif key == "SetAutoFocus" then
                self._autoFocus = a
            elseif key == "ClearFocus" then
                self._focus = false
            elseif key == "SetFontObject" or key == "SetTextInsets" or key == "SetJustifyH"
                or key == "SetWordWrap" or key == "SetFrameStrata" or key == "Raise"
                or key == "SetAllPoints" or key == "RegisterForClicks" then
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
    return _G.__raid and 10 or (_G.__group and 5 or 0)
end
function _G.issecretvalue(v)
    return secrets[v] ~= nil
end
function _G.UnitExists(unit)
    if unit == "player" then
        return true
    end
    return _G.__units and _G.__units[unit] == true
end
function _G.UnitName(unit)
    if _G.__secretName then
        return Secret("name")
    end
    return (_G.__names and _G.__names[unit]) or unit
end
function _G.GetSpellInfo(id)
    if id == 20475 then
        return "Living Bomb"
    end
    return nil
end
function _G.GetInstanceInfo()
    return _G.__instance
end
function _G.GetRealZoneText()
    return _G.__zone
end

_G.__auras = {}
_G.__auraMode = "plain"
_G.C_UnitAuras = {
    GetUnitAuras = function(unit, filter)
        _G.__lastFilter = filter
        _G.__filters = _G.__filters or {}
        _G.__filters[#_G.__filters + 1] = filter
        if _G.__auraMode == "error" then
            error("Auras cannot be accessed when secret while tainted")
        end
        local bag = _G.__auras[unit] or {}
        if filter == "HARMFUL|RAID_IN_COMBAT" then
            return bag.raid or bag.harmful or {}
        end
        return bag.harmful or {}
    end,
}

local order = {
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "RaidDebuffData.lua",
    "Core.lua", "Frames.lua", "CooldownFlash.lua", "ProcAlert.lua",
    "AlertLook.lua", "BossAlert.lua", "RaidDebuffFocus.lua", "Settings.lua",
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
local RD = _G.ForeverRaidFrames_RaidDebuffData
local BP = _G.ForeverRaidFrames_BossPlan
check(F.VERSION == "0.6.22", "version is 0.6.22")
check(RD ~= nil, "RaidDebuffData loaded")

-- Layout lint: 0 overlaps, 0 clipping, every raid tab.
local issues = RD.PanelIssues()
if #issues > 0 then
    for i = 1, #issues do
        io.stderr:write("PANEL: " .. issues[i] .. "\n")
    end
end
check(#issues == 0, "raid debuff panel layout clean, got " .. tostring(#issues))
for rows = 1, 10 do
    local focusIssues = RD.FocusIssues(rows)
    check(#focusIssues == 0, "focus window layout clean at " .. rows .. " rows")
end
check(#RD.RAIDS == 9, "nine raid tabs")
local wantTabs = {
    "Hyjal Summit", "Barrow Deeps", "Molten Core", "Onyxia", "BWL",
    "ZG", "AQ20", "AQ40", "Naxx",
}
for i = 1, 9 do
    check(RD.RAIDS[i].label == wantTabs[i], "raid tab " .. wantTabs[i])
    check(type(RD.DEBUFFS[RD.RAIDS[i].key]) == "table" and #RD.DEBUFFS[RD.RAIDS[i].key] > 0,
        "curated debuffs for " .. RD.RAIDS[i].key)
end
local rects = RD.PanelRects()
check(rects.enable.label == "Enable Raid Debuff Focus window", "enable label")
check(rects.showOoc.label == "Show box out of combat", "show box out of combat label")
check(rects.customAdd.label == "+ Add to Raid", "add to raid label")
check(rects.reset.label == "Reset window place", "reset window place label")
check(rects.note.label:find("HARMFUL|RAID_IN_COMBAT", 1, true) ~= nil, "secret-value fallback note")
check(L.SettingsRects().debuffChip ~= nil, "options window has Raid debuffs chip")
local foundCmd = false
for i = 1, #L.COMMANDS do
    if L.COMMANDS[i][1] == "/frf debuffs" then
        foundCmd = true
    end
end
check(foundCmd, "slash help lists /frf debuffs")
check(#BP.LayoutIssues() == 0, "boss layout stays clean")

F.InitDB()
F.started = true
_G.__time = 5000
_G.__group = true
_G.__raid = false
_G.__lock = false
_G.__units = { party1 = true, party2 = true }

-- Saved settings and persistence across /reload.
check(F.RaidDebuffOn() == false, "Raid Debuff Focus defaults off")
check(F.db.raidDebuffs.enabled == false, "InitDB writes enabled false")
check(F.db.raidDebuffs.scale == 1.0, "default scale 1.0")
check(F.db.raidDebuffs.maxRows == 5, "default maxRows 5")
check(F.db.raidDebuffs.raid == "hyjal", "default raid Hyjal Summit")
F.SetRaidDebuffEnabled(true)
F.SetRaidDebuffScale(1.3)
F.SetRaidDebuffMaxRows(7)
F.SetRaidDebuffRaid("mc")
F.SetRaidDebuffChecked("mc", "livingbomb", false)
check(_G.ForeverRaidFramesDB.raidDebuffs.enabled == true, "enabled true is saved")
check(_G.ForeverRaidFramesDB.raidDebuffs.scale == 1.3, "scale 1.3 is saved")
check(_G.ForeverRaidFramesDB.raidDebuffs.maxRows == 7, "maxRows 7 is saved")
check(_G.ForeverRaidFramesDB.raidDebuffs.raid == "mc", "selected raid is saved")
check(_G.ForeverRaidFramesDB.raidDebuffs.checked.mc.livingbomb == false, "unchecked Living Bomb is saved")
F.InitDB()
check(F.RaidDebuffOn() == true, "enabled survives reload")
check(F.RaidDebuffDB().scale == 1.3, "scale survives reload")
check(F.RaidDebuffDB().maxRows == 7, "maxRows survives reload")
check(F.RaidDebuffDB().raid == "mc", "raid tab survives reload")
check(F.RaidDebuffDB().checked.mc.livingbomb == false, "per-debuff checkbox survives reload")

-- Clamp scale and maxRows.
F.SetRaidDebuffScale(0.1)
check(F.RaidDebuffDB().scale == 0.5, "scale clamps to 0.5")
F.SetRaidDebuffScale(9)
check(F.RaidDebuffDB().scale == 2.0, "scale clamps to 2.0")
F.SetRaidDebuffScale(1.24)
check(F.RaidDebuffDB().scale == 1.2, "scale steps to 0.1")
F.SetRaidDebuffMaxRows(0)
check(F.RaidDebuffDB().maxRows == 1, "maxRows clamps to 1")
F.SetRaidDebuffMaxRows(99)
check(F.RaidDebuffDB().maxRows == 10, "maxRows clamps to 10")
F.SetRaidDebuffScale(1.0)
F.SetRaidDebuffMaxRows(5)

-- Options window: tabs, checkboxes, custom add/remove.
F.OpenRaidDebuffPanel()
local panel = _G.ForeverRaidFramesRaidDebuffPanel
check(panel and panel:IsShown() == true, "/frf debuffs panel opens")
check(_G.ForeverRaidFramesRaidDebuffPanelEnable ~= nil, "enable checkbox exists")
check(_G.ForeverRaidFramesRaidDebuffPanelShowOoc ~= nil, "show box out of combat checkbox exists")
check(_G.ForeverRaidFramesRaidDebuffPanelTab1 ~= nil, "first raid tab exists")
check(_G.ForeverRaidFramesRaidDebuffPanelTab1.label:GetText() == "Hyjal Summit", "first tab is Hyjal Summit")
check(_G.ForeverRaidFramesRaidDebuffPanelTab9.label:GetText() == "Naxx", "ninth tab is Naxx")
_G.ForeverRaidFramesRaidDebuffPanelTab3:GetScript("OnClick")(_G.ForeverRaidFramesRaidDebuffPanelTab3)
check(F.RaidDebuffDB().raid == "mc", "Molten Core tab selects mc")
local livingRow
for i = 1, 16 do
    local row = F.raidDebuffUI.rows[i]
    if row and row.entryKey == "livingbomb" then
        livingRow = row
    end
end
check(livingRow ~= nil, "Living Bomb checkbox is on the Molten Core list")
check(livingRow.check.check:GetText() == "", "Living Bomb stays unchecked after reload")
livingRow.check:GetScript("OnClick")(livingRow.check)
check(F.RaidDebuffDB().checked.mc.livingbomb == true, "clicking the checkbox turns Living Bomb on")

local edit = _G.ForeverRaidFramesRaidDebuffPanelCustomEdit
check(edit ~= nil, "custom spell input exists")
edit:SetText("20475")
_G.ForeverRaidFramesRaidDebuffPanelAdd:GetScript("OnClick")(_G.ForeverRaidFramesRaidDebuffPanelAdd)
local custom = F.RaidDebuffDB().custom.mc
check(#custom >= 1, "custom spell ID is added to the selected raid")
check(custom[#custom].id == 20475, "custom entry stores spell ID 20475")
check(custom[#custom].name == "Living Bomb", "custom ID resolves the spell name")
edit:SetText("Tim's Test Debuff")
F.AddRaidDebuffCustom(edit:GetText())
custom = F.RaidDebuffDB().custom.mc
check(custom[#custom].name == "Tim's Test Debuff", "custom spell name is added")
local customKey = custom[#custom].key
F.RemoveRaidDebuffCustom("mc", customKey)
local still = false
for i = 1, #F.RaidDebuffDB().custom.mc do
    if F.RaidDebuffDB().custom.mc[i].key == customKey then
        still = true
    end
end
check(still == false, "custom entry can be removed")

-- Window size / max rows / reset from the panel.
_G.ForeverRaidFramesRaidDebuffPanelScalePlus:GetScript("OnClick")()
check(F.RaidDebuffDB().scale == 1.1, "panel + raises window scale")
_G.ForeverRaidFramesRaidDebuffPanelRowsPlus:GetScript("OnClick")()
check(F.RaidDebuffDB().maxRows == 6, "panel + raises max rows")
_G.ForeverRaidFramesRaidDebuffPanelScaleMinus:GetScript("OnClick")()
_G.ForeverRaidFramesRaidDebuffPanelRowsMinus:GetScript("OnClick")()
check(F.RaidDebuffDB().scale == 1.0, "panel - lowers window scale")
check(F.RaidDebuffDB().maxRows == 5, "panel - lowers max rows")

-- showBoxesOoc sync across /frf flash, /frf boss, and /frf debuffs.
F.OpenFlashPanel()
F.OpenBossPanel()
F.SetFlashShowBoxesOoc(false)
F.RefreshRaidDebuffPanel()
check(F.FlashShowBoxesOoc() == false, "showBoxesOoc starts off")
_G.ForeverRaidFramesRaidDebuffPanelShowOoc:GetScript("OnClick")(_G.ForeverRaidFramesRaidDebuffPanelShowOoc)
check(F.FlashShowBoxesOoc() == true, "debuffs checkbox turns showBoxesOoc on")
check(_G.ForeverRaidFramesFlashOoc.check:GetText() == "X", "flash checkbox syncs on from debuffs")
check(_G.ForeverRaidFramesBossPanelShowBoxesOoc.check:GetText() == "X", "boss checkbox syncs on from debuffs")
_G.ForeverRaidFramesFlashOoc:GetScript("OnClick")(_G.ForeverRaidFramesFlashOoc)
check(F.FlashShowBoxesOoc() == false, "flash checkbox turns showBoxesOoc off")
F.RefreshRaidDebuffPanel()
check(_G.ForeverRaidFramesRaidDebuffPanelShowOoc.check:GetText() == "", "debuffs checkbox syncs off from flash")
_G.ForeverRaidFramesBossPanelShowBoxesOoc:GetScript("OnClick")(_G.ForeverRaidFramesBossPanelShowBoxesOoc)
check(F.FlashShowBoxesOoc() == true, "boss checkbox turns showBoxesOoc on")
F.RefreshRaidDebuffPanel()
check(_G.ForeverRaidFramesRaidDebuffPanelShowOoc.check:GetText() == "X", "debuffs checkbox syncs on from boss")

-- OOC placeholder, drag-save, reset, combat swap.
F.SetRaidDebuffEnabled(true)
F.SetRaidDebuffRaid("hyjal")
F.RefreshOocBoxes()
local focus = _G.ForeverRaidFramesRaidDebuffFocus
check(focus and focus:IsShown() == true, "OOC placeholder shows when showBoxesOoc is on")
check(focus.title:GetText() == "Raid Debuff Focus — drag to move",
    "placeholder is labeled Raid Debuff Focus — drag to move")
check(focus._dontSave == true, "focus window uses SetDontSavePosition(true)")
check(focus._movable == true, "focus window is movable")
check(_G.ForeverRaidFramesRaidDebuffRow1:IsShown() == true, "placeholder shows sample row 1")
check(_G.ForeverRaidFramesRaidDebuffRow3:IsShown() == true, "placeholder shows 3 sample rows")
focus:GetScript("OnDragStart")(focus)
focus._point = { "CENTER", _G.UIParent, "CENTER", 120, -40 }
focus:GetScript("OnDragStop")(focus)
check(F.RaidDebuffDB().pos ~= nil, "drag saves db.raidDebuffs.pos")
check(F.RaidDebuffDB().pos.x == 120 and F.RaidDebuffDB().pos.y == -40, "saved place keeps the drag offsets")
F.InitDB()
check(F.RaidDebuffDB().pos.x == 120, "saved place survives reload")
_G.ForeverRaidFramesRaidDebuffPanelReset:GetScript("OnClick")()
check(F.RaidDebuffDB().pos == nil, "Reset window place clears the saved pos")

_G.__lock = true
local oocWatch = _G.ForeverRaidFramesOocBoxWatch
if oocWatch and oocWatch:GetScript("OnEvent") then
    oocWatch:GetScript("OnEvent")(oocWatch, "PLAYER_REGEN_DISABLED")
end
F.raidDebuffEventFrame:GetScript("OnEvent")(F.raidDebuffEventFrame, "PLAYER_REGEN_DISABLED")
check(F.raidDebuffState.ooc ~= true, "combat start hides the OOC placeholder")

-- Plain-aura filtering: only checked debuffs show.
F.SetRaidDebuffRaid("mc")
F.SetRaidDebuffChecked("mc", "livingbomb", true)
F.SetRaidDebuffChecked("mc", "panic", false)
_G.__auraMode = "plain"
_G.__auras = {
    player = {
        harmful = {
            { name = "Living Bomb", spellId = 20475, icon = 135826, dispelName = "Magic", duration = 8, expirationTime = 5008 },
            { name = "Panic", spellId = 19408, icon = 136184, dispelName = "Boss", duration = 6, expirationTime = 5006 },
            { name = "Renew", spellId = 139, icon = 135953, dispelName = "Magic", duration = 15, expirationTime = 5015 },
        },
    },
    party1 = {
        harmful = {
            { name = "Living Bomb", spellId = 20475, icon = 135826, dispelName = "Magic", duration = 5, expirationTime = 5005 },
        },
    },
}
_G.__names = { player = "Tim", party1 = "Healbot" }
local scanOk, scanErr = pcall(F.RaidDebuffScan)
check(scanOk, "plain scan does not error: " .. tostring(scanErr))
check(focus:IsShown() == true, "plain scan shows the focus window")
check(_G.ForeverRaidFramesRaidDebuffRow1.nameText:GetText() == "Living Bomb", "checked Living Bomb is shown")
check(_G.ForeverRaidFramesRaidDebuffRow1.onText:GetText() == "On: Tim", "row shows On: player name")
local sawPanic, sawRenew = false, false
for i = 1, 5 do
    local row = _G["ForeverRaidFramesRaidDebuffRow" .. i]
    if row and row:IsShown() then
        if row.nameText:GetText() == "Panic" then
            sawPanic = true
        end
        if row.nameText:GetText() == "Renew" then
            sawRenew = true
        end
    end
end
check(sawPanic == false, "unchecked Panic is hidden")
check(sawRenew == false, "unchecked Renew is hidden")
check(_G.ForeverRaidFramesRaidDebuffRow2.nameText:GetText() == "Living Bomb", "party Living Bomb is shown")
check(_G.ForeverRaidFramesRaidDebuffRow2.onText:GetText() == "On: Healbot", "party row names the player")

-- Secret-aura fallback: HARMFUL|RAID_IN_COMBAT, no Lua error.
_G.__auraMode = "plain"
_G.__filters = {}
local secretName = Secret("spell")
local secretId = Secret("id")
_G.__auras.player.harmful = {
    { name = secretName, spellId = secretId, icon = Secret("icon"), dispelName = Secret("dispel"), duration = Secret("dur"), expirationTime = Secret("exp") },
}
_G.__auras.player.raid = {
    { name = secretName, spellId = secretId, icon = 135826, dispelName = Secret("dispel"), duration = Secret("dur"), expirationTime = Secret("exp") },
}
local fallbackOk, fallbackErr = pcall(F.RaidDebuffScan)
check(fallbackOk, "secret scan does not error: " .. tostring(fallbackErr))
check(F.raidDebuffState.fallback == true, "secret identity uses the RAID_IN_COMBAT fallback")
local usedRaidFilter = false
for i = 1, #(_G.__filters or {}) do
    if _G.__filters[i] == "HARMFUL|RAID_IN_COMBAT" then
        usedRaidFilter = true
    end
end
check(usedRaidFilter, "fallback reads HARMFUL|RAID_IN_COMBAT")
check(focus:IsShown() == true, "secret fallback still shows a row")
check(_G.ForeverRaidFramesRaidDebuffRow1:IsShown() == true, "secret fallback row is visible")

-- M1: short raid tabs hide unused checkboxes and remove buttons.
F.OpenRaidDebuffPanel()
F.SetRaidDebuffRaid("onyxia")
check(#RD.RaidEntries(F.RaidDebuffDB(), "onyxia") == 2, "Onyxia list is short after the catalog cleanup")
local onyxiaShown = 0
for i = 1, 16 do
    local row = F.raidDebuffUI.rows[i]
    if row.entryKey then
        onyxiaShown = onyxiaShown + 1
        check(row:IsShown() == true, "Onyxia used row " .. i .. " stays shown")
        check(row.check:IsShown() == true, "Onyxia used row " .. i .. " keeps its checkbox")
    else
        check(row:IsShown() == false, "Onyxia unused row " .. i .. " is hidden")
        check(row.check:IsShown() == false, "Onyxia unused row " .. i .. " hides its checkbox")
        check(row.remove:IsShown() == false, "Onyxia unused row " .. i .. " hides its remove button")
    end
end
check(onyxiaShown == 2, "Onyxia shows exactly 2 checklist rows")
F.AddRaidDebuffCustom("Onyxia Custom")
F.RefreshRaidDebuffPanel()
local customRow
for i = 1, 16 do
    local row = F.raidDebuffUI.rows[i]
    if row.custom and row.entryKey then
        customRow = row
    end
end
check(customRow ~= nil, "custom Onyxia row exists")
check(customRow.remove:IsShown() == true, "custom row shows its remove button")
local customKey2 = customRow.entryKey
F.RemoveRaidDebuffCustom("onyxia", customKey2)
check(customRow.remove:IsShown() == false, "removing a custom entry hides its remove button")

-- S1 catalog labels.
local function findDebuff(raid, key)
    local list = RD.DEBUFFS[raid] or {}
    for i = 1, #list do
        if list[i].key == key then
            return list[i]
        end
    end
    return nil
end
check(findDebuff("mc", "ignitemana").boss == "Baron Geddon", "Ignite Mana is listed under Baron Geddon")
check(findDebuff("mc", "deadenmagic") == nil, "Deaden Magic is not in the Molten Core list")
check(findDebuff("onyxia", "flamebreath") == nil, "Flame Breath is not listed as an Onyxia debuff")
check(findDebuff("zg", "holyfire").boss == "High Priest Venoxis", "Holy Fire is listed under Venoxis")
check(findDebuff("zg", "poisonbolt").boss == "Hakkar", "Poison Bolt Volley is listed under Hakkar")
check(findDebuff("zg", "sonicburst").boss == "High Priestess Jeklik", "Sonic Burst is listed under Jeklik")
check(findDebuff("zg", "corrosivepoison") == nil, "Corrosive Poison is not in the ZG list")
check(findDebuff("bwl", "veilofshadow").boss == "Nefarian", "Veil of Shadow is listed under Nefarian")
check(findDebuff("aq40", "digestiveacid").boss == "C'Thun", "Digestive Acid is listed under C'Thun")
check(findDebuff("aq40", "fear").boss == "Princess Yauj", "Fear 26580 is listed under Princess Yauj")
check(findDebuff("aq40", "darkglare") == nil, "Dark Glare is not listed as a player debuff")
check(findDebuff("naxx", "frostblast").boss == "Kel'Thuzad", "Frost Blast is listed under Kel'Thuzad")
check(findDebuff("naxx", "lifedrain").boss == "Sapphiron", "Life Drain stays on Sapphiron")
check(findDebuff("naxx", "lifedrain").id == 28542, "Life Drain uses Sapphiron spell ID 28542")
check(RD.ZONE_RAID["Ahn'Qiraj Temple"] == "aq40", "Ahn'Qiraj Temple maps to AQ40")
check(RD.ZONE_RAID["Temple of Ahn'Qiraj"] == "aq40", "Temple of Ahn'Qiraj maps to AQ40")
check(findDebuff("naxx", "widowsembrace") == nil, "Widow's Embrace is not a player debuff")

-- S2: focus rows have a dark inner fill so the color is a border.
check(F.RaidDebuffFrame().rows[1].bg ~= nil, "focus row has an inner dark fill")

-- S3: a checked BWL debuff still matches when the UI tab is Molten Core.
F.SetRaidDebuffRaid("mc")
F.SetRaidDebuffChecked("bwl", "burningadrenaline", true)
_G.__lock = true
_G.__auraMode = "plain"
_G.__auras.player.harmful = {
    { name = "Burning Adrenaline", spellId = 18173, icon = 135805, dispelName = "Boss", duration = 20, expirationTime = 5020 },
}
local crossOk, crossErr = pcall(F.RaidDebuffScan)
check(crossOk, "cross-raid scan does not error: " .. tostring(crossErr))
check(_G.ForeverRaidFramesRaidDebuffRow1.nameText:GetText() == "Burning Adrenaline",
    "checked BWL Burning Adrenaline matches while the MC tab is selected")
_G.__instance = "Blackwing Lair"
_G.__zone = nil
F.RaidDebuffDetectRaid()
check(F.RaidDebuffDB().raid == "bwl", "PLAYER_ENTERING_WORLD zone detect selects the BWL tab")
_G.__instance = "Unknown Instance"
_G.__zone = "Ahn'Qiraj Temple"
F.RaidDebuffDetectRaid()
check(F.RaidDebuffDB().raid == "aq40", "zone text Ahn'Qiraj Temple selects AQ40 when instance name misses")
_G.__instance = nil
_G.__zone = nil

-- SG1: a tick without dirty does not rescan.
F.SetRaidDebuffEnabled(true)
F.RaidDebuffApply()
local scansBefore = F.raidDebuffState.scans or 0
F.raidDebuffState.dirty = false
local ticker = F.raidDebuffEventFrame:GetScript("OnUpdate")
check(type(ticker) == "function", "combat ticker is running")
if type(ticker) == "function" then
    ticker(F.raidDebuffEventFrame, 0.3)
end
check((F.raidDebuffState.scans or 0) == scansBefore, "tick without dirty does not rescan unit debuffs")
F.raidDebuffEventFrame:GetScript("OnEvent")(F.raidDebuffEventFrame, "UNIT_AURA", "player")
if type(ticker) == "function" then
    ticker(F.raidDebuffEventFrame, 0.3)
end
check((F.raidDebuffState.scans or 0) == scansBefore + 1, "UNIT_AURA marks dirty and the next tick rescans")

-- F2: generic names do not match outside a raid; raid zones stay scoped.
F.SetRaidDebuffChecked("aq40", "fear", true)
F.SetRaidDebuffChecked("onyxia", "fireball", true)
_G.__instance = nil
_G.__zone = "Elwynn Forest"
_G.__auras.player.harmful = {
    { name = "Fear", spellId = 5782, icon = 136183, dispelName = "Magic", duration = 8, expirationTime = 5008 },
    { name = "Fireball", spellId = 133, icon = 135812, dispelName = "Magic", duration = 4, expirationTime = 5004 },
}
F.RaidDebuffScan()
local sawFear, sawFireball = false, false
for i = 1, 5 do
    local row = _G["ForeverRaidFramesRaidDebuffRow" .. i]
    if row and row:IsShown() then
        if row.nameText:GetText() == "Fear" then
            sawFear = true
        end
        if row.nameText:GetText() == "Fireball" then
            sawFireball = true
        end
    end
end
check(sawFear == false, "outside a raid, warlock Fear 5782 does not match checked raid Fear")
check(sawFireball == false, "outside a raid, Fireball 133 does not match checked Onyxia Fireball")

-- N2: a custom name-only entry still matches outside known raid zones.
F.SetRaidDebuffRaid("mc")
F.AddRaidDebuffCustom("Dungeon Curse")
_G.__auras.player.harmful = {
    { name = "Dungeon Curse", spellId = 999001, icon = 136139, dispelName = "Curse", duration = 10, expirationTime = 5010 },
    { name = "Fear", spellId = 5782, icon = 136183, dispelName = "Magic", duration = 8, expirationTime = 5008 },
}
F.RaidDebuffScan()
local sawCustom, sawFearAgain = false, false
for i = 1, 5 do
    local row = _G["ForeverRaidFramesRaidDebuffRow" .. i]
    if row and row:IsShown() then
        if row.nameText:GetText() == "Dungeon Curse" then
            sawCustom = true
        end
        if row.nameText:GetText() == "Fear" then
            sawFearAgain = true
        end
    end
end
check(sawCustom == true, "outside a raid, a custom name-only entry still matches")
check(sawFearAgain == false, "outside a raid, built-in Fear still does not match by name")

_G.__instance = "Blackwing Lair"
_G.__zone = "Blackwing Lair"
F.SetRaidDebuffRaid("mc")
F.SetRaidDebuffChecked("bwl", "burningadrenaline", true)
_G.__auras.player.harmful = {
    { name = "Burning Adrenaline", spellId = 18173, icon = 135805, dispelName = "Boss", duration = 20, expirationTime = 5020 },
    { name = "Fear", spellId = 5782, icon = 136183, dispelName = "Magic", duration = 8, expirationTime = 5008 },
}
F.RaidDebuffScan()
check(_G.ForeverRaidFramesRaidDebuffRow1.nameText:GetText() == "Burning Adrenaline",
    "inside BWL, checked Burning Adrenaline matches even if the UI tab is MC")
local leakedFear = false
for i = 1, 5 do
    local row = _G["ForeverRaidFramesRaidDebuffRow" .. i]
    if row and row:IsShown() and row.nameText:GetText() == "Fear" then
        leakedFear = true
    end
end
check(leakedFear == false, "inside BWL, AQ40 Fear does not leak in by name")

_G.__instance = "Ahn'Qiraj Temple"
_G.__zone = "Ahn'Qiraj Temple"
F.SetRaidDebuffRaid("hyjal")
_G.__auras.player.harmful = {
    { name = "Fear", spellId = 26580, icon = 136183, dispelName = "Magic", duration = 6, expirationTime = 5006 },
    { name = "Fireball", spellId = 133, icon = 135812, dispelName = "Magic", duration = 4, expirationTime = 5004 },
}
F.RaidDebuffScan()
check(_G.ForeverRaidFramesRaidDebuffRow1.nameText:GetText() == "Fear",
    "inside AQ40, checked Princess Yauj Fear matches by name or id")
local leakedFireball = false
for i = 1, 5 do
    local row = _G["ForeverRaidFramesRaidDebuffRow" .. i]
    if row and row:IsShown() and row.nameText:GetText() == "Fireball" then
        leakedFireball = true
    end
end
check(leakedFireball == false, "inside AQ40, Onyxia Fireball does not leak in by name")
_G.__instance = nil
_G.__zone = nil

-- F3: rapid UNIT_AURA bursts scan at most once per RD.TICK.
F.SetRaidDebuffEnabled(true)
F.RaidDebuffApply()
F.raidDebuffState.dirty = false
F.raidDebuffState.accum = 0
local burstBefore = F.raidDebuffState.scans or 0
ticker = F.raidDebuffEventFrame:GetScript("OnUpdate")
for _ = 1, 8 do
    F.raidDebuffEventFrame:GetScript("OnEvent")(F.raidDebuffEventFrame, "UNIT_AURA", "player")
    if type(ticker) == "function" then
        ticker(F.raidDebuffEventFrame, 0.02)
    end
end
check((F.raidDebuffState.scans or 0) == burstBefore, "UNIT_AURA burst under RD.TICK does not scan yet")
if type(ticker) == "function" then
    ticker(F.raidDebuffEventFrame, RD.TICK)
end
check((F.raidDebuffState.scans or 0) == burstBefore + 1, "dirty scan runs once RD.TICK has elapsed")
for _ = 1, 8 do
    F.raidDebuffEventFrame:GetScript("OnEvent")(F.raidDebuffEventFrame, "UNIT_AURA", "player")
    if type(ticker) == "function" then
        ticker(F.raidDebuffEventFrame, 0.02)
    end
end
check((F.raidDebuffState.scans or 0) == burstBefore + 1, "a second UNIT_AURA burst still waits for RD.TICK")

-- Slash command opens the panel.
F.ToggleRaidDebuffPanel()
check(panel:IsShown() ~= true, "toggle closes the panel")
_G.SlashCmdList.FOREVERRAIDFRAMES("debuffs")
check(panel:IsShown() == true, "/frf debuffs opens the panel")

local toc = io.open(ADDON .. "/ForeverRaidFrames.toc", "r"):read("*a")
check(toc:find("## Version: 0.6.22", 1, true) ~= nil, "TOC version 0.6.22")
check(toc:find("RaidDebuffData.lua", 1, true) ~= nil, "TOC loads RaidDebuffData.lua")
check(toc:find("RaidDebuffFocus.lua", 1, true) ~= nil, "TOC loads RaidDebuffFocus.lua")
check(toc:find("## Interface: 16001", 1, true) ~= nil, "TOC Interface 16001")

io.write(string.format("raid_debuff_focus_0620: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
