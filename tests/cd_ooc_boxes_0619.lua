-- ForeverRaidFrames 0.6.19: out-of-combat boxes, independent On CD look,
-- and separate On CD / Avail spell picks. Lua 5.1.
-- Run: lua5.1 tests/cd_ooc_boxes_0619.lua

local ROOT = arg[0]:match("^(.*)/tests/cd_ooc_boxes_0619%.lua$") or "."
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
            elseif key == "GetLeft" then
                return (self._cx or 960) - ((self._w or 100) / 2)
            elseif key == "GetTop" then
                return (self._cy or 540) + ((self._h or 40) / 2)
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
            elseif key == "GetName" then
                return self._name
            elseif key == "SetCooldown" then
                self._swipe = { a, b }
            elseif key == "SetHideCountdownNumbers" then
                self._hideNumbers = a
            elseif key == "SetHitRectInsets" then
                self._hitInsets = { a, b, c, d }
            elseif key == "GetHitRectInsets" then
                local h = self._hitInsets or {}
                return h[1], h[2], h[3], h[4]
            elseif key == "SetMinMaxValues" then
                self._min, self._max = a, b
            elseif key == "SetValue" then
                self._value = a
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
    "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua", "BossAlert.lua",
    "RaidDebuffData.lua", "RaidDebuffFocus.lua", "Range.lua", "Settings.lua",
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
check(F.VERSION == "0.7.1", "version is 0.7.1")

local function ready(id)
    _G.__cd[id] = { duration = 0, startTime = _G.__time or 1000, isActive = false, isOnGCD = false }
end

local function cooling(id, dur)
    _G.__cd[id] = { duration = dur or 10, startTime = _G.__time or 1000, isActive = true, isOnGCD = false }
end

local function fireFlash(event)
    local ev = F.cooldownEventFrame
    local handler = ev and ev:GetScript("OnEvent")
    if type(handler) == "function" then
        handler(ev, event)
    end
end

local function fireOoc(event)
    local ev = _G.ForeverRaidFramesOocBoxWatch
    local handler = ev and ev:GetScript("OnEvent")
    check(type(handler) == "function", "OOC watch handles " .. tostring(event))
    if type(handler) == "function" then
        handler(ev, event)
    end
end

