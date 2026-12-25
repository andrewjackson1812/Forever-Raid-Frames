-- ForeverRaidFrames 0.2.0 — size, opacity and place of the alerts
-- (the cooldown flash, the proc popup, and since 0.6.19 the On CD countdown).
-- Saved per character in flash.look = { flash = {...}, proc = {...}, countdown = {...} }.
-- 0.6.16: live alerts can be dragged at any time; the new place is saved
-- at once. "Preview and move" still shows a mock for size and opacity.
-- Cancel, closing the panel, or combat starting drops the draft. The frames
-- are plain frames on UIParent. Preview is refused while you are in combat.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

F.ALERT_KINDS = { "flash", "proc", "countdown" }
F.ALERT_DEFAULTS = {
    flash = { scale = 1.0, alpha = 1.0, point = "CENTER", relPoint = "CENTER", x = 0, y = 140 },
    proc = { scale = 1.0, alpha = 1.0, point = "CENTER", relPoint = "CENTER", x = 0, y = 250 },
    countdown = { scale = 1.0, alpha = 1.0, point = "CENTER", relPoint = "CENTER", x = 0, y = 62 },
}
F.ALERT_LABELS = { flash = "Available box", proc = "Proc popup", countdown = "On CD box" }
F.ALERT_SCALE_MIN, F.ALERT_SCALE_MAX, F.ALERT_SCALE_STEP = 0.5, 2.0, 0.1
F.ALERT_ALPHA_MIN, F.ALERT_ALPHA_MAX, F.ALERT_ALPHA_STEP = 0.2, 1.0, 0.1

local function Round1(v)
    return math.floor(v * 10 + 0.5) / 10
end

local function Clamp(v, lo, hi)
    if type(v) ~= "number" or v ~= v then
        return nil
    end
    if v < lo then
        return lo
    end
    if v > hi then
        return hi
    end
    return v
end

local function CopyLook(t, def)
    t = type(t) == "table" and t or {}
    def = def or {}
    return {
        scale = Clamp(t.scale, F.ALERT_SCALE_MIN, F.ALERT_SCALE_MAX) or def.scale or 1,
        alpha = Clamp(t.alpha, F.ALERT_ALPHA_MIN, F.ALERT_ALPHA_MAX) or def.alpha or 1,
        point = type(t.point) == "string" and t.point or def.point or "CENTER",
        relPoint = type(t.relPoint) == "string" and t.relPoint or def.relPoint or "CENTER",
        x = type(t.x) == "number" and t.x or def.x or 0,
        y = type(t.y) == "number" and t.y or def.y or 0,
    }
end

-- The saved look only. A preview edits a draft and does not write this until Save.
function F.SavedAlertLook(kind)
    local def = F.ALERT_DEFAULTS[kind]
    local fdb = F.FlashDB and F.FlashDB()
    if not def or not fdb then
        return def
    end
    if type(fdb.look) ~= "table" then
        fdb.look = {}
    end
    local t = fdb.look[kind]
    if type(t) ~= "table" then
        t = {}
        fdb.look[kind] = t
    end
    local copy = CopyLook(t, def)
    t.scale, t.alpha, t.point, t.relPoint, t.x, t.y = copy.scale, copy.alpha, copy.point, copy.relPoint, copy.x, copy.y
    return t
end

function F.AlertLook(kind)
    if F.alertPreview and type(F.previewDraft) == "table" and type(F.previewDraft[kind]) == "table" then
        return F.previewDraft[kind]
    end
    return F.SavedAlertLook(kind)
end

local function FrameFor(kind)
    if kind == "flash" then
        return F.EnsureFlashFrame and F.EnsureFlashFrame()
    end
    if kind == "countdown" then
        return F.EnsureCountdownHolder and F.EnsureCountdownHolder()
    end
    return F.EnsureProcFrame and F.EnsureProcFrame()
end

-- Preview boxes sit above the DIALOG options window so they stay clickable.
local function SetPreviewStrata(strata)
    for _, kind in ipairs(F.ALERT_KINDS) do
        local frame = FrameFor(kind)
        if frame and frame.SetFrameStrata then
            frame:SetFrameStrata(strata)
        end
    end
