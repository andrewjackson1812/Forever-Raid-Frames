-- ForeverRaidFrames 0.6.2 — Boss cast flash and Debuffs on me: saved settings,
-- sizes, the stacked slot places, the alert frame insides and the Boss alerts
-- window layout. Plain data only (no frames, no events); the runtime is
-- BossAlert.lua. layout_qc and the boss alert sim load this file.

local BP = {}
_G.ForeverRaidFrames_BossPlan = BP

BP.STYLES = { "edge", "banner", "compact" }
BP.STYLE_LABELS = { edge = "Edge Glow", banner = "Center Banner", compact = "Compact Bar" }
BP.ANNOUNCE = { "off", "raid", "raid_warning" }
BP.ANNOUNCE_LABELS = { off = "Off", raid = "Raid", raid_warning = "Raid Warning" }
BP.UNITS = { "boss1", "boss2", "boss3", "boss4", "boss5", "target", "focus" }
BP.UNIT_LABELS = { boss1 = "boss1", boss2 = "boss2", boss3 = "boss3", boss4 = "boss4", boss5 = "boss5", target = "Target", focus = "Focus" }
BP.BOSS_UNITS = { boss1 = true, boss2 = true, boss3 = true, boss4 = true, boss5 = true }

-- 0.6.1: up to 3 casts at once, each in its own slot (stacked).
BP.SLOTS = 3
BP.SLOT_GAP = 6

-- 0.6.1: Debuffs on me. The saved key -> the C_UnitAuras filter string.
BP.DEBUFF_FILTERS = { "raid", "cc", "all" }
BP.DEBUFF_FILTER_STRINGS = { raid = "HARMFUL|RAID_IN_COMBAT", cc = "HARMFUL|CROWD_CONTROL", all = "HARMFUL" }
BP.DEBUFF_FILTER_LABELS = { raid = "Raid/boss", cc = "Crowd control", all = "All debuffs" }
BP.DEBUFF_MAX = 3

BP.SCALE_MIN, BP.SCALE_MAX, BP.SCALE_STEP = 0.5, 2.0, 0.05
BP.OPACITY_MIN, BP.OPACITY_MAX = 0.2, 1.0
BP.DURATION_MIN, BP.DURATION_MAX = 0.5, 5.0
BP.TEXT_MAX = 120
BP.DEFAULT_TEXT = "Boss is casting - get ready!"
BP.ANNOUNCE_GAP = 5      -- seconds between two raid messages
BP.ANNOUNCE_BLOCKS = 3   -- real send failures in a row before announce turns itself off (0.6.1: holds do not count)
BP.CAST_MAX = 10         -- an alert whose cast end is unknown hides after this many seconds
BP.FADE = 0.3

BP.COLORS = {
    { 1.00, 0.67, 0.12 }, -- amber (default)
    { 0.92, 0.20, 0.16 }, -- red
    { 1.00, 0.92, 0.24 }, -- yellow
    { 0.35, 0.78, 1.00 }, -- blue
    { 0.78, 0.40, 1.00 }, -- purple
}

-- Base sizes at 100 percent (the mockups): banner 420 x 126, compact icon 48 plus
-- a 190 px bar, edge style center cast bar 260 x 34 plus (0.6.1) its 14 px boss
-- name line inside the frame (50 tall), so the clamp keeps the name on screen.
-- 0.6.1 debuffs: the Debuffs on me strip, 3 rows of 30 with 4 px gaps.
BP.BASE = {
    banner = { w = 420, h = 126 },
    compact = { w = 250, h = 56 },
    edge = { w = 260, h = 50 },
    debuffs = { w = 250, h = 98 },
}
BP.POS_KEYS = { "edge", "banner", "compact", "debuffs" }
-- Default places: the frame's center as a fraction of the screen (x from the left,
-- y from the bottom).
BP.DEFAULT_POS = {
    banner = { fx = 0.5, fy = 0.80 },
    compact = { fx = 0.62, fy = 0.70 },
    edge = { fx = 0.5, fy = 0.60 },
    debuffs = { fx = 0.15, fy = 0.45 },
}

