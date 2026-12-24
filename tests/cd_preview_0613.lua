-- ForeverRaidFrames 0.6.14: preview, move, size and opacity before save. Lua 5.1.
-- Run: lua5.1 tests/cd_preview_0613.lua

local ROOT = arg[0]:match("^(.*)/tests/cd_preview_0613%.lua$") or "."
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
            elseif key == "GetScale" then
                return self._scale
            elseif key == "SetAlpha" then
                self._alpha = a
            elseif key == "GetAlpha" then
                return self._alpha
            elseif key == "CreateTexture" or key == "CreateFontString" then
                return widget()
            elseif key == "RegisterEvent" or key == "UnregisterEvent" then
                self._events[a] = key == "RegisterEvent" and true or nil
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "SetTexture" then
                self._texture = a
            elseif key == "EnableMouse" then
                self._mouse = a ~= false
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
_G.SlashCmdList = {}
_G.__chat = {}
function _G.print(msg)
    _G.__chat[#_G.__chat + 1] = tostring(msg)
end
function _G.UnitClass()
    return "Paladin", "PALADIN"
end
function _G.IsInGroup()
    return false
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
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua",
    "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua", "IconMenu.lua",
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

F.InitDB()
F.started = true
F.db.shown = false
F.SetFlashEnabled(false)
_G.__lock = false
check(F.IsOn() == false, "frames are hidden")
check(F.InGroup() == false, "preview test is solo")
check(F.db.flash.enabled == false, "master switch is off")

local panelIssues = L.FlashPanelIssues(13, 1)
check(#panelIssues == 0, "flash panel layout is clean, got " .. tostring(#panelIssues))
check(#BP.LayoutIssues() == 0, "boss layout stays clean")

F.OpenAlertPreview()
check(F.alertPreview == true, "preview is open")
local flash = _G.ForeverRaidFramesCooldownFlash
local proc = _G.ForeverRaidFramesProcAlert
local counts = _G.ForeverRaidFramesCdCounts
check(flash and flash:IsShown() == true, "sample ready flash is shown")
check(flash.text:GetText() == "Holy Shock ready", "sample flash reads Holy Shock ready")
check(flash.previewTag and flash.previewTag:GetText() == "Preview: drag to move", "flash says drag to move")
check(proc and proc:IsShown() == true, "sample proc is shown")
check(proc.text:GetText() == "Infusion of Light", "sample proc name")
check(proc.previewTag and proc.previewTag:GetText() == "Preview: drag to move", "proc says drag to move")
check(counts and counts:IsShown() == true, "sample countdowns are shown")
check(counts.previewTag and counts.previewTag:GetText() == "Preview: drag to move", "countdown row says drag to move")
check(counts:GetScript("OnUpdate") == nil, "the preview does not run the countdown ticker")
local anchorPoint, anchorFrame, anchorRel, anchorX, anchorY = counts:GetPoint()
check(anchorPoint == "TOP" and anchorFrame == flash and anchorRel == "BOTTOM", "the countdown hangs under the ready flash")
check(anchorX == 0 and anchorY == -6, "the countdown gap is 6, got " .. tostring(anchorX) .. "," .. tostring(anchorY))
F.ShowFlash("Exorcism", nil)
check(flash.text:GetText() == "Holy Shock ready" and flash:IsShown() == true, "a ready flash during preview leaves the sample up")
F.TestProcPopup()
check(proc.text:GetText() == "Infusion of Light" and proc:IsShown() == true, "a proc during preview leaves the sample up")
check(_G.ForeverRaidFramesCdCount1.text:GetText() == "6", "Holy Shock sample reads 6")
check(_G.ForeverRaidFramesCdCount2.text:GetText() == "45", "Divine Favor sample reads 45")
check(F.db.flash.look == nil or F.db.flash.look.flash == nil or F.db.flash.look.flash.scale == 1, "opening preview does not change the saved size")

local savedScale = F.SavedAlertLook("flash").scale
local savedAlpha = F.SavedAlertLook("flash").alpha
local savedX = F.SavedAlertLook("flash").x
F.StepAlertLook("flash", "scale", 1)
check(flash:GetScale() == savedScale + 0.1, "size change updates the mock")
check(F.SavedAlertLook("flash").scale == savedScale, "size change is not saved yet")
F.StepAlertLook("flash", "alpha", -1)
check(math.abs((flash:GetAlpha() or 0) - (savedAlpha - 0.1)) < 0.001, "opacity change updates the mock")
check(F.SavedAlertLook("flash").alpha == savedAlpha, "opacity change is not saved yet")

flash:SetPoint("CENTER", _G.UIParent, "CENTER", 30, 90)
flash:GetScript("OnDragStop")(flash)
check(F.previewDraft.flash.x == 30 and F.previewDraft.flash.y == 90, "drag updates the draft")
check(F.SavedAlertLook("flash").x == 30 and F.SavedAlertLook("flash").y == 90, "drag saves the place at once")

F.CancelAlertPreview()
check(F.alertPreview ~= true, "cancel closes the preview")
check(F.SavedAlertLook("flash").scale == savedScale, "cancel restores the saved size")
check(F.SavedAlertLook("flash").x == savedX, "cancel restores the saved place")
check(flash:IsShown() ~= true, "cancel hides the mock")

F.OpenAlertPreview()
F.StepAlertLook("proc", "scale", 2)
F.SaveAlertPreview()
check(F.alertPreview ~= true, "save closes the preview")
check(F.db.flash.look.proc.scale == 1.2, "save writes the proc size")
local again = F.EnsureProcFrame()
F.ApplyAlertLook("proc", again)
check(again:GetScale() == 1.2, "a real proc uses the saved size")

local keep = F.db.flash.look.flash.scale
F.OpenAlertPreview()
F.StepAlertLook("flash", "scale", 1)
local watch = _G.ForeverRaidFramesAlertPreviewWatch
check(type(watch:GetScript("OnEvent")) == "function", "preview watches for combat")
local ok, err = pcall(watch:GetScript("OnEvent"), watch, "PLAYER_REGEN_DISABLED")
check(ok == true, "combat start does not error, " .. tostring(err))
check(F.alertPreview ~= true, "combat start closes the preview")
check(F.SavedAlertLook("flash").scale == keep, "combat start keeps the last save")

-- /frf flash preview still works, and /frf alerts move opens the same preview
F.CancelAlertPreview()
_G.__lock = false
_G.SlashCmdList.FOREVERRAIDFRAMES("flash preview")
check(F.alertPreview == true, "slash flash preview opens the mock")
local panel = _G.ForeverRaidFramesFlashPanel
check(panel and panel:IsShown() == true, "slash preview opens the flash panel")
F.CancelAlertPreview()
F.AlertsCommand("move")
check(F.alertPreview == true, "the old move command opens the preview")
check(panel:IsShown() == true, "the move command opens the flash panel")
F.CancelAlertPreview()
F.ToggleIconMenu()
local menu = F.iconMenu
local moveRow
for i = 1, #(menu.rows or {}) do
    if menu.rows[i]._key == "move" then
        moveRow = menu.rows[i]
    end
end
check(moveRow ~= nil, "the icon menu has Preview and move")
moveRow:GetScript("OnClick")(moveRow)
check(F.alertPreview == true, "the icon menu opens the preview")
check(panel:IsShown() == true, "the icon menu opens the flash panel")
F.CancelAlertPreview()
F.flashCount = 0
F.AlertsCommand("test")
check((F.flashCount or 0) >= 1, "the old test command still shows a sample")
check(F.CountdownShown("__test") == true, "the old test command shows a sample countdown")

F.CancelAlertPreview()
_G.__lock = true
_G.__chat = {}
check(F.OpenFlashPanel("preview") == false, "the panel refuses preview in combat")
check(F.alertPreview ~= true, "preview stays closed in combat")
check(_G.__chat[#_G.__chat] == "Forever Raid Frames: Preview and move works out of combat.", "combat chat, got " .. tostring(_G.__chat[#_G.__chat]))
_G.SlashCmdList.FOREVERRAIDFRAMES("flash preview")
check(F.alertPreview ~= true, "slash preview is refused in combat")
F.AlertsCommand("move")
check(F.alertPreview ~= true, "the move command is refused in combat")
F.ToggleIconMenu()
moveRow:GetScript("OnClick")(moveRow)
check(F.alertPreview ~= true, "the icon menu is refused in combat")

io.write(string.format("cd_preview_0613: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
