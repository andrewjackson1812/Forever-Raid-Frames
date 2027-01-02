-- ForeverRaidFrames 0.8.0 — Protection Paladin helper: the pure plan (no WoW API calls).
-- Priority, buff guard, Holy Shield window, Forbearance, threat, mana, pre-pull,
-- weapon skill, target-of-target, post-fight math, group scanning, and nameplate
-- threat colors live here so ProtHud.lua and the tests compute from the same numbers.
--
-- Forever 1.60.1 notes (research Dec 31, 2026):
-- Seal of Fury judgement is the taunt. Off-tank mode swaps to Seal of Righteousness.
-- Holy Shield lasts 10 s with 4 charges; Shieldsworn wants 2 Holy Strikes in that window.
-- Templar's Bulwark, Divine Shield and Divine Protection share Forbearance.
-- Lay on Hands does not cause Forbearance.

local PP = {}
_G.ForeverRaidFrames_ProtPlan = PP

PP.GCD_MAX = 1.51
PP.HOLY_SHIELD_DURATION = 10
PP.HOLY_SHIELD_CHARGES = 4
PP.HOLY_STRIKE_GOAL = 2
PP.BUBBLE_TAUNT = 6
PP.RF_PREPULL = 300
PP.SEAL_WARN = 5
PP.SUMMARY_MIN = 20
PP.WEAPON_WARN = 295
PP.DEFENSE_CAP = 440
PP.SCALE_MIN, PP.SCALE_MAX, PP.SCALE_DEFAULT = 0.5, 2.0, 1.0
PP.ICON_MIN, PP.ICON_MAX, PP.ICON_DEFAULT = 28, 64, 40
PP.DOT_MIN, PP.DOT_MAX, PP.DOT_DEFAULT = 10, 28, 16
PP.WARN_MIN, PP.WARN_MAX, PP.WARN_DEFAULT = 50, 99, 85
PP.MANA_GATE_DEFAULT = 40
-- Unconfirmed Forever IDs. Aura checks also match by name; /frf prot probe prints these.
PP.UNCONFIRMED_IDS = {
    { name = "Iron Creed", id = 1311033 },
    { name = "Swift Judgement", id = 1310994 },
    { name = "Holy Shield rank 4", id = 1239570 },
    { name = "Seal of Fury rank 2", id = 1311656 },
    { name = "Seal of Fury rank 4", id = 20419 },
    { name = "Seal of Fury rank 5", id = 20421 },
    { name = "Seal of Fury rank 6", id = 20422 },
}
PP.MANA_LOW_DEFAULT = 20

PP.MODES = { st = true, aoe = true, ot = true }
PP.MODE_LABEL = { st = "MT (ST)", aoe = "AoE", ot = "Off-Tank" }

PP.PIECES = {
    "strip", "buffs", "holyshield", "defensives", "threat", "alert",
    "mana", "tot", "prepull", "summary",
}

PP.PIECE_LABEL = {
    strip = "Priority strip",
    buffs = "Buff guard",
    holyshield = "Holy Shield",
    defensives = "Defensives",
    threat = "Threat lead",
    alert = "Mob on healer",
    mana = "Mana bar",
    tot = "Target of target",
    prepull = "Pre-pull checklist",
    summary = "Post-fight summary",
}

-- Default top-left as screen fractions (x from left, y from bottom), matching the mockup.
PP.DEFAULT_POS = {
    strip = { fx = 0.34, fy = 0.42 },
    buffs = { fx = 0.34, fy = 0.48 },
    holyshield = { fx = 0.28, fy = 0.42 },
    defensives = { fx = 0.32, fy = 0.28 },
    threat = { fx = 0.34, fy = 0.52 },
    alert = { fx = 0.30, fy = 0.72 },
    mana = { fx = 0.34, fy = 0.32 },
    tot = { fx = 0.52, fy = 0.48 },
    prepull = { fx = 0.74, fy = 0.55 },
    summary = { fx = 0.28, fy = 0.12 },
}

