-- ForeverRaidFrames 0.5.0 — Ret rotation helper: the pure plan (no WoW API calls).
-- The grid layout, the saved-settings repair and the spell priority live here so
-- the live bar (RetBar.lua) and the check kit compute from the same numbers.
--
-- Priority source: Wowhead, "Retribution Paladin DPS Rotation and Cooldowns -
-- WoW: Forever" by Surveillant, updated 2026/11/23, read Dec 10 2026:
-- https://www.wowhead.com/forever/guide/classes/paladin/retribution/rotation-cooldowns-pve-dps
-- Single target (Unsealed Wrath): Judge Crusader before the pull (then Command),
-- keep Seal of Command up, Judgement on cooldown, Hammer of Wrath under 20%,
-- Holy Strike on cooldown, at 3 Unsealed Wrath stacks switch to Righteousness
-- for one swing and then back to Command, Exorcism on Undead or Demons.
-- Consecration is left out (Tim does not use it in his rotation).
-- Unsealed Wrath (talent 1310735): "Your melee attacks store a copy of your
-- active Seal for 15 sec, stacking up to 3 times. Landing an attack with a
-- different Seal consumes all stacks". The stored copy is the buff Echo of
-- Command (spell 1311703, 15 sec, max 3 stacks).

local RP = {}
_G.ForeverRaidFrames_RetPlan = RP

RP.ECHO_COMMAND_ID = 1311703
RP.ECHO_COMMAND_NAME = "Echo of Command"
RP.ECHO_MAX = 3
RP.ECHO_DURATION = 15
RP.UNSEALED_WRATH_ID = 1310735