-- 0.6.1: the insides of each alert frame (x, y from the frame's top left, at
-- 100 percent). Shared by the frame builder and layout_qc, so a long spell
-- name never runs under the timer (Claude 0.6.0 nit 6) and the edge style's
-- boss name line stays inside its frame (nit 8).
BP.INSIDE = {
    banner = {
        unitText = { x = 96, y = 8, w = 220, h = 18 },
        kindText = { x = 320, y = 8, w = 86, h = 18 },
        icon = { x = 16, y = 34, w = 64, h = 64 },
        spellText = { x = 96, y = 32, w = 310, h = 34 },
        bar = { x = 96, y = 78, w = 308, h = 26 },
        timeText = { x = 316, y = 81, w = 80, h = 20 },
    },
    compact = {
        icon = { x = 4, y = 4, w = 48, h = 48 },
        unitText = { x = 58, y = 6, w = 190, h = 16 },
        bar = { x = 58, y = 26, w = 190, h = 24 },
        spellText = { x = 64, y = 28, w = 130, h = 20 },
        timeText = { x = 200, y = 28, w = 44, h = 20 },
    },
    edge = {
        unitText = { x = 0, y = 0, w = 260, h = 14 },
        icon = { x = 0, y = 16, w = 34, h = 34 },
        bar = { x = 38, y = 16, w = 222, h = 34 },
        spellText = { x = 46, y = 21, w = 150, h = 24 },
        timeText = { x = 204, y = 21, w = 50, h = 24 },
    },
}
-- One Debuffs on me row (y is added per row: (i - 1) * DEBUFF_PITCH).
BP.DEBUFF_ROW_H = 30
BP.DEBUFF_PITCH = 34
BP.DEBUFF_INSIDE = {
    icon = { x = 0, y = 0, w = 30, h = 30 },
    bar = { x = 34, y = 0, w = 216, h = 30 },
    nameText = { x = 42, y = 3, w = 150, h = 24 },
    timeText = { x = 196, y = 3, w = 48, h = 24 },
}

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
BP.Clamp = Clamp

function BP.IsStyle(s)
    return s == "edge" or s == "banner" or s == "compact"
end

function BP.IsAnnounce(s)
    return s == "off" or s == "raid" or s == "raid_warning"
end

function BP.IsPosKey(s)
    return BP.IsStyle(s) or s == "debuffs"
end

function BP.IsDebuffFilter(s)
    return s == "raid" or s == "cc" or s == "all"
end

-- The C_UnitAuras filter string for a saved key (default raid/boss debuffs).
function BP.DebuffFilter(key)
    return BP.DEBUFF_FILTER_STRINGS[BP.IsDebuffFilter(key) and key or "raid"]
end

-- boss1 .. boss5 (a plain unit token string only).
function BP.IsBossUnit(u)
    return type(u) == "string" and BP.BOSS_UNITS[u] == true
end

function BP.RoundScale(v)
    v = Clamp(v, BP.SCALE_MIN, BP.SCALE_MAX) or 1
    return math.floor(v / BP.SCALE_STEP + 0.5) * BP.SCALE_STEP
end

-- Plain text only: no escape codes (no | at all), no line breaks, at most
-- TEXT_MAX characters, trimmed. Empty -> the default text.
function BP.CleanText(s)
    if type(s) ~= "string" then
        return BP.DEFAULT_TEXT
    end
    s = s:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if #s > BP.TEXT_MAX then
        s = s:sub(1, BP.TEXT_MAX):gsub("%s+$", "")
    end
    if s == "" then
        return BP.DEFAULT_TEXT
    end
    return s
end

function BP.Defaults()
    local watch = {}
    for _, u in ipairs(BP.UNITS) do
        watch[u] = u ~= "focus"
    end
    local pos = {}
    for k, p in pairs(BP.DEFAULT_POS) do
        pos[k] = { fx = p.fx, fy = p.fy }
    end
    return {
        enabled = false,
        watch = watch,
        style = "banner",
        scale = 1.0,
        debuffScale = 1.0,      -- 0.6.2: the Debuffs on me strip's own size
        opacity = 0.9,
        duration = 1.5,
        color = { BP.COLORS[1][1], BP.COLORS[1][2], BP.COLORS[1][3] },
        pulse = true,
        sound = true,
        pos = pos,
        announce = "off",
        announceText = BP.DEFAULT_TEXT,
        -- 0.6.1 (all off by default)
        trash = false,          -- flash Target / Focus casts of non-boss enemies
        announceTrash = false,  -- also announce Target / Focus casts (boss1-boss5 only otherwise)
        debuffs = false,        -- Debuffs on me
        debuffFilter = "raid",  -- HARMFUL|RAID_IN_COMBAT
    }