PP.SPELLS = {
    fury = { name = "Seal of Fury", ids = { 20423, 20422, 20421, 20419, 20163, 1311656, 1311649 } },
    righteousness = { name = "Seal of Righteousness", ids = { 20293, 20292, 20291, 20290, 20289, 20288, 20287, 21084 } },
    wisdom = { name = "Seal of Wisdom", ids = { 20357, 20356, 20166 } },
    crusader = { name = "Seal of the Crusader", ids = { 20308, 20307, 20306, 20305, 20162, 21082 } },
    judgement = { name = "Judgement", ids = { 20271 } },
    holyshield = { name = "Holy Shield", ids = { 1239570, 20928, 20927, 20925 } },
    holystrike = { name = "Holy Strike", ids = { 10333, 10332, 5569, 2495, 680, 1866, 678, 679 } },
    consecration = { name = "Consecration", ids = { 20924, 20923, 20922, 20116, 26573 } },
    exorcism = { name = "Exorcism", ids = { 10314, 10313, 10312, 5615, 5614, 879 } },
    wrath = { name = "Hammer of Wrath", ids = { 24239, 24274, 24275 } },
    holywrath = { name = "Holy Wrath", ids = { 10318, 2812 } },
    righteousfury = { name = "Righteous Fury", ids = { 25780 } },
    retribution = { name = "Retribution Aura", ids = { 10301, 10300, 10299, 10298, 7294 } },
    devotion = { name = "Devotion Aura", ids = { 10293, 10292, 1032, 10291, 643, 10290, 465 } },
    concentration = { name = "Concentration Aura", ids = { 19746 } },
    fireaura = { name = "Fire Resistance Aura", ids = { 19900, 19899, 19891 } },
    frostaura = { name = "Frost Resistance Aura", ids = { 19898, 19897, 19888 } },
    shadowaura = { name = "Shadow Resistance Aura", ids = { 19896, 19895, 19876 } },
    bulwark = { name = "Templar's Bulwark", ids = { 1311015 } },
    divineshield = { name = "Divine Shield", ids = { 1020, 642 } },
    divineprotection = { name = "Divine Protection", ids = { 5573, 498 } },
    swiftjudgement = { name = "Swift Judgement", ids = { 1310994 } },
    bop = { name = "Blessing of Protection", ids = { 10278, 5599, 1022 } },
    layonhands = { name = "Lay on Hands", ids = { 10310, 2800, 633 } },
}

PP.AURA_NAMES = {
    "Retribution Aura", "Devotion Aura", "Concentration Aura",
    "Fire Resistance Aura", "Frost Resistance Aura", "Shadow Resistance Aura",
}

PP.SEAL_NAMES = {
    "Seal of Fury", "Seal of Righteousness", "Seal of Wisdom", "Seal of the Crusader",
    "Seal of Command", "Seal of Light", "Seal of Justice",
}

PP.FORBEARANCE_ID = 25771
PP.FORBEARANCE_NAME = "Forbearance"
PP.IRON_CREED_ID = 1311033
PP.IRON_CREED_NAME = "Iron Creed"
PP.HOLY_SHIELD_NAME = "Holy Shield"
PP.RIGHTEOUS_FURY_NAME = "Righteous Fury"

PP.CREATURE_DEMON = 3
PP.CREATURE_UNDEAD = 6

local function Num(v, fallback)
    v = tonumber(v)
    if not v or v ~= v then
        return fallback
    end
    return v
end

function PP.Clamp(v, lo, hi, fallback)
    v = Num(v, fallback)
    if v < lo then
        return lo
    end
    if v > hi then
        return hi
    end
    return v
end

function PP.ClampScale(v)
    return PP.Clamp(v, PP.SCALE_MIN, PP.SCALE_MAX, PP.SCALE_DEFAULT)
end

function PP.ClampIcon(v)
    v = PP.Clamp(v, PP.ICON_MIN, PP.ICON_MAX, PP.ICON_DEFAULT)
    return math.floor(v + 0.5)
end

-- Priority strip geometry. Title sits at the top; spell labels sit between the
-- title and the icons. Distances are pixels down from the top of the strip.
-- GameFontHighlightSmall is 12 px. OFF-GCD and NEXT #1 need about 52 px so they
-- do not touch at the smallest icon size.
PP.STRIP_TITLE_TOP = 4
PP.STRIP_TITLE_H = 12
PP.STRIP_ICON_TOP = 36
PP.STRIP_LABEL_H = 12
PP.STRIP_LABEL_GAP = 5
PP.STRIP_LABEL_MIN = 52
PP.STRIP_PAD = 8
PP.STRIP_EXTRA_H = 52
PP.STRIP_GLOW = 3

function PP.StripLayout(icon)
    icon = PP.ClampIcon(icon)
    local step = math.max(icon + 4, PP.STRIP_LABEL_MIN)
    local titleBottom = PP.STRIP_TITLE_TOP + PP.STRIP_TITLE_H
    local labelBottom = PP.STRIP_ICON_TOP - PP.STRIP_LABEL_GAP
    local labelTop = labelBottom - PP.STRIP_LABEL_H
    return {
        icon = icon,
        step = step,
        width = PP.STRIP_PAD + (4 * step) + icon + PP.STRIP_PAD,
        height = icon + PP.STRIP_EXTRA_H,
        iconY = -PP.STRIP_ICON_TOP,
        titleBottom = titleBottom,
        labelTop = labelTop,
        labelBottom = labelBottom,
        titleGap = labelTop - titleBottom,
        labelGap = step - PP.STRIP_LABEL_MIN,
        glowTop = PP.STRIP_ICON_TOP - PP.STRIP_GLOW,
    }
