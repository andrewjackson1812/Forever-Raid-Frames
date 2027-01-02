-- ForeverRaidFrames 0.8.1 — events, saved variables, slash commands, roster.
-- Unit values may be secret. Never compare, concatenate, index, or save a secret.
-- Secure button create / SetAttribute / SetPoint / Show happen only out of combat.

local ADDON_NAME = "ForeverRaidFrames"
local DB_VERSION = 9
local LOG_CAP = 80

local issecretvalue = _G.issecretvalue

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

F.VERSION = "0.8.1"
F.logOn = true
F.log = { n = 0, entries = {} }
F.pendingSecure = false
F.built = false

-- 0.6.21: config / options windows are fully opaque so stacked panels stay
-- readable. Live HUD frames keep the user's own opacity slider.
F.OPTIONS_BG = { 0.07, 0.08, 0.11, 1 }
F.OPTIONS_BORDER = { 0.58, 0.62, 0.70, 1 }
F.OPTIONS_HEADER = { 0.12, 0.14, 0.19, 1 }
F.OPTIONS_DIVIDER = { 0.72, 0.62, 0.32, 1 }
F.OPTIONS_GAP = 8

local function Num(v)
    if type(v) == "number" then
        return v
    end
    return nil
end

function F.PaintOptionsChrome(frame, titleBar)
    if not frame or type(frame.CreateTexture) ~= "function" then
        return nil
    end
    if frame._frfChrome then
        return frame._frfChrome
    end
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    if bg.SetAllPoints then
        bg:SetAllPoints()
    end
    if bg.SetColorTexture then
        bg:SetColorTexture(F.OPTIONS_BG[1], F.OPTIONS_BG[2], F.OPTIONS_BG[3], 1)
    end
    local border = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    if border.SetPoint then
        border:SetPoint("TOPLEFT", frame, "TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 1, -1)
    end
    if border.SetColorTexture then
        border:SetColorTexture(F.OPTIONS_BORDER[1], F.OPTIONS_BORDER[2], F.OPTIONS_BORDER[3], 1)
    end
    local header, divider
    if titleBar and type(titleBar.CreateTexture) == "function" then
        header = titleBar._frfHeader
        if not header then
            header = titleBar:CreateTexture(nil, "BACKGROUND")
            if header.SetAllPoints then
                header:SetAllPoints()
            end
            if header.SetColorTexture then
                header:SetColorTexture(F.OPTIONS_HEADER[1], F.OPTIONS_HEADER[2], F.OPTIONS_HEADER[3], 1)
            end
            titleBar._frfHeader = header
        end
        divider = titleBar:CreateTexture(nil, "OVERLAY")
        if divider.SetPoint then
            divider:SetPoint("BOTTOMLEFT", titleBar, "BOTTOMLEFT", 0, 0)
            divider:SetPoint("BOTTOMRIGHT", titleBar, "BOTTOMRIGHT", 0, 0)
        end
        if divider.SetHeight then
            divider:SetHeight(1)
        end
        if divider.SetColorTexture then
            divider:SetColorTexture(F.OPTIONS_DIVIDER[1], F.OPTIONS_DIVIDER[2], F.OPTIONS_DIVIDER[3], 1)
        end
    end
    frame._frfBg = bg
    frame._frfBorder = border
    frame._frfChrome = { bg = bg, border = border, header = header, divider = divider }
    return frame._frfChrome
end

function F.ArmOptionsWindow(frame, opts)
    if not frame then
        return
    end
    opts = opts or {}
    local strata = opts.strata or "DIALOG"
    frame._frfStrata = strata
    if frame.SetFrameStrata then
        frame:SetFrameStrata(strata)
    end
    if frame.SetToplevel then
        frame:SetToplevel(true)
    end
    frame._frfToplevel = true
    if frame.HookScript and frame._frfClickRaise ~= true then
        frame._frfClickRaise = true
        pcall(frame.HookScript, frame, "OnMouseDown", function(self)
            if self and self.Raise then
                self:Raise()
            end
        end)
    end
end

function F.RaiseOptionsWindow(frame)
    if not frame then
        return
    end
    if frame.SetFrameStrata then
        frame:SetFrameStrata(frame._frfStrata or "DIALOG")
    end
    if frame.Raise then
        frame:Raise()
    end
end

function F.MarkOptionsMoved(frame)
    if frame then
        frame._frfUserMoved = true
    end
end

local function ScreenWidth()
    local ui = _G.UIParent
    if ui and ui.GetWidth then
        local w = Num(ui:GetWidth())
        if w and w > 200 then
            return w
        end
    end
    return 1920
end

local function FrameWidth(frame, fallback)
    if frame and frame.GetWidth then
        local w = Num(frame:GetWidth())
        if w and w > 0 then
            return w
        end
    end
    return fallback or 0
end

local function FrameLeft(frame, uiW)
    if frame and frame.GetLeft then
        local left = Num(frame:GetLeft())
        if left then
            return left
        end
    end
    local w = FrameWidth(frame, 0)
    return (uiW - w) / 2
end

local function AnyConfigSubShown()
    local frames = {
        F.pinsPanel, F.slashWindow, F.retPanel,
        _G.ForeverRaidFramesPicker,
    }
    for i = 1, #frames do
        local f = frames[i]
        if f and f.IsShown and f:IsShown() then
            return true
        end
    end
    return false
end

function F.RestoreSettingsPlace()
    local main = F.settings
    if not main or main._frfAutoShifted ~= true or main._frfUserMoved then
        return
    end
    if AnyConfigSubShown() then
        return
    end
    if main.ClearAllPoints then
        main:ClearAllPoints()
    end
    if main.SetPoint then
        main:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 0)
    end
    main._frfAutoShifted = nil
end

local function HookSubRestore(sub)
    if not sub or sub._frfRestoreHook or not sub.HookScript then
        return
    end
    sub._frfRestoreHook = true
    pcall(sub.HookScript, sub, "OnHide", function()
        if F.RestoreSettingsPlace then
            F.RestoreSettingsPlace()
        end
    end)
end

local function ShiftMainToLeft(main, left, uiW)
    local mainW = FrameWidth(main, 0)
    local x = (left + mainW / 2) - (uiW / 2)
    if main.ClearAllPoints then
        main:ClearAllPoints()
    end
    if main.SetPoint then
        main:SetPoint("CENTER", _G.UIParent, "CENTER", x, 0)
    end
    main._frfAutoShifted = true
end