end

-- Keeps every valid saved value, fills the rest from Defaults. Only plain
-- numbers, booleans and strings are kept.
function BP.NormalizeDB(t)
    local d = BP.Defaults()
    if type(t) ~= "table" then
        return d
    end
    local out = {}
    out.enabled = t.enabled == true
    out.watch = {}
    local w = type(t.watch) == "table" and t.watch or {}
    for _, u in ipairs(BP.UNITS) do
        if type(w[u]) == "boolean" then
            out.watch[u] = w[u]
        else
            out.watch[u] = d.watch[u]
        end
    end
    out.style = BP.IsStyle(t.style) and t.style or d.style
    out.scale = BP.RoundScale(Clamp(t.scale, BP.SCALE_MIN, BP.SCALE_MAX) or d.scale)
    -- 0.6.2 (db 8 -> 9): the debuff strip's own scale. A save without one
    -- (0.6.0 / 0.6.1) starts at its current flash scale, so nothing changes size.
    out.debuffScale = BP.RoundScale(Clamp(t.debuffScale, BP.SCALE_MIN, BP.SCALE_MAX) or out.scale)
    out.opacity = Clamp(t.opacity, BP.OPACITY_MIN, BP.OPACITY_MAX) or d.opacity
    out.duration = Clamp(t.duration, BP.DURATION_MIN, BP.DURATION_MAX) or d.duration
    local c = t.color
    if type(c) == "table" and Clamp(c[1], 0, 1) and Clamp(c[2], 0, 1) and Clamp(c[3], 0, 1) then
        out.color = { Clamp(c[1], 0, 1), Clamp(c[2], 0, 1), Clamp(c[3], 0, 1) }
    else
        out.color = d.color
    end
    out.pulse = t.pulse ~= false
    out.sound = t.sound ~= false
    out.pos = {}
    local p = type(t.pos) == "table" and t.pos or {}
    for _, s in ipairs(BP.POS_KEYS) do
        local e = p[s]
        local fx = type(e) == "table" and Clamp(e.fx, 0, 1)
        local fy = type(e) == "table" and Clamp(e.fy, 0, 1)
        if fx and fy then
            out.pos[s] = { fx = fx, fy = fy }
        else
            out.pos[s] = d.pos[s]
        end
    end
    out.announce = BP.IsAnnounce(t.announce) and t.announce or "off"
    out.announceText = BP.CleanText(t.announceText)
    out.trash = t.trash == true
    out.announceTrash = t.announceTrash == true
    out.debuffs = t.debuffs == true
    out.debuffFilter = BP.IsDebuffFilter(t.debuffFilter) and t.debuffFilter or d.debuffFilter
    return out
end

-- 0.6.2: the scale of one place: the debuff strip has its own, every cast
-- style (banner, compact, edge) shares the flash scale.
function BP.ScaleFor(b, key)
    if type(b) ~= "table" then
        return 1
    end
    if key == "debuffs" then
        return BP.RoundScale(type(b.debuffScale) == "number" and b.debuffScale or b.scale)
    end
    return BP.RoundScale(b.scale)
end

-- The frame size in pixels for a style and scale.
function BP.Size(style, scale)
    local b = BP.BASE[BP.IsPosKey(style) and style or "banner"]
    local s = BP.RoundScale(scale)
    return math.floor(b.w * s + 0.5), math.floor(b.h * s + 0.5)
end

-- A center fraction that keeps a w x h frame inside a W x H screen.
function BP.ClampFraction(fx, fy, w, h, W, H)
    fx = Clamp(fx, 0, 1) or 0.5
    fy = Clamp(fy, 0, 1) or 0.5
    if type(W) ~= "number" or type(H) ~= "number" or W <= 0 or H <= 0 then
        return fx, fy
    end
    local hx = math.min(0.5, (w or 0) / 2 / W)
    local hy = math.min(0.5, (h or 0) / 2 / H)
    if fx < hx then fx = hx end
    if fx > 1 - hx then fx = 1 - hx end
    if fy < hy then fy = hy end
    if fy > 1 - hy then fy = 1 - hy end
    return fx, fy