end

function PP.ClampDot(v)
    v = PP.Clamp(v, PP.DOT_MIN, PP.DOT_MAX, PP.DOT_DEFAULT)
    return math.floor(v + 0.5)
end

function PP.ClampWarn(v)
    v = PP.Clamp(v, PP.WARN_MIN, PP.WARN_MAX, PP.WARN_DEFAULT)
    return math.floor(v + 0.5)
end

function PP.ClampPct(v, fallback)
    v = PP.Clamp(v, 1, 99, fallback)
    return math.floor(v + 0.5)
end

local function Flag(t, key, defaultOn)
    if t[key] == nil then
        t[key] = defaultOn and true or false
    elseif t[key] ~= true then
        t[key] = false
    end
end

function PP.NormalizeDB(t)
    if type(t) ~= "table" then
        t = {}
    end
    -- Auto: show for a Protection Paladin, or any Paladin with Righteous Fury up.
    if t.enabled ~= true and t.enabled ~= false then
        t.enabled = true
    end
    if t.force ~= true then
        t.force = false
    end
    if t.locked ~= false then
        t.locked = true
    end
    if not PP.MODES[t.mode] then
        t.mode = "st"
    end
    Flag(t, "priority", true)
    Flag(t, "tauntGuard", true)
    Flag(t, "tot", true)
    Flag(t, "holyShield", true)
    Flag(t, "threat", true)
    Flag(t, "healerAlert", true)
    Flag(t, "sound", true)
    Flag(t, "rfWarn", true)
    Flag(t, "auraWarn", true)
    Flag(t, "defensives", true)
    Flag(t, "forbearance", true)
    Flag(t, "cdSounds", true)
    Flag(t, "prepull", true)
    Flag(t, "weaponWarn", true)
    Flag(t, "defenseWarn", true)
    Flag(t, "summary", false)
    Flag(t, "showOoc", false)
    Flag(t, "mana", true)
    Flag(t, "buffs", true)
    Flag(t, "plateDot", true)
    Flag(t, "platePct", true)
    Flag(t, "plateWho", true)
    t.manaGate = PP.ClampPct(t.manaGate, PP.MANA_GATE_DEFAULT)
    t.manaLow = PP.ClampPct(t.manaLow, PP.MANA_LOW_DEFAULT)
    if t.manaLow >= t.manaGate then
        t.manaLow = math.max(1, t.manaGate - 1)
    end
    t.iconSize = PP.ClampIcon(t.iconSize)
    t.plateSize = PP.ClampDot(t.plateSize)
    t.plateWarn = PP.ClampWarn(t.plateWarn)
    if t.plateSide ~= "left" then
        t.plateSide = "right"
    end
    if type(t.scale) ~= "table" then
        t.scale = {}
    end
    if type(t.pos) ~= "table" then
        t.pos = {}
    end
    for i = 1, #PP.PIECES do
        local key = PP.PIECES[i]
        t.scale[key] = PP.ClampScale(t.scale[key])
        local p = t.pos[key]
        if type(p) ~= "table" or type(p.fx) ~= "number" or type(p.fy) ~= "number"
            or p.fx < 0 or p.fx > 1 or p.fy < 0 or p.fy > 1 then
            t.pos[key] = nil
        end
    end
    t.tanks = PP.CleanTankList(t.tanks)
    if type(t.tankGroup) ~= "table" or (t.tankGroup.kind ~= "party" and t.tankGroup.kind ~= "raid")
        or type(t.tankGroup.members) ~= "table" then
        t.tankGroup = nil
    end
    return t
end

-- Name-Realm when the realm is known, otherwise the plain name.
function PP.NameKey(name, realm)
    if type(name) ~= "string" or name == "" or name == "Unknown" then
        return nil
    end
    if type(realm) == "string" and realm ~= "" then
        return name .. "-" .. realm
    end
    return name
end