end

-- Put size and place on the frame; returns the opacity to use (0.2 .. 1).
-- The countdown holder keeps its own saved place (look.countdownPos), so this
-- only applies scale for that kind.
function F.ApplyAlertLook(kind, frame)
    local t = F.AlertLook(kind)
    frame = frame or FrameFor(kind)
    if not t or not frame then
        return 1
    end
    frame:SetScale(t.scale)
    if kind == "countdown" then
        if frame.SetAlpha then
            frame:SetAlpha(t.alpha)
        end
        return t.alpha
    end
    -- While the player is dragging, keep the live place. A tick must not snap it back.
    if frame.isDragging ~= true then
        frame:ClearAllPoints()
        frame:SetPoint(t.point, UIParent, t.relPoint, t.x, t.y)
    end
    return t.alpha
end

local function RefreshPreview(kind)
    if kind == "countdown" then
        if F.PlacePreviewCountdowns then
            F.PlacePreviewCountdowns()
        elseif F.PlaceCountdownHolder then
            F.PlaceCountdownHolder()
        end
        return
    end
    local frame = FrameFor(kind)
    local a = F.ApplyAlertLook(kind, frame)
    if frame and F.alertPreview then
        frame:SetAlpha(a)
        frame:Show()
    end
    if kind == "flash" and F.PlacePreviewCountdowns then
        F.PlacePreviewCountdowns()
    end
end

function F.StepAlertLook(kind, field, dir)
    local t = F.AlertLook(kind)
    if not t then
        return
    end
    if field == "scale" then
        t.scale = Round1(Clamp(t.scale + dir * F.ALERT_SCALE_STEP, F.ALERT_SCALE_MIN, F.ALERT_SCALE_MAX))
    elseif field == "alpha" then
        t.alpha = Round1(Clamp(t.alpha + dir * F.ALERT_ALPHA_STEP, F.ALERT_ALPHA_MIN, F.ALERT_ALPHA_MAX))
    end
    if F.alertPreview then
        RefreshPreview(kind)
        return
    end
    F.Save()
    local frame = FrameFor(kind)
    if frame then
        F.ApplyAlertLook(kind, frame)
    end
    if kind == "countdown" and F.PlaceCountdownHolder then
        F.PlaceCountdownHolder()
    end
    if F.RefreshOocBoxes then
        F.RefreshOocBoxes()
    end
end

function F.ResetAlertLook()
    if F.alertPreview and type(F.previewDraft) == "table" then
        for _, kind in ipairs(F.ALERT_KINDS) do
            F.previewDraft[kind] = CopyLook(F.ALERT_DEFAULTS[kind], F.ALERT_DEFAULTS[kind])
            RefreshPreview(kind)
        end
        -- M1: preview Reset look also drops the independent countdown place.
        -- Cancel still restores it from the snapshot taken when preview opened.
        local fdb = F.FlashDB and F.FlashDB()
        if fdb then
            if type(fdb.look) ~= "table" then
                fdb.look = {}
            end
            fdb.look.countdownPos = nil
        end
        if F.PlacePreviewCountdowns then
            F.PlacePreviewCountdowns()
        end
        return
    end
    local fdb = F.FlashDB and F.FlashDB()
    if fdb then
        fdb.look = {}
        F.Save()
    end
    for _, kind in ipairs(F.ALERT_KINDS) do
        local frame = FrameFor(kind)
        if frame then
            F.ApplyAlertLook(kind, frame)
        end
    end
    -- N4: a showing countdown row re-places as soon as countdownPos is cleared.
    if F.PlaceCountdownHolder then
        F.PlaceCountdownHolder()
    end
    if F.RefreshOocBoxes then
        F.RefreshOocBoxes()
    end
end

local function ReadPoint(frame)
    if F.ReadAlertPoint then
        return F.ReadAlertPoint(frame)
    end
    return nil
end