end

-- From a frame's center on screen (pixels from the bottom left) to the saved fraction.
function BP.FractionFromCenter(cx, cy, w, h, W, H)
    if type(cx) ~= "number" or type(cy) ~= "number" or type(W) ~= "number" or type(H) ~= "number" or W <= 0 or H <= 0 then
        return nil
    end
    return BP.ClampFraction(cx / W, cy / H, w, h, W, H)
end

-- Size from a resize drag: the new scale from the dragged width.
function BP.ScaleFromWidth(style, width)
    local b = BP.BASE[BP.IsPosKey(style) and style or "banner"]
    if type(width) ~= "number" or width <= 0 then
        return 1
    end
    return BP.RoundScale(width / b.w)
end

-- 0.6.1: the screen centers (pixels from the bottom left) of the n stacked
-- slots. Slot 1 sits at the saved place; the others go below it, or above it
-- when there is no room below. If neither fits, the stack is moved (and its
-- gap shrunk) so every slot stays on screen.
function BP.SlotCenters(style, scale, fx, fy, W, H, n)
    n = n or BP.SLOTS
    if type(W) ~= "number" or W <= 0 then W = 1920 end
    if type(H) ~= "number" or H <= 0 then H = 1080 end
    local w, h = BP.Size(style, scale)
    fx, fy = BP.ClampFraction(fx, fy, w, h, W, H)
    local cx, cy = fx * W, fy * H
    local pitch = h + math.floor(BP.SLOT_GAP * BP.RoundScale(scale) + 0.5)
    local out = {}
    local span = (n - 1) * pitch
    local dir
    if cy - span - h / 2 >= 0 then
        dir = -1
    elseif cy + span + h / 2 <= H then
        dir = 1
    end
    if not dir then
        if n > 1 and span + h > H then
            pitch = (H - h) / (n - 1)
            span = (n - 1) * pitch
        end
        dir = -1
        cy = math.max(cy, span + h / 2)
        cy = math.min(cy, H - h / 2)
    end
    for i = 1, n do
        out[i] = { x = cx, y = cy + dir * (i - 1) * pitch }
    end
    return out
end

-- 0.6.1: screen rects (x, y from the top left) of the stacked slots and the
-- debuff strip at their saved places (layout_qc).
function BP.ScreenRects(b, W, H)
    b = BP.NormalizeDB(b)
    local rects = {}
    for _, style in ipairs(BP.STYLES) do
        local w, h = BP.Size(style, b.scale)
        local p = b.pos[style]
        local c = BP.SlotCenters(style, b.scale, p.fx, p.fy, W, H)
        rects[style] = {}
        for i = 1, #c do
            rects[style][i] = { name = style .. "-" .. i, x = c[i].x - w / 2, y = H - c[i].y - h / 2, w = w, h = h }
        end
    end
    local w, h = BP.Size("debuffs", b.debuffScale)
    local p = b.pos.debuffs
    local fx, fy = BP.ClampFraction(p.fx, p.fy, w, h, W, H)
    rects.debuffs = { name = "debuffs", x = fx * W - w / 2, y = H - fy * H - h / 2, w = w, h = h }
    return rects
end

function BP.ScaleText(style, scale)
    local w, h = BP.Size(style, scale)
    return tostring(math.floor(BP.RoundScale(scale) * 100 + 0.5)) .. "% (" .. w .. " x " .. h .. ")"
end

BP.NOTE = "Spell names, icons, cast times and debuffs are secret values in combat on Forever 1.60.1: "
    .. "they show on your screen only, never in chat. Raid announce sends only your plain message, "
    .. "for boss1-boss5 casts (Target/Focus only with Announce trash), once per 5 seconds, in a raid. "
    .. "While chat is locked a send is held, not counted; 3 real send errors in a row turn announce off. "
    .. "If a dungeon boss has no boss1-boss5 unit and is not skull level, turn Trash on. "
    .. "Blizzard Private Auras cannot be read by addons."
