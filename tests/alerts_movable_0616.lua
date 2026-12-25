-- ForeverRaidFrames 0.6.16: every alert frame is movable by LeftButton drag
-- at all times. Lua 5.1.
-- Run: lua5.1 tests/alerts_movable_0616.lua

local ROOT = arg[0]:match("^(.*)/tests/alerts_movable_0616%.lua$") or "."
local ADDON = ROOT .. "/ForeverRaidFrames"

local fails, checks = 0, 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then
        fails = fails + 1
        io.stderr:write("FAIL: " .. msg .. "\n")
    end
end

local function widget(kind)
    local w = {
        _kind = kind, _shown = false, _scripts = {}, _events = {}, _text = "",
        _w = 100, _h = 40, _level = 1, _mouse = false, _movable = false,
        _clamped = false, _drag = nil, _cx = 960, _cy = 540,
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
                return self._w or 1920
            elseif key == "GetHeight" then
                return self._h or 1080
            elseif key == "GetEffectiveScale" then
                return 1
            elseif key == "GetCenter" then
                return self._cx, self._cy
            elseif key == "GetLeft" then
                return (self._cx or 960) - 50
            elseif key == "GetTop" then
                return (self._cy or 540) + 20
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
            elseif key == "IsMouseEnabled" then
                return self._mouse == true
            elseif key == "SetMovable" then
                self._movable = a ~= false
            elseif key == "IsMovable" then
                return self._movable == true
            elseif key == "SetClampedToScreen" then
                self._clamped = a ~= false
            elseif key == "RegisterForDrag" then
                self._drag = a
            elseif key == "StartMoving" then
                self._moving = true
            elseif key == "StopMovingOrSizing" then
                self._moving = false
            elseif key == "SetFrameStrata" then
                self._strata = a
            elseif key == "GetFrameLevel" then
                return self._level or 1
            elseif key == "SetFrameLevel" then
                self._level = a
            elseif key == "SetDontSavePosition" then
                self._dontSave = a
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
_G.__chat = {}
function _G.print(msg)
    _G.__chat[#_G.__chat + 1] = tostring(msg)
end
function _G.UnitClass()
    return "Paladin", "PALADIN"
end
function _G.IsInGroup()
    return true
end
function _G.IsInRaid()
    return true
end
function _G.InCombatLockdown()
    return _G.__lock == true
end
function _G.UnitAffectingCombat()
    return _G.__lock == true
end
function _G.GetTime()
    return 1000
end
function _G.time()
    return 1000
end
function _G.GetNumGroupMembers()
    return 10
end
function _G.PlaySound()
end
function _G.GetSpellInfo()
    return "Holy Shock", nil, 135928
end
_G.C_Spell = {
    GetSpellInfo = function()
        return { name = "Holy Shock", iconID = 135928, spellID = 20473 }
    end,
}

local order = {
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua",
    "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua",
    "BossAlert.lua", "Range.lua",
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
F.InitDB()
F.started = true
check(F.VERSION == "0.6.22", "version is 0.6.22")

local function armed(frame, name)
    check(frame ~= nil, name .. " exists")
    if not frame then
        return
    end
    check(frame._movable == true, name .. " is movable")
    check(frame._clamped == true, name .. " is clamped to the screen")
    check(frame._mouse == true, name .. " takes the mouse")
    check(frame._drag == "LeftButton", name .. " registers LeftButton drag")
    check(type(frame:GetScript("OnDragStart")) == "function", name .. " has OnDragStart")
    check(type(frame:GetScript("OnDragStop")) == "function", name .. " has OnDragStop")
end

local function dragTo(frame, point, rel, x, y, cx, cy)
    frame:GetScript("OnDragStart")(frame)
    check(frame.isDragging == true, (frame._name or "?") .. " sets isDragging on drag start")
    check(frame._moving == true, (frame._name or "?") .. " calls StartMoving")
    frame:SetPoint(point, _G.UIParent, rel, x, y)
    if cx then
        frame._cx, frame._cy = cx, cy
    end
    frame:GetScript("OnDragStop")(frame)
    check(frame.isDragging ~= true, (frame._name or "?") .. " clears isDragging on drag stop")
    check(frame._moving ~= true, (frame._name or "?") .. " calls StopMovingOrSizing")
end

-- Live ready flash, including in combat, with no unlock.
_G.__lock = true
F.ShowFlash("Holy Shock", 135928)
local flash = _G.ForeverRaidFramesCooldownFlash
armed(flash, "ForeverRaidFramesCooldownFlash")
check(flash:IsShown() == true, "live ready flash is shown in combat")
dragTo(flash, "CENTER", "CENTER", 40, 80)
check(F.SavedAlertLook("flash").x == 40 and F.SavedAlertLook("flash").y == 80, "live flash drag saves the place")
flash.isDragging = true
flash:SetPoint("CENTER", _G.UIParent, "CENTER", 40, 80)
F.ApplyAlertLook("flash", flash)
local fp, _, _, fx, fy = flash:GetPoint()
check(fp == "CENTER" and fx == 40 and fy == 80, "flash tick does not snap back while dragging")
flash.isDragging = false
F.ApplyAlertLook("flash", flash)
_, _, _, fx, fy = flash:GetPoint()
check(fx == 40 and fy == 80, "flash keeps the saved place after drag")

-- Live proc popup.
F.TestProcPopup()
local proc = _G.ForeverRaidFramesProcAlert
armed(proc, "ForeverRaidFramesProcAlert")
dragTo(proc, "CENTER", "CENTER", -20, 200)
check(F.SavedAlertLook("proc").x == -20 and F.SavedAlertLook("proc").y == 200, "live proc drag saves the place")
proc.isDragging = true
proc:SetPoint("CENTER", _G.UIParent, "CENTER", -20, 200)
F.ApplyAlertLook("proc", proc)
local _, _, _, px, py = proc:GetPoint()
check(px == -20 and py == 200, "proc tick does not snap back while dragging")
proc.isDragging = false

-- Countdown holder and each icon slot.
F.ShowTestCountdown()
local counts = _G.ForeverRaidFramesCdCounts
armed(counts, "ForeverRaidFramesCdCounts")
local slot = _G.ForeverRaidFramesCdCount1
check(slot ~= nil, "ForeverRaidFramesCdCount1 exists")
check(slot and slot._mouse == true, "countdown icon takes the mouse")
check(slot and slot._drag == "LeftButton", "countdown icon registers LeftButton drag")
check(slot and type(slot:GetScript("OnDragStart")) == "function", "countdown icon has OnDragStart")
dragTo(counts, "CENTER", "CENTER", 12, 30)
check(F.db.flash.look.countdownPos and F.db.flash.look.countdownPos.x == 12, "countdown drag saves the place")
counts.isDragging = true
counts:SetPoint("CENTER", _G.UIParent, "CENTER", 12, 30)
F.PlaceCountdownHolder()
local _, _, _, cx, cy = counts:GetPoint()
check(cx == 12 and cy == 30, "countdown tick does not snap back while dragging")
counts.isDragging = false
F.PlaceCountdownHolder()
_, _, _, cx, cy = counts:GetPoint()
check(cx == 12 and cy == 30, "countdown keeps the saved place after drag")

-- Preview samples stay draggable.
_G.__lock = false
F.OpenAlertPreview()
armed(_G.ForeverRaidFramesCooldownFlash, "preview ForeverRaidFramesCooldownFlash")
armed(_G.ForeverRaidFramesProcAlert, "preview ForeverRaidFramesProcAlert")
armed(_G.ForeverRaidFramesCdCounts, "preview ForeverRaidFramesCdCounts")
F.CancelAlertPreview()

-- Boss emote, whisper, stacked slots, and Debuffs on me. No unlock required.
F.InitDB()
F.SetBossEmotes(true)
F.BossTestEmote()
local banner = _G.ForeverRaidFramesBossBanner
local banner2 = _G.ForeverRaidFramesBossBanner2
armed(banner, "ForeverRaidFramesBossBanner")
check(banner and banner:IsShown() == true, "boss emote banner is shown")
if banner2 then
    armed(banner2, "ForeverRaidFramesBossBanner2")
end
dragTo(banner, "CENTER", "BOTTOMLEFT", 400, 700, 400, 700)
check(F.BossDB().pos.banner ~= nil, "boss banner drag writes a saved place")
banner.isDragging = true
banner:SetPoint("CENTER", _G.UIParent, "BOTTOMLEFT", 410, 710)
F.BossShowEmote("CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia", true, 1)
local bp = banner:GetPoint()
check(bp == "CENTER", "boss emote update does not snap back while dragging")
banner.isDragging = false

F.SetBossDebuffs(true)
F.BossTestDebuffs()
local debuffs = _G.ForeverRaidFramesBossDebuffs
armed(debuffs, "ForeverRaidFramesBossDebuffs")
dragTo(debuffs, "CENTER", "BOTTOMLEFT", 200, 400, 200, 400)
check(F.BossDB().pos.debuffs ~= nil, "debuff strip drag writes a saved place")

-- Compact and edge styles also arm every slot.
F.SetBossStyle("compact")
F.BossTestEmote()
armed(_G.ForeverRaidFramesBossCompact, "ForeverRaidFramesBossCompact")
F.SetBossStyle("edge")
F.BossTestEmote()
armed(_G.ForeverRaidFramesBossEdgeBar, "ForeverRaidFramesBossEdgeBar")

-- Range indicator is always movable, even with the old lock flag set.
F.db.range = { boss = true, locked = true }
F.RangePaint({ boss = { { label = "Target", band = "in8" } } })
local range = _G.ForeverRaidFramesRangeIndicator
check(range ~= nil, "ForeverRaidFramesRangeIndicator was created")
if range then
    armed(range, "ForeverRaidFramesRangeIndicator")
    range:Show()
    dragTo(range, "CENTER", "CENTER", 8, 160)
    check(F.RangeDB().pos ~= nil, "range indicator drag saves the place")
    range.isDragging = true
    range:SetPoint("CENTER", _G.UIParent, "CENTER", 8, 160)
    F.RangeApply()
    local _, _, _, rx, ry = range:GetPoint()
    check(rx == 8 and ry == 160, "range tick does not snap back while dragging")
    range.isDragging = false
end

-- Reset look / reset places still work.
F.ResetAlertLook()
check(F.SavedAlertLook("flash").x == 0 and F.SavedAlertLook("flash").y == 140, "Reset look puts the flash back")
check(F.SavedAlertLook("proc").y == 250, "Reset look puts the proc back")
check(F.db.flash.look.countdownPos == nil, "Reset look clears the countdown place")
F.RangeResetPlace()
check(F.RangeDB().pos == nil, "range Reset place clears the saved place")
F.ResetBossAlert()
check(F.BossDB().pos.banner.fx == 0.5, "boss Reset puts the banner back")

-- Positions survive a reload from SavedVariables.
F.ShowFlash("Holy Shock", 135928)
flash = _G.ForeverRaidFramesCooldownFlash
dragTo(flash, "CENTER", "CENTER", 55, 95)
F.TestProcPopup()
proc = _G.ForeverRaidFramesProcAlert
dragTo(proc, "CENTER", "CENTER", -15, 210)
F.ShowTestCountdown()
counts = _G.ForeverRaidFramesCdCounts
dragTo(counts, "CENTER", "CENTER", 18, 36)
local savedDB = _G.ForeverRaidFramesDB
F.db = nil
_G.ForeverRaidFramesDB = savedDB
F.InitDB()
check(F.SavedAlertLook("flash").x == 55 and F.SavedAlertLook("flash").y == 95, "flash place survives reload")
check(F.SavedAlertLook("proc").x == -15 and F.SavedAlertLook("proc").y == 210, "proc place survives reload")
check(F.db.flash.look.countdownPos and F.db.flash.look.countdownPos.x == 18, "countdown place survives reload")

-- Hide while dragging must stop the move and clear isDragging.
local function startDrag(frame)
    frame:GetScript("OnDragStart")(frame)
    check(frame.isDragging == true, (frame._name or "?") .. " is dragging before hide")
    check(frame._moving == true, (frame._name or "?") .. " is moving before hide")
end

_G.__lock = true
F.ShowFlash("Holy Shock", 135928)
flash = _G.ForeverRaidFramesCooldownFlash
flash:SetPoint("CENTER", _G.UIParent, "CENTER", 70, 88)
startDrag(flash)
F.StopCooldownFlash()
check(flash.isDragging ~= true, "flash hide mid-drag clears isDragging")
check(flash._moving ~= true, "flash hide mid-drag calls StopMovingOrSizing")
check(F.SavedAlertLook("flash").x == 70 and F.SavedAlertLook("flash").y == 88, "flash hide mid-drag saves the place")
F.ShowFlash("Holy Shock", 135928)
check(flash.isDragging ~= true, "next flash show is not stuck dragging")
local _, _, _, sfx, sfy = flash:GetPoint()
check(sfx == 70 and sfy == 88, "next flash show uses the saved place")

F.TestProcPopup()
proc = _G.ForeverRaidFramesProcAlert
proc:SetPoint("CENTER", _G.UIParent, "CENTER", -33, 177)
startDrag(proc)
F.StopProcAlerts()
check(proc.isDragging ~= true, "proc hide mid-drag clears isDragging")
check(proc._moving ~= true, "proc hide mid-drag calls StopMovingOrSizing")
check(F.SavedAlertLook("proc").x == -33 and F.SavedAlertLook("proc").y == 177, "proc hide mid-drag saves the place")
F.TestProcPopup()
check(proc.isDragging ~= true, "next proc show is not stuck dragging")

F.ShowTestCountdown()
counts = _G.ForeverRaidFramesCdCounts
slot = _G.ForeverRaidFramesCdCount1
counts:SetPoint("CENTER", _G.UIParent, "CENTER", 21, 44)
slot:GetScript("OnDragStart")(slot)
check(counts.isDragging == true, "countdown slot drag marks the holder dragging")
F.HideAllCountdowns()
check(counts.isDragging ~= true, "countdown hide mid-drag clears isDragging")
check(counts._moving ~= true, "countdown hide mid-drag calls StopMovingOrSizing")
check(F.db.flash.look.countdownPos and F.db.flash.look.countdownPos.x == 21, "countdown hide mid-drag saves the place")
F.ShowTestCountdown()
check(counts.isDragging ~= true, "next countdown show is not stuck dragging")

F.ShowTestCountdown()
counts:SetPoint("CENTER", _G.UIParent, "CENTER", 25, 48)
counts:GetScript("OnDragStart")(counts)
F.HideSpellCountdown("__test")
check(counts.isDragging ~= true, "empty countdown relayout clears isDragging")
check(counts._moving ~= true, "empty countdown relayout calls StopMovingOrSizing")

-- Two icons: hiding icon 2 must not cut off a drag started by icon 1.
F.HideAllCountdowns()
F.ShowPreviewCountdowns()
counts = _G.ForeverRaidFramesCdCounts
local icon1 = _G.ForeverRaidFramesCdCount1
local icon2 = _G.ForeverRaidFramesCdCount2
check(icon1 and icon1:IsShown() == true, "preview countdown icon 1 is shown")
check(icon2 and icon2:IsShown() == true, "preview countdown icon 2 is shown")
icon1:GetScript("OnDragStart")(icon1)
check(counts.isDragging == true, "dragging icon 1 marks the holder dragging")
check(counts.dragSource == icon1, "holder records icon 1 as the drag source")
check(counts._moving == true, "dragging icon 1 starts moving the holder")
F.HideSpellCountdown("__preview2")
check(icon2:IsShown() ~= true, "icon 2 hides when its countdown ends")
check(icon1:IsShown() == true, "icon 1 stays shown after icon 2 hides")
check(counts:IsShown() == true, "holder stays shown after icon 2 hides")
check(counts.isDragging == true, "hiding icon 2 does not cut off icon 1 drag")
check(counts._moving == true, "holder keeps moving after icon 2 hides")
check(counts.dragSource == icon1, "drag source stays icon 1 after icon 2 hides")
icon1:Hide()
check(counts.isDragging ~= true, "hiding icon 1 finishes the holder drag")
check(counts._moving ~= true, "hiding icon 1 calls StopMovingOrSizing")
check(counts.dragSource == nil, "hiding icon 1 clears the drag source")

F.ShowPreviewCountdowns()
counts = _G.ForeverRaidFramesCdCounts
icon1 = _G.ForeverRaidFramesCdCount1
icon1:GetScript("OnDragStart")(icon1)
check(counts.isDragging == true, "second two-icon drag is active")
F.HideAllCountdowns()
check(counts.isDragging ~= true, "hiding the holder finishes the drag")
check(counts._moving ~= true, "hiding the holder calls StopMovingOrSizing")
check(counts.dragSource == nil, "hiding the holder clears the drag source")

F.SetBossEmotes(true)
F.BossTestEmote()
banner = _G.ForeverRaidFramesBossBanner
banner:SetPoint("CENTER", _G.UIParent, "BOTTOMLEFT", 420, 720)
banner._cx, banner._cy = 420, 720
startDrag(banner)
F.BossHideAll()
check(banner.isDragging ~= true, "boss alert hide mid-drag clears isDragging")
check(banner._moving ~= true, "boss alert hide mid-drag calls StopMovingOrSizing")

F.SetBossDebuffs(true)
F.BossTestDebuffs()
debuffs = _G.ForeverRaidFramesBossDebuffs
debuffs._cx, debuffs._cy = 210, 410
startDrag(debuffs)
F.ResetBossAlert()
check(debuffs.isDragging ~= true, "debuff strip hide mid-drag clears isDragging")
check(debuffs._moving ~= true, "debuff strip hide mid-drag calls StopMovingOrSizing")

F.RangePaint({ boss = { { label = "Target", band = "in8" } } })
range = _G.ForeverRaidFramesRangeIndicator
range:SetPoint("CENTER", _G.UIParent, "CENTER", 9, 161)
startDrag(range)
F.RangePaint({})
check(range.isDragging ~= true, "range empty paint hide mid-drag clears isDragging")
check(range._moving ~= true, "range empty paint hide mid-drag calls StopMovingOrSizing")
check(F.RangeDB().pos and F.RangeDB().pos.x == 9, "range hide mid-drag saves the place")
F.RangePaint({ boss = { { label = "Target", band = "in8" } } })
check(range.isDragging ~= true, "next range show is not stuck dragging")
startDrag(range)
F.RangeApply()
-- RangeApply with boss on but no units stops the ticker and hides.
if range:IsShown() ~= true then
    check(range.isDragging ~= true, "range stop hide mid-drag clears isDragging")
    check(range._moving ~= true, "range stop hide mid-drag calls StopMovingOrSizing")
end

-- M1: preview Reset look clears countdownPos; Save keeps it cleared.
_G.__lock = false
F.HideAllCountdowns()
F.OpenAlertPreview()
counts = _G.ForeverRaidFramesCdCounts
counts:SetPoint("CENTER", _G.UIParent, "CENTER", 31, 52)
counts:GetScript("OnDragStop")(counts)
check(F.db.flash.look.countdownPos and F.db.flash.look.countdownPos.x == 31, "preview countdown drag saves countdownPos")
F.ResetAlertLook()
check(F.db.flash.look.countdownPos == nil, "preview Reset look clears countdownPos")
F.SaveAlertPreview()
check(F.db.flash.look == nil or F.db.flash.look.countdownPos == nil, "Save after preview Reset keeps countdownPos cleared")

-- Preview drag then Cancel restores the pre-preview places.
F.ResetAlertLook()
F.ShowFlash("Holy Shock", 135928)
flash = _G.ForeverRaidFramesCooldownFlash
flash:SetPoint("CENTER", _G.UIParent, "CENTER", 44, 66)
flash:GetScript("OnDragStop")(flash)
F.ShowTestCountdown()
counts = _G.ForeverRaidFramesCdCounts
counts:SetPoint("CENTER", _G.UIParent, "CENTER", 17, 28)
counts:GetScript("OnDragStop")(counts)
local preFlashX, preFlashY = F.SavedAlertLook("flash").x, F.SavedAlertLook("flash").y
local preCountX = F.db.flash.look.countdownPos and F.db.flash.look.countdownPos.x
F.OpenAlertPreview()
flash:SetPoint("CENTER", _G.UIParent, "CENTER", 90, 10)
flash:GetScript("OnDragStop")(flash)
counts:SetPoint("CENTER", _G.UIParent, "CENTER", 77, 12)
counts:GetScript("OnDragStop")(counts)
F.CancelAlertPreview()
check(F.SavedAlertLook("flash").x == preFlashX and F.SavedAlertLook("flash").y == preFlashY, "Cancel restores the pre-preview flash place")
check(F.db.flash.look.countdownPos and F.db.flash.look.countdownPos.x == preCountX, "Cancel restores the pre-preview countdown place")

-- N4: live Reset look re-places a showing countdown row.
F.ShowTestCountdown()
counts = _G.ForeverRaidFramesCdCounts
counts:SetPoint("CENTER", _G.UIParent, "CENTER", 19, 33)
counts:GetScript("OnDragStop")(counts)
F.ResetAlertLook()
check(F.db.flash.look.countdownPos == nil, "live Reset look clears countdownPos")
local hangPoint, hangTo, hangRel = counts:GetPoint()
check(hangPoint == "TOP" and hangTo == flash and hangRel == "BOTTOM", "live Reset look re-places the showing countdown under the flash")

-- S2: live flash fade pauses while dragging.
_G.__lock = true
F.ShowFlash("Holy Shock", 135928)
flash = _G.ForeverRaidFramesCooldownFlash
local fade = flash:GetScript("OnUpdate")
check(type(fade) == "function", "live flash has a fade OnUpdate")
flash:GetScript("OnDragStart")(flash)
fade(flash, 2.0)
check(flash:IsShown() == true, "flash stays shown while dragging past the fade time")
check((flash.elapsed or 0) == 0, "flash fade does not advance while dragging")
flash:GetScript("OnDragStop")(flash)
fade(flash, 2.0)
check(flash:IsShown() ~= true, "flash fade finishes after the drag ends")

-- Boss slots 2 and 3 keep saved places through NormalizeDB and lose them on Reset.
F.SetBossEnabled(true)
F.BossTest()
local slot2 = _G.ForeverRaidFramesBossBanner2
local slot3 = _G.ForeverRaidFramesBossBanner3
check(slot2 ~= nil and slot3 ~= nil, "boss slots 2 and 3 exist")
if slot2 then
    slot2._cx, slot2._cy = 300, 500
    slot2:GetScript("OnDragStart")(slot2)
    slot2:GetScript("OnDragStop")(slot2)
end
if slot3 then
    slot3._cx, slot3._cy = 340, 460
    slot3:GetScript("OnDragStart")(slot3)
    slot3:GetScript("OnDragStop")(slot3)
end
check(F.BossDB().pos.banner2 ~= nil, "slot 2 drag saves banner2")
check(F.BossDB().pos.banner3 ~= nil, "slot 3 drag saves banner3")
local BP = _G.ForeverRaidFrames_BossPlan
local normalized = BP.NormalizeDB(F.BossDB())
check(normalized.pos.banner2 and normalized.pos.banner2.fx == F.BossDB().pos.banner2.fx, "NormalizeDB keeps slot 2 place")
check(normalized.pos.banner3 and normalized.pos.banner3.fy == F.BossDB().pos.banner3.fy, "NormalizeDB keeps slot 3 place")
F.ResetBossAlert()
check(F.BossDB().pos.banner2 == nil, "boss Reset clears slot 2 place")
check(F.BossDB().pos.banner3 == nil, "boss Reset clears slot 3 place")

-- Source scan: no protected APIs on the alert drag path.
local function scan(path, banned)
    local src = io.open(path, "r"):read("*a")
    local code = src:gsub("%-%-[^\n]*", "")
    for i = 1, #banned do
        check(code:find(banned[i], 1, true) == nil, path .. " does not call " .. banned[i])
    end
end
local banned = { "SetPropagateKeyboardInput", "SetAttribute", "SetParent", "hooksecurefunc", "SetPassThroughButtons" }
scan(ADDON .. "/Core.lua", banned)
scan(ADDON .. "/CooldownFlash.lua", banned)
scan(ADDON .. "/ProcAlert.lua", banned)
scan(ADDON .. "/BossAlert.lua", banned)
scan(ADDON .. "/Range.lua", banned)
scan(ADDON .. "/AlertLook.lua", banned)

io.write(string.format("alerts_movable_0616: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