-- Write the frame's current place into the saved look (and the preview draft).
function F.SaveLiveAlertPlace(kind, frame, yAdd)
    local p, rp, px, py = ReadPoint(frame)
    if not p then
        return false
    end
    py = py + (yAdd or 0)
    local saved = F.SavedAlertLook(kind)
    if saved then
        saved.point, saved.relPoint, saved.x, saved.y = p, rp, px, py
    end
    if F.alertPreview and type(F.previewDraft) == "table" and type(F.previewDraft[kind]) == "table" then
        local t = F.previewDraft[kind]
        t.point, t.relPoint, t.x, t.y = p, rp, px, py
    end
    if F.Save then
        F.Save()
    end
    return true
end

function F.NotePreviewDrag(kind, frame, yAdd)
    if F.SaveLiveAlertPlace then
        local ok = F.SaveLiveAlertPlace(kind, frame, yAdd)
        if ok and F.alertPreview then
            RefreshPreview(kind)
        end
        return ok
    end
    return false
end

local previewOpenLook

local function SnapshotLooks()
    previewOpenLook = {}
    for _, kind in ipairs(F.ALERT_KINDS) do
        previewOpenLook[kind] = CopyLook(F.SavedAlertLook(kind), F.ALERT_DEFAULTS[kind])
    end
    local fdb = F.FlashDB and F.FlashDB()
    if fdb and type(fdb.look) == "table" and type(fdb.look.countdownPos) == "table" then
        local c = fdb.look.countdownPos
        previewOpenLook.countdownPos = {
            point = c.point, relPoint = c.relPoint, x = c.x, y = c.y,
        }
    else
        previewOpenLook.countdownPos = false
    end
end

local function RestoreLooks()
    if type(previewOpenLook) ~= "table" then
        return
    end
    local fdb = F.FlashDB and F.FlashDB()
    if fdb then
        fdb.look = type(fdb.look) == "table" and fdb.look or {}
        for _, kind in ipairs(F.ALERT_KINDS) do
            fdb.look[kind] = CopyLook(previewOpenLook[kind], F.ALERT_DEFAULTS[kind])
        end
        if previewOpenLook.countdownPos == false then
            fdb.look.countdownPos = nil
        elseif type(previewOpenLook.countdownPos) == "table" then
            fdb.look.countdownPos = {
                point = previewOpenLook.countdownPos.point,
                relPoint = previewOpenLook.countdownPos.relPoint,
                x = previewOpenLook.countdownPos.x,
                y = previewOpenLook.countdownPos.y,
            }
        end
        if F.Save then
            F.Save()
        end
    end
    previewOpenLook = nil
end

local previewWatch = CreateFrame("Frame", "ForeverRaidFramesAlertPreviewWatch", UIParent)
previewWatch:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" and F.alertPreview then
        -- A fight uses the last saved look. Unsaved preview edits are dropped.
        F.CancelAlertPreview()
    end
end)

local function PreviewTag(frame)
    if not frame then
        return
    end
    if not frame.previewTag then
        local fs = frame:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontHighlightSmall or GameFontNormal)
        fs:SetPoint("BOTTOM", frame, "TOP", 0, 6)
        frame.previewTag = fs
    end
    frame.previewTag:SetText("Preview: drag to move")
    frame.previewTag:Show()
end

local function HidePreviewTag(frame)
    if frame and frame.previewTag then
        frame.previewTag:Hide()
    end
end

local function ArmDrag(kind, frame)
    if F.ArmAlertDrag then
        F.ArmAlertDrag(frame, function(self)
            F.SaveLiveAlertPlace(kind, self, 0)
        end)
        return
    end
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    if frame.RegisterForDrag then
        frame:RegisterForDrag("LeftButton")
    end
    frame:SetScript("OnDragStart", function(self)
        self.isDragging = true
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.isDragging = false
        F.SaveLiveAlertPlace(kind, self, 0)
    end)
end

-- After preview, keep the frames draggable. Hide the sample and the tag.
local function Disarm(frame)
    if not frame then
        return
    end
    HidePreviewTag(frame)
    if F.FinishAlertDrag then
        F.FinishAlertDrag(frame)
    end
    frame:Hide()