BP.UNLOCK_HELP = "Unlock: drag the flash or the debuff strip; pull a corner grip to resize. Click Lock when done."

-- 0.6.2: the held texts (shown in the status line) and the status line itself,
-- one pure function so layout_qc can measure the worst case.
BP.HELD_CHAT = "held: chat locked"
BP.HELD_RESTRICTED = "held: addon chat restricted"
BP.HELD_AURA = "held: aura access blocked, retrying"
BP.HELD_AURA_LIST = "held: aura list unreadable, retrying"
BP.AURA_RETRY = 2.0        -- seconds between aura read retries while held
BP.STATUS_LINES = 2        -- the status line wraps to at most this many lines
function BP.StatusText(s)
    local line
    if not s.enabled then
        line = "Flash off: nothing runs. Test Flash and Unlock still work here."
    else
        local n = s.units or 0
        line = "Flash on (" .. n .. " unit" .. (n == 1 and "" or "s") .. ", trash " .. (s.trash and "on" or "off")
            .. "). Announce: " .. tostring(s.announceLabel)
        if s.announceHeld then
            line = line .. " (" .. s.announceHeld .. ")"
        end
        line = line .. "."
    end
    if s.debuffs then
        line = line .. " Debuffs: on" .. (s.debuffHeld and (" (" .. s.debuffHeld .. ")") or "") .. "."
    end
    return line
end
-- The longest the status line can get (layout_qc measures this one).
function BP.StatusWorst()
    local longest = BP.HELD_AURA_LIST
    if #BP.HELD_AURA > #longest then longest = BP.HELD_AURA end
    local ann = BP.HELD_RESTRICTED
    if #BP.HELD_CHAT > #ann then ann = BP.HELD_CHAT end
    local label = ""
    for _, a in ipairs(BP.ANNOUNCE) do
        if #tostring(BP.ANNOUNCE_LABELS[a]) > #label then label = BP.ANNOUNCE_LABELS[a] end
    end
    return BP.StatusText({ enabled = true, units = #BP.UNITS, trash = false, announceLabel = label,
        announceHeld = ann, debuffs = true, debuffHeld = longest })
end

