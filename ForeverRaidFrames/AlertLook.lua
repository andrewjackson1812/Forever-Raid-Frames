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

-- The saved look for one alert, repaired if anything in it is broken.
function F.AlertLook(kind)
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
    t.scale = Clamp(t.scale, F.ALERT_SCALE_MIN, F.ALERT_SCALE_MAX) or def.scale
    t.alpha = Clamp(t.alpha, F.ALERT_ALPHA_MIN, F.ALERT_ALPHA_MAX) or def.alpha
    if type(t.point) ~= "string" or type(t.relPoint) ~= "string" or type(t.x) ~= "number" or type(t.y) ~= "number" then
        t.point, t.relPoint, t.x, t.y = def.point, def.relPoint, def.x, def.y
    end
    return t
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
    F.Save()
    local frame = FrameFor(kind)
    local a = F.ApplyAlertLook(kind, frame)
    if F.alertsUnlocked and frame then
        frame:SetAlpha(a)
    end
end

function F.ResetAlertLook()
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

local function SaveSpot(kind, frame)
    local point, _, relPoint, x, y = frame:GetPoint(1)
    local p, pTag = F.Plain(point)
    local rp, rpTag = F.Plain(relPoint)
    local px, xTag = F.Plain(x)
    local py, yTag = F.Plain(y)
    if pTag == "ok" and rpTag == "ok" and xTag == "ok" and yTag == "ok"
        and type(p) == "string" and type(rp) == "string" and type(px) == "number" and type(py) == "number" then
        local t = F.AlertLook(kind)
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
    if not on then
        F.procShown = nil
        if F.ScanProcs then
            F.ScanProcs()
        end
    end
end
