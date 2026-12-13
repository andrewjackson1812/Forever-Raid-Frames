-- ForeverRaidFrames 0.2.0 — size, opacity and place of the two alerts
-- (the cooldown flash and the proc popup). Saved per character in
-- flash.look = { flash = {...}, proc = {...} }.
-- "Move alerts" shows both alerts as previews you can drag; closing it (or the
-- panel) locks them again. They are plain frames on UIParent, so moving them
-- is allowed any time, in or out of combat.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

F.ALERT_KINDS = { "flash", "proc" }
F.ALERT_DEFAULTS = {
    flash = { scale = 1.0, alpha = 1.0, point = "CENTER", relPoint = "CENTER", x = 0, y = 140 },
    proc = { scale = 1.0, alpha = 1.0, point = "CENTER", relPoint = "CENTER", x = 0, y = 250 },
}
F.ALERT_LABELS = { flash = "Cooldown flash", proc = "Proc popup" }
F.ALERT_SCALE_MIN, F.ALERT_SCALE_MAX, F.ALERT_SCALE_STEP = 0.5, 2.0, 0.1
F.ALERT_ALPHA_MIN, F.ALERT_ALPHA_MAX, F.ALERT_ALPHA_STEP = 0.2, 1.0, 0.1

F.alertsUnlocked = false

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
    return F.EnsureProcFrame and F.EnsureProcFrame()
end

-- Put size and place on the frame; returns the opacity to use (0.2 .. 1).
function F.ApplyAlertLook(kind, frame)
    local t = F.AlertLook(kind)
    frame = frame or FrameFor(kind)
    if not t or not frame then
        return 1
    end
    frame:SetScale(t.scale)
    frame:ClearAllPoints()
    frame:SetPoint(t.point, UIParent, t.relPoint, t.x, t.y)
    return t.alpha
end

local function RefreshPreview(kind)
    local frame = FrameFor(kind)
    local a = F.ApplyAlertLook(kind, frame)
    if frame and (F.alertPreview or F.alertsUnlocked) then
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
    local a = F.ApplyAlertLook(kind, frame)
    if F.alertsUnlocked and frame then
        frame:SetAlpha(a)
    end
end

function F.ResetAlertLook()
    if F.alertPreview and type(F.previewDraft) == "table" then
        for _, kind in ipairs(F.ALERT_KINDS) do
            F.previewDraft[kind] = CopyLook(F.ALERT_DEFAULTS[kind], F.ALERT_DEFAULTS[kind])
            RefreshPreview(kind)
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
        local a = F.ApplyAlertLook(kind, frame)
        if F.alertsUnlocked and frame then
            frame:SetAlpha(a)
        end
    end
end

local function ReadPoint(frame)
    if not frame or not frame.GetPoint then
        return nil
    end
    local point, _, relPoint, x, y = frame:GetPoint(1)
    local p, pTag = F.Plain(point)
    local rp, rpTag = F.Plain(relPoint)
    local px, xTag = F.Plain(x)
    local py, yTag = F.Plain(y)
    if pTag == "ok" and rpTag == "ok" and xTag == "ok" and yTag == "ok"
        and type(p) == "string" and type(rp) == "string" and type(px) == "number" and type(py) == "number" then
        return p, rp, px, py
    end
    return nil
end

function F.NotePreviewDrag(kind, frame, yAdd)
    if not F.alertPreview or type(F.previewDraft) ~= "table" or type(F.previewDraft[kind]) ~= "table" then
        return false
    end
    local p, rp, px, py = ReadPoint(frame)
    if not p then
        return false
    end
    local t = F.previewDraft[kind]
    t.point, t.relPoint, t.x, t.y = p, rp, px, py + (yAdd or 0)
    RefreshPreview(kind)
    return true
end

local function SaveSpot(kind, frame)
    if F.alertPreview then
        F.NotePreviewDrag(kind, frame, 0)
        return
    end
    local p, rp, px, py = ReadPoint(frame)
    if p then
        local t = F.SavedAlertLook(kind)
        t.point, t.relPoint, t.x, t.y = p, rp, px, py
        F.Save()
        F.Log("alert", "moved " .. kind)
    end
end

-- Preview both alerts and let them be dragged; off locks and hides them.
function F.SetAlertsUnlocked(on)
    on = on and true or false
    for _, kind in ipairs(F.ALERT_KINDS) do
        local frame = FrameFor(kind)
        if frame then
            if on then
                frame:SetScript("OnUpdate", nil)
                local a = F.ApplyAlertLook(kind, frame)
                if frame.text then
                    frame.text:SetText(F.ALERT_LABELS[kind] .. " - drag me")
                end
                if frame.icon then
                    frame.icon:Show()
                end
                frame:SetAlpha(a)
                frame:SetMovable(true)
                frame:SetClampedToScreen(true)
                frame:EnableMouse(true)
                frame:RegisterForDrag("LeftButton")
                frame:SetScript("OnDragStart", function(self)
                    self:StartMoving()
                end)
                frame:SetScript("OnDragStop", function(self)
                    self:StopMovingOrSizing()
                    SaveSpot(kind, self)
                end)
                frame:Show()
            else
                frame:SetScript("OnDragStart", nil)
                frame:SetScript("OnDragStop", nil)
                frame:EnableMouse(false)
                frame:Hide()
            end
        end
    end
    F.alertsUnlocked = on
    if on then
        if F.HideAllCountdowns then
            F.HideAllCountdowns()
        end
    else
        F.procShown = nil
        if F.ScanProcs then
            F.ScanProcs()
        end
        if F.ScanCooldowns then
            F.ScanCooldowns(true)
        end
    end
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
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    if frame.RegisterForDrag then
        frame:RegisterForDrag("LeftButton")
    end
    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        F.NotePreviewDrag(kind, self, 0)
    end)
end

local function Disarm(frame)
    if not frame then
        return
    end
    frame:SetScript("OnDragStart", nil)
    frame:SetScript("OnDragStop", nil)
    frame:EnableMouse(false)
    HidePreviewTag(frame)
    frame:Hide()
end

function F.OpenAlertPreview()
    if F.alertPreview then
        return
    end
    F.previewDraft = {}
    for _, kind in ipairs(F.ALERT_KINDS) do
        F.previewDraft[kind] = CopyLook(F.SavedAlertLook(kind), F.ALERT_DEFAULTS[kind])
    end
    F.alertPreview = true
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
    F.alertsUnlocked = false
    F.procShown = nil
    if F.RefreshFlashPanel then
        F.RefreshFlashPanel()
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
    ClosePreviewFrames()
    return true
end

function F.CancelAlertPreview()
    if not F.alertPreview then
        return false
    end
    ClosePreviewFrames()
    for _, kind in ipairs(F.ALERT_KINDS) do
        local frame = FrameFor(kind)
        if frame then
            F.ApplyAlertLook(kind, frame)
            frame:Hide()
        end
    end
    return true
end