-- Place a config sub-window beside the main /frf options window when that
-- window is open and the sub-window has not been dragged. If /frf is still
-- at its default place and there is no room beside it, slide /frf left so
-- the pair sits side by side. A truly narrow screen, or a dragged /frf,
-- stacks the sub-window on /frf with a slight offset and a higher frame level.
function F.PlaceConfigSubWindow(sub)
    if not sub then
        return "none"
    end
    F.RaiseOptionsWindow(sub)
    HookSubRestore(sub)
    if sub._frfUserMoved then
        return "kept"
    end
    local main = F.settings
    local mainShown = main and main.IsShown and main:IsShown()
    if not mainShown then
        return "default"
    end
    local uiW = ScreenWidth()
    local gap = F.OPTIONS_GAP or 8
    local margin = 4
    local subW = FrameWidth(sub, 0)
    local mainW = FrameWidth(main, 0)
    local mainLeft = FrameLeft(main, uiW)
    local mainRight = mainLeft + mainW
    if sub.ClearAllPoints then
        sub:ClearAllPoints()
    end
    sub._frfRaisedOnTop = nil
    if mainRight + gap + subW <= uiW - margin then
        if sub.SetPoint then
            sub:SetPoint("TOPLEFT", main, "TOPRIGHT", gap, 0)
        end
        F.RaiseOptionsWindow(sub)
        return "right"
    end
    if mainLeft - gap - subW >= margin then
        if sub.SetPoint then
            sub:SetPoint("TOPRIGHT", main, "TOPLEFT", -gap, 0)
        end
        F.RaiseOptionsWindow(sub)
        return "left"
    end
    if main._frfUserMoved ~= true then
        if mainW + gap + subW <= uiW then
            local pairLeft = math.floor((uiW - (mainW + gap + subW)) / 2)
            ShiftMainToLeft(main, pairLeft, uiW)
            if sub.SetPoint then
                sub:SetPoint("TOPLEFT", main, "TOPRIGHT", gap, 0)
            end
            F.RaiseOptionsWindow(sub)
            return "right"
        end
        if mainW <= uiW and subW <= uiW then
            local overlap = (margin + mainW) - (uiW - margin - subW)
            local minW = math.min(mainW, subW)
            if overlap < minW * 0.5 then
                ShiftMainToLeft(main, margin, uiW)
                if sub.SetPoint then
                    sub:SetPoint("TOPLEFT", main, "TOPLEFT", (uiW - margin - subW) - margin, 0)
                end
                F.RaiseOptionsWindow(sub)
                return "right"
            end
        end
    end
    if sub.SetPoint then
        sub:SetPoint("CENTER", main, "CENTER", 28, -28)
    end
    if sub.SetFrameLevel and main.GetFrameLevel then
        local base = Num(main:GetFrameLevel()) or 1
        sub:SetFrameLevel(base + 20)
    end
    F.RaiseOptionsWindow(sub)
    sub._frfRaisedOnTop = true
    return "stack"
end

local function Plain(value)
    if value == nil then
        return nil, "nil"
    end
    if issecretvalue and issecretvalue(value) then
        return nil, "secret"
    end
    return value, "ok"
end

function F.Plain(value)
    return Plain(value)
end

local function PlainNumber(value, fallback)
    local p, tag = Plain(value)
    if tag == "ok" and type(p) == "number" then
        return p
    end
    return fallback
end

local function NowSeconds()
    if type(time) ~= "function" then
        return 0
    end
    return PlainNumber(time(), 0)
end

-- Dedupe against the most recent line before allocating. A secret health tick
-- used to build a fresh table on every event even when the line did not change.
function F.Log(kind, detail)
    if F.logOn ~= true then
        return
    end
    if type(detail) ~= "string" then
        detail = ""
    end
    local log = F.log
    local last
    if log.n > 0 then
        last = log.entries[((log.n - 1) % LOG_CAP) + 1]
    end
    if last and last.kind == kind and last.detail == detail then
        last.count = (last.count or 1) + 1
        last.t = NowSeconds()
        return
    end
    log.n = log.n + 1
    log.entries[((log.n - 1) % LOG_CAP) + 1] = {
        t = NowSeconds(), kind = kind, detail = detail, count = 1,
    }
end

local function PrintLog()
    local log = F.log
    local n = log.n
    if n == 0 then
        print("Forever Raid Frames: log is empty (logging is " .. (F.logOn and "on" or "off") .. ").")
        return
    end
    local start = (n > LOG_CAP) and (n - LOG_CAP + 1) or 1
    print("Forever Raid Frames: log (" .. n .. " events, last " .. (n - start + 1) .. " shown).")
    for i = start, n do
        local e = log.entries[((i - 1) % LOG_CAP) + 1]
        if e then
            local c = (e.count and e.count > 1) and (" x" .. e.count) or ""
            print("  " .. tostring(e.kind) .. c .. "  " .. tostring(e.detail))
        end
    end
end

-- Turned off (db.shown == false) means the raid frames do nothing (0.1.6).
-- Cooldown and proc alerts have their own switch and keep running (0.6.12).
function F.IsOn()
    local db = F.db
    if type(db) == "table" and db.shown == false then
        return false
    end
    return true
end

function F.InLockdown()
    if type(InCombatLockdown) ~= "function" then
        return false
    end
    local locked = InCombatLockdown()
    local p, tag = Plain(locked)
    if tag == "secret" then
        return true
    end
    return tag == "ok" and p == true
end

-- Group size without truth-testing the return. Missing (nil) is 0.
-- A secret count is returned as nil, "secret" so the caller can skip the roster.
local function GroupMemberCount()
    if type(GetNumGroupMembers) ~= "function" then
        return 0, "ok"
    end
    local n = GetNumGroupMembers()
    local p, tag = Plain(n)
    if tag == "nil" then
        return 0, "ok"
    end
    return p, tag
end

-- Private tooltip. Secure buttons must not drive the global GameTooltip:
-- that taints Blizzard tooltips in combat. This frame is ours, on UIParent.
local ownTip
local TIP_MAX = 280