-- Boss alerts window (600 x 562). Rows top to bottom; see layout_qc.
BP.PANEL_W = 600
BP.PANEL_H = 562
function BP.PanelRects()
    local w = BP.PANEL_W
    local r = {
        window = { name = "window", x = 0, y = 0, w = w, h = BP.PANEL_H },
        titleBar = { name = "titleBar", x = 0, y = 0, w = w - 40, h = 28 },
        close = { name = "close", x = w - 34, y = 4, w = 24, h = 20 },
        enable = { name = "enable", x = 16, y = 38, w = 300, h = 24, label = "Enable boss cast flash" },
        trash = { name = "trash", x = 336, y = 38, w = 248, h = 24, label = "Trash casts (Target/Focus)" },
        watchLabel = { name = "watchLabel", x = 16, y = 70, w = 76, h = 24, label = "Watch:" },
        styleLabel = { name = "styleLabel", x = 16, y = 102, w = 76, h = 26, label = "Style:" },
        scaleLabel = { name = "scaleLabel", x = 16, y = 138, w = 76, h = 20, label = "Size" },
        scale = { name = "scale", x = 96, y = 140, w = 300, h = 16 },
        scaleValue = { name = "scaleValue", x = 408, y = 138, w = 176, h = 20 },
        opacityLabel = { name = "opacityLabel", x = 16, y = 168, w = 76, h = 20, label = "Opacity" },
        opacity = { name = "opacity", x = 96, y = 170, w = 300, h = 16 },
        opacityValue = { name = "opacityValue", x = 408, y = 168, w = 176, h = 20 },
        durationLabel = { name = "durationLabel", x = 16, y = 198, w = 76, h = 20, label = "Flash" },
        duration = { name = "duration", x = 96, y = 200, w = 300, h = 16 },
        durationValue = { name = "durationValue", x = 408, y = 198, w = 176, h = 20 },
        colorLabel = { name = "colorLabel", x = 16, y = 230, w = 76, h = 24, label = "Color:" },
        custom = { name = "custom", x = 272, y = 230, w = 130, h = 24, label = "Custom color..." },
        pulse = { name = "pulse", x = 412, y = 230, w = 82, h = 24, label = "Pulse" },
        sound = { name = "sound", x = 500, y = 230, w = 84, h = 24, label = "Sound" },
        unlock = { name = "unlock", x = 16, y = 266, w = 200, h = 26, label = "Unlock / Drag & Resize" },
        test = { name = "test", x = 224, y = 266, w = 120, h = 26, label = "Test Flash" },
        reset = { name = "reset", x = 352, y = 266, w = 120, h = 26, label = "Reset" },
        unlockHelp = { name = "unlockHelp", x = 16, y = 298, w = 568, h = 16, label = BP.UNLOCK_HELP },
        announceLabel = { name = "announceLabel", x = 16, y = 326, w = 76, h = 26, label = "Announce:" },
        announceTrash = { name = "announceTrash", x = 450, y = 327, w = 134, h = 24, label = "Announce trash" },
        textLabel = { name = "textLabel", x = 16, y = 362, w = 76, h = 24, label = "Message:" },
        text = { name = "text", x = 96, y = 362, w = 488, h = 24 },
        debuffsOn = { name = "debuffsOn", x = 16, y = 396, w = 146, h = 24, label = "Debuffs on me" },
        testDebuff = { name = "testDebuff", x = 476, y = 395, w = 108, h = 26, label = "Test Debuff" },
        note = { name = "note", x = 16, y = 430, w = 568, h = 74, label = BP.NOTE },
        slash = { name = "slash", x = 16, y = 510, w = 568, h = 16, label = "Opens with: /frf boss. Also: on, off, test, unlock, lock, reset, style, trash, debuffs (see /frf help)" },
        status = { name = "status", x = 16, y = 530, w = 568, h = 28 },
        units = {}, styles = {}, swatches = {}, announce = {}, filters = {},
    }
    local ux = { 96, 160, 224, 288, 352, 416, 490 }
    local uw = { 62, 62, 62, 62, 62, 72, 70 }
    for i, u in ipairs(BP.UNITS) do
        r.units[i] = { name = "unit-" .. u, x = ux[i], y = 70, w = uw[i], h = 24, label = BP.UNIT_LABELS[u], key = u }
    end
    for i, s in ipairs(BP.STYLES) do
        r.styles[i] = { name = "style-" .. s, x = 96 + (i - 1) * 128, y = 102, w = 120, h = 26, label = BP.STYLE_LABELS[s], key = s }
    end
    for i = 1, #BP.COLORS do
        r.swatches[i] = { name = "swatch-" .. i, x = 96 + (i - 1) * 34, y = 231, w = 26, h = 22 }
    end
    for i, a in ipairs(BP.ANNOUNCE) do
        r.announce[i] = { name = "announce-" .. a, x = 96 + (i - 1) * 118, y = 326, w = 110, h = 26, label = BP.ANNOUNCE_LABELS[a], key = a }
    end
    for i, k in ipairs(BP.DEBUFF_FILTERS) do
        r.filters[i] = { name = "filter-" .. k, x = 168 + (i - 1) * 102, y = 395, w = 96, h = 26, label = BP.DEBUFF_FILTER_LABELS[k], key = k }
    end
    return r
end

-- Every rect in one list (layout_qc).
function BP.PanelList(r)
    r = r or BP.PanelRects()
    local list = {}
    for _, k in ipairs({ "enable", "watchLabel", "styleLabel", "scaleLabel", "scale", "scaleValue", "opacityLabel",
        "opacity", "opacityValue", "durationLabel", "duration", "durationValue", "colorLabel", "custom", "pulse",
        "sound", "unlock", "test", "reset", "unlockHelp", "announceLabel", "textLabel", "text", "note", "slash",
        "status", "trash", "announceTrash", "debuffsOn", "testDebuff" }) do
        list[#list + 1] = r[k]
    end
    for _, group in ipairs({ r.units, r.styles, r.swatches, r.announce, r.filters }) do
        for i = 1, #group do
            list[#list + 1] = group[i]
        end
    end
    return list
end

return BP