-- Creature type ids (UnitCreatureType's second return; C_CreatureInfo ids).
RP.CREATURE_DEMON = 3
RP.CREATURE_UNDEAD = 6

-- Grid: 3 x 3, (col, row) from the top-left. The four most-pressed spells sit
-- next to the center (Holy Strike); situational spells take the corners.
RP.COLS, RP.ROWS = 3, 3
-- ids: every rank, highest first. name: English fallback when no id answers.
RP.SPELLS = {
    { key = "crusader", label = "SotC", name = "Seal of the Crusader", col = 1, row = 1,
      ids = { 20308, 20307, 20306, 20305, 20162, 21082 } },
    { key = "wrath", label = "HoW", name = "Hammer of Wrath", col = 2, row = 1,
      ids = { 24239, 24274, 24275 } },
    { key = "exorcism", label = "Exo", name = "Exorcism", col = 3, row = 1,
      ids = { 10314, 10313, 10312, 5615, 5614, 879 } },
    { key = "righteousness", label = "SoR", name = "Seal of Righteousness", col = 1, row = 2,
      ids = { 20293, 20292, 20291, 20290, 20289, 20288, 20287, 21084 } },
    { key = "holystrike", label = "HS", name = "Holy Strike", col = 2, row = 2,
      ids = { 10333, 10332, 5569, 2495, 680, 1866, 678, 679 } },
    { key = "judgement", label = "J", name = "Judgement", col = 3, row = 2,
      ids = { 20271 } },
    { key = "hoj", label = "HoJ", name = "Hammer of Justice", col = 1, row = 3,
      ids = { 10308, 5589, 5588, 853 } },
    { key = "command", label = "SoC", name = "Seal of Command", col = 2, row = 3,
      ids = { 20920, 20919, 20918, 20915, 20375 } },
}
RP.BY_KEY = {}
for i = 1, #RP.SPELLS do
    RP.BY_KEY[RP.SPELLS[i].key] = RP.SPELLS[i]
end

-- Seal buffs on the player, by key (names come from the client at run time;
-- these English names are the fallback).
RP.SEAL_KEYS = { "command", "righteousness", "crusader" }
RP.OTHER_SEALS = { "Seal of Fury", "Seal of Light", "Seal of Wisdom", "Seal of Justice" }

-- Button size in pixels. 32 px is the easy-to-click minimum for this bar
-- (the raid frame spell strip's own minimum is 14/18 px; this bar is a
-- standalone click target, so its floor is higher).
RP.SIZE_MIN, RP.SIZE_MAX, RP.SIZE_STEP, RP.SIZE_DEFAULT = 32, 64, 4, 40
RP.GAP = 2
RP.GRIP_H = 12
RP.NOTICE_H = 18
RP.ENLARGE = 1.18 -- highlight overlay size vs. the button

function RP.ClampSize(v)
    v = tonumber(v)
    if not v or v ~= v then
        return RP.SIZE_DEFAULT
    end
    v = math.floor(v + 0.5)
    if v < RP.SIZE_MIN then
        return RP.SIZE_MIN
    end
    if v > RP.SIZE_MAX then
        return RP.SIZE_MAX
    end
    return v
end

-- Saved settings (db.ret). Every key is repaired on its own; nothing else in
-- the saved table is touched.
function RP.NormalizeDB(t)
    if type(t) ~= "table" then
        t = {}
    end
    if t.on ~= true then t.on = false end
    if t.lock ~= true then t.lock = false end
    if t.sound ~= false then t.sound = true end
    t.size = RP.ClampSize(t.size)
    if type(t.fx) ~= "number" or type(t.fy) ~= "number" or t.fx < 0 or t.fx > 1 or t.fy < 0 or t.fy > 1 then
        t.fx, t.fy = nil, nil
    end
    return t
end

-- Container layout for button size s. y grows downward from the container's
-- top-left. Returns { w, h, grip, cells = { key = rect } }.
function RP.GridRects(size)
    local s = RP.ClampSize(size)
    local g = RP.GAP
    local top = RP.GRIP_H + g
    local cells = {}
    for i = 1, #RP.SPELLS do
        local d = RP.SPELLS[i]
        cells[d.key] = {
            name = "ret-" .. d.key,
            x = (d.col - 1) * (s + g),
            y = top + (d.row - 1) * (s + g),
            w = s, h = s,
        }
    end
    local w = RP.COLS * s + (RP.COLS - 1) * g
    local h = top + RP.ROWS * s + (RP.ROWS - 1) * g
    return {
        size = s, w = w, h = h,
        grip = { name = "ret-grip", x = 0, y = 0, w = w, h = RP.GRIP_H },
        notice = { name = "ret-notice", x = -60, y = -(RP.NOTICE_H * 2 + 2), w = w + 120, h = RP.NOTICE_H * 2 },
        cells = cells,
    }
end

-- The bigger highlight square for one cell, centered on it (same coordinates).
function RP.EnlargedRect(cell)
    local big = math.floor(cell.w * RP.ENLARGE + 0.5)
    local d = math.floor((big - cell.w) / 2)
    return { x = cell.x - d, y = cell.y - d, w = big, h = big }
end

-- Default top-left corner as screen fractions (from the bottom-left): centered,
-- a little below the middle.
function RP.DefaultFractions(gridW, screenW)
    local fx = 0.5
    if type(screenW) == "number" and screenW > 0 then
        fx = 0.5 - (gridW / 2) / screenW
    end
    return fx, 0.36
end

-- Creature type from UnitCreatureType's two returns (already checked plain by
-- the caller; nil = unknown). Localized names come from the client.
function RP.ClassifyCreature(name, id, localized)
    if type(id) == "number" then
        if id == RP.CREATURE_UNDEAD then return "undead" end
        if id == RP.CREATURE_DEMON then return "demon" end
        return "other"
    end
    if type(name) == "string" and name ~= "" then
        localized = localized or {}
        if name == "Undead" or name == localized.undead then return "undead" end
        if name == "Demon" or name == localized.demon then return "demon" end
        return "other"
    end
    return nil
end

-- s = {
--   inCombat, hasTarget, known = { key = true }, ready = { key = true|false|nil },
--   seal = "command" | "righteousness" | "crusader" | "other" | nil,
--   echo = stacks of Echo of Command (number or nil), echoTalent = bool,
--   howUsable = bool|nil, creature = "undead" | "demon" | "other" | nil,
--   casting = bool, interruptible = true|false|nil,
-- }
-- ready[key] == nil means "can't tell": treated as ready.
-- Returns { next = key|nil, swap = "toRighteousness"|"spend"|"toCommand"|nil,
--           exo = bool, stun = bool, lines = { notice lines } }.
local function Ready(s, key)
    if not (s.known and s.known[key]) then
        return false
    end
    local r = s.ready and s.ready[key]
    return r ~= false
end