local function EnsureOwnTip()
    if ownTip or type(CreateFrame) ~= "function" then
        return ownTip
    end
    ownTip = CreateFrame("Frame", "ForeverRaidFramesOwnTip", UIParent)
    ownTip:SetFrameStrata("TOOLTIP")
    if ownTip.SetClampedToScreen then
        ownTip:SetClampedToScreen(true)
    end
    ownTip:EnableMouse(false)
    ownTip:Hide()
    local bg = ownTip:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.06, 0.05, 0.96)
    local function edgeLine(a, b, w, h)
        local e = ownTip:CreateTexture(nil, "BORDER")
        e:SetPoint(a)
        e:SetPoint(b)
        if w then
            e:SetWidth(w)
        end
        if h then
            e:SetHeight(h)
        end
        e:SetColorTexture(0.78, 0.70, 0.39, 1)
        return e
    end
    ownTip._edges = {
        edgeLine("TOPLEFT", "TOPRIGHT", nil, 1),
        edgeLine("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1),
        edgeLine("TOPLEFT", "BOTTOMLEFT", 1, nil),
        edgeLine("TOPRIGHT", "BOTTOMRIGHT", 1, nil),
    }
    ownTip._lines = {}
    return ownTip
end

function F.ShowOwnTip(owner, lines)
    local tip = EnsureOwnTip()
    if not tip or not owner or type(lines) ~= "table" then
        return
    end
    local fonts = tip._lines
    for i = 1, #fonts do
        fonts[i]:Hide()
    end
    local y = -8
    local width = 40
    local shown = 0
    for i = 1, #lines do
        local line = lines[i]
        local text, r, g, b
        if type(line) == "table" then
            text, r, g, b = line[1], line[2], line[3], line[4]
        else
            text = line
        end
        if type(text) ~= "string" then
            text = ""
        end
        shown = shown + 1
        local fs = fonts[shown]
        if not fs then
            fs = tip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fonts[shown] = fs
        end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", tip, "TOPLEFT", 8, y)
        if fs.SetWordWrap then
            fs:SetWordWrap(false)
        end
        if fs.SetWidth then
            fs:SetWidth(0)
        end
        fs:SetText(text)
        if fs.SetTextColor then
            local cr = (type(r) == "number") and r or 1
            local cg = (type(g) == "number") and g or 1
            local cb = (type(b) == "number") and b or 1
            fs:SetTextColor(cr, cg, cb, 1)
        end
        fs:Show()
        local measured = 80
        if fs.GetStringWidth then
            measured = PlainNumber(fs:GetStringWidth(), 80)
        end
        local w = measured
        local rowH = 14
        if w > TIP_MAX then
            w = TIP_MAX
            if fs.SetWordWrap then
                fs:SetWordWrap(true)
            end
            if fs.SetWidth then
                fs:SetWidth(TIP_MAX)
            end
            local rows = math.ceil(measured / TIP_MAX)
            if rows < 1 then
                rows = 1
            end
            rowH = 14 * rows
        elseif fs.SetWidth and measured > 0 then
            if fs.SetWordWrap then
                fs:SetWordWrap(false)
            end
            fs:SetWidth(measured)
        end
        if w > width then
            width = w
        end
        y = y - rowH
    end
    tip:SetSize(width + 16, -y + 8)
    tip:ClearAllPoints()
    tip:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT", 4, 4)
    tip:Show()
end

function F.HideOwnTip()
    if ownTip then
        ownTip:Hide()
    end
end

local function DefaultDB()
    return {
        version = DB_VERSION,
        frameSize = "compact",
        order = "raid",
        healthText = "percent",
        onlyDispellable = false,
        spellBar = true,
        split = false,
        groupPos = {},
        memberHide = {},
        cleanseOnly = true,
        shown = true,
        logOn = true,
        point = "TOPLEFT",
        relPoint = "TOPLEFT",
        x = 20,
        y = -200,
        minimapAngle = 5,
        -- 0.4.0 (db version 5): pinned frames, by player name.
        -- pins[name] = { hide = { [slotKey] = true } or nil, fx = 0..1, fy = 0..1 }
        -- fx, fy: the pinned frame's top-left corner as a fraction of the screen
        -- (UIParent), from the bottom-left. nil = default spot.
        pins = {},
        pinOrder = {},
        pinLock = false,
        pinScale = 1.0,
        -- 0.6.22 / 0.7.1: hide WoW Forever's Honor Status Bar 1 everywhere.
        hideBgHonorBar = false,
        -- 0.7.0: last options tab. Unknown or wrong type becomes "home".
        optionsTab = "home",
    }
end

function F.DefaultDB()
    return DefaultDB()
end

local function ApplyDefaults(db)
    local d = DefaultDB()
    if type(db) ~= "table" then
        db = {}
    end
    if db.frameSize ~= "compact" and db.frameSize ~= "normal" then
        db.frameSize = d.frameSize
    end
    if db.healthText ~= "percent" and db.healthText ~= "deficit" then
        db.healthText = d.healthText
    end
    if db.order ~= "raid" and db.order ~= "class" then
        db.order = d.order
    end
    if db.onlyDispellable ~= true then
        db.onlyDispellable = false
    end
    if db.spellBar ~= false then
        db.spellBar = true
    end
    if db.split ~= true then
        db.split = false
    end
    if type(db.groupPos) ~= "table" then
        db.groupPos = {}
    end
    for k, v in pairs(db.groupPos) do
        if type(k) ~= "string" or type(v) ~= "table" or type(v.point) ~= "string" or type(v.relPoint) ~= "string"
            or type(v.x) ~= "number" or type(v.y) ~= "number" then
            db.groupPos[k] = nil
        end
    end
    -- 0.3.0: per-player hidden spell buttons { [name] = { [slotKey] = true } }
    -- and the Cleanse-only rule (default on). Bad entries are dropped.
    if db.cleanseOnly ~= false then
        db.cleanseOnly = true
    end
    if type(db.memberHide) ~= "table" then
        db.memberHide = {}
    end
    for k, v in pairs(db.memberHide) do
        if type(k) ~= "string" or type(v) ~= "table" then
            db.memberHide[k] = nil
        else
            for key, flag in pairs(v) do
                if type(key) ~= "string" or flag ~= true then
                    v[key] = nil
                end
            end
            if next(v) == nil then
                db.memberHide[k] = nil
            end
        end
    end
    if db.shown ~= false then
        db.shown = true
    end
    if db.logOn ~= false then
        db.logOn = true
    end
    if type(db.point) ~= "string" then
        db.point = d.point
    end
    if type(db.relPoint) ~= "string" then
        db.relPoint = d.relPoint
    end
    if type(db.x) ~= "number" then
        db.x = d.x
    end
    if type(db.y) ~= "number" then
        db.y = d.y
    end
    if type(db.minimapAngle) ~= "number" then
        db.minimapAngle = d.minimapAngle
    end
    -- 0.4.0 (db version 4 -> 5): pinned frames. Every older key above is kept
    -- as it was; only the new keys are added. Bad pin entries are dropped.
    local from = (type(db.version) == "number") and db.version or 0
    if from < DB_VERSION then
        F.migratedFrom = from
    end
    -- 0.5.0 (db version 5 -> 6): the Ret rotation helper's own table, db.ret
    -- (on = false by default). Every older key is kept as it was.
    local RP = _G.ForeverRaidFrames_RetPlan
    if RP and RP.NormalizeDB then
        db.ret = RP.NormalizeDB(db.ret)
    end
    -- 0.8.0: Protection Paladin HUD table, db.prot. Saved data version stays 9.
    local PP = _G.ForeverRaidFrames_ProtPlan
    if PP and PP.NormalizeDB then
        db.prot = PP.NormalizeDB(db.prot)
    end
    -- 0.5.0: Pinned only (hide the full raid, keep the pinned frames). Added
    -- off by default; every older key is kept as it was.
    if db.pinnedOnly ~= true then
        db.pinnedOnly = false
    end
    -- 0.6.0 (db version 6 -> 7): the boss cast flash's own table, db.bossAlert
    -- (enabled = false and announce = "off" by default). Every older key is
    -- kept as it was; a saved bossAlert keeps every valid value.
    -- 0.6.1 (db version 7 -> 8): db.bossAlert gains trash, announceTrash,
    -- debuffs (all false) and debuffFilter ("raid") plus pos.debuffs; every
    -- 0.6.0 bossAlert value and every older key is kept.
    -- 0.6.2 (db version 8 -> 9): db.bossAlert gains debuffScale (the debuff
    -- strip's own size; starts at the saved flash scale). Nothing else changes.
    -- 0.6.11: db.bossAlert.emotes and db.bossAlert.announceEmotes (each false
    -- when the key is missing). Saved data version stays 9.
    -- 0.6.17: db.flash.sounds holds per-spell ready-sound keys. Missing or
    -- unknown keys become Off. Saved data version stays 9.
    -- 0.6.18: db.flash.stayUntilUsed defaults true. A saved false stays false.
    -- 0.6.19: db.flash.showBoxesOoc defaults false. db.flash.spellCd and
    -- db.flash.spellAvail split the old per-spell boolean. db.flash.look.countdown
    -- holds the On CD box size and opacity.
    local BP = _G.ForeverRaidFrames_BossPlan
    if BP and BP.NormalizeDB then
        db.bossAlert = BP.NormalizeDB(db.bossAlert)
    end
    if type(db.flash) ~= "table" then
        db.flash = {}
    end
    if F.NormalizeFlashSounds then
        F.NormalizeFlashSounds(db.flash)
    end
    if F.NormalizeFlashStay then
        F.NormalizeFlashStay(db.flash)
    elseif db.flash.stayUntilUsed ~= false then
        db.flash.stayUntilUsed = true
    end
    if F.NormalizeFlashBoxes then
        F.NormalizeFlashBoxes(db.flash)
    elseif db.flash.showBoxesOoc ~= true then
        db.flash.showBoxesOoc = false
    end
    if F.NormalizeFlashSpellPicks then
        F.NormalizeFlashSpellPicks(db.flash)
    end
    if F.SavedAlertLook then
        F.SavedAlertLook("countdown")
    end
    -- 0.8.1: mana consumable reminders. Missing keys default on / 80% / 56.
    if F.NormalizeManaRemind then
        F.NormalizeManaRemind(db)
    end
    -- 0.6.20: Raid Debuff Focus window. enabled defaults false.
    if F.NormalizeRaidDebuffs then
        F.NormalizeRaidDebuffs(db)
    else
        local RD = _G.ForeverRaidFrames_RaidDebuffData
        if RD and RD.NormalizeDB then
            db.raidDebuffs = RD.NormalizeDB(db.raidDebuffs)
        end
    end
    local L = _G.ForeverRaidFrames_Layout
    local maxPins = (L and L.MAX_PINS) or 10
    if type(db.pins) ~= "table" then
        db.pins = {}
    end
    for k, v in pairs(db.pins) do
        if type(k) ~= "string" or k == "" or type(v) ~= "table" then
            db.pins[k] = nil
        else
            if type(v.hide) ~= "table" then
                v.hide = nil
            else
                for key, flag in pairs(v.hide) do
                    if type(key) ~= "string" or flag ~= true then
                        v.hide[key] = nil
                    end
                end
                if next(v.hide) == nil then
                    v.hide = nil
                end
            end
            if type(v.fx) ~= "number" or type(v.fy) ~= "number" or v.fx < 0 or v.fx > 1 or v.fy < 0 or v.fy > 1 then
                v.fx, v.fy = nil, nil
            end
        end
    end
    if type(db.pinOrder) ~= "table" then
        db.pinOrder = {}
    end
    local order, seen = {}, {}
    for i = 1, #db.pinOrder do
        local n = db.pinOrder[i]
        if type(n) == "string" and db.pins[n] and not seen[n] and #order < maxPins then
            seen[n] = true
            order[#order + 1] = n
        end
    end
    local extra = {}
    for n in pairs(db.pins) do
        if not seen[n] then
            extra[#extra + 1] = n
        end
    end
    -- Names not in the saved order go last, A to Z (insertion sort: a few names).
    for i = 2, #extra do
        local v, j = extra[i], i - 1
        while j >= 1 and extra[j] > v do
            extra[j + 1] = extra[j]
            j = j - 1
        end
        extra[j + 1] = v
    end
    for i = 1, #extra do
        if #order < maxPins then
            seen[extra[i]] = true
            order[#order + 1] = extra[i]
        else
            db.pins[extra[i]] = nil
        end
    end
    db.pinOrder = order
    -- 0.4.0 fix (lesson 81): main window and split group places as screen
    -- fractions (top-left corner, from the bottom-left). Old saves keep their
    -- point/relPoint/x/y; the new fx/fy are added next to them. A place whose
    -- frame point is not TOPLEFT needs the frame's size, so it is converted the
    -- first time that window is laid out (PlaceSaved in Frames.lua), out of combat.
    do
        local W = UIParent and UIParent.GetWidth and Plain(UIParent:GetWidth())
        local H = UIParent and UIParent.GetHeight and Plain(UIParent:GetHeight())
        local pe = UIParent and UIParent.GetEffectiveScale and Plain(UIParent:GetEffectiveScale())
        local function frac(t)
            if not L or not L.LegacyTopLeftFractions or type(t) ~= "table" then
                return nil
            end
            if type(t.fx) == "number" and type(t.fy) == "number" then
                return t.fx, t.fy
            end
            if L.AnchorNeedsSize(t.point) then
                return nil
            end
            return L.LegacyTopLeftFractions(t.point, t.relPoint, t.x, t.y, nil, nil, W, H, pe, pe)
        end
        db.mainPos = (type(db.mainPos) == "table") and db.mainPos or {}
        local fx, fy = frac({ point = db.point, relPoint = db.relPoint, x = db.x, y = db.y, fx = db.mainPos.fx, fy = db.mainPos.fy })
        db.mainPos.fx, db.mainPos.fy = fx, fy
        for _, v in pairs(db.groupPos) do
            local gx, gy = frac(v)
            v.fx, v.fy = gx, gy
        end
    end
    if db.pinLock ~= true then
        db.pinLock = false
    end
    if L and L.ClampPinScale then
        db.pinScale = L.ClampPinScale(db.pinScale)
    elseif type(db.pinScale) ~= "number" then
        db.pinScale = 1.0
    end
    -- 0.6.22: optional BG Honor bar hide. Missing or bad values stay off.
    -- Saved data version stays 9.
    if db.hideBgHonorBar ~= true then
        db.hideBgHonorBar = false
    end
    -- 0.7.0: last options tab as a string key. Unknown or wrong type: home.
    if L and L.OptionsTabOk then
        if not L.OptionsTabOk(db.optionsTab) then
            db.optionsTab = "home"
        end
    elseif db.optionsTab ~= "home" and db.optionsTab ~= "cooldowns" and db.optionsTab ~= "boss"
        and db.optionsTab ~= "debuffs" and db.optionsTab ~= "range" and db.optionsTab ~= "raid"
        and db.optionsTab ~= "prot" then
        db.optionsTab = "home"
    end
    db.version = DB_VERSION
    return db
end

function F.InitDB()
    local db = ApplyDefaults(_G.ForeverRaidFramesDB)
    _G.ForeverRaidFramesDB = db
    F.db = db
    F.logOn = db.logOn ~= false
    if F.migratedFrom then
        F.Log("migrate", "db " .. tostring(F.migratedFrom) .. " -> " .. tostring(DB_VERSION))
        F.migratedFrom = nil
    end
    return db
end

function F.Save()
    if type(F.db) == "table" then
        _G.ForeverRaidFramesDB = F.db
    end
end

-- 0.6.16: every alert frame is a plain UIParent frame and can be dragged with
-- LeftButton at any time (live, test, preview, and in combat). No Unlock step.
function F.ReadAlertPoint(frame)
    if not frame or not frame.GetPoint then
        return nil
    end
    local point, _, relPoint, x, y = frame:GetPoint(1)
    local p, pTag = Plain(point)
    local rp, rpTag = Plain(relPoint)
    local px, xTag = Plain(x)
    local py, yTag = Plain(y)
    if pTag == "ok" and rpTag == "ok" and xTag == "ok" and yTag == "ok"
        and type(p) == "string" and type(rp) == "string" and type(px) == "number" and type(py) == "number" then
        return p, rp, px, py
    end
    return nil
end

function F.ArmAlertDrag(frame, saveFn)
    if not frame then
        return
    end
    if frame.SetMovable then
        frame:SetMovable(true)
    end
    if frame.SetClampedToScreen then
        frame:SetClampedToScreen(true)
    end
    if frame.EnableMouse then
        frame:EnableMouse(true)
    end
    if frame.RegisterForDrag then
        frame:RegisterForDrag("LeftButton")
    end
    -- N3: match the boss frames; the addon saves the place itself.
    if frame.SetDontSavePosition then
        frame:SetDontSavePosition(true)
    end
    frame:SetScript("OnDragStart", function(self)
        self.isDragging = true
        if self.StartMoving then
            self:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(self)
        if self.StopMovingOrSizing then
            self:StopMovingOrSizing()
        end
        self.isDragging = false
        if type(saveFn) == "function" then
            saveFn(self)
        elseif F.Save then
            F.Save()
        end
    end)
    frame.frfSavePlace = saveFn
    frame:SetScript("OnHide", function(self)
        if F.FinishAlertDrag then
            F.FinishAlertDrag(self, self.frfSavePlace)
        end
    end)
end

-- If an alert hides mid-drag, stop the move, save the place, and clear the flag
-- so the next Show cannot stay stuck in a dragging state.
function F.FinishAlertDrag(frame, saveFn)
    if not frame then
        return
    end
    if frame.isDragging == true then
        if frame.StopMovingOrSizing then
            frame:StopMovingOrSizing()
        end
        frame.isDragging = false
        frame.dragSource = nil
        local saver = saveFn or frame.frfSavePlace
        if type(saver) == "function" then
            saver(frame)
        elseif F.Save then
            F.Save()
        end
    else
        frame.isDragging = false
        frame.dragSource = nil
    end
end

function F.SetFrameSize(size)
    local L = _G.ForeverRaidFrames_Layout
    local nextSize = L and L.NormalizeSize(size) or "compact"
    if F.db.frameSize == nextSize then
        return
    end
    F.db.frameSize = nextSize
    F.Save()
    F.Log("size", nextSize)
    if F.ApplySecure then
        F.ApplySecure()
    end
end

function F.SetOrder(order)
    local L = _G.ForeverRaidFrames_Layout
    local nextOrder = L and L.NormalizeOrder(order) or "raid"
    if F.db.order == nextOrder then
        return
    end
    F.db.order = nextOrder
    F.Save()
    F.Log("order", nextOrder)
    if F.ApplySecure then
        F.ApplySecure()
    end
end

function F.SetHealthText(mode)
    if mode ~= "percent" and mode ~= "deficit" then
        return
    end
    F.db.healthText = mode
    F.Save()
    if F.UpdateDisplays then
        F.UpdateDisplays()
    end
end

-- 0.2.0: spell buttons under each square. Layout change, so out of combat.
function F.SetSpellBar(on)
    local nextOn = on and true or false
    if F.db.spellBar == nextOn then
        return
    end
    F.db.spellBar = nextOn
    F.Save()
    F.Log("spells", nextOn and "on" or "off")
    if F.ApplySecure then
        F.ApplySecure()
    end
end

-- 0.3.0: Cleanse-only rule. In combat the other buttons only dim (SpellBar.lua).
function F.SetCleanseOnly(on)
    local nextOn = on and true or false
    if (F.db.cleanseOnly ~= false) == nextOn then
        return
    end
    F.db.cleanseOnly = nextOn
    F.Save()
    F.Log("cleanse", nextOn and "on" or "off")
    if F.ApplyAllBars then
        F.ApplyAllBars()
    end
end

-- 0.2.0: split groups into their own movable windows. Layout change, so out of combat.
function F.SetSplit(on)
    local nextOn = on and true or false
    if F.db.split == nextOn then
        return
    end
    F.db.split = nextOn
    F.Save()
    F.Log("split", nextOn and "on" or "off")
    if F.ApplySecure then
        F.ApplySecure()
    end
end

function F.SetOnlyDispellable(on)
    F.db.onlyDispellable = on and true or false
    F.Save()
    if F.UpdateDisplays then
        F.UpdateDisplays()
    end
end

-- Roster in raid/group order. No health sort.
function F.CollectUnits()
    local units = {}
    local mode = "party"
    if IsInRaid and IsInRaid() then
        mode = "raid"
        local nPlain, nTag = GroupMemberCount()
        if nTag ~= "ok" or type(nPlain) ~= "number" then
            F.Log("secret", "GetNumGroupMembers")
            return mode, units
        end
        for i = 1, nPlain do
            local name, _, subgroup, _, _, fileName = GetRaidRosterInfo(i)
            local sg, sgTag = Plain(subgroup)
            local nm, nmTag = Plain(name)
            local cf, cfTag = Plain(fileName)
            if sgTag == "secret" or nmTag == "secret" or cfTag == "secret" then
                F.Log("secret", "GetRaidRosterInfo " .. i)
            end
            if sgTag == "ok" and type(sg) == "number" then
                local classFile = nil
                if cfTag == "ok" and type(cf) == "string" and cf ~= "" then
                    classFile = cf
                end
                units[#units + 1] = {
                    unit = "raid" .. i,
                    subgroup = sg,
                    index = i,
                    name = (nmTag == "ok") and nm or nil,
                    classFile = classFile,
                }
            end
        end
    else
        -- Party fallback, including solo (just the player) so the window is never empty.
        -- (mode is already "party" from the declaration above.)
        units[#units + 1] = { unit = "player", subgroup = 1, index = 1 }
        if IsInGroup and IsInGroup() then
            local nPlain, nTag = GroupMemberCount()
            if nTag == "ok" and type(nPlain) == "number" and nPlain > 1 then
                -- GetNumGroupMembers includes the player.
                for i = 1, nPlain - 1 do
                    units[#units + 1] = { unit = "party" .. i, subgroup = 1, index = i + 1 }
                end
            end
        end
    end
    for i = 1, #units do
        local u = units[i]
        if not u.classFile and UnitClass and u.unit then
            local _, fileName = UnitClass(u.unit)
            local cf, cfTag = Plain(fileName)
            if cfTag == "ok" and type(cf) == "string" and cf ~= "" then
                u.classFile = cf
            elseif cfTag == "secret" then
                F.Log("secret", "UnitClass " .. tostring(u.unit))
            end
        end
    end
    return mode, units
end

-- 0.5.0 (R2 open item 7): off at login (db.shown == false). Build the main window,
-- its buttons, the split groups and the pinned frames once, hidden, out of combat,
-- so a Raid or Pins toggle click in combat has real frames to show. Nothing is
-- shown, no event is registered and nothing polls (F.eventsOn stays false). The
-- layout is the roster as it was at login. Out of combat only; a no-op when on.
function F.PrebuildHidden()
    if F.IsOn() or F.InLockdown() or F.prebuilt then
        return false
    end
    F.prebuilt = true
    F.prebuilding = true
    if F.LayoutFrames then
        F.LayoutFrames()
    end
    if F.LayoutPins then
        F.LayoutPins()
    end
    F.prebuilding = false
    -- LayoutFrames hides the main window when off; the pins are laid out shown
    -- and hidden here (hide only, the unit stays so the toggle can show them).
    if F.HideFrames then
        F.HideFrames()
    end
    F.Log("prebuild", "hidden at login")
    return true
end

function F.ApplySecure()
    if not F.IsOn() then
        if F.InLockdown() then
            if F.root then
                F.pendingSecure = true
            end
            return false
        end
        F.pendingSecure = false
        if F.HideFrames then
            F.HideFrames()
        end
        if F.ApplyEventState then
            F.ApplyEventState()
        end
        -- 0.6.7 (Claude's 0.6.6 review, SF1): a Raid / Pins buttons or minimap
        -- left-click change made in combat while the frames are off is applied
        -- here too (out of combat; the push touches only those buttons).
        if F.PushSecureState then
            F.PushSecureState()
        end
        return false
    end
    if F.InLockdown() then
        F.pendingSecure = true
        F.Log("lockdown", "queued secure apply")
        return false
    end
    F.pendingSecure = false
    if F.BuildFrames then
        F.BuildFrames()
    end
    if F.LayoutFrames then
        F.LayoutFrames()
    end
    -- 0.4.0: pinned frames are laid out after the main frames (they read the
    -- roster the main frames just placed).
    if F.LayoutPins then
        F.LayoutPins()
    end
    if F.UpdateDisplays then
        F.UpdateDisplays()
    end
    -- 0.5.0: hide the full raid in Pinned only, and sync the secure toggles.
    if F.AfterSecureLayout then
        F.AfterSecureLayout()
    end
    return true
end

local function HandleSlash(msg)
    local cmd = string.lower(string.trim and string.trim(msg) or (msg and msg:match("^%s*(.-)%s*$") or ""))
    if cmd == "" or cmd == "help" then
        print("Forever Raid Frames " .. F.VERSION .. " commands:")
        local L = _G.ForeverRaidFrames_Layout
        for i = 1, #((L and L.COMMANDS) or {}) do
            print("  " .. L.COMMANDS[i][1] .. "  -  " .. L.COMMANDS[i][2])
        end
        return
    end
    if cmd == "buttons" or string.sub(cmd, 1, 8) == "buttons " then
        -- Player names keep their capitals: take the name from the raw text.
        local raw = string.trim and string.trim(msg) or (msg or ""):match("^%s*(.-)%s*$")
        local who = raw:match("^%S+%s+(.+)$")
        if F.OpenMemberPicker then
            F.OpenMemberPicker(who)
        end
        return
    end
    -- 0.4.0: pinned frames. Names keep their capitals: take them from the raw text.
    if cmd == "pin" or string.sub(cmd, 1, 4) == "pin " or cmd == "unpin" or string.sub(cmd, 1, 6) == "unpin " then
        local raw = string.trim and string.trim(msg) or (msg or ""):match("^%s*(.-)%s*$")
        local who = raw:match("^%S+%s+(.+)$")
        local verb = (string.sub(cmd, 1, 3) == "pin") and "pin" or "unpin"
        if F.PinCommand then
            F.PinCommand(verb, who)
        end
        return
    end
    if cmd == "pins" or string.sub(cmd, 1, 5) == "pins " then
        local raw = string.trim and string.trim(msg) or (msg or ""):match("^%s*(.-)%s*$")
        local rest = raw:match("^%S+%s+(.+)$")
        if F.PinsCommand then
            F.PinsCommand(rest)
        end
        return
    end
    if cmd == "cleanse" or cmd == "cleanse on" or cmd == "cleanse off" then
        local on = cmd ~= "cleanse off"
        if cmd == "cleanse" then
            on = not (F.db and F.db.cleanseOnly ~= false)
        end
        F.SetCleanseOnly(on)
        if F.InLockdown() then
            print("Forever Raid Frames: in combat the other buttons only dim; they hide when combat ends.")
        end
        print("Forever Raid Frames: Cleanse only " .. (on and "on." or "off."))
        return
    end
    if cmd == "move" then
        if F.ToggleHudMove then
            F.ToggleHudMove()
        elseif F.StartHudMove then
            F.StartHudMove()
        end
        return
    end
    if cmd == "alerts move" or cmd == "alerts reset" or cmd == "alerts test" then
        if F.AlertsCommand then
            F.AlertsCommand((string.gsub(cmd, "^alerts ", "")))
        end
        return
    end
    -- 0.6.4: minimap left-click in combat (SecureToggle.lua).
    if cmd == "minimap" or string.sub(cmd, 1, 8) == "minimap " then
        if F.MinimapCommand then
            F.MinimapCommand(string.sub(cmd, 8))
        end
        return
    end
    -- 0.5.0: Pinned only (SecureToggle.lua).
    if cmd == "pinned" or string.sub(cmd, 1, 7) == "pinned " then
        if F.PinnedCommand then
            F.PinnedCommand(string.sub(cmd, 7))
        end
        return
    end
    -- 0.6.0: boss cast flash (BossAlert.lua).
    if cmd == "boss" or string.sub(cmd, 1, 5) == "boss " then
        if F.BossCommand then
            F.BossCommand((string.gsub(string.sub(cmd, 5), "^%s+", "")))
        end
        return
    end
    -- 0.5.0: Ret rotation helper (RetBar.lua).
    if cmd == "ret" or string.sub(cmd, 1, 4) == "ret " then
        if F.RetCommand then
            F.RetCommand((string.gsub(string.sub(cmd, 4), "^%s+", "")))
        end
        return
    end
    -- 0.8.0: Protection Paladin HUD (ProtHud.lua).
    if cmd == "prot" or string.sub(cmd, 1, 5) == "prot " then
        if F.ProtCommand then
            F.ProtCommand((string.gsub(string.sub(cmd, 5), "^%s+", "")))
        end
        return
    end
    if cmd == "options" or cmd == "settings" or cmd == "config" then
        if F.ToggleSettings then
            F.ToggleSettings()
        end
        return
    end
    if cmd == "on" or cmd == "show" then
        if F.ToggleWindow then
            F.ToggleWindow(true)
        end
        return
    end
    if cmd == "off" or cmd == "hide" then
        if F.ToggleWindow then
            F.ToggleWindow(false)
        end
        print("Forever Raid Frames: FRF raid frames off. Your alerts, callouts and range checks keep running.")
        return
    end
    if cmd == "toggle" then
        if F.ToggleWindow then
            F.ToggleWindow()
        end
        return
    end
    if cmd == "compact" or cmd == "normal" then
        if F.InLockdown() then
            print("Forever Raid Frames: size changes when you leave combat.")
        end
        F.SetFrameSize(cmd)
        return
    end
    if cmd == "order" or cmd == "order raid" or cmd == "raidorder" or cmd == "raid order" then
        if F.InLockdown() then
            print("Forever Raid Frames: order changes when you leave combat.")
        end
        F.SetOrder("raid")
        return
    end
    if cmd == "class" or cmd == "order class" or cmd == "byclass" or cmd == "by class" then
        if F.InLockdown() then
            print("Forever Raid Frames: order changes when you leave combat.")
        end
        F.SetOrder("class")
        return
    end
    if cmd == "spells" or cmd == "spells on" or cmd == "spells off" or cmd == "spells toggle" then
        local on = cmd ~= "spells off"
        if cmd == "spells" or cmd == "spells toggle" then
            on = not (F.db and F.db.spellBar ~= false)
        end
        if F.InLockdown() then
            print("Forever Raid Frames: spell buttons change when you leave combat.")
        end
        F.SetSpellBar(on)
        print("Forever Raid Frames: spell buttons " .. (on and "on." or "off."))
        return
    end
    if cmd == "split" or cmd == "split on" or cmd == "split off" or cmd == "split reset" then
        if F.InLockdown() then
            print("Forever Raid Frames: group windows change when you leave combat.")
        end
        if cmd == "split reset" then
            if F.ResetGroupPositions then
                F.ResetGroupPositions()
            end
            print("Forever Raid Frames: group windows moved back next to the main bar.")
            return
        end
        local on = cmd ~= "split off"
        if cmd == "split" then
            on = not (F.db and F.db.split == true)
        end
        F.SetSplit(on)
        print("Forever Raid Frames: split groups " .. (on and "on. Drag a group by its name bar." or "off."))
        return
    end
    if cmd == "flash" then
        if F.ToggleFlashPanel then
            F.ToggleFlashPanel()
        end
        return
    end
    -- 0.6.20: Raid Debuff Focus window.
    if cmd == "debuffs" or string.sub(cmd, 1, 8) == "debuffs " then
        if F.RaidDebuffCommand then
            local rest = ""
            if cmd ~= "debuffs" then
                rest = string.gsub(string.sub(cmd, 9), "^%s+", "")
            end
            F.RaidDebuffCommand(rest)
        end
        return
    end
    if cmd == "flash preview" then
        if F.OpenFlashPanel then
            F.OpenFlashPanel("preview")
        end
        return
    end
    if cmd == "flash on" or cmd == "flash off" then
        if F.SetFlashEnabled then
            F.SetFlashEnabled(cmd == "flash on")
        end
        if F.SayFlashState then
            F.SayFlashState(cmd == "flash on")
        end
        return
    end
    -- 0.6.15: range checks. "/frf range" prints every raw reading.
    if cmd == "range" or string.sub(cmd, 1, 6) == "range " then
        if F.RangeCommand then
            F.RangeCommand(string.sub(cmd, 7))
        end
        return
    end
    -- 0.6.22 / 0.7.1: hide Honor Status Bar 1 everywhere.
    if cmd == "honorbar" or cmd == "honorbar on" or cmd == "honorbar off" or cmd == "honorbar toggle" then
        local on = cmd ~= "honorbar off"
        if cmd == "honorbar" or cmd == "honorbar toggle" then
            on = not (F.HideBgHonorBarOn and F.HideBgHonorBarOn())
        end
        if F.SetHideBgHonorBar then
            F.SetHideBgHonorBar(on)
        end
        print("Forever Raid Frames: Hide PvP Honor bar " .. (on and "on." or "off."))
        return
    end
    if cmd == "talents" then
        if F.PrintTalents then
            F.PrintTalents()
        end
        return
    end
    if cmd == "log" then
        PrintLog()
        return
    end
    if cmd == "log on" then
        F.logOn = true
        if F.db then F.db.logOn = true end
        F.Save()
        print("Forever Raid Frames: log on.")
        return
    end
    if cmd == "log off" then
        F.logOn = false
        if F.db then F.db.logOn = false end
        F.Save()
        print("Forever Raid Frames: log off.")
        return
    end
    print("Forever Raid Frames: unknown command. Try /frf help.")
end

local ev = CreateFrame("Frame", "ForeverRaidFramesEventFrame")
-- Only the two load events are registered at file load. Everything else is
-- registered after PLAYER_LOGIN, and only while the addon is on.
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
F.eventFrame = ev
F.started = false

local RUNTIME_EVENTS = {
    "PLAYER_ENTERING_WORLD",
    "PLAYER_LOGOUT",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_REGEN_DISABLED",
    "GROUP_ROSTER_UPDATE",
    "RAID_ROSTER_UPDATE",
    "UNIT_HEALTH",
    "UNIT_MAXHEALTH",
    "UNIT_AURA",
    "UNIT_CONNECTION",
    "UNIT_NAME_UPDATE",
    "SPELLS_CHANGED",
    -- 0.6.12: SPELL_UPDATE_COOLDOWN lives on the cooldown alert frame.
    -- 0.4.0: pinned frames (focus label, re-place after a UI scale or screen change).
    "PLAYER_FOCUS_CHANGED",
    "UI_SCALE_CHANGED",
    "DISPLAY_SIZE_CHANGED",
}

-- On: every runtime event. Off: none, except PLAYER_REGEN_ENABLED while a
-- combat-time hide is still waiting (the secure window can only hide out of combat).
function F.ApplyEventState()
    if not F.started then
        return
    end
    if F.IsOn() then
        for i = 1, #RUNTIME_EVENTS do
            ev:RegisterEvent(RUNTIME_EVENTS[i])
        end
        F.eventsOn = true
        return
    end
    ev:UnregisterAllEvents()
    F.eventsOn = false
    -- 0.6.12: hiding the frames does not stop cooldown or proc alerts.
    if F.pendingSecure or F.secureClicked then
        ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end

ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        local loaded, tag = Plain(arg1)
        if tag == "ok" and loaded == ADDON_NAME then
            F.InitDB()
            F.Log("load", F.VERSION)
            ev:UnregisterEvent("ADDON_LOADED")
        end
        return
    end
    if not F.db then
        F.InitDB()
    end
    if event == "PLAYER_LOGIN" then
        ev:UnregisterEvent("PLAYER_LOGIN")
        F.started = true
        -- The minimap button is how the addon is turned back on, so it is
        -- created either way. It has no events and no OnUpdate unless dragged.
        if F.EnsureMinimapButton then
            F.EnsureMinimapButton()
        end
        F.ApplyEventState()
        if F.IsOn() then
            F.ApplySecure()
        elseif F.PrebuildHidden then
            F.PrebuildHidden()
        end
        -- 0.5.0: the Ret helper has its own switch and its own event frame;
        -- off (the default) registers nothing.
        if F.RetStart then
            F.RetStart()
        end
        -- 0.8.0: Prot HUD. Non-Paladins return at once and register nothing.
        if F.ProtStart then
            F.ProtStart()
        end
        -- 0.6.0: the boss cast flash has its own switch and event frame; off
        -- (the default) registers nothing. It runs with the frames off too.
        if F.BossStart then
            F.BossStart()
        end
        -- 0.6.12: cooldown and proc alerts, on their own events, even if the
        -- frames are hidden. Off (the master switch) registers nothing.
        if F.ApplyFlashEvents then
            F.ApplyFlashEvents()
        end
        -- 0.8.1: mana potion and Dark Rune reminders. Defaults on; events
        -- register only while a reminder is on.
        if F.ManaRemindStart then
            F.ManaRemindStart()
        end
        -- 0.6.15: range checks have their own switches and event frame; off
        -- (the default) creates and registers nothing.
        if F.RangeStart then
            F.RangeStart()
        end
        -- 0.6.20: Raid Debuff Focus. Off (the default) still listens when
        -- Show boxes out of combat is on, so the placeholder can appear.
        if F.RaidDebuffStart then
            F.RaidDebuffStart()
        end
        -- 0.5.0: secure toggle buttons (Pinned only / in-combat show and hide).
        -- 0.6.4: also the minimap icon's secure left-click (on by default).
        if F.SecureToggleStart then
            F.SecureToggleStart()
        end
        -- 0.6.4 (Claude 0.6.3 review): make the right-click menu and its secure
        -- Set focus button now, out of combat, never in a click in combat.
        if F.UnitMenuPrebuild then
            F.UnitMenuPrebuild()
        end
        -- 0.6.22: Honor bar hide has its own switch and event frame. Off (the
        -- default) registers nothing and never touches Blizzard status bars.
        if F.BgHonorStart then
            F.BgHonorStart()
        end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        if F.ClearAuraBlock then
            F.ClearAuraBlock()
        end
        -- 0.5.0: the secure toggle buttons may have shown or hidden frames in
        -- combat. Read the real state back into the saved flags first.
        if F.SecureCombatEnd then
            F.SecureCombatEnd()
        end
        if F.pendingSecure then
            F.ApplySecure()
        end
        if F.UnitMenuCombatEnd then
            F.UnitMenuCombatEnd()
        end
        if F.IsOn() then
            F.Log("regen", "enabled")
        else
            F.ApplyEventState()
        end
        return
    end
    if not F.IsOn() then
        -- Off: should be unreachable (events are unregistered). Do nothing.
        F.ApplyEventState()
        return
    end
    if event == "PLAYER_LOGOUT" then
        F.Save()
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if F.ClearAuraBlock then
            F.ClearAuraBlock()
        end
        F.ApplySecure()
        if F.EnsureMinimapButton then
            F.EnsureMinimapButton()
        end
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        F.Log("regen", "disabled")
        -- 0.4.0: the right-click menu's secure Set focus row is hidden as combat
        -- starts (it can't be hidden once the lockdown is on).
        -- Stop a title-bar or group-window drag before lockdown. Pins do this
        -- in UnitMenuCombatStart (StopPinDrags).
        if F.StopFrameDrags then
            F.StopFrameDrags()
        end
        if F.UnitMenuCombatStart then
            F.UnitMenuCombatStart()
        end
        return
    end
    if event == "PLAYER_FOCUS_CHANGED" then
        if F.RefreshPinLabels then
            F.RefreshPinLabels()
        end
        return
    end
    if event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        F.Log("scale", event)
        if F.PlacePins then
            F.PlacePins()
        end
        -- 0.4.0 fix (lesson 81): the main window and split groups too.
        if F.PlaceMainAndGroups then
            F.PlaceMainAndGroups()
        end
        return
    end
    if event == "SPELLS_CHANGED" then
        -- New rank, talent, or spell learned: refresh the spell buttons.
        -- Cooldown alerts hear this on their own frame.
        if F.stripShown or (F.SpellBarWanted and F.SpellBarWanted()) then
            F.ApplySecure()
        end
        return
    end
    if event == "GROUP_ROSTER_UPDATE" or event == "RAID_ROSTER_UPDATE" then
        F.Log("roster", event)
        F.ApplySecure()
        -- 0.4.0: in combat the layout waits, but a pinned frame whose unit now
        -- holds someone else is grayed out right away (looks only).
        if F.InLockdown() and F.UpdatePins then
            F.UpdatePins()
        end
        return
    end
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        -- Health only. Debuff scans stay on UNIT_AURA (a full scan per health
        -- tick is too much work in a 40-player raid).
        if F.UpdateUnit then
            F.UpdateUnit(arg1, "health")
        end
        return
    end
    if event == "UNIT_AURA" or event == "UNIT_CONNECTION" or event == "UNIT_NAME_UPDATE" then
        if F.UpdateUnit then
            F.UpdateUnit(arg1)
        end
        return
    end
end)

_G.SLASH_FOREVERRAIDFRAMES1 = "/frf"
_G.SLASH_FOREVERRAIDFRAMES2 = "/raidframes"
if type(_G.SlashCmdList) == "table" then
    _G.SlashCmdList["FOREVERRAIDFRAMES"] = HandleSlash
end