end

function F.OpenAlertPreview()
    if F.FlashInCombat and F.FlashInCombat() then
        print("Forever Raid Frames: Preview and move works out of combat.")
        return
    end
    if F.alertPreview then
        return
    end
    SnapshotLooks()
    F.previewDraft = {}
    for _, kind in ipairs(F.ALERT_KINDS) do
        F.previewDraft[kind] = CopyLook(F.SavedAlertLook(kind), F.ALERT_DEFAULTS[kind])
    end
    if F.ClearAllReadyPending then
        F.ClearAllReadyPending()
    end
    F.alertPreview = true
    if F.HideOocBoxes then
        F.HideOocBoxes()
    end
    if previewWatch.RegisterEvent then
        previewWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
    end
    if F.HideLiveCountdowns then
        F.HideLiveCountdowns()
    end
    local flash = FrameFor("flash")
    local proc = FrameFor("proc")
    if flash then
        flash:SetScript("OnUpdate", nil)
        local a = F.ApplyAlertLook("flash", flash)
        if flash.text then
            flash.text:SetText("Holy Shock ready")
        end
        if flash.icon then
            flash.icon:SetTexture(135928)
            flash.icon:Show()
        end
        flash:SetAlpha(a)
        PreviewTag(flash)
        ArmDrag("flash", flash)
        flash:Show()
        if F.PreviewFlashSpellSound then
            F.PreviewFlashSpellSound("holyshock")
        end
    end
    if proc then
        proc:SetScript("OnUpdate", nil)
        local a = F.ApplyAlertLook("proc", proc)
        if proc.text then
            proc.text:SetText("Infusion of Light")
        end
        if proc.icon then
            proc.icon:SetTexture(135928)
            proc.icon:Show()
        end
        proc:SetAlpha(a)
        PreviewTag(proc)
        ArmDrag("proc", proc)
        proc:Show()
    end
    if F.ShowPreviewCountdowns then
        F.ShowPreviewCountdowns()
    end
    SetPreviewStrata("FULLSCREEN_DIALOG")
    if F.RefreshFlashPanel then
        F.RefreshFlashPanel()
    end
end

local function ClosePreviewFrames()
    if previewWatch.UnregisterEvent then
        previewWatch:UnregisterEvent("PLAYER_REGEN_DISABLED")
    end
    Disarm(FrameFor("flash"))
    Disarm(FrameFor("proc"))
    if F.HideAllCountdowns then
        F.HideAllCountdowns()
    end
    F.alertPreview = false
    F.previewDraft = nil
    F.procShown = nil
    SetPreviewStrata("HIGH")
    if F.RefreshFlashPanel then
        F.RefreshFlashPanel()
    end
    if F.RefreshOocBoxes then
        F.RefreshOocBoxes()
    end
end

function F.SaveAlertPreview()
    if not F.alertPreview or type(F.previewDraft) ~= "table" then
        return false
    end
    local fdb = F.FlashDB and F.FlashDB()
    if fdb then
        fdb.look = type(fdb.look) == "table" and fdb.look or {}
        for _, kind in ipairs(F.ALERT_KINDS) do
            fdb.look[kind] = CopyLook(F.previewDraft[kind], F.ALERT_DEFAULTS[kind])
        end
        if F.Save then
            F.Save()
        end
    end
    previewOpenLook = nil
    ClosePreviewFrames()
    return true
end

function F.CancelAlertPreview()
    if not F.alertPreview then
        return false
    end
    ClosePreviewFrames()
    RestoreLooks()
    for _, kind in ipairs(F.ALERT_KINDS) do
        local frame = FrameFor(kind)
        if frame then
            F.ApplyAlertLook(kind, frame)
            frame:Hide()
        end
    end
    if F.PlaceCountdownHolder then
        F.PlaceCountdownHolder()
    end
    if F.RefreshOocBoxes then
        F.RefreshOocBoxes()
    end
    return true
end