-- Layout lint: 0-16 spells, 0-3 procs, 0 overlaps / clips.
-- Live paladin Cooldowns uses 13 spells and 1 proc, which must fit in 556 px.
for n = 0, 16 do
    for p = 0, 3 do
        local issues = L.FlashPanelIssues(n, p)
        local blocking = {}
        for i = 1, #issues do
            local issue = issues[i]
            if p <= 1 or not issue:find("^tall ") then
                blocking[#blocking + 1] = issue
            end
        end
        if #blocking > 0 then
            for i = 1, #blocking do
                io.stderr:write("PANEL " .. n .. "/" .. p .. ": " .. blocking[i] .. "\n")
            end
        end
        check(#blocking == 0, "flash panel layout clean at " .. n .. " spells, " .. p .. " procs")
        local rects = L.FlashPanelRects(n, p)
        check(L.SettingsRects().showBoxesOoc ~= nil, "Home has Show alert boxes out of combat at " .. n)
        check(L.SettingsRects().showBoxesOoc.label == "Show alert boxes out of combat",
            "Show alert boxes out of combat label is American English")
        check(#rects.lookRows == 3, "three Look rows at " .. n .. " spells")
        check(rects.lookRows[1].kind == "countdown", "first Look row is On CD")
        check(rects.lookRows[2].kind == "flash", "second Look row is Available")
        check(rects.lookRows[3].kind == "proc", "third Look row is Proc popup")
        if n >= 1 then
            check(rects.cdChecks[1] ~= nil and rects.cdChecks[1].label == "On CD",
                "On CD checkbox exists at " .. n)
            check(rects.availChecks[1] ~= nil and rects.availChecks[1].label == "Avail",
                "Avail checkbox exists at " .. n)
        end
        check(rects.window.w == 736, n .. " spells use the 736 px Cooldowns tab")
    end
end
check(#BP.LayoutIssues() == 0, "boss layout stays clean")
check(BP.PanelRects().showBoxesOoc == nil, "boss tab has no duplicate out-of-combat checkbox")
check(L.SettingsRects().showBoxesOoc.label == "Show alert boxes out of combat",
    "Home owns the shared out-of-combat checkbox")

F.InitDB()
F.started = true
_G.__time = 5000
_G.__group = true
_G.__lock = false
F.db.shown = false
ready(20930)
ready(20216)
F.SetFlashEnabled(true)
F.RefreshFlashSpells()
F.ScanCooldowns(true)

-- showBoxesOoc default false, persistence across /reload.
check(F.FlashShowBoxesOoc() == false, "showBoxesOoc defaults to false")
check(F.db.flash.showBoxesOoc == false, "InitDB writes showBoxesOoc false")
F.SetFlashShowBoxesOoc(true)
check(F.db.flash.showBoxesOoc == true, "showBoxesOoc true is saved")
check(_G.ForeverRaidFramesDB.flash.showBoxesOoc == true, "SavedVariables keep showBoxesOoc true")
F.InitDB()
check(F.FlashShowBoxesOoc() == true, "showBoxesOoc true survives reload")
F.SetFlashShowBoxesOoc(false)
F.InitDB()
check(F.FlashShowBoxesOoc() == false, "showBoxesOoc false survives reload")
_G.ForeverRaidFramesDB.flash.showBoxesOoc = nil
F.InitDB()
check(F.FlashShowBoxesOoc() == false, "missing showBoxesOoc normalizes to false")

-- Single Home checkbox owns showBoxesOoc.
F.ToggleSettings()
F.OpenOptionsTab("home")
local homeOoc = _G.ForeverRaidFramesHomeOoc
check(homeOoc ~= nil, "Home tab has Show alert boxes out of combat")
check(homeOoc.label and homeOoc.label:GetText() == "Show alert boxes out of combat",
    "Home checkbox label is Show alert boxes out of combat")
homeOoc:GetScript("OnClick")(homeOoc)
check(F.FlashShowBoxesOoc() == true, "Home checkbox turns showBoxesOoc on")
homeOoc:GetScript("OnClick")(homeOoc)
check(F.FlashShowBoxesOoc() == false, "Home checkbox turns showBoxesOoc off")
check(_G.ForeverRaidFramesFlashOoc == nil, "Cooldowns tab has no duplicate OOC checkbox")
check(_G.ForeverRaidFramesBossPanelShowBoxesOoc == nil, "Boss tab has no duplicate OOC checkbox")

-- Showing all 3 boxes out of combat.
F.SetFlashShowBoxesOoc(true)
F.RefreshOocBoxes()
local flash = _G.ForeverRaidFramesCooldownFlash
local counts = _G.ForeverRaidFramesCdCounts
local banner = _G.ForeverRaidFramesBossBanner
check(flash and flash:IsShown() == true, "Available box shows out of combat")
check(flash.text and flash.text:GetText() == "Holy Shock ready", "Available box shows Holy Shock ready")
check(flash.oocTag and flash.oocTag:GetText() == "Available - drag to move",
    "Available box is labeled Available - drag to move")
check(counts and counts:IsShown() == true, "On CD box shows out of combat")
check(counts.oocTag and counts.oocTag:GetText() == "On CD - drag to move",
    "On CD box is labeled On CD - drag to move")
check(_G.ForeverRaidFramesCdCount1 and _G.ForeverRaidFramesCdCount1.text:GetText() == "6",
    "On CD sample Holy Shock reads 6")
check(_G.ForeverRaidFramesCdCount2 and _G.ForeverRaidFramesCdCount2.text:GetText() == "45",
    "On CD sample Divine Favor reads 45")
check(banner and banner:IsShown() == true, "Boss and Dungeon Callouts box shows out of combat")
check(banner.oocTag and banner.oocTag:GetText() == "Boss & Dungeon Callouts - drag / resize",
    "boss box is labeled Boss & Dungeon Callouts - drag / resize")
local l, r, t, btm = flash:GetHitRectInsets()
check(l == 0 and r == 0 and t == 0 and btm == 0, "OOC Available box is easy to drag")
check(flash._dontSave == true, "OOC Available box keeps SetDontSavePosition")
check(counts._dontSave == true, "OOC On CD box keeps SetDontSavePosition")

-- Debuffs strip appears with the boss box when Debuffs on me is on.
F.SetBossDebuffs(true)
F.RefreshOocBoxes()
local debuffs = _G.ForeverRaidFramesBossDebuffs
check(debuffs and debuffs:IsShown() == true, "debuffs strip shows with the OOC boss box")
F.SetBossDebuffs(false)
F.RefreshOocBoxes()

-- Auto-hide on combat start, auto-restore on combat end.
_G.__lock = true
fireOoc("PLAYER_REGEN_DISABLED")
fireFlash("PLAYER_REGEN_DISABLED")
check(flash:IsShown() ~= true, "combat start hides the Available OOC box")
check(counts:IsShown() ~= true, "combat start hides the On CD OOC box")
check(banner:IsShown() ~= true, "combat start hides the boss OOC box")
_G.__lock = false
fireFlash("PLAYER_REGEN_ENABLED")
fireOoc("PLAYER_REGEN_ENABLED")
check(flash:IsShown() == true, "combat end restores the Available OOC box")
check(counts:IsShown() == true, "combat end restores the On CD OOC box")
check(banner:IsShown() == true, "combat end restores the boss OOC box")

-- Turning showBoxesOoc off hides the boxes at once.
F.SetFlashShowBoxesOoc(false)
check(flash:IsShown() ~= true, "turning showBoxesOoc off hides the Available box")
check(counts:IsShown() ~= true, "turning showBoxesOoc off hides the On CD box")
check(banner:IsShown() ~= true, "turning showBoxesOoc off hides the boss box")

-- Preview and move hides the OOC boxes.
F.SetFlashShowBoxesOoc(true)
F.RefreshOocBoxes()
check(flash:IsShown() == true, "OOC boxes are up before preview")
F.OpenAlertPreview()
check(F.alertPreview == true, "preview is open")
check(flash.oocTag == nil or flash.oocTag:IsShown() ~= true, "preview hides the Available OOC tag")
check(flash.previewTag and flash.previewTag:GetText() == "Preview: drag to move",
    "preview uses the preview tag")
F.CancelAlertPreview()
check(F.alertPreview ~= true, "preview cancel closes preview")
check(flash:IsShown() == true, "canceling preview restores OOC boxes")

-- Drag-saving each box position.
F.SetFlashShowBoxesOoc(true)
F.RefreshOocBoxes()
flash:SetPoint("CENTER", _G.UIParent, "CENTER", 40, 80)
flash:GetScript("OnDragStart")(flash)
flash:GetScript("OnDragStop")(flash)
check(F.SavedAlertLook("flash").x == 40 and F.SavedAlertLook("flash").y == 80,
    "dragging the Available box saves its place")
counts:SetPoint("CENTER", _G.UIParent, "CENTER", 12, -20)
counts:GetScript("OnDragStart")(counts)
counts:GetScript("OnDragStop")(counts)
check(F.db.flash.look.countdownPos and F.db.flash.look.countdownPos.x == 12
    and F.db.flash.look.countdownPos.y == -20, "dragging the On CD box saves countdownPos")
banner._cx, banner._cy = 700, 400
banner:GetScript("OnDragStart")(banner)
banner:GetScript("OnDragStop")(banner)
check(F.BossDB().pos.banner ~= nil, "dragging the boss box saves db.bossAlert.pos")

-- Independent countdown vs flash vs boss vs proc scale/alpha.
F.StepAlertLook("countdown", "scale", 1)
F.StepAlertLook("flash", "scale", -1)
F.StepAlertLook("proc", "alpha", -1)
F.StepBossLook("scale", 1)
F.StepBossLook("alpha", -1)
check(math.abs(F.SavedAlertLook("countdown").scale - 1.1) < 0.001, "On CD scale steps independently")
check(math.abs(F.SavedAlertLook("flash").scale - 0.9) < 0.001, "Available scale steps independently")
check(math.abs(F.SavedAlertLook("proc").alpha - 0.9) < 0.001, "proc opacity steps independently")
check(math.abs(F.BossDB().scale - 1.1) < 0.001, "boss size steps from the flash Look row")
check(math.abs(F.BossDB().opacity - 0.8) < 0.001, "boss opacity steps from the flash Look row")
check(math.abs((counts:GetScale() or 0) - 1.1) < 0.001, "On CD holder uses countdown scale")
check(math.abs((flash:GetScale() or 0) - 0.9) < 0.001, "Available box uses flash scale")
F.InitDB()
check(math.abs(F.SavedAlertLook("countdown").scale - 1.1) < 0.001, "countdown scale survives reload")
check(math.abs(F.SavedAlertLook("flash").scale - 0.9) < 0.001, "flash scale survives reload")
check(math.abs(F.BossDB().scale - 1.1) < 0.001, "boss scale survives reload")
check(F.SavedAlertLook("countdown").alpha == 1, "missing countdown alpha migrates to 1")

-- Live combat countdown uses the independent countdown look.
_G.__lock = true
F.HideOocBoxes()
cooling(20930, 10)
F.ScanCooldowns(true)
F.ScanCooldowns()
check(counts:IsShown() == true, "live countdown shows in combat")
check(math.abs((counts:GetScale() or 0) - 1.1) < 0.001, "live countdown uses countdown scale")
_G.__lock = false
ready(20930)
F.ScanCooldowns(true)

-- Separate On CD and Avail picks, plus legacy migration.
_G.ForeverRaidFramesDB.flash.spells = { holyshock = true, divinefavor = false }
_G.ForeverRaidFramesDB.flash.spellCd = nil
_G.ForeverRaidFramesDB.flash.spellAvail = nil
F.InitDB()
check(F.FlashSpellCdOn("holyshock") == true, "legacy true fills On CD")
check(F.FlashSpellAvailOn("holyshock") == true, "legacy true fills Avail")
check(F.FlashSpellCdOn("divinefavor") == false, "legacy false fills On CD")
check(F.FlashSpellAvailOn("divinefavor") == false, "legacy false fills Avail")
check(F.FlashSpellOn("holyshock") == true, "FlashSpellOn is true when either pick is on")

F.SetFlashSpellCd("holyshock", true)
F.SetFlashSpellAvail("holyshock", false)
check(F.FlashSpellCdOn("holyshock") == true, "On CD can stay on")
check(F.FlashSpellAvailOn("holyshock") == false, "Avail can turn off")
check(F.FlashSpellOn("holyshock") == true, "FlashSpellOn stays true for On CD only")

F.SetFlashEnabled(true)
F.RefreshFlashSpells()
F.SetFlashSpellSound("holyshock", "readycheck")
_G.__sounds = {}
_G.__lock = true
_G.__group = true
if F.HideOocBoxes then
    F.HideOocBoxes()
end
ready(20930)
F.ScanCooldowns(true)
cooling(20930, 10)
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "On CD only still shows the countdown")
ready(20930)
F.ScanCooldowns()
check(_G.ForeverRaidFramesCooldownFlash == nil or _G.ForeverRaidFramesCooldownFlash:IsShown() ~= true,
    "On CD only does not show a live ready flash")
check(#_G.__sounds == 0, "On CD only does not play the ready sound")
check(F.ReadyPendingHas("holyshock") ~= true, "On CD only does not enter readyPending")

F.SetFlashSpellCd("holyshock", false)
F.SetFlashSpellAvail("holyshock", true)
_G.__sounds = {}
ready(20930)
F.ScanCooldowns(true)
cooling(20930, 10)
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "Avail only hides the countdown")
ready(20930)
F.ScanCooldowns()
check(_G.ForeverRaidFramesCooldownFlash and _G.ForeverRaidFramesCooldownFlash:IsShown() == true,
    "Avail only shows the ready flash")
check(#_G.__sounds == 1, "Avail only plays the ready sound")

-- Unticking Avail clears live ready state; unticking On CD hides the countdown.
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
check(F.ReadyPendingHas("holyshock") == true, "ready Holy Shock is pending")
F.SetFlashSpellAvail("holyshock", false)
check(F.ReadyPendingHas("holyshock") ~= true, "turning Avail off clears readyPending")
check(_G.ForeverRaidFramesCooldownFlash:IsShown() ~= true, "turning Avail off hides the stay flash")

F.SetFlashSpellCd("holyshock", true)
F.SetFlashSpellAvail("holyshock", true)
cooling(20930, 10)
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "countdown is live before On CD is unticked")
F.SetFlashSpellCd("holyshock", false)
check(F.CountdownShown("holyshock") ~= true, "turning On CD off hides the live countdown")

-- Live flash keeps the icon hit inset.
F.SetFlashSpellCd("holyshock", true)
F.SetFlashSpellAvail("holyshock", true)
ready(20930)
F.ScanCooldowns(true)
cooling(20930, 10)
F.ScanCooldowns()
ready(20930)
F.ScanCooldowns()
local live = _G.ForeverRaidFramesCooldownFlash
local hl, hr, ht, hb = live:GetHitRectInsets()
check(hl == 82 and hr == 82 and ht == 0 and hb == 40, "live staying flash keeps SetHitRectInsets(82, 82, 0, 40)")

-- M1: style changes hide leftover boss oocTag, so a later Test does not keep it.
_G.__lock = false
F.SetFlashShowBoxesOoc(true)
F.RefreshOocBoxes()
check(banner and banner.oocTag and banner.oocTag:IsShown() == true,
    "boss OOC tag is up before the style change")
F.SetBossStyle("compact")
F.SetBossStyle("banner")
_G.__lock = true
fireFlash("PLAYER_REGEN_DISABLED")
F.BossTest()
banner = _G.ForeverRaidFramesBossBanner
check(banner ~= nil, "banner exists after BossTest")
check(banner.oocTag and banner.oocTag:IsShown() == false,
    "BossTest does not keep a leftover banner oocTag")

-- S2: locking restores the boss OOC placeholder.
_G.__lock = false
fireFlash("PLAYER_REGEN_ENABLED")
F.SetFlashShowBoxesOoc(true)
F.RefreshOocBoxes()
F.BossUnlock(true)
F.BossUnlock(false)
banner = _G.ForeverRaidFramesBossBanner
check(banner and banner:IsShown() == true, "locking restores the boss OOC placeholder")
check(banner.oocTag and banner.oocTag:IsShown() == true,
    "locking restores the boss OOC tag")

-- S1: with boxes Off, an out-of-combat Test flash survives ScanCooldowns.
_G.__lock = false
F.SetFlashShowBoxesOoc(false)
F.RefreshOocBoxes()
F.ShowFlash("Holy Shock", 135928)
flash = _G.ForeverRaidFramesCooldownFlash
check(flash and flash:IsShown() == true, "out-of-combat Test flash is shown with boxes Off")
F.ScanCooldowns()
check(flash:IsShown() == true, "ScanCooldowns does not cut the out-of-combat Test flash short")

-- S2: Test fade end restores OOC boxes when they are on.
F.SetFlashShowBoxesOoc(true)
F.ShowFlash("Holy Shock", 135928)
local fade = flash:GetScript("OnUpdate")
check(type(fade) == "function", "Test flash has a fade OnUpdate")
if type(fade) == "function" then
    fade(flash, 1.3)
end
check(flash:IsShown() == true, "ending the Test fade restores the Available OOC box")
check(flash.oocTag and flash.oocTag:IsShown() == true, "ending the Test fade restores the Available OOC tag")

-- Panel checkboxes exist for On CD / Avail.
F.OpenFlashPanel()
check(_G.ForeverRaidFramesFlashSpellCd1 ~= nil, "first spell has an On CD checkbox")
check(_G.ForeverRaidFramesFlashSpellAvail1 ~= nil, "first spell has an Avail checkbox")
check(_G.ForeverRaidFramesLook1SizePlus ~= nil, "On CD Look size plus exists")
check(_G.ForeverRaidFramesLook3SizePlus ~= nil, "Proc Look size plus exists")
check(_G.ForeverRaidFramesLook3AlphaMinus ~= nil, "Proc Look opacity minus exists")
check(_G.ForeverRaidFramesLook4AlphaMinus == nil, "Boss Look row is gone from the Cooldowns tab")

local src = io.open(ADDON .. "/CooldownFlash.lua", "r"):read("*a")
check(src:find("showBoxesOoc", 1, true) ~= nil, "CooldownFlash stores showBoxesOoc")
check(src:find("FlashSpellCdOn", 1, true) ~= nil, "CooldownFlash has FlashSpellCdOn")
check(src:find("FlashSpellAvailOn", 1, true) ~= nil, "CooldownFlash has FlashSpellAvailOn")
local toc = io.open(ADDON .. "/ForeverRaidFrames.toc", "r"):read("*a")
check(toc:find("## Version: 0.7.1", 1, true) ~= nil, "TOC version 0.7.1")
check(toc:find("## Interface: 16001", 1, true) ~= nil, "TOC Interface 16001")

io.write(string.format("cd_ooc_boxes_0619: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