function RP.Next(s)
    local out = { next = nil, swap = nil, exo = false, stun = false, lines = {} }
    if type(s) ~= "table" or not s.inCombat then
        return out
    end
    local known = s.known or {}
    -- Seal swap (Unsealed Wrath). Notice even with no target (stacks still expire).
    if s.echoTalent and known.command and known.righteousness then
        local echo = tonumber(s.echo) or 0
        if s.seal == "command" and echo >= RP.ECHO_MAX then
            out.swap = "toRighteousness"
        elseif s.seal == "righteousness" and echo > 0 then
            out.swap = "spend"
        elseif s.seal == "righteousness" then
            out.swap = "toCommand"
        end
    end
    if s.hasTarget then
        out.stun = s.casting == true and s.interruptible ~= false and Ready(s, "hoj")
        out.exo = (s.creature == "undead" or s.creature == "demon") and Ready(s, "exorcism")
    end
    if out.stun then
        out.lines[#out.lines + 1] = "Stun! Hammer of Justice"
    end
    if out.swap == "toRighteousness" then
        out.lines[#out.lines + 1] = "3 Echoes: switch to Righteousness"
    elseif out.swap == "spend" then
        out.lines[#out.lines + 1] = "Swing to spend the Echoes"
    elseif out.swap == "toCommand" then
        out.lines[#out.lines + 1] = "Echoes spent: back to Command"
    end
    if out.exo and #out.lines < 2 then
        out.lines[#out.lines + 1] = (s.creature == "demon" and "Demon" or "Undead") .. ": Exorcism"
    end
    -- One highlighted button, Wowhead order (stun first: it is time-critical).
    local pick
    if out.stun then
        pick = "hoj"
    elseif s.seal == nil and (known.command or known.righteousness) then
        pick = known.command and "command" or "righteousness"
    elseif s.seal == "crusader" and s.hasTarget and Ready(s, "judgement") then
        pick = "judgement"
    elseif s.seal == "crusader" and known.command then
        pick = "command"
    elseif s.hasTarget and Ready(s, "judgement") then
        pick = "judgement"
    elseif s.hasTarget and s.howUsable == true and Ready(s, "wrath") then
        pick = "wrath"
    elseif s.hasTarget and Ready(s, "holystrike") then
        pick = "holystrike"
    elseif out.swap == "toRighteousness" then
        pick = "righteousness"
    elseif out.swap == "toCommand" then
        pick = "command"
    elseif out.exo then
        pick = "exorcism"
    end
    out.next = pick
    return out
end

-- The panel (opened by /frf ret, the icon menu and the options chip).
function RP.PanelRects()
    local w = 420
    local y = 40
    local rows = {}
    rows.on = { name = "retOn", x = 16, y = y, w = 388, h = 24 }
    y = y + 28
    rows.lock = { name = "retLock", x = 16, y = y, w = 186, h = 24 }
    rows.sound = { name = "retSound", x = 210, y = y, w = 194, h = 24 }
    y = y + 28
    rows.sizeLabel = { name = "retSizeLabel", x = 16, y = y + 3, w = 120, h = 18 }
    rows.sizeDown = { name = "retSizeDown", x = 140, y = y, w = 28, h = 24 }
    rows.sizeValue = { name = "retSizeValue", x = 172, y = y + 3, w = 60, h = 18 }
    rows.sizeUp = { name = "retSizeUp", x = 236, y = y, w = 28, h = 24 }
    rows.reset = { name = "retReset", x = 280, y = y, w = 124, h = 24 }
    y = y + 32
    rows.help = { name = "retHelp", x = 16, y = y, w = 388, h = 122 }
    y = y + 122 + 4
    rows.status = { name = "retStatus", x = 16, y = y, w = 388, h = 30 }
    y = y + 30 + 2
    rows.slash = { name = "retSlash", x = 16, y = y, w = 388, h = 30 }
    local h = y + 30 + 12
    rows.window = { name = "window", x = 0, y = 0, w = w, h = h }
    rows.titleBar = { name = "titleBar", x = 0, y = 0, w = w, h = 28 }
    rows.close = { name = "close", x = w - 28, y = 2, w = 24, h = 24 }
    return rows
end

RP.HELP = "Off by default. When on, a 3 x 3 grid of click-to-cast buttons shows the Ret spells you know"
    .. " (highest rank). In combat the next spell lights up gold and grows a little; spells on cooldown"
    .. " are grayed. Order (Wowhead Forever): Judgement, Hammer of Wrath under 20%, Holy Strike, then the"
    .. " seal swap and Exorcism. With Unsealed Wrath: at 3 Echoes of Command switch to Righteousness, swing"
    .. " once, then back to Command. Exorcism lights on Undead and Demons; Stun! lights Hammer of Justice"
    .. " when your target starts a cast. The addon never casts on its own: you click."