function PP.CleanTankList(list)
    local out, seen = {}, {}
    if type(list) ~= "table" then
        return out
    end
    for i = 1, #list do
        local key = list[i]
        if type(key) == "string" and key ~= "" and key ~= "Unknown" and not seen[key] then
            seen[key] = true
            out[#out + 1] = key
        end
    end
    table.sort(out)
    return out
end

function PP.TankSet(list)
    local set = {}
    list = PP.CleanTankList(list)
    for i = 1, #list do
        set[list[i]] = true
    end
    return set
end

-- Only names that are in the current group count.
function PP.PickedInGroup(tanks, groupKeys)
    local set = PP.TankSet(tanks)
    local n = 0
    local hit = {}
    if type(groupKeys) ~= "table" then
        return 0, hit
    end
    for i = 1, #groupKeys do
        local key = groupKeys[i]
        if type(key) == "string" and set[key] then
            n = n + 1
            hit[key] = true
        end
    end
    return n, hit
end

-- Same group across /reload, including a party that converts to a raid.
-- Party and raid count as the same group when at least one saved member is
-- still present. Leaving the group, or a group with no shared members, is new.
function PP.SameTankGroup(saved, kind, keys)
    if kind ~= "party" and kind ~= "raid" then
        return false
    end
    if type(saved) ~= "table" or type(saved.members) ~= "table" then
        return false
    end
    if saved.kind ~= "party" and saved.kind ~= "raid" then
        return false
    end
    if type(keys) ~= "table" then
        return false
    end
    if #saved.members == 0 and #keys == 0 then
        return true
    end
    local now = {}
    for i = 1, #keys do
        now[keys[i]] = true
    end
    for i = 1, #saved.members do
        if now[saved.members[i]] then
            return true
        end
    end
    return false
end

function PP.DefaultPos(key)
    local d = PP.DEFAULT_POS[key]
    if not d then
        return 0.4, 0.4
    end
    return d.fx, d.fy
end

function PP.ResetPositions(t)
    t = PP.NormalizeDB(t)
    t.pos = {}
    return t
end

-- Party: player + party1-4. Raid: raid1-40 (player is one of those slots).
-- Solo: player only.
function PP.GroupUnits(inRaid, inParty)
    local units = {}
    if inRaid then
        for i = 1, 40 do
            units[#units + 1] = "raid" .. i
        end
        return units
    end
    units[1] = "player"
    if inParty then
        for i = 1, 4 do
            units[#units + 1] = "party" .. i
        end
    end
    return units
end

-- Role first (HEALER). Priest is a healer when the role is missing.
-- Hybrid classes count only when the role says HEALER.
function PP.IsHealer(role, classFile)
    if role == "HEALER" then
        return true
    end
    if role == "TANK" or role == "DAMAGER" then
        return false
    end
    return classFile == "PRIEST"
end

-- pick, when the Prot HUD has at least one picked tank in the group, overrides
-- role, MAINTANK and MAINASSIST. The player is always a tank.
function PP.IsTank(role, assignment, pick)
    if type(pick) == "table" and pick.active == true then
        if pick.isPlayer == true then
            return true
        end
        return pick.picked == true
    end
    if role == "TANK" then
        return true
    end
    return assignment == "MAINTANK" or assignment == "MAINASSIST"
end

function PP.ClassifyCreature(name, id)
    if type(id) == "number" then
        if id == PP.CREATURE_UNDEAD then
            return "undead"
        end
        if id == PP.CREATURE_DEMON then
            return "demon"
        end
        return "other"
    end
    if type(name) == "string" then
        if name == "Undead" then
            return "undead"
        end
        if name == "Demon" then
            return "demon"
        end
        if name ~= "" then
            return "other"
        end
    end
    return nil
end

local function Ready(s, key)
    if not (s.known and s.known[key]) then
        return false
    end
    local r = s.ready and s.ready[key]
    return r ~= false
end

local function SealKey(mode)
    if mode == "ot" then
        return "righteousness"
    end
    return "fury"
end

-- s = {
--   mode, manaPct, manaGate, hasTarget, targetHpPct, creature,
--   seal = "fury"|"righteousness"|"other"|nil, sealLeft,
--   known, ready, gcd, holyShieldUp, beingHit
-- }
-- Returns { next, offgcd, icons = { { key, tag, dim, taunt } }, tauntWarn, sealWanted }
function PP.Priority(s)
    s = s or {}
    local mode = PP.MODES[s.mode] and s.mode or "st"
    local want = SealKey(mode)
    local out = {
        next = nil, offgcd = nil, icons = {}, tauntWarn = false,
        sealWanted = want, mode = mode,
    }
    local mana = Num(s.manaPct, 100)
    local gate = Num(s.manaGate, PP.MANA_GATE_DEFAULT)
    local sealOk = s.seal == want
    local sealLow = sealOk and type(s.sealLeft) == "number" and s.sealLeft > 0 and s.sealLeft <= PP.SEAL_WARN
    if mode == "ot" and s.seal == "fury" then
        out.tauntWarn = true
    end

    local order
    if mode == "aoe" then
        order = { "consecration", "holyshield", want, "judgement", "holystrike", "holywrath" }
    elseif mode == "ot" then
        order = { want, "holyshield", "holystrike", "consecration", "judgement" }
    else
        order = { want, "judgement", "holyshield", "holystrike", "consecration", "exorcism", "wrath" }
    end

    local pick
    if not sealOk then
        -- A missing Seal stays above every mode, including AoE.
        pick = want
    elseif mode == "aoe" and Ready(s, "consecration") then
        -- AoE: Consecration is #1 while the Seal is up (research priority).
        pick = "consecration"
    elseif sealLow then
        pick = want
    elseif Ready(s, "holyshield") and not s.holyShieldUp then
        pick = "holyshield"
    elseif Ready(s, "holystrike") then
        pick = "holystrike"
    elseif mode ~= "aoe" and Ready(s, "consecration") and mana >= gate then
        pick = "consecration"
    elseif s.hasTarget and (s.creature == "undead" or s.creature == "demon") and Ready(s, "exorcism") then
        pick = "exorcism"
    elseif mode == "aoe" and (s.creature == "undead" or s.creature == "demon")
        and s.beingHit ~= true and Ready(s, "holywrath") then
        pick = "holywrath"
    elseif s.hasTarget and type(s.targetHpPct) == "number" and s.targetHpPct <= 20 and Ready(s, "wrath") then
        pick = "wrath"
    elseif Ready(s, "judgement") then
        pick = "judgement"
    end

    if Ready(s, "judgement") then
        out.offgcd = "judgement"
    end
    if pick == "judgement" then
        -- Judgement is off the GCD; keep it as the cyan press and pick the next GCD.
        pick = nil
        if not sealOk then
            pick = want
        elseif mode == "aoe" and Ready(s, "consecration") then
            pick = "consecration"
        elseif sealLow then
            pick = want
        elseif Ready(s, "holyshield") and not s.holyShieldUp then
            pick = "holyshield"
        elseif Ready(s, "holystrike") then
            pick = "holystrike"
        elseif Ready(s, "consecration") and mana >= gate then
            pick = "consecration"
        end
    end
    out.next = pick

    local shown = {}
    local function add(key, tag, dim, taunt)
        if shown[key] or #out.icons >= 5 then
            return
        end
        shown[key] = true
        out.icons[#out.icons + 1] = { key = key, tag = tag, dim = dim and true or false, taunt = taunt }
    end
    if out.offgcd then
        local taunt = (mode == "ot" and s.seal == "fury") and "TAUNT!" or ((mode == "ot") and "SAFE" or nil)
        add("judgement", "OFF-GCD", false, taunt)
    end
    if pick then
        add(pick, "NEXT #1", false, nil)
    end
    for i = 1, #order do
        local key = order[i]
        local dim = (key == "consecration" and mode ~= "aoe" and mana < gate)
        add(key, nil, dim, nil)
    end
    return out
end

-- Buff guard. durationOk is false in combat when remaining time is secret.
function PP.BuffGuard(s)
    s = s or {}
    local chips = {}
    local function chip(key, text, level)
        chips[#chips + 1] = { key = key, text = text, level = level }
    end
    if s.rfWarn ~= false then
        if not s.rf then
            chip("rf", "Missing Righteous Fury", "danger")
        elseif s.durationOk and type(s.rfLeft) == "number" and s.rfLeft < PP.RF_PREPULL and not s.inCombat then
            chip("rf", "Righteous Fury under 5 min", "warn")
        else
            chip("rf", "Righteous Fury", "ok")
        end
    end
    if s.auraWarn ~= false then
        if not s.aura then
            chip("aura", "Missing Aura", "warn")
        else
            chip("aura", s.auraName or "Aura", "ok")
        end
    end
    local want = (s.mode == "ot") and "righteousness" or "fury"
    local wantName = (want == "righteousness") and "Seal of Righteousness" or "Seal of Fury"
    if s.mode == "ot" and s.seal == "fury" and s.tauntGuard ~= false then
        chip("seal", "Seal of Fury: Judgement will taunt", "danger")
    elseif s.seal ~= want then
        chip("seal", "Missing " .. wantName, "warn")
    elseif s.durationOk and type(s.sealLeft) == "number" and s.sealLeft <= PP.SEAL_WARN then
        chip("seal", wantName .. ": " .. tostring(math.floor(s.sealLeft + 0.5)) .. "s left", "warn")
    else
        chip("seal", wantName, "ok")
    end
    return chips
end

function PP.HolyShieldState(s)
    s = s or {}
    local charges = s.charges
    local usable = type(charges) == "number"
    local left = s.left
    local strikes = Num(s.strikes, 0)
    if strikes > PP.HOLY_STRIKE_GOAL then
        strikes = PP.HOLY_STRIKE_GOAL
    end
    return {
        show = s.up == true,
        charges = usable and charges or nil,
        chargesText = usable and (tostring(charges) .. "/" .. PP.HOLY_SHIELD_CHARGES) or nil,
        left = (type(left) == "number") and left or nil,
        strikes = strikes,
        goal = PP.HOLY_STRIKE_GOAL,
        expired = s.up ~= true,
        ready = s.ready == true,
    }
end

-- Forbearance locks Bulwark, Divine Shield and Divine Protection. Lay on Hands stays usable.
function PP.DefensiveState(s)
    s = s or {}
    local forb = s.forbearance == true
    local left = s.forbearanceLeft
    local rows = {
        { key = "bulwark", name = "Templar's Bulwark", lockedByForb = true },
        { key = "divineshield", name = "Divine Shield", lockedByForb = true },
        { key = "divineprotection", name = "Divine Protection", lockedByForb = true },
        { key = "swiftjudgement", name = "Swift Judgement", lockedByForb = false, tag = "BACKUP TAUNT" },
        { key = "bop", name = "Blessing of Protection", lockedByForb = false, tag = "on others" },
        { key = "layonhands", name = "Lay on Hands", lockedByForb = false, tag = "No Forbearance" },
    }
    local out = {}
    for i = 1, #rows do
        local r = rows[i]
        local ready = s.ready and s.ready[r.key]
        local locked = forb and r.lockedByForb and s.forbearanceOn ~= false
        local stat
        if locked then
            if type(left) == "number" then
                stat = "Forbearance " .. tostring(math.floor(left + 0.5)) .. "s"
            else
                stat = "Forbearance"
            end
        elseif r.key == "bop" and forb then
            stat = "on others"
        elseif ready == true then
            stat = r.tag or "READY"
        elseif ready == false then
            stat = "On cooldown"
        else
            stat = r.tag or ""
        end
        out[#out + 1] = {
            key = r.key, name = r.name, locked = locked, ready = ready == true and not locked,
            stat = stat, noForb = r.key == "layonhands",
        }
    end
    return out
end

function PP.ThreatLead(s)
    s = s or {}
    if s.usable ~= true then
        return { show = false }
    end
    local you = Num(s.youPct, 0)
    local nextPct = Num(s.nextPct, 0)
    local lead = you - nextPct
    local warn = Num(s.warn, PP.WARN_DEFAULT)
    local status = s.status
    local color = "green"
    local text = "TANKING — SAFE LEAD"
    if s.coTank == true then
        color = "green"
        text = "CO-TANK — SAFE"
        nextPct = nil
        lead = nil
    elseif s.unknown == true then
        color = "gray"
        text = "TANKING — lead unknown"
        nextPct = nil
        lead = nil
    elseif status == 0 or status == 1 or s.tanking == false then
        color = "red"
        text = "AGGRO LOST"
    elseif status == 2 or (type(nextPct) == "number" and nextPct >= warn) then
        color = "amber"
        text = "LEAD SLIPPING"
    end
    return {
        show = true, youPct = you, nextPct = nextPct, lead = lead,
        nextName = s.nextName, color = color, text = text,
    }
end

-- members: { { unit, name, classFile, role, assignment, threat, isPlayer } }
-- threat 3 = securely tanking that unit's target.
function PP.MobOnHealer(members, listActive)
    members = members or {}
    local healerHit, loose
    for i = 1, #members do
        local m = members[i]
        if m and not m.isPlayer and m.threat == 3 then
            if PP.IsHealer(m.role, m.classFile) then
                healerHit = m
                break
            elseif listActive == true then
                -- Picked-tank list overrides role, MAINTANK and MAINASSIST.
                if m.picked ~= true and not loose then
                    loose = m
                end
            elseif m.role == "DAMAGER" and not PP.IsTank(m.role, m.assignment) and not loose then
                -- Unknown-role tanks (Main Tank flag, no TANK role) are not loose aggro.
                loose = m
            end
        end
    end
    local hit = healerHit or loose
    if not hit then
        return { show = false }
    end
    local kind = healerHit and "healer" or "caster"
    local title = (kind == "healer") and ("MOB ON HEALER: " .. (hit.name or hit.unit or "?"))
        or ("LOOSE AGGRO: " .. (hit.name or hit.unit or "?"))
    local detail = nil
    if kind == "caster" and listActive == true then
        local className = PP.CLASS_LABEL[hit.classFile or ""] or hit.classFile
        if type(className) == "string" and className ~= "" then
            detail = (hit.name or hit.unit or "?") .. " (" .. className .. ") is not a picked tank."
        else
            detail = (hit.name or hit.unit or "?") .. " is not a picked tank."
        end
    end
    return { show = true, kind = kind, unit = hit.unit, name = hit.name, title = title, detail = detail }
end

PP.CLASS_LABEL = {
    WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue",
    PRIEST = "Priest", DEATHKNIGHT = "Death Knight", SHAMAN = "Shaman", MAGE = "Mage",
    WARLOCK = "Warlock", MONK = "Monk", DRUID = "Druid", DEMONHUNTER = "Demon Hunter",
    EVOKER = "Evoker",
}

function PP.ManaState(s)
    s = s or {}
    local pct = Num(s.pct, 100)
    local gate = Num(s.gate, PP.MANA_GATE_DEFAULT)
    local low = Num(s.low, PP.MANA_LOW_DEFAULT)
    local text = "Mana: " .. tostring(math.floor(pct + 0.5)) .. "%"
    local note = ""
    local level = "ok"
    if pct < low then
        level = "low"
        note = "Low Mana — Seal of Wisdom / Pot"
    elseif pct < gate then
        level = "gate"
        note = "Gate: " .. tostring(gate) .. "% (Hold Consecration)"
    end
    return { pct = pct, text = text, note = note, level = level, gate = gate, low = low }
end

function PP.WeaponWarn(skill, cap)
    cap = Num(cap, 300)
    skill = Num(skill, nil)
    if type(skill) ~= "number" then
        return { show = false }
    end
    if skill >= PP.WEAPON_WARN then
        return { show = false, skill = skill, cap = cap }
    end
    local level = (skill < 150) and "danger" or "warn"
    return {
        show = true, skill = skill, cap = cap, level = level,
        text = "Weapon skill " .. tostring(math.floor(skill)) .. " / " .. tostring(math.floor(cap)),
    }
end

function PP.DefenseLine(defense, cap)
    cap = Num(cap, PP.DEFENSE_CAP)
    defense = Num(defense, nil)
    if type(defense) ~= "number" then
        return { show = false }
    end
    local level = (defense >= cap) and "ok" or "warn"
    return {
        show = true, defense = defense, cap = cap, level = level,
        text = tostring(math.floor(defense)) .. " / " .. tostring(math.floor(cap)),
    }
end

function PP.PrePull(s)
    s = s or {}
    local rows = {}
    local function add(label, value, level)
        rows[#rows + 1] = { label = label, value = value, level = level }
    end
    if s.rf then
        local left = s.rfLeft
        if type(left) == "number" and left < PP.RF_PREPULL then
            add("Righteous Fury (>5m)", "under 5 min", "warn")
        else
            add("Righteous Fury (>5m)", "ok", "ok")
        end
    else
        add("Righteous Fury (>5m)", "Missing", "miss")
    end
    add("Aura", s.aura and (s.auraName or "ok") or "Missing", s.aura and "ok" or "miss")
    add("Flask / Phalanx", s.flask and "ok" or "Missing", s.flask and "ok" or "miss")
    add("Elixir of the Mongoose", s.mongoose and "ok" or "Missing", s.mongoose and "ok" or "miss")
    add("Well Fed", s.wellfed and "ok" or "Missing", s.wellfed and "ok" or "miss")
    add("Dragonbreath Chili", s.chili and "ok" or "Missing", s.chili and "ok" or "miss")
    add("Rumsey Rum", s.rum and "ok" or "Missing", s.rum and "ok" or "miss")
    if type(s.stoneshield) == "number" then
        add("Greater Stoneshield", tostring(s.stoneshield) .. " in bags", s.stoneshield > 0 and "ok" or "miss")
    end
    add("Shield equipped", s.shield and "ok" or "Missing", s.shield and "ok" or "miss")
    local def = PP.DefenseLine(s.defense, s.defenseCap)
    if def.show then
        add("Defense (Cap " .. tostring(def.cap) .. ")", def.text, def.level)
    end
    local weap = PP.WeaponWarn(s.weaponSkill, s.weaponCap)
    return { rows = rows, weapon = weap }
end

function PP.TargetOfTarget(s)
    s = s or {}
    if s.plain ~= true then
        return { show = false }
    end
    if s.isYou then
        return { show = true, color = "green", text = "Target → YOU (Tanking)" }
    end
    if s.isTank then
        local warn = s.seal == "fury"
        return {
            show = true, color = warn and "amber" or "blue",
            text = "Target → " .. (s.name or "Tank"),
            warn = warn,
        }
    end
    if s.name then
        return { show = true, color = "red", text = "Target → " .. s.name, flash = true }
    end
    return { show = false }
end

function PP.BubbleTaunt(elapsed)
    elapsed = Num(elapsed, nil)
    if type(elapsed) ~= "number" or elapsed < 0 or elapsed > PP.BUBBLE_TAUNT then
        return { show = false }
    end
    local text
    if elapsed < 3 then
        text = "Judge now → Swift Judge at 3s → /cancelaura Divine Shield"
    else
        text = "Swift Judge now → /cancelaura Divine Shield"
    end
    return { show = true, left = PP.BUBBLE_TAUNT - elapsed, text = text }
end

function PP.SummaryNew()
    return {
        started = nil, samples = 0, hs = 0, seal = 0, iron = 0,
        consecrate = 0, aggroLost = 0, readable = false,
    }
end

function PP.SummarySample(sum, snap)
    if type(sum) ~= "table" then
        return sum
    end
    snap = snap or {}
    sum.samples = (sum.samples or 0) + 1
    if snap.readable then
        sum.readable = true
        if snap.holyShield then
            sum.hs = (sum.hs or 0) + 1
        end
        if snap.seal then
            sum.seal = (sum.seal or 0) + 1
        end
        if snap.iron then
            sum.iron = (sum.iron or 0) + 1
        end
    end
    return sum
end

function PP.SummaryNoteCast(sum, key)
    if type(sum) == "table" and key == "consecration" then
        sum.consecrate = (sum.consecrate or 0) + 1
    end
    return sum
end

function PP.SummaryNoteAggro(sum)
    if type(sum) == "table" then
        sum.aggroLost = (sum.aggroLost or 0) + 1
    end
    return sum
end

local function Pct(part, whole)
    if type(whole) ~= "number" or whole <= 0 then
        return nil
    end
    return math.floor((part or 0) * 100 / whole + 0.5)
end

function PP.SummaryText(sum, duration)
    if type(sum) ~= "table" then
        return nil
    end
    duration = Num(duration, 0)
    if duration < PP.SUMMARY_MIN then
        return nil
    end
    local m = math.floor(duration / 60)
    local sec = math.floor(duration - m * 60)
    local clock = string.format("%dm %02ds", m, sec)
    local bits = { "Prot (" .. clock .. ")" }
    if sum.readable and (sum.samples or 0) > 0 then
        bits[#bits + 1] = "Holy Shield " .. tostring(Pct(sum.hs, sum.samples)) .. "%"
        bits[#bits + 1] = "Seal " .. tostring(Pct(sum.seal, sum.samples)) .. "%"
        bits[#bits + 1] = "Iron Creed " .. tostring(Pct(sum.iron, sum.samples)) .. "%"
    end
    bits[#bits + 1] = "Consecrations " .. tostring(sum.consecrate or 0)
    bits[#bits + 1] = "Aggro Lost " .. tostring(sum.aggroLost or 0)
    return table.concat(bits, " · ")
end

-- Nameplate threat marker (idea 11).
-- status: UnitThreatSituation. 3 securely tanking, 2 insecurely tanking, 1/0 not tanking.
-- runnerUp: highest other player's threat percent on this mob, or nil if unknown.
function PP.PlateThreat(s)
    s = s or {}
    if s.usable ~= true or s.inCombat ~= true then
        return { show = false }
    end
    local status = s.status
    if type(status) ~= "number" then
        return { show = false }
    end
    local warn = Num(s.warn, PP.WARN_DEFAULT)
    local pct = s.pct
    local color, mark, line
    if status == 3 then
        if type(s.runnerUp) == "number" and s.runnerUp >= warn then
            color, mark = "amber", "!"
            line = "Slipping"
        else
            color, mark = "green", "OK"
            line = "You have it"
        end
    elseif status == 2 then
        color, mark = "amber", "!"
        line = "Slipping"
    else
        color, mark = "red", "X"
        line = "LOST"
        if s.holderTank == true and type(s.holder) == "string" and s.holder ~= "" then
            color, mark = "green", "OK"
            line = "on " .. s.holder .. " (tank)"
        elseif s.showWho and type(s.holder) == "string" and s.holder ~= "" then
            line = "LOST · on " .. s.holder
            if s.holderHealer then
                line = line .. " (healer)"
            end
        end
    end
    return {
        show = true, color = color, mark = mark, line = line,
        pct = (type(pct) == "number") and pct or nil,
        pctText = (type(pct) == "number") and (tostring(math.floor(pct + 0.5)) .. "%") or nil,
    }
end

function PP.PlateSide(side)
    if side == "left" then
        return "left"
    end
    return "right"
end

-- Combat queue: a move or scale asked for in combat waits until regen.
function PP.QueueOrApply(inCombat, pending, change)
    pending = pending or {}
    if inCombat then
        pending[#pending + 1] = change
        return pending, false
    end
    return pending, true
end

function PP.ShowHud(s)
    s = s or {}
    if s.classFile ~= "PALADIN" then
        return false
    end
    if s.enabled == false then
        return false
    end
    if s.force == true then
        return true
    end
    if s.protSpec == true then
        return true
    end
    if s.righteousFury == true then
        return true
    end
    return false
end
