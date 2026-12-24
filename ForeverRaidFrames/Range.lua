-- ForeverRaidFrames 0.6.16 — range checks (Tim, Dec 13, 2026: "can you do that
-- and for players as well?").
--
-- 1. Boss 8-yard indicator: for your hostile target and boss1-boss5, shows
--    whether you are inside 8 yards, with item range checks only (the same
--    items DBM calibrated on Era and Forever to +/-0.5 yd). Optional bands
--    0-8 / 8-13 / 13+. Bands, never exact yards. Item ranges count the
--    boss's size, so a big boss (Onyxia) reads as nearer than its center.
-- 2. Player 8-yard count (spread check): how many party or raid members are
--    within 8 yards, optionally marked on the raid frames. UnitDistanceSquared
--    when it answers with a plain, checked number; else the 8 yd item when
--    allowed (never on a friendly unit in combat); else unknown.
-- 3. /frf range: every raw reading, in pcall, safe in combat.
--
-- Rules: off (the default) registers no events and runs no OnUpdate (lesson
-- 82). Every API call is in pcall. Every value goes through F.Plain before it
-- is compared (secret values are never compared, printed or saved). Nothing
-- here calls CheckInteractDistance (it can raise a blocked-action popup in
-- combat on Forever) or truth-tests UnitInRange (SecretReturns). Friendly
-- unit item checks are skipped in combat (DBM: "Friendly unit checks are
-- permitted only out of combat"). All frames are our own, on UIParent; the
-- raid frame marks are textures on our own squares (Show/Hide only).

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

-- DBM-Core/DBM-RangeCheck.lua (DBM master 1f14c90d), the isClassic table:
-- "Eight shared items passed hostile discovery and friendly-player +/-0.5-yard
-- calibration on Era and Forever."
F.RANGE_ITEMS = {
    { yd = 8, id = 8149, name = "Voodoo Charm" },
    { yd = 13, id = 17626, name = "Frostwolf Muzzle" },
    { yd = 23, id = 17757, name = "Amulet of Spirits" },
    { yd = 28, id = 13289, name = "Egan's Blaster" },
    { yd = 33, id = 17202, name = "Snowball" },
    { yd = 38, id = 18904, name = "Zorbin's Ultra-Shrinker" },
    { yd = 48, id = 221316, name = "Premo's Poise-Demanding Uniform" },
    { yd = 103, id = 5418, name = "Weapon of Mass Destruction" },
}
F.RANGE_ITEM_8 = 8149
F.RANGE_ITEM_13 = 17626
F.RANGE_TICK = 0.5 -- seconds between readings while on
F.RANGE_SOUND_GAP = 3 -- seconds: no second warning sound sooner than this (Claude R1 S3)
F.RANGE_EVENT_GAP = 0.1 -- seconds: an event does not read again sooner than this (Claude R1 N3)
F.RANGE_BOX_W = 220 -- indicator width
F.RANGE_LINE_W = 210 -- text width inside the indicator; longer text is cut (Claude R1 S5)
F.RANGE_MAX_BOSS = 5
F.RANGE_DIAG_MEMBERS = 5
F.RANGE_WARN_MODES = { show = true, inside = true, outside = true }
F.RANGE_BAND_TEXT = { in8 = "0-8", ["8to13"] = "8-13", out13 = "13+", out8 = "8+" }

local function Plain(v)
    if F.Plain then
        return F.Plain(v)
    end
    if v == nil then
        return nil, "nil"
    end
    return v, "ok"
end

local function Call(fn, ...)
    if type(fn) ~= "function" then
        return false, "noapi"
    end
    return pcall(fn, ...)
end

-- A plain true (or 1). Anything else (false, nil, secret, error) is false.
local function PlainTrue(fn, ...)
    local ok, v = Call(fn, ...)
    if not ok then
        return false
    end
    local p, tag = Plain(v)
    return tag == "ok" and (p == true or p == 1)
end

-- ---------------------------------------------------------------- settings
local DEFAULTS = {
    boss = false, -- boss 8-yard indicator
    bands = false, -- also show 8-13 / 13+
    warn = "show", -- show | inside | outside
    sound = false, -- sound when a warning starts
    players = false, -- player 8-yard count
    marks = false, -- mark players within 8 on the raid frames
    locked = true,
}

function F.RangeDefaults()
    local t = {}
    for k, v in pairs(DEFAULTS) do
        t[k] = v
    end
    return t
end

function F.RangeDB()
    local db = F.db
    if type(db) ~= "table" then
        return F.RangeDefaults()
    end
    local r = db.range
    if type(r) ~= "table" then
        r = {}
        db.range = r
    end
    for _, k in ipairs({ "boss", "bands", "sound", "players", "marks" }) do
        if r[k] ~= true then
            r[k] = false
        end
    end
    if r.locked ~= false then
        r.locked = true
    end
    if type(r.warn) ~= "string" or not F.RANGE_WARN_MODES[r.warn] then
        r.warn = "show"
    end
    local pos = r.pos
    if pos ~= nil and (type(pos) ~= "table" or type(pos.point) ~= "string" or type(pos.relPoint) ~= "string"
        or type(pos.x) ~= "number" or type(pos.y) ~= "number") then
        r.pos = nil
    end
    return r
end

function F.RangeOn()
    local r = F.RangeDB()
    return r.boss == true or r.players == true
end

-- ---------------------------------------------------------------- readings
local requested = {}

local function ItemApi()
    local C = _G.C_Item
    if type(C) == "table" and type(C.IsItemInRange) == "function" then
        return C.IsItemInRange, "C_Item.IsItemInRange"
    end
    if type(_G.IsItemInRange) == "function" then
        return _G.IsItemInRange, "IsItemInRange"
    end
    return nil, "none"
end

-- Ask the client to load an item's data once per session (a nil range answer
-- can mean the item is not cached yet).
function F.RangeRequestItem(id)
    if requested[id] then
        return false
    end
    requested[id] = true
    local C = _G.C_Item
    if type(C) == "table" and type(C.RequestLoadItemDataByID) == "function" then
        pcall(C.RequestLoadItemDataByID, id)
        return true
    end
    return false
end

function F.RangeResetRequests()
    requested = {}
end

function F.RangePreloadItems()
    for i = 1, #F.RANGE_ITEMS do
        F.RangeRequestItem(F.RANGE_ITEMS[i].id)
    end
end

-- true / false / nil (unknown), plus a tag: ok, nil, secret, error, noapi, odd.
function F.RangeItemCheck(id, unit)
    local fn = ItemApi()
    if not fn then
        return nil, "noapi"
    end
    local ok, v = pcall(fn, id, unit)
    if not ok then
        return nil, "error"
    end
    local p, tag = Plain(v)
    if tag == "secret" then
        return nil, "secret"
    end
    if tag == "nil" then
        F.RangeRequestItem(id)
        return nil, "nil"
    end
    if p == true or p == 1 then
        return true, "ok"
    end
    if p == false or p == 0 then
        return false, "ok"
    end
    return nil, "odd"
end

function F.RangeExists(unit)
    return PlainTrue(_G.UnitExists, unit)
end

-- Lesson 25: UnitCanAttack takes two unit tokens. Only a plain true counts
-- as hostile; nil, secret or an error is "not known to be hostile".
function F.RangeHostile(unit)
    return PlainTrue(_G.UnitCanAttack, "player", unit)
end

function F.RangeInCombat()
    if F.InLockdown then
        return F.InLockdown()
    end
    return PlainTrue(_G.InCombatLockdown)
end

-- Item checks on a friendly (or not known hostile) unit are skipped in combat.
function F.RangeItemAllowed(unit)
    if F.RangeHostile(unit) then
        return true
    end
    return not F.RangeInCombat()
end

-- in8 / 8to13 / out13 / out8, or nil plus why (none, skipped, unknown).
function F.RangeBand(unit, wantBands)
    if not F.RangeExists(unit) then
        return nil, "none"
    end
    if not F.RangeItemAllowed(unit) then
        return nil, "skipped"
    end
    local r8 = F.RangeItemCheck(F.RANGE_ITEM_8, unit)
    if r8 == true then
        return "in8", "item"
    end
    if r8 == nil then
        return nil, "unknown"
    end
    if not wantBands then
        return "out8", "item"
    end
    local r13 = F.RangeItemCheck(F.RANGE_ITEM_13, unit)
    if r13 == true then
        return "8to13", "item"
    end
    if r13 == false then
        return "out13", "item"
    end
    return "out8", "item"
end

function F.RangeBandText(band)
    return F.RANGE_BAND_TEXT[band] or "?"
end

-- UnitDistanceSquared: distance only when the second return is a plain true
-- and the first a plain number. Returns yards squared or nil plus a tag.
function F.RangeDistanceSq(unit)
    local ok, d, checked = Call(_G.UnitDistanceSquared, unit)
    if not ok then
        return nil, (d == "noapi") and "noapi" or "error"
    end
    local pd, dTag = Plain(d)
    local pc, cTag = Plain(checked)
    if dTag == "secret" or cTag == "secret" then
        return nil, "secret"
    end
    if cTag ~= "ok" or pc ~= true then
        return nil, "unchecked"
    end
    if dTag ~= "ok" or type(pd) ~= "number" then
        return nil, "nil"
    end
    return pd, "ok"
end

-- Claude R1 S2: dead, ghost and disconnected members are left out of the player
-- count (DBM does the same). Only a plain true from UnitIsDeadOrGhost, or a
-- plain false from UnitIsConnected, leaves a member out; nil, secret or an
-- error keeps the member (it is then counted or shown as unknown as before).
local function PlainBool(fn, ...)
    local ok, v = Call(fn, ...)
    if not ok then
        return nil
    end
    local p, tag = Plain(v)
    if tag ~= "ok" then
        return nil
    end
    if p == true or p == 1 then
        return true
    end
    if p == false or p == 0 then
        return false
    end
    return nil
end

function F.RangeMemberLeftOut(unit)
    if PlainBool(_G.UnitIsDeadOrGhost, unit) == true then
        return true, "dead"
    end
    if PlainBool(_G.UnitIsConnected, unit) == false then
        return true, "offline"
    end
    return false
end

-- in / out / nil, plus the method (dist, item) or why not.
function F.RangeMemberState(unit)
    if not F.RangeExists(unit) then
        return nil, "none"
    end
    local d2 = F.RangeDistanceSq(unit)
    if d2 then
        return (d2 <= 64) and "in" or "out", "dist"
    end
    if not F.RangeItemAllowed(unit) then
        return nil, "skipped"
    end
    local r8 = F.RangeItemCheck(F.RANGE_ITEM_8, unit)
    if r8 == true then
        return "in", "item"
    end
    if r8 == false then
        return "out", "item"
    end
    return nil, "unknown"
end

-- Party or raid unit tokens, without the player.
function F.RangeGroupUnits()
    local units = {}
    if type(_G.GetNumGroupMembers) ~= "function" then
        return units
    end
    local ok, n = pcall(_G.GetNumGroupMembers)
    if not ok then
        return units
    end
    local pn, tag = Plain(n)
    if tag ~= "ok" or type(pn) ~= "number" or pn < 2 then
        return units
    end
    if pn > 40 then
        pn = 40
    end
    if PlainTrue(_G.IsInRaid) then
        -- Your own raid index (UnitInRaid is the GetRaidRosterInfo index, the
        -- N in raidN). UnitIsUnit is the fallback; it can be secret on a
        -- restricted map, and then this unit stays in the list.
        local selfIdx
        local okIdx, idx = Call(_G.UnitInRaid, "player")
        if okIdx then
            local pi, iTag = Plain(idx)
            if iTag == "ok" and type(pi) == "number" then
                selfIdx = pi
            end
        end
        for i = 1, pn do
            local u = "raid" .. i
            local isSelf
            if selfIdx then
                isSelf = (i == selfIdx)
            else
                isSelf = PlainTrue(_G.UnitIsUnit, u, "player")
            end
            if not isSelf then
                units[#units + 1] = u
            end
        end
    else
        for i = 1, math.min(pn - 1, 4) do
            units[#units + 1] = "party" .. i
        end
    end
    return units
end

-- Same rule as BossAlert's BossLike (skull level -1 or world boss), read
-- here directly so Range.lua does not depend on BossAlert's helpers.
local function TargetBossLike()
    local ok, lvl = Call(_G.UnitLevel, "target")
    if ok then
        local p, tag = Plain(lvl)
        if tag == "ok" and p == -1 then
            return true
        end
    end
    ok, lvl = Call(_G.UnitClassification, "target")
    if ok then
        local p, tag = Plain(lvl)
        if tag == "ok" and p == "worldboss" then
            return true
        end
    end
    return false
end

-- Boss units first (boss1-boss5), then your target if it is hostile and is not
-- one of them, then (0.6.15) boss-like enemy nameplates (worldboss, or skull level and elite) that are
-- none of those, so a boss you do not target (Onyxia has no boss1 unit) still
-- reads. At most F.RANGE_MAX_BOSS entries. { unit = token, label = text }.
function F.RangeBossUnits()
    local list = {}
    for i = 1, F.RANGE_MAX_BOSS do
        local u = "boss" .. i
        if F.RangeExists(u) then
            list[#list + 1] = { unit = u, label = "Boss " .. i }
        end
    end
    local targetListed = false
    if F.RangeExists("target") and F.RangeHostile("target") then
        local dup = false
        for i = 1, #list do
            if PlainTrue(_G.UnitIsUnit, "target", list[i].unit) then
                dup = true
                break
            end
        end
        targetListed = not dup
        -- Claude R2 M1: only a boss-like target goes before the boss
        -- nameplates; a trash target (an Onyxia whelp) goes after them.
        if targetListed and TargetBossLike() then
            list[#list + 1] = { unit = "target", label = "Target" }
            targetListed = false
        end
    end
    if type(F.BossPlateUnits) == "function" and #list < F.RANGE_MAX_BOSS then
        local plates = F.BossPlateUnits(true)
        for p = 1, #plates do
            if #list >= F.RANGE_MAX_BOSS then
                break
            end
            local dup = false
            for i = 1, #list do
                if PlainTrue(_G.UnitIsUnit, plates[p], list[i].unit) then
                    dup = true
                    break
                end
            end
            -- A trash target not listed yet still folds its own plate.
            if targetListed and PlainTrue(_G.UnitIsUnit, plates[p], "target") then
                dup = true
            end
            if not dup then
                -- Claude R2 S1: short label, so the main line fits in 210 px.
                list[#list + 1] = { unit = plates[p], label = "Boss plate" }
            end
        end
    end
    if targetListed and #list < F.RANGE_MAX_BOSS then
        list[#list + 1] = { unit = "target", label = "Target" }
    end
    -- Claude R1 S4: when your target is one of the boss units (boss2-boss5, or
    -- a boss nameplate), that unit goes first, so the main line and its
    -- warning follow the boss you target. A secret UnitIsUnit answer never
    -- moves anything.
    if #list > 1 and F.RangeExists("target") then
        for i = 2, #list do
            -- Your target stands for the targeted boss when it is the same
            -- unit as a listed boss, or when it is itself boss-like (skull
            -- level or world boss) and its boss unit / nameplate was folded
            -- into the "target" entry. A plain hostile trash target stays last.
            local isTargetEntry = list[i].unit == "target" and TargetBossLike()
            -- (UnitIsUnit("target", "target") is always true, so the "target"
            -- entry itself is decided only by isTargetEntry.)
            local sameBoss = list[i].unit ~= "target" and PlainTrue(_G.UnitIsUnit, "target", list[i].unit)
            if isTargetEntry or sameBoss then
                local e = table.remove(list, i)
                table.insert(list, 1, e)
                break
            end
        end
    end
    return list
end

-- Should a warning show for this band?
function F.RangeWarn(mode, band)
    if band == nil then
        return false
    end
    if mode == "inside" then
        return band == "in8"
    end
    if mode == "outside" then
        return band ~= "in8"
    end
    return false
end

-- One reading of everything that is on. Pure (no drawing).
function F.RangeRead()
    local r = F.RangeDB()
    local out = { boss = nil, players = nil }
    if r.boss then
        local list = F.RangeBossUnits()
        for i = 1, #list do
            local band, why = F.RangeBand(list[i].unit, r.bands)
            list[i].band = band
            list[i].why = why
        end
        out.boss = list
    end
    if r.players then
        local units = F.RangeGroupUnits()
        local res = { near = 0, known = 0, unknown = 0, leftOut = 0, total = #units, state = {} }
        for i = 1, #units do
            local st, how
            if F.RangeMemberLeftOut(units[i]) then
                st, how = nil, "leftout"
                res.leftOut = res.leftOut + 1
            else
                st, how = F.RangeMemberState(units[i])
            end
            res.state[units[i]] = st
            -- A left-out member (dead, ghost, offline) is neither near nor unknown.
            if how ~= "leftout" and st == "in" then
                res.near = res.near + 1
                res.known = res.known + 1
            elseif how ~= "leftout" and st == "out" then
                res.known = res.known + 1
            elseif how ~= "leftout" then
                res.unknown = res.unknown + 1
            end
        end
        -- S1: why nothing is known (raid combat hides player distances).
        res.inCombat = F.RangeInCombat()
        out.players = res
    end
    return out
end

-- ---------------------------------------------------------------- display
local indicator, evFrame
local lastWarn = false
local lastSoundAt -- GetTime of the last warning sound (Claude R1 S3)

local function Now()
    if type(_G.GetTime) ~= "function" then
        return nil
    end
    local ok, t = pcall(_G.GetTime)
    if not ok then
        return nil
    end
    local p, tag = Plain(t)
    if tag == "ok" and type(p) == "number" then
        return p
    end
    return nil
end

local function SetTextIfChanged(fs, text)
    if not fs then
        return
    end
    text = text or ""
    if fs.GetText and fs:GetText() == text then
        return
    end
    fs:SetText(text)
end

local function SavePos()
    if not indicator or not indicator.GetPoint then
        return
    end
    local ok, point, _, relPoint, x, y = pcall(indicator.GetPoint, indicator, 1)
    if not ok then
        return
    end
    local p1, t1 = Plain(point)
    local p2, t2 = Plain(relPoint)
    local px, t3 = Plain(x)
    local py, t4 = Plain(y)
    if t1 == "ok" and t2 == "ok" and t3 == "ok" and t4 == "ok" and type(p1) == "string" and type(p2) == "string"
        and type(px) == "number" and type(py) == "number" then
        F.RangeDB().pos = { point = p1, relPoint = p2, x = px, y = py }
        if F.Save then
            F.Save()
        end
    end
end

local function PlaceIndicator()
    if not indicator then
        return
    end
    if indicator.isDragging == true then
        return
    end
    local pos = F.RangeDB().pos
    indicator:ClearAllPoints()
    if pos then
        indicator:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        indicator:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
    end
end

local function EnsureIndicator()
    if indicator then
        return indicator
    end
    indicator = CreateFrame("Frame", "ForeverRaidFramesRangeIndicator", UIParent)
    indicator:SetFrameStrata("HIGH")
    indicator:SetSize(F.RANGE_BOX_W, 58)
    indicator:SetClampedToScreen(true)
    indicator:SetMovable(true)
    -- 0.6.16: the range indicator is always movable. No Unlock step.
    indicator:EnableMouse(true)
    -- PR #10 R2 N1: match the other movable alerts; the addon saves the place.
    if indicator.SetDontSavePosition then
        indicator:SetDontSavePosition(true)
    end
    local bg = indicator:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.06, 0.08, 0.55)
    indicator.bg = bg
    local warn = indicator:CreateTexture(nil, "BORDER")
    warn:SetPoint("TOPLEFT", indicator, "TOPLEFT", -3, 3)
    warn:SetPoint("BOTTOMRIGHT", indicator, "BOTTOMRIGHT", 3, -3)
    warn:SetColorTexture(0.85, 0.12, 0.10, 0.75)
    warn:Hide()
    indicator.warnGlow = warn
    local main = indicator:CreateFontString(nil, "OVERLAY")
    main:SetFontObject(GameFontNormalLarge)
    main:SetPoint("TOP", indicator, "TOP", 0, -5)
    main:SetWidth(F.RANGE_LINE_W)
    main:SetWordWrap(false)
    indicator.main = main
    local detail = indicator:CreateFontString(nil, "OVERLAY")
    detail:SetFontObject(GameFontHighlightSmall)
    detail:SetPoint("TOP", main, "BOTTOM", 0, -3)
    -- Claude R1 S5: with bands on and 3 or more units the second line is cut
    -- at the box edge instead of running past it.
    detail:SetWidth(F.RANGE_LINE_W)
    detail:SetWordWrap(false)
    indicator.detail = detail
    local players = indicator:CreateFontString(nil, "OVERLAY")
    players:SetFontObject(GameFontHighlightSmall)
    players:SetPoint("BOTTOM", indicator, "BOTTOM", 0, 5)
    players:SetWidth(F.RANGE_LINE_W)
    players:SetWordWrap(false)
    indicator.players = players
    indicator:RegisterForDrag("LeftButton")
    indicator:SetScript("OnDragStart", function(self)
        self.isDragging = true
        self:StartMoving()
    end)
    indicator:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.isDragging = false
        SavePos()
    end)
    indicator.frfSavePlace = SavePos
    indicator:SetScript("OnHide", function(self)
        if F.FinishAlertDrag then
            F.FinishAlertDrag(self, SavePos)
        end
    end)
    PlaceIndicator()
    indicator:Hide()
    F.rangeIndicator = indicator
    return indicator
end

local function PlaySoundSafe()
    local kit = (_G.SOUNDKIT and _G.SOUNDKIT.RAID_WARNING) or 8959
    if type(_G.PlaySound) == "function" then
        pcall(_G.PlaySound, kit, "Master")
    end
end

-- The text the indicator shows for a reading. Pure, for the tests.
function F.RangeTexts(reading, r)
    r = r or F.RangeDB()
    local mainText, detailText, playerText = "", "", ""
    local warn = false
    local color = { 1, 1, 1 }
    local boss = reading and reading.boss
    if boss and boss[1] then
        local p = boss[1]
        if p.band == nil then
            mainText = p.label .. ": ?"
            color = { 1, 0.82, 0.2 }
        elseif p.band == "in8" then
            mainText = p.label .. ": inside 8"
            color = { 0.35, 0.95, 0.40 }
        else
            mainText = p.label .. ": outside 8"
            color = { 0.85, 0.85, 0.85 }
        end
        if r.bands and p.band ~= nil then
            mainText = mainText .. " (" .. F.RangeBandText(p.band) .. ")"
        end
        warn = F.RangeWarn(r.warn, p.band)
        if warn then
            color = { 1, 0.25, 0.2 }
        end
        if r.bands and #boss > 1 then
            local parts = {}
            for i = 2, #boss do
                parts[#parts + 1] = boss[i].label .. " " .. F.RangeBandText(boss[i].band)
            end
            detailText = table.concat(parts, "   ")
        end
    end
    local pl = reading and reading.players
    -- Dead, ghost and disconnected members are left out (S2): a group of only
    -- those shows no player line.
    if pl and pl.total > (pl.leftOut or 0) then
        if pl.known == 0 then
            -- Claude R1 S1: say why the count is unknown in combat.
            if pl.inCombat then
                playerText = "Players within 8: ? (in combat)"
            else
                playerText = "Players within 8: ?"
            end
        else
            playerText = "Players within 8: " .. pl.near
            if pl.unknown > 0 then
                playerText = playerText .. " (" .. pl.unknown .. " ?)"
            end
        end
    end
    return mainText, detailText, playerText, warn, color
end

local function PaintMarks(state)
    local function paint(btn)
        if not btn or not btn.rangeMark then
            return
        end
        local u = btn._unit
        if state and type(u) == "string" and state[u] == "in" then
            btn.rangeMark:Show()
        else
            btn.rangeMark:Hide()
        end
    end
    local buttons = F.buttons or {}
    for i = 1, #buttons do
        paint(buttons[i])
    end
    for _, w in pairs(F.pinWins or {}) do
        if type(w) == "table" then
            paint(w.square)
        end
    end
end

function F.RangeClearMarks()
    PaintMarks(nil)
end

function F.RangePaint(reading)
    local r = F.RangeDB()
    local mainText, detailText, playerText, warn, color = F.RangeTexts(reading, r)
    if mainText == "" and playerText == "" then
        if indicator then
            if F.FinishAlertDrag then
                F.FinishAlertDrag(indicator, SavePos)
            end
            indicator:Hide()
        end
        lastWarn = false
        return false
    end
    local f = EnsureIndicator()
    f:EnableMouse(true)
    SetTextIfChanged(f.main, mainText)
    f.main:SetTextColor(color[1], color[2], color[3], 1)
    SetTextIfChanged(f.detail, detailText)
    SetTextIfChanged(f.players, playerText)
    local pl = reading and reading.players
    if pl and pl.near > 0 then
        f.players:SetTextColor(1, 0.6, 0.15, 1)
    else
        f.players:SetTextColor(0.9, 0.9, 0.9, 1)
    end
    if warn then
        f.warnGlow:Show()
        if not lastWarn and r.sound then
            -- Claude R1 S3: standing at the 8-yard edge, the reading can flip
            -- every tick; play no second sound within F.RANGE_SOUND_GAP s.
            local now = Now()
            if not (now and lastSoundAt and now >= lastSoundAt and now - lastSoundAt < F.RANGE_SOUND_GAP) then
                PlaySoundSafe()
                lastSoundAt = now
                F.rangeSoundCount = (F.rangeSoundCount or 0) + 1
            end
        end
    else
        f.warnGlow:Hide()
    end
    lastWarn = warn
    f:Show()
    return true
end

-- ---------------------------------------------------------------- running
local function StopTicker()
    if evFrame then
        evFrame:SetScript("OnUpdate", nil)
    end
    F.rangeRunning = false
    if indicator then
        if F.FinishAlertDrag then
            F.FinishAlertDrag(indicator, SavePos)
        end
        indicator:Hide()
    end
    lastWarn = false
    PaintMarks(nil)
end

function F.RangeTick()
    local ok, reading = pcall(F.RangeRead)
    if not ok then
        if F.Log then
            F.Log("range", "read error")
        end
        F.rangeErrors = (F.rangeErrors or 0) + 1
        return nil
    end
    F.rangeLast = reading
    F.rangeTicks = (F.rangeTicks or 0) + 1
    local okPaint, shown = pcall(F.RangePaint, reading)
    local r = F.RangeDB()
    if r.players and r.marks and reading.players then
        PaintMarks(reading.players.state)
    else
        PaintMarks(nil)
    end
    -- Nothing left to show (target gone, left the group): stop until an event.
    if okPaint and shown == false then
        StopTicker()
    end
    return reading
end

local acc = 0
-- Throttled: one reading per F.RANGE_TICK seconds. Returns true when it read.
function F.RangeOnUpdate(_, dt)
    acc = acc + ((type(dt) == "number") and dt or 0)
    if acc < F.RANGE_TICK then
        return false
    end
    acc = 0
    F.RangeTick()
    return true
end

-- Is there anything to read right now?
function F.RangeWanted()
    local r = F.RangeDB()
    if not (r.boss or r.players) then
        return false
    end
    if r.boss and #F.RangeBossUnits() > 0 then
        return true
    end
    if r.players and #F.RangeGroupUnits() > 0 then
        return true
    end
    return false
end

function F.RangeRefresh()
    if not F.RangeOn() or not evFrame then
        StopTicker()
        return false
    end
    if F.RangeWanted() then
        local started = false
        if not F.rangeRunning then
            acc = 0
            evFrame:SetScript("OnUpdate", F.RangeOnUpdate)
            F.rangeRunning = true
            started = true
        end
        -- Claude R1 N3: events read at once, but a burst of events (several
        -- GROUP_ROSTER_UPDATE in one frame) reads at most once per
        -- F.RANGE_EVENT_GAP seconds. Starting the ticker always reads.
        local now = Now()
        if not started and now and F.rangeLastReadAt and now >= F.rangeLastReadAt
            and now - F.rangeLastReadAt < F.RANGE_EVENT_GAP then
            return true
        end
        F.rangeLastReadAt = now
        F.RangeTick()
        return true
    end
    StopTicker()
    return false
end

local RANGE_EVENTS = {
    "PLAYER_TARGET_CHANGED",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT",
    "GROUP_ROSTER_UPDATE",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
}
-- 0.6.15: only while the boss indicator is on: a boss nameplate appearing or
-- going away starts or stops the readings.
local RANGE_PLATE_EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }
-- Claude R2 N3: only while the player count is on: a member resurrected or
-- back online restarts the readings (the ticker stops when nothing shows).
local RANGE_MEMBER_EVENTS = { "UNIT_HEALTH", "UNIT_CONNECTION" }

-- On: the event frame and its events. Off: no events, no OnUpdate (lesson 82).
function F.RangeApply()
    if not F.RangeOn() then
        if evFrame then
            evFrame:UnregisterAllEvents()
        end
        StopTicker()
        return false
    end
    if not evFrame then
        evFrame = CreateFrame("Frame", "ForeverRaidFramesRangeEvents", UIParent)
        evFrame:SetScript("OnEvent", function(_, event, unit)
            -- Claude R3 M1: UNIT_HEALTH fires for every unit, many times a second
            -- in a raid. The member events only restart a stopped ticker, so
            -- while it runs they read nothing. Only party1-4 and raid1-40
            -- member tokens go on (Claude R4 S1/N2: not the player, whom the
            -- count never includes, and not partypetN / raidpetN); a secret
            -- unit token is dropped before any compare.
            if event == "UNIT_HEALTH" or event == "UNIT_CONNECTION" then
                if F.rangeRunning then
                    return
                end
                if type(unit) ~= "string" then
                    return
                end
                if _G.issecretvalue and _G.issecretvalue(unit) == true then
                    return
                end
                -- a plain string here, so the prefix checks cannot error
                if not (unit:match("^party%d+$") or unit:match("^raid%d+$")) then
                    return
                end
            end
            F.RangeRefresh()
        end)
        F.rangeEventFrame = evFrame
    end
    for i = 1, #RANGE_EVENTS do
        evFrame:RegisterEvent(RANGE_EVENTS[i])
    end
    for i = 1, #RANGE_MEMBER_EVENTS do
        if F.RangeDB().players then
            evFrame:RegisterEvent(RANGE_MEMBER_EVENTS[i])
        else
            evFrame:UnregisterEvent(RANGE_MEMBER_EVENTS[i])
        end
    end
    for i = 1, #RANGE_PLATE_EVENTS do
        if F.RangeDB().boss then
            evFrame:RegisterEvent(RANGE_PLATE_EVENTS[i])
        else
            evFrame:UnregisterEvent(RANGE_PLATE_EVENTS[i])
        end
    end
    if not F.RangeInCombat() then
        F.RangePreloadItems()
    end
    if indicator then
        if indicator.EnableMouse then
            indicator:EnableMouse(true)
        end
        PlaceIndicator()
    end
    F.RangeRefresh()
    return true
end

function F.RangeStart()
    F.RangeApply()
end

function F.RangeSet(key, value)
    local r = F.RangeDB()
    if key == "warn" then
        if F.RANGE_WARN_MODES[value] then
            r.warn = value
        end
    elseif DEFAULTS[key] ~= nil then
        r[key] = value and true or false
    end
    if F.Save then
        F.Save()
    end
    F.RangeApply()
    if F.RefreshRangePanel then
        F.RefreshRangePanel()
    end
end

function F.RangeResetPlace()
    F.RangeDB().pos = nil
    if F.Save then
        F.Save()
    end
    PlaceIndicator()
end

-- ---------------------------------------------------------------- /frf range
local function Out(line)
    if type(_G.print) == "function" then
        _G.print(line)
    end
end

local function Fmt(v, tag)
    if tag == "ok" then
        return tostring(v)
    end
    return tag
end

-- One line per unit with the raw answer of every method. Pure text (for tests).
function F.RangeDiagLines()
    local lines = {}
    local inCombat = F.RangeInCombat()
    local restricted
    do
        local ok, x = Call(_G.UnitPosition, "player")
        if not ok then
            restricted = "unknown (UnitPosition " .. ((x == "noapi") and "missing" or "error") .. ")"
        else
            local _, tag = Plain(x)
            if tag == "nil" then
                restricted = "yes (UnitPosition nil)"
            elseif tag == "secret" then
                restricted = "unknown (UnitPosition secret)"
            else
                restricted = "no"
            end
        end
    end
    local _, apiName = ItemApi()
    lines[#lines + 1] = "Forever Raid Frames " .. tostring(F.VERSION) .. " range readings. In combat: "
        .. (inCombat and "yes" or "no") .. ". Map restricted: " .. restricted .. ". Item API: " .. apiName .. "."
    local units = { "target" }
    for i = 1, F.RANGE_MAX_BOSS do
        units[#units + 1] = "boss" .. i
    end
    if type(F.BossPlateUnits) == "function" then
        local plates = F.BossPlateUnits(true)
        for i = 1, math.min(#plates, F.RANGE_MAX_BOSS) do
            units[#units + 1] = plates[i]
        end
    end
    local group = F.RangeGroupUnits()
    for i = 1, math.min(#group, F.RANGE_DIAG_MEMBERS) do
        units[#units + 1] = group[i]
    end
    local shown = 0
    for i = 1, #units do
        local u = units[i]
        if F.RangeExists(u) then
            shown = shown + 1
            local hostile = F.RangeHostile(u)
            local parts = { u .. (hostile and " (hostile)" or " (not hostile)") }
            if F.RangeItemAllowed(u) then
                local items = {}
                for k = 1, #F.RANGE_ITEMS do
                    local it = F.RANGE_ITEMS[k]
                    local v, tag = F.RangeItemCheck(it.id, u)
                    if v == true then
                        items[#items + 1] = it.yd .. "=in"
                    elseif v == false then
                        items[#items + 1] = it.yd .. "=out"
                    else
                        items[#items + 1] = it.yd .. "=" .. tostring(tag)
                    end
                end
                parts[#parts + 1] = "items " .. table.concat(items, " ")
            else
                parts[#parts + 1] = "items skipped (friendly unit in combat)"
            end
            local d2, dTag = F.RangeDistanceSq(u)
            if d2 then
                parts[#parts + 1] = string.format("UnitDistanceSquared %.1f yd", math.sqrt(d2))
            else
                parts[#parts + 1] = "UnitDistanceSquared " .. Fmt(nil, dTag)
            end
            -- UnitInRange is SecretReturns: only say whether the answer is secret.
            local ok, v = Call(_G.UnitInRange, u)
            local uir
            if not ok then
                uir = (v == "noapi") and "missing" or "error"
            elseif v == nil then
                uir = "nil"
            elseif _G.issecretvalue and _G.issecretvalue(v) then
                uir = "secret"
            else
                uir = "plain"
            end
            parts[#parts + 1] = "UnitInRange " .. uir
            if u == "target" or u:sub(1, 4) == "boss" or u:sub(1, 9) == "nameplate" then
                local band, why = F.RangeBand(u, true)
                parts[#parts + 1] = "band " .. (band and F.RangeBandText(band) or ("? (" .. tostring(why) .. ")"))
            else
                local st, how = F.RangeMemberState(u)
                parts[#parts + 1] = "within 8: " .. (st and (st .. " by " .. how) or ("? (" .. tostring(how) .. ")"))
            end
            lines[#lines + 1] = table.concat(parts, " | ")
        end
    end
    if shown == 0 then
        lines[#lines + 1] = "No target, boss or group member to read."
    end
    lines[#lines + 1] = "Bands, not exact yards. Item ranges count the target's size."
    return lines
end

function F.RangeDiag()
    local ok, lines = pcall(F.RangeDiagLines)
    if not ok then
        Out("Forever Raid Frames: range readings failed (" .. tostring(lines) .. ").")
        return false
    end
    for i = 1, #lines do
        Out(lines[i])
    end
    return true
end

local function OnOff(word)
    if word == "on" then
        return true
    end
    if word == "off" then
        return false
    end
    return nil
end

function F.RangeCommand(rest)
    rest = rest or ""
    rest = rest:match("^%s*(.-)%s*$") or ""
    if rest == "" then
        F.RangeDiag()
        return
    end
    if rest == "options" or rest == "window" then
        if F.ToggleRangePanel then
            F.ToggleRangePanel()
        end
        return
    end
    if rest == "lock" or rest == "unlock" then
        Out("Forever Raid Frames: range indicator is always movable. Drag it at any time. /frf range reset puts it back.")
        return
    end
    if rest == "reset" then
        F.RangeResetPlace()
        Out("Forever Raid Frames: range indicator moved back.")
        return
    end
    local key, word = rest:match("^(%S+)%s+(%S+)$")
    if key == "warn" and F.RANGE_WARN_MODES[word] then
        F.RangeSet("warn", word)
        Out("Forever Raid Frames: range warning: " .. word .. ".")
        return
    end
    local map = { boss = "boss", players = "players", marks = "marks", bands = "bands", sound = "sound" }
    local v = OnOff(word)
    if key and map[key] and v ~= nil then
        F.RangeSet(map[key], v)
        Out("Forever Raid Frames: range " .. key .. " " .. word .. ".")
        return
    end
    Out("Forever Raid Frames: /frf range [options | boss on|off | players on|off | marks on|off | bands on|off | sound on|off | warn show|inside|outside | lock | unlock | reset].")
end

-- ---------------------------------------------------------------- options window
local panel, built
local checks = {}
local warnChips = {}

local function PaintCheck(btn, on)
    if btn and btn.check then
        SetTextIfChanged(btn.check, on and "X" or "")
    end
end

local function PaintChip(btn, selected)
    if not btn or not btn.bg then
        return
    end
    if selected then
        btn.bg:SetColorTexture(0.16, 0.28, 0.19, 1)
        btn.label:SetTextColor(0.92, 0.92, 0.88, 1)
    else
        btn.bg:SetColorTexture(0.10, 0.12, 0.15, 1)
        btn.label:SetTextColor(0.60, 0.63, 0.66, 1)
    end
end

function F.RefreshRangePanel()
    if not built then
        return
    end
    local r = F.RangeDB()
    for key, btn in pairs(checks) do
        PaintCheck(btn, r[key] == true)
    end
    for mode, btn in pairs(warnChips) do
        PaintChip(btn, r.warn == mode)
    end
    if panel.lockChip then
        SetTextIfChanged(panel.lockChip.label, "Drag anytime")
    end
end

local function Place(f, rect)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
    f:SetSize(rect.w, rect.h)
end

local function MakeCheck(key, rect, name)
    local btn = CreateFrame("Button", name, panel)
    btn:EnableMouse(true)
    Place(btn, rect)
    local box = btn:CreateTexture(nil, "ARTWORK")
    box:SetSize(16, 16)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    box:SetColorTexture(0.18, 0.20, 0.24, 1)
    local check = btn:CreateFontString(nil, "OVERLAY")
    check:SetFontObject(GameFontHighlight)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    btn.check = check
    local label = btn:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(GameFontNormal)
    label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    label:SetWidth(rect.w - 28)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    SetTextIfChanged(label, rect.label)
    btn:SetScript("OnClick", function()
        F.RangeSet(key, F.RangeDB()[key] ~= true)
    end)
    checks[key] = btn
    return btn
end

local function MakeChip(name, rect, onClick)
    local btn = CreateFrame("Button", name, panel)
    btn:EnableMouse(true)
    Place(btn, rect)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.10, 0.12, 0.15, 1)
    btn.bg = bg
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlightSmall)
    fs:SetPoint("CENTER")
    SetTextIfChanged(fs, rect.label)
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function AddSpecial(name)
    local frames = _G.UISpecialFrames
    if type(frames) ~= "table" then
        return
    end
    for i = 1, #frames do
        if frames[i] == name then
            return
        end
    end
    frames[#frames + 1] = name
end

local function BuildPanel()
    if built then
        return
    end
    L = L or _G.ForeverRaidFrames_Layout
    local r = L.RangeRects()
    panel = CreateFrame("Frame", "ForeverRaidFramesRangePanel", UIParent)
    panel:SetFrameStrata("DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(panel)
    end
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetSize(r.window.w, r.window.h)
    panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    panel:Hide()
    AddSpecial("ForeverRaidFramesRangePanel")
    local tb = CreateFrame("Frame", "ForeverRaidFramesRangePanelTitle", panel)
    tb:EnableMouse(true)
    tb:RegisterForDrag("LeftButton")
    tb:SetScript("OnDragStart", function()
        panel:StartMoving()
    end)
    tb:SetScript("OnDragStop", function()
        panel:StopMovingOrSizing()
        if F.MarkOptionsMoved then
            F.MarkOptionsMoved(panel)
        end
    end)
    tb:SetPoint("TOPLEFT", panel, "TOPLEFT", r.titleBar.x, -r.titleBar.y)
    tb:SetSize(r.titleBar.w, r.titleBar.h)
    if F.PaintOptionsChrome then
        F.PaintOptionsChrome(panel, tb)
    else
        local bg = panel:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.07, 0.08, 0.11, 1)
        local tbg = tb:CreateTexture(nil, "ARTWORK")
        tbg:SetAllPoints()
        tbg:SetColorTexture(0.11, 0.13, 0.16, 1)
    end
    local title = tb:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(GameFontNormal)
    title:SetPoint("LEFT", tb, "LEFT", 12, 0)
    title:SetText(r.title.label)
    -- Close: child of the title bar with a higher frame level (lesson 36).
    local close = CreateFrame("Button", "ForeverRaidFramesRangePanelClose", tb)
    close:EnableMouse(true)
    if type(close.SetFrameLevel) == "function" and type(tb.GetFrameLevel) == "function" then
        close:SetFrameLevel((tb:GetFrameLevel() or 1) + 5)
    end
    close:SetPoint("TOPLEFT", panel, "TOPLEFT", r.close.x, -r.close.y)
    close:SetSize(r.close.w, r.close.h)
    local cfs = close:CreateFontString(nil, "OVERLAY")
    cfs:SetFontObject(GameFontHighlight)
    cfs:SetPoint("CENTER")
    cfs:SetText("X")
    close:SetScript("OnClick", function()
        panel:Hide()
    end)
    panel.close = close
    MakeCheck("boss", r.boss, "ForeverRaidFramesRangeBoss")
    MakeCheck("bands", r.bands, "ForeverRaidFramesRangeBands")
    local wl = panel:CreateFontString(nil, "OVERLAY")
    wl:SetFontObject(GameFontNormal)
    wl:SetJustifyH("LEFT")
    Place(wl, r.warnLabel)
    wl:SetText(r.warnLabel.label)
    warnChips.show = MakeChip("ForeverRaidFramesRangeWarnShow", r.warnShow, function()
        F.RangeSet("warn", "show")
    end)
    warnChips.inside = MakeChip("ForeverRaidFramesRangeWarnInside", r.warnInside, function()
        F.RangeSet("warn", "inside")
    end)
    warnChips.outside = MakeChip("ForeverRaidFramesRangeWarnOutside", r.warnOutside, function()
        F.RangeSet("warn", "outside")
    end)
    MakeCheck("sound", r.sound, "ForeverRaidFramesRangeSound")
    MakeCheck("players", r.players, "ForeverRaidFramesRangePlayers")
    MakeCheck("marks", r.marks, "ForeverRaidFramesRangeMarks")
    panel.lockChip = MakeChip("ForeverRaidFramesRangeLock", r.lock, function()
        Out("Forever Raid Frames: range indicator is always movable. Drag it at any time.")
    end)
    panel.resetChip = MakeChip("ForeverRaidFramesRangeReset", r.reset, function()
        F.RangeResetPlace()
    end)
    local help = panel:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(GameFontDisableSmall)
    help:SetJustifyH("LEFT")
    help:SetJustifyV("TOP")
    help:SetWordWrap(true)
    Place(help, r.help)
    help:SetText(r.help.label)
    F.rangePanel = panel
    built = true
    F.RefreshRangePanel()
end

function F.ToggleRangePanel()
    BuildPanel()
    if panel:IsShown() then
        panel:Hide()
        return
    end
    if F.PlaceConfigSubWindow then
        local placed = F.PlaceConfigSubWindow(panel)
        if placed == "default" and not panel._frfUserMoved then
            panel:ClearAllPoints()
            panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
    else
        panel:ClearAllPoints()
        if F.settings and F.settings.IsShown and F.settings:IsShown() then
            panel:SetPoint("TOPLEFT", F.settings, "TOPRIGHT", 8, 0)
        else
            panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
    end
    F.RefreshRangePanel()
    panel:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(panel)
    elseif panel.Raise then
        panel:Raise()
    end
end
