-- ForeverRaidFrames 0.4.1 — layout numbers. Pure Lua, no WoW APIs.
-- 0.2.0: optional spell-button strip under each square (strip = true).
-- 0.3.0: squares about 20% bigger; spell buttons resize to how many are showing
--        (L.StripLayout); per-player picker, icon menu and settings rects.
-- Shared by Frames.lua, Settings.lua, and the layout_qc / render checks.

_G.ForeverRaidFrames_Layout = _G.ForeverRaidFrames_Layout or {}
local L = _G.ForeverRaidFrames_Layout

L.MAX_UNITS = 40
L.RAID_COLS = 8
L.RAID_ROWS = 5
L.PARTY_COLS = 1
L.PARTY_ROWS = 5
L.DEFAULT_SIZE = "compact"
L.DEFAULT_ORDER = "raid"

L.DISPEL_COLORS = {
    Magic = { 0.20, 0.60, 1.00 },
    Curse = { 0.60, 0.00, 1.00 },
    Disease = { 0.60, 0.40, 0.00 },
    Poison = { 0.00, 0.60, 0.00 },
    Bleed = { 0.80, 0.20, 0.20 },
    None = { 0.80, 0.00, 0.00 },
}

L.DISPELLABLE = {
    Magic = true,
    Curse = true,
    Disease = true,
    Poison = true,
    Bleed = true,
}

-- Stable class column order (Forever class list, plus unknown last).
-- RGB for WARRIOR..EVOKER are the traditional RAID_CLASS_COLORS values.
-- ADVENTURER and TRAVELER colors were not found as RGB in Forever UI Lua.
L.CLASS_ORDER = {
    "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT",
    "SHAMAN", "MAGE", "WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER",
    "ADVENTURER", "TRAVELER",
}

L.CLASS_LABELS = {
    WARRIOR = "Warrior",
    PALADIN = "Paladin",
    HUNTER = "Hunter",
    ROGUE = "Rogue",
    PRIEST = "Priest",
    DEATHKNIGHT = "Death Knight",
    SHAMAN = "Shaman",
    MAGE = "Mage",
    WARLOCK = "Warlock",
    MONK = "Monk",
    DRUID = "Druid",
    DEMONHUNTER = "Demon Hunter",
    EVOKER = "Evoker",
    ADVENTURER = "Adventurer",
    TRAVELER = "Traveler",
    UNKNOWN = "Unknown",
}

L.CLASS_SHORT = {
    WARRIOR = "War",
    PALADIN = "Pal",
    HUNTER = "Hunt",
    ROGUE = "Rogue",
    PRIEST = "Priest",
    DEATHKNIGHT = "DK",
    SHAMAN = "Sham",
    MAGE = "Mage",
    WARLOCK = "Lock",
    MONK = "Monk",
    DRUID = "Druid",
    DEMONHUNTER = "DH",
    EVOKER = "Evoker",
    ADVENTURER = "Adv",
    TRAVELER = "Trav",
    UNKNOWN = "?",
}

L.CLASS_COLORS = {
    WARRIOR = { 0.78, 0.61, 0.43 },
    PALADIN = { 0.96, 0.55, 0.73 },
    HUNTER = { 0.67, 0.83, 0.45 },
    ROGUE = { 1.00, 0.96, 0.41 },
    PRIEST = { 1.00, 1.00, 1.00 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    SHAMAN = { 0.00, 0.44, 0.87 },
    MAGE = { 0.25, 0.78, 1.00 },
    WARLOCK = { 0.53, 0.53, 0.77 },
    MONK = { 0.00, 1.00, 0.59 },
    DRUID = { 1.00, 0.49, 0.04 },
    DEMONHUNTER = { 0.64, 0.19, 0.79 },
    EVOKER = { 0.20, 0.58, 0.50 },
    ADVENTURER = { 0.45, 0.72, 0.75 },
    TRAVELER = { 0.55, 0.68, 0.42 },
    UNKNOWN = { 0.60, 0.63, 0.66 },
}

-- Compact is the default: short name, thin bar, small icons, tight gap.
local SIZES = {
    compact = {
        cellW = 120,
        cellH = 38,
        gap = 2,
        pad = 8,
        titleH = 22,
        nameSize = 11,
        pctSize = 10,
        barH = 4,
        iconS = 11,
        iconMax = 3,
        innerPad = 4,
        nameY = 2,
        barGap = 1,
        iconGap = 2,
        titleBtnW = 56,
        titleBtnH = 16,
        classHeaderH = 12,
        classBarW = 2,
        stripH = 18,
        stripBtn = 13,
        stripGap = 1,
        stripPad = 2,
        stripVPad = 1,
        stripMin = 14,
    },
    normal = {
        cellW = 164,
        cellH = 61,
        gap = 4,
        pad = 10,
        titleH = 26,
        nameSize = 14,
        pctSize = 13,
        barH = 7,
        iconS = 16,
        iconMax = 4,
        innerPad = 6,
        nameY = 4,
        barGap = 3,
        iconGap = 3,
        titleBtnW = 64,
        titleBtnH = 18,
        classHeaderH = 16,
        classBarW = 3,
        stripH = 24,
        stripBtn = 17,
        stripGap = 2,
        stripPad = 3,
        stripVPad = 1,
        stripMin = 18,
    },
}

function L.NormalizeSize(frameSize)
    if frameSize == "normal" then
        return "normal"
    end
    return "compact"
end

function L.NormalizeOrder(order)
    if order == "class" then
        return "class"
    end
    return "raid"
end

function L.ClassKey(unit)
    if type(unit) ~= "table" then
        return "UNKNOWN"
    end
    local c = unit.classFile or unit.class
    if type(c) == "string" and c ~= "" then
        return string.upper(c)
    end
    return "UNKNOWN"
end

function L.ClassColor(classFile)
    local key = classFile
    if type(key) == "string" then
        key = string.upper(key)
    end
    return L.CLASS_COLORS[key] or L.CLASS_COLORS.UNKNOWN
end

function L.ClassShort(classFile)
    local key = classFile
    if type(key) == "string" then
        key = string.upper(key)
    end
    return L.CLASS_SHORT[key] or L.CLASS_SHORT.UNKNOWN
end

function L.ClassHeaderTextColor(classFile)
    local c = L.ClassColor(classFile)
    local lum = 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3]
    if lum > 0.55 then
        return 0.10, 0.10, 0.12
    end
    return 0.95, 0.95, 0.93
end

function L.Metrics(frameSize)
    return SIZES[L.NormalizeSize(frameSize)]
end

-- 0.2.0 spell strip directly under each square: line 1 = 7 spell buttons,
-- line 2 = 3 blessing buttons (Might, Kings, Wisdom).
L.STRIP_LINES = { 7, 3 }
L.STRIP_SLOTS = 10

function L.StripHeight(frameSize, strip)
    if not strip then
        return 0
    end
    return L.Metrics(frameSize).stripH * #L.STRIP_LINES
end

-- Distance from the top of one square to the top of the square below it.
function L.RowPitch(frameSize, strip)
    local m = L.Metrics(frameSize)
    return m.cellH + L.StripHeight(frameSize, strip) + m.gap
end

function L.GridCounts(mode)
    if mode == "raid" then
        return L.RAID_COLS, L.RAID_ROWS
    end
    return L.PARTY_COLS, L.PARTY_ROWS
end

function L.WindowSize(frameSize, mode, visibleRows, visibleCols, order, strip)
    local m = L.Metrics(frameSize)
    local cols, rows = L.GridCounts(mode)
    local isClass = L.NormalizeOrder(order) == "class"
    if visibleCols and visibleCols > 0 then
        cols = visibleCols
    end
    if visibleRows and visibleRows > 0 then
        if isClass or visibleRows < rows then
            rows = visibleRows
        end
    end
    if cols < 1 then cols = 1 end
    if rows < 1 then rows = 1 end
    local gridW = cols * m.cellW + (cols - 1) * m.gap
    local gridH = rows * (m.cellH + L.StripHeight(frameSize, strip)) + (rows - 1) * m.gap
    local header = 0
    if isClass then
        header = (m.classHeaderH or 12) + 1
    end
    local w = m.pad * 2 + gridW
    -- Narrow grids (a 5-person party column) still need room for the title and the Options/Hide chips.
    local minW = L.MinWindowWidth(frameSize)
    if w < minW then
        w = minW
    end
    local h = m.titleH + m.pad + header + gridH + m.pad
    return w, h, gridW, gridH
end

function L.MinWindowWidth(frameSize)
    local m = L.Metrics(frameSize)
    return m.pad + 88 + 8 + m.titleBtnW * 2 + m.pad
end

function L.GridOrigin(frameSize, order)
    local m = L.Metrics(frameSize)
    local gy = m.titleH + (m.pad > 6 and (m.pad - 2) or m.pad)
    if L.NormalizeOrder(order) == "class" then
        gy = gy + (m.classHeaderH or 12) + 1
    end
    return m.pad, gy
end

function L.HeaderOrigin(frameSize)
    local m = L.Metrics(frameSize)
    return m.pad, m.titleH + (m.pad > 6 and (m.pad - 2) or m.pad)
end

function L.CellRect(frameSize, col, row, order, strip)
    -- col and row are 1-based. Returns x, y, w, h inside the window.
    local m = L.Metrics(frameSize)
    local gx, gy = L.GridOrigin(frameSize, order)
    local x = gx + (col - 1) * (m.cellW + m.gap)
    local y = gy + (row - 1) * L.RowPitch(frameSize, strip)
    return { name = "cell-" .. col .. "-" .. row, x = x, y = y, w = m.cellW, h = m.cellH }
end

-- The strip sits directly under its square, same width.
function L.StripRect(frameSize, col, row, order)
    local m = L.Metrics(frameSize)
    local cell = L.CellRect(frameSize, col, row, order, true)
    return { name = "strip-" .. col .. "-" .. row, x = cell.x, y = cell.y + m.cellH, w = m.cellW, h = L.StripHeight(frameSize, true) }
end

-- 0.3.1: the spell buttons fill the strip under a square and resize to how many
-- are showing. The strip area is fixed (cellW wide, two lines high). Buttons are
-- squares inside that area, never below m.stripMin (14 px compact, 18 px normal).
-- The two lines of 0.2.0 stay apart: line 1 = spells (slots 1..STRIP_LINES[1]),
-- line 2 = blessings (the rest). After per-player hiding, the buttons are sized by
-- the longer line: a full compact spell line of 7 gets 15 px (7*15 + 6 = 111 of 116),
-- a full normal line 20 px. When one group is empty (all blessings hidden, or all
-- spells hidden) the other group is laid out alone and may use both rows or one
-- bigger row, whichever gives the bigger button; Cleanse-only (one button) is one
-- big button. Rows are centered. Relative to the strip's top-left.
function L.StripArea(frameSize)
    local m = L.Metrics(frameSize)
    local vpad = m.stripVPad or 1
    return {
        x = m.stripPad,
        y = vpad,
        w = m.cellW - m.stripPad * 2,
        h = L.StripHeight(frameSize, true) - vpad * 2,
    }
end

-- Which of the two lines slot k (1-based, full set) belongs to.
function L.SlotLine(k)
    if k <= (L.STRIP_LINES[1] or 7) then
        return 1
    end
    return 2
end

local function CenteredRow(rects, k, count, size, gap, a, y, line)
    local rowW = count * size + (count - 1) * gap
    local x0 = a.x + math.floor((a.w - rowW) / 2)
    for c = 1, count do
        k = k + 1
        rects[k] = { name = "spell-" .. k, x = x0 + (c - 1) * (size + gap), y = y, w = size, h = size, line = line }
    end
    return k
end

-- One group alone: one row, or two rows when that gives the bigger button.
local function SingleGroup(m, a, n)
    local gap = m.stripGap
    local best
    for rows = 1, 2 do
        if rows <= n then
            local per = math.ceil(n / rows)
            local sw = math.floor((a.w - (per - 1) * gap) / per)
            local sh = math.floor((a.h - (rows - 1) * gap) / rows)
            local s = math.min(sw, sh)
            if not best or s > best.size then
                best = { rows = rows, perRow = per, size = s }
            end
        end
    end
    local shown = n
    if best.size < m.stripMin then
        -- More buttons than fit at the minimum size (not reachable with 10 slots).
        local rows = (2 * m.stripMin + gap <= a.h) and 2 or 1
        local per = math.floor((a.w + gap) / (m.stripMin + gap))
        best = { rows = rows, perRow = per, size = m.stripMin }
        shown = math.min(n, per * rows)
    end
    local s, rows = best.size, best.rows
    local rects = {}
    local blockH = rows * s + (rows - 1) * gap
    local y0 = a.y + math.floor((a.h - blockH) / 2)
    local k = 0
    for r = 1, rows do
        local count = math.min(best.perRow, shown - k)
        if count < 1 then break end
        k = CenteredRow(rects, k, count, s, gap, a, y0 + (r - 1) * (s + gap), r)
    end
    return rects, { rows = rows, perRow = best.perRow, size = s, shown = shown, overflow = n - shown }
end

-- nSpells = buttons on line 1, nBless = buttons on line 2 (default 0). Returns
-- rects (spells first, then blessings, each in slot order) and info
-- { rows, perRow, size, shown, overflow, lines }.
function L.StripLayout(frameSize, nSpells, nBless)
    local m = L.Metrics(frameSize)
    local a = L.StripArea(frameSize)
    local gap = m.stripGap
    local n1 = math.max(0, math.floor(tonumber(nSpells) or 0))
    local n2 = math.max(0, math.floor(tonumber(nBless) or 0))
    if n1 + n2 < 1 then
        return {}, { rows = 0, perRow = 0, size = 0, shown = 0, overflow = 0, lines = 0 }
    end
    if n1 < 1 or n2 < 1 then
        local rects, info = SingleGroup(m, a, n1 + n2)
        info.lines = info.rows
        return rects, info
    end
    -- Both lines: size by the longer line, never taller than half the area.
    local longer = math.max(n1, n2)
    local sw = math.floor((a.w - (longer - 1) * gap) / longer)
    local sh = math.floor((a.h - gap) / 2)
    local s = math.max(math.min(sw, sh), m.stripMin)
    local blockH = 2 * s + gap
    local y0 = a.y + math.floor((a.h - blockH) / 2)
    local rects = {}
    local k = CenteredRow(rects, 0, n1, s, gap, a, y0, 1)
    CenteredRow(rects, k, n2, s, gap, a, y0 + s + gap, 2)
    return rects, { rows = 2, perRow = longer, size = s, shown = n1 + n2, overflow = 0, lines = 2 }
end

-- Button k (1-based) of the full set (all STRIP_SLOTS showing).
function L.StripButtonRect(frameSize, k)
    local rects = L.StripLayout(frameSize, L.STRIP_LINES[1], L.STRIP_SLOTS - L.STRIP_LINES[1])
    return rects[k]
end

-- 0.3.0: which slots a player's frame shows. keys = slot keys in order; hidden =
-- set of keys Tim turned off for this player (nil = default, all). When the
-- player has a debuff Cleanse can remove (cureActive), only the Cleanse slot,
-- even if it was turned off for that player.
function L.VisibleSlots(keys, hidden, cureActive, cleanseKey)
    cleanseKey = cleanseKey or "cleanse"
    local out = {}
    if cureActive then
        for i = 1, #keys do
            if keys[i] == cleanseKey then
                out[1] = i
            end
        end
        return out
    end
    for i = 1, #keys do
        if not (hidden and hidden[keys[i]]) then
            out[#out + 1] = i
        end
    end
    return out
end

-- 0.2.0 split groups: each column (a raid group, or a class block in By class)
-- gets its own small window with a drag handle on top. One column of squares.
L.GROUP_PAD = 3

function L.GroupHandleH(frameSize)
    return (L.NormalizeSize(frameSize) == "normal") and 16 or 14
end

function L.GroupWindowSize(frameSize, rows, strip)
    local m = L.Metrics(frameSize)
    if not rows or rows < 1 then rows = 1 end
    local p = L.GROUP_PAD
    local w = p * 2 + m.cellW
    local h = L.GroupHandleH(frameSize) + p + rows * (m.cellH + L.StripHeight(frameSize, strip)) + (rows - 1) * m.gap + p
    return w, h
end

function L.GroupHandleRect(frameSize, rows, strip)
    local w = L.GroupWindowSize(frameSize, rows, strip)
    return { name = "groupHandle", x = 0, y = 0, w = w, h = L.GroupHandleH(frameSize) }
end

function L.GroupCellRect(frameSize, row, strip)
    local m = L.Metrics(frameSize)
    local p = L.GROUP_PAD
    local y = L.GroupHandleH(frameSize) + p + (row - 1) * L.RowPitch(frameSize, strip)
    return { name = "gcell-" .. row, x = p, y = y, w = m.cellW, h = m.cellH }
end

function L.GroupStripRect(frameSize, row)
    local m = L.Metrics(frameSize)
    local cell = L.GroupCellRect(frameSize, row, true)
    return { name = "gstrip-" .. row, x = cell.x, y = cell.y + m.cellH, w = m.cellW, h = L.StripHeight(frameSize, true) }
end

-- Rects inside one group window, for layout QC.
function L.GroupRects(frameSize, rows, strip)
    local w, h = L.GroupWindowSize(frameSize, rows, strip)
    local rects = { L.GroupHandleRect(frameSize, rows, strip) }
    for r = 1, rows do
        rects[#rects + 1] = L.GroupCellRect(frameSize, r, strip)
        if strip then
            rects[#rects + 1] = L.GroupStripRect(frameSize, r)
        end
    end
    return rects, w, h
end

-- 0.7.0: Cooldowns tab content. Home owns the master switch and the shared
-- out-of-combat box. The Boss tab owns Boss look sliders.
L.FLASH_LOOK_ROWS = {
    { kind = "countdown", label = "On CD box" },
    { kind = "flash", label = "Available box" },
    { kind = "proc", label = "Proc popup" },
}
L.TAB_CONTENT_W = 736
-- 0.8.1: Cooldowns tab also holds the Mana Consumable Reminders card.
L.TAB_CONTENT_H = 654

function L.FlashPanelRects(count, procCount)
    local spellCount = count or 0
    -- Full 736 px tab content. 13 spells use 2 columns of 7 and 6 rows so
    -- "Divine Intervention" (20 characters) and "Blessing of Protection"
    -- (23 characters) never clip.
    local cols = spellCount > 7 and 2 or 1
    local w = L.TAB_CONTENT_W
    local rowH = 24
    local nameH = 16
    local soundH = 14
    local spellPitch = nameH + soundH
    local y = 4
    local half = math.floor((w - 32) / 2)
    local countdown = { name = "countdown", x = 16, y = y, w = half - 8, h = rowH, label = "Show countdown after cast" }
    local stayUntilUsed = { name = "stayUntilUsed", x = 16 + half, y = y, w = half - 8, h = rowH, label = "Stay until used" }
    y = y + rowH + 6
    local cdHeader = { name = "cdHeader", x = 16, y = y, w = w - 32, h = 18 }
    y = y + 20
    local rows, soundBtns, soundTests, cdChecks, availChecks = {}, {}, {}, {}, {}
    local spellRows = cols == 2 and math.ceil(spellCount / 2) or spellCount
    if spellRows < 1 then
        spellRows = 1
    end
    local gutter = 12
    local colW = cols == 2 and math.floor((w - 32 - gutter) / 2) or (w - 32)
    local testW = 36
    local soundGap = 4
    local soundW = colW - testW - soundGap
    local cdW, availW, pickGap = 62, 58, 4
    for i = 1, spellCount do
        local col, row
        if cols == 2 then
            col = math.floor((i - 1) / spellRows)
            row = (i - 1) % spellRows
        else
            col, row = 0, i - 1
        end
        local x = 16 + col * (colW + gutter)
        local cellY = y + row * spellPitch
        local nameW = colW - cdW - availW - pickGap * 2
        rows[i] = { name = "row-" .. i, x = x, y = cellY, w = nameW, h = nameH }
        cdChecks[i] = {
            name = "cdCheck-" .. i, x = x + nameW + pickGap, y = cellY, w = cdW, h = nameH,
            label = "On CD",
        }
        availChecks[i] = {
            name = "availCheck-" .. i, x = x + nameW + pickGap + cdW + pickGap, y = cellY,
            w = availW, h = nameH, label = "Avail",
        }
        soundBtns[i] = {
            name = "sound-" .. i, x = x, y = cellY + nameH, w = soundW, h = soundH,
            label = "Sound: Bell / Auction",
        }
        soundTests[i] = {
            name = "soundTest-" .. i, x = x + soundW + soundGap, y = cellY + nameH,
            w = testW, h = soundH, label = "Play",
        }
    end
    y = y + spellRows * spellPitch + 4
    local procHeader = { name = "procHeader", x = 16, y = y, w = w - 32, h = 18 }
    y = y + 20
    local procRows = {}
    for i = 1, (procCount or 0) do
        procRows[i] = { name = "proc-" .. i, x = 28, y = y + (i - 1) * rowH, w = w - 44, h = rowH }
    end
    y = y + (procCount or 0) * rowH + 2
    -- Compact Look: 3 rows, Size and Opacity steppers side by side.
    local lookHeader = { name = "lookHeader", x = 16, y = y, w = 80, h = 18 }
    local sizeHead = { name = "sizeHead", x = 150, y = y, w = 70, h = 18 }
    local alphaHead = { name = "alphaHead", x = 280, y = y, w = 76, h = 18 }
    y = y + 20
    local lookRows = {}
    local lookPitch = 22
    for i = 1, #L.FLASH_LOOK_ROWS do
        local ry = y + (i - 1) * lookPitch
        lookRows[i] = {
            kind = L.FLASH_LOOK_ROWS[i].kind,
            label = { name = "lookLabel-" .. i, x = 16, y = ry, w = 128, h = 20, text = L.FLASH_LOOK_ROWS[i].label },
            sizeMinus = { name = "sizeMinus-" .. i, x = 150, y = ry, w = 18, h = 20 },
            sizeValue = { name = "sizeValue-" .. i, x = 170, y = ry, w = 36, h = 20 },
            sizePlus = { name = "sizePlus-" .. i, x = 208, y = ry, w = 18, h = 20 },
            alphaMinus = { name = "alphaMinus-" .. i, x = 280, y = ry, w = 18, h = 20 },
            alphaValue = { name = "alphaValue-" .. i, x = 300, y = ry, w = 36, h = 20 },
            alphaPlus = { name = "alphaPlus-" .. i, x = 338, y = ry, w = 18, h = 20 },
        }
    end
    y = y + #L.FLASH_LOOK_ROWS * lookPitch + 2
    local preview = { name = "preview", x = 16, y = y, w = 150, h = 24, label = "Preview and move" }
    local savePreview = { name = "savePreview", x = 172, y = y, w = 80, h = 24, label = "Save" }
    local cancelPreview = { name = "cancelPreview", x = 258, y = y, w = 80, h = 24, label = "Cancel" }
    local resetLook = { name = "resetLook", x = 344, y = y, w = 110, h = 24, label = "Reset look" }
    local test = { name = "test", x = 460, y = y, w = 80, h = 24, label = "Test" }
    y = y + 24 + 6
    local help = { name = "help", x = 16, y = y, w = w - 32, h = 24 }
    local slash = { name = "slash", x = 16, y = y + 26, w = w - 32, h = 16 }
    local h = y + 26 + 16
    return {
        window = { name = "window", x = 0, y = 0, w = w, h = h },
        countdown = countdown,
        stayUntilUsed = stayUntilUsed,
        cdHeader = cdHeader,
        rows = rows,
        cdChecks = cdChecks,
        availChecks = availChecks,
        soundBtns = soundBtns,
        soundTests = soundTests,
        procHeader = procHeader,
        procRows = procRows,
        lookHeader = lookHeader,
        sizeHead = sizeHead,
        alphaHead = alphaHead,
        lookRows = lookRows,
        preview = preview,
        savePreview = savePreview,
        cancelPreview = cancelPreview,
        resetLook = resetLook,
        test = test,
        help = help,
        slash = slash,
    }
end

-- The Cooldowns tab, including the countdown and Stay until used checkboxes.
-- Every pair must be clear, labels must fit at 7 px per character, and the
-- content must stay inside the 556 px tab height.
function L.FlashPanelIssues(count, procCount)
    local r = L.FlashPanelRects(count, procCount)
    local list = {}
    local function add(rect)
        if type(rect) == "table" and type(rect.x) == "number" and type(rect.w) == "number" and rect.name ~= "window" then
            list[#list + 1] = rect
        end
    end
    add(r.countdown)
    add(r.stayUntilUsed)
    add(r.cdHeader)
    add(r.procHeader)
    add(r.lookHeader)
    add(r.sizeHead)
    add(r.alphaHead)
    add(r.preview)
    add(r.savePreview)
    add(r.cancelPreview)
    add(r.resetLook)
    add(r.test)
    add(r.help)
    add(r.slash)
    for i = 1, #(r.rows or {}) do
        add(r.rows[i])
    end
    for i = 1, #(r.cdChecks or {}) do
        add(r.cdChecks[i])
    end
    for i = 1, #(r.availChecks or {}) do
        add(r.availChecks[i])
    end
    for i = 1, #(r.soundBtns or {}) do
        add(r.soundBtns[i])
    end
    for i = 1, #(r.soundTests or {}) do
        add(r.soundTests[i])
    end
    for i = 1, #(r.procRows or {}) do
        add(r.procRows[i])
    end
    for i = 1, #(r.lookRows or {}) do
        local row = r.lookRows[i]
        add(row.label)
        add(row.sizeMinus)
        add(row.sizeValue)
        add(row.sizePlus)
        add(row.alphaMinus)
        add(row.alphaValue)
        add(row.alphaPlus)
    end
    local issues = {}
    local function skip(a, b)
        local an, bn = a.name, b.name
        -- "Look" is the row title; Size and Opacity sit on that same line.
        if an == "lookHeader" and (bn == "sizeHead" or bn == "alphaHead") then
            return true
        end
        if bn == "lookHeader" and (an == "sizeHead" or an == "alphaHead") then
            return true
        end
        return false
    end
    for i = 1, #list do
        local a = list[i]
        if a.x < -0.5 or a.y < -0.5 or a.x + a.w > r.window.w + 0.5 or a.y + a.h > r.window.h + 0.5 then
            issues[#issues + 1] = "outside " .. tostring(a.name)
        end
        for j = i + 1, #list do
            local b = list[j]
            local overlap = not (a.x + a.w <= b.x + 0.5 or b.x + b.w <= a.x + 0.5
                or a.y + a.h <= b.y + 0.5 or b.y + b.h <= a.y + 0.5)
            if overlap and not skip(a, b) then
                issues[#issues + 1] = "overlap " .. tostring(a.name) .. " " .. tostring(b.name)
            end
        end
    end
    local label = r.countdown and r.countdown.label
    if type(label) == "string" and #label * 7 > (r.countdown.w - 28) + 0.5 then
        issues[#issues + 1] = "clip countdown"
    end
    local stayLabel = r.stayUntilUsed and r.stayUntilUsed.label
    if type(stayLabel) == "string" and #stayLabel * 7 > (r.stayUntilUsed.w - 28) + 0.5 then
        issues[#issues + 1] = "clip stayUntilUsed"
    end
    if type(r.preview.label) == "string" and #r.preview.label * 7 > r.preview.w + 0.5 then
        issues[#issues + 1] = "clip preview"
    end
    if type(r.savePreview.label) == "string" and #r.savePreview.label * 7 > r.savePreview.w + 0.5 then
        issues[#issues + 1] = "clip savePreview"
    end
    if type(r.cancelPreview.label) == "string" and #r.cancelPreview.label * 7 > r.cancelPreview.w + 0.5 then
        issues[#issues + 1] = "clip cancelPreview"
    end
    if type(r.resetLook.label) == "string" and #r.resetLook.label * 7 > r.resetLook.w + 0.5 then
        issues[#issues + 1] = "clip resetLook"
    end
    if type(r.test.label) == "string" and #r.test.label * 7 > r.test.w + 0.5 then
        issues[#issues + 1] = "clip test"
    end
    for i = 1, #(r.soundBtns or {}) do
        local btn = r.soundBtns[i]
        if type(btn.label) == "string" and #btn.label * 7 > btn.w + 0.5 then
            issues[#issues + 1] = "clip " .. tostring(btn.name)
        end
    end
    for i = 1, #(r.cdChecks or {}) do
        local btn = r.cdChecks[i]
        if type(btn.label) == "string" and #btn.label * 7 > (btn.w - 20) + 0.5 then
            issues[#issues + 1] = "clip " .. tostring(btn.name)
        end
    end
    for i = 1, #(r.availChecks or {}) do
        local btn = r.availChecks[i]
        if type(btn.label) == "string" and #btn.label * 7 > (btn.w - 20) + 0.5 then
            issues[#issues + 1] = "clip " .. tostring(btn.name)
        end
    end
    -- Longest paladin names: "Blessing of Protection" (23) and
    -- "Divine Intervention" (20). Both must fit at 7 px per character.
    for i = 1, #(r.rows or {}) do
        local row = r.rows[i]
        if row.w < 23 * 7 - 0.5 then
            issues[#issues + 1] = "clip " .. tostring(row.name)
        end
        if row.w < 20 * 7 - 0.5 then
            issues[#issues + 1] = "clip divine " .. tostring(row.name)
        end
    end
    for i = 1, #(r.lookRows or {}) do
        local lab = r.lookRows[i] and r.lookRows[i].label
        local text = lab and lab.text
        if type(text) == "string" and #text * 7 > lab.w + 0.5 then
            issues[#issues + 1] = "clip " .. tostring(lab.name)
        end
    end
    -- Paladin cooldown controls stay in the original 556 px block. The 0.8.1
    -- mana card sits under that block; the tab content height covers both.
    if r.window.h > 556 then
        issues[#issues + 1] = "tall " .. tostring(r.window.h)
    end
    if r.window.w ~= (L.TAB_CONTENT_W or 736) then
        issues[#issues + 1] = "width " .. tostring(r.window.w)
    end
    return issues
end

-- 0.8.1: Mana Consumable Reminders card. y0 is the top of the card.
function L.ManaRemindRects(y0)
    y0 = y0 or 8
    local w = L.TAB_CONTENT_W or 736
    local header = { name = "manaHeader", x = 16, y = y0, w = w - 32, h = 14, label = "Mana Consumable Reminders" }
    local potion = { name = "manaPotion", x = 16, y = y0 + 16, w = 420, h = 16, label = "Major Mana Potion reminder" }
    local rune = { name = "manaRune", x = 16, y = y0 + 34, w = 420, h = 16, label = "Dark Rune reminder" }
    local groupCombat = { name = "manaGroupCombat", x = 16, y = y0 + 52, w = 420, h = 16, label = "Only in combat in a party or raid" }
    local trackW = w - 32
    local thresholdLabel = { name = "manaThresholdLabel", x = 16, y = y0 + 70, w = 560, h = 12, label = "Show when mana is at or below" }
    local thresholdValue = { name = "manaThresholdValue", x = 672, y = y0 + 70, w = 48, h = 12 }
    local threshold = { name = "manaThreshold", x = 16, y = y0 + 82, w = trackW, h = 12 }
    local potionSizeLabel = { name = "manaPotionSizeLabel", x = 16, y = y0 + 96, w = 560, h = 12, label = "Potion icon size" }
    local potionSizeValue = { name = "manaPotionSizeValue", x = 672, y = y0 + 96, w = 48, h = 12 }
    local potionSize = { name = "manaPotionSize", x = 16, y = y0 + 108, w = trackW, h = 12 }
    local runeSizeLabel = { name = "manaRuneSizeLabel", x = 16, y = y0 + 122, w = 560, h = 12, label = "Rune icon size" }
    local runeSizeValue = { name = "manaRuneSizeValue", x = 672, y = y0 + 122, w = 48, h = 12 }
    local runeSize = { name = "manaRuneSize", x = 16, y = y0 + 134, w = trackW, h = 12 }
    local moveHud = { name = "manaMoveHud", x = 16, y = y0 + 146, w = 150, h = 20, label = "Move HUD Boxes" }
    local resetPos = { name = "manaResetPos", x = 174, y = y0 + 146, w = 130, h = 20, label = "Reset position" }
    local help = {
        name = "manaHelp", x = 16, y = y0 + 166, w = w - 32, h = 12,
        label = "Move HUD Boxes if these icons overlap another alert, such as the compact boss cast style.",
    }
    local h = (y0 + 166 + 12) - y0
    return {
        window = { name = "manaWindow", x = 0, y = y0, w = w, h = h },
        header = header,
        potion = potion,
        rune = rune,
        groupCombat = groupCombat,
        thresholdLabel = thresholdLabel,
        threshold = threshold,
        thresholdValue = thresholdValue,
        potionSizeLabel = potionSizeLabel,
        potionSize = potionSize,
        potionSizeValue = potionSizeValue,
        runeSizeLabel = runeSizeLabel,
        runeSize = runeSize,
        runeSizeValue = runeSizeValue,
        moveHud = moveHud,
        resetPos = resetPos,
        help = help,
    }
end

function L.CooldownsTabHeight(paladin)
    local flashH = 8
    if paladin then
        flashH = L.FlashPanelRects(13, 1).window.h
    end
    local card = L.ManaRemindRects(flashH + 2)
    return card.window.y + card.window.h
end

function L.ManaRemindIssues(y0)
    local r = L.ManaRemindRects(y0)
    local list = {
        r.header, r.potion, r.rune, r.groupCombat,
        r.thresholdLabel, r.threshold, r.thresholdValue,
        r.potionSizeLabel, r.potionSize, r.potionSizeValue,
        r.runeSizeLabel, r.runeSize, r.runeSizeValue,
        r.moveHud, r.resetPos, r.help,
    }
    local issues = {}
    for i = 1, #list do
        local a = list[i]
        if a.x < -0.5 or a.y < -0.5 or a.x + a.w > (L.TAB_CONTENT_W or 736) + 0.5 then
            issues[#issues + 1] = "outside " .. tostring(a.name)
        end
        if a.y + a.h > (L.TAB_CONTENT_H or 654) + 0.5 then
            issues[#issues + 1] = "tall " .. tostring(a.name)
        end
        for j = i + 1, #list do
            local b = list[j]
            local overlap = not (a.x + a.w <= b.x + 0.5 or b.x + b.w <= a.x + 0.5
                or a.y + a.h <= b.y + 0.5 or b.y + b.h <= a.y + 0.5)
            if overlap then
                issues[#issues + 1] = "overlap " .. tostring(a.name) .. " " .. tostring(b.name)
            end
        end
    end
    local function clip(rect)
        if type(rect.label) == "string" and #rect.label * 7 > rect.w + 0.5 then
            issues[#issues + 1] = "clip " .. tostring(rect.name)
        end
    end
    clip(r.potion)
    clip(r.rune)
    clip(r.groupCombat)
    clip(r.thresholdLabel)
    clip(r.potionSizeLabel)
    clip(r.runeSizeLabel)
    clip(r.moveHud)
    clip(r.resetPos)
    clip(r.help)
    if L.CooldownsTabHeight(true) > (L.TAB_CONTENT_H or 654) then
        issues[#issues + 1] = "tab tall " .. tostring(L.CooldownsTabHeight(true))
    end
    return issues
end

function L.ClassHeaderRect(frameSize, col)
    local m = L.Metrics(frameSize)
    local gx, hy = L.HeaderOrigin(frameSize)
    local x = gx + (col - 1) * (m.cellW + m.gap)
    return {
        name = "classHeader-" .. col,
        x = x,
        y = hy,
        w = m.cellW,
        h = m.classHeaderH or 12,
    }
end

function L.CellInner(frameSize)
    local m = L.Metrics(frameSize)
    local p = m.innerPad
    local nameH = m.nameSize + 2
    local barY = m.nameY + nameH + m.barGap
    local iconY = barY + m.barH + 2
    if iconY + m.iconS > m.cellH - 1 then
        iconY = m.cellH - 1 - m.iconS
    end
    return {
        name = { x = p, y = m.nameY, w = m.cellW - p * 2, h = nameH, tooltip = true },
        bar = { x = p, y = barY, w = m.cellW - p * 2, h = m.barH },
        iconY = iconY,
        iconS = m.iconS,
        iconGap = m.iconGap,
        iconMax = m.iconMax,
        innerPad = p,
    }
end

-- Pixels left for the name once the percent column (and an optional class bar)
-- is reserved. Frames.lua anchors the name's right edge innerPad+28 from the
-- cell's right edge. name.w from CellInner is the full inner width.
function L.NameBudget(frameSize, classBarW)
    local inner = L.CellInner(frameSize)
    local m = L.Metrics(frameSize)
    local bar = (type(classBarW) == "number" and classBarW > 0) and classBarW or 0
    local pctCol = (m.innerPad or 0) + 28
    local budget = inner.name.w - bar - pctCol
    if budget < 24 then
        budget = 24
    end
    return budget, m.nameSize or 11
end

-- Byte index just after one UTF-8 character starting at i. A broken byte is
-- one character so a bad name cannot loop. Continuation bytes are not a cut.
local function Utf8Next(s, i)
    local b = s:byte(i)
    if not b then
        return nil
    end
    local len = 1
    if b >= 240 and b <= 247 then
        len = 4
    elseif b >= 224 and b <= 239 then
        len = 3
    elseif b >= 192 and b <= 223 then
        len = 2
    end
    if i + len - 1 > #s then
        return i + 1
    end
    for j = 1, len - 1 do
        local c = s:byte(i + j)
        if not c or c < 128 or c >= 192 then
            return i + 1
        end
    end
    return i + len
end

-- Shorten a plain name so it stays inside budget pixels. A capital is about
-- 0.62em in the small game font. The cut is on a character, never mid-letter
-- (an accented name is more than one byte). Names that fit are unchanged.
function L.FitName(name, widthPx, fontPx)
    if type(name) ~= "string" or name == "" then
        return ""
    end
    if type(fontPx) ~= "number" or fontPx <= 0 then
        fontPx = 11
    end
    if type(widthPx) ~= "number" or widthPx <= 0 then
        widthPx = 48
    end
    local maxChars = math.floor(widthPx / (fontPx * 0.62))
    if maxChars < 1 then
        maxChars = 1
    end
    local stops = {}
    local i = 1
    while i <= #name do
        local n = Utf8Next(name, i)
        stops[#stops + 1] = n - 1
        i = n
    end
    if #stops <= maxChars then
        return name
    end
    if maxChars == 1 then
        return "."
    end
    return name:sub(1, stops[maxChars - 1]) .. "."
end

function L.TitleBar(frameSize, windowW)
    local m = L.Metrics(frameSize)
    return {
        bar = { name = "titleBar", x = 0, y = 0, w = windowW, h = m.titleH },
        options = { name = "optionsBtn", x = windowW - m.pad - m.titleBtnW * 2 - 6, y = (m.titleH - m.titleBtnH) / 2, w = m.titleBtnW, h = m.titleBtnH },
        close = { name = "closeBtn", x = windowW - m.pad - m.titleBtnW, y = (m.titleH - m.titleBtnH) / 2, w = m.titleBtnW, h = m.titleBtnH },
        title = { name = "titleText", x = 8, y = 2, w = (windowW - m.pad - m.titleBtnW * 2 - 6) - 8 - 6, h = m.titleH - 4, tooltip = true },
    }
end

-- 0.7.0: one opaque 760 x 620 tabbed options window. SETTINGS_H_MAX is raised
-- from 600 to 620 on purpose so the six tabs and 556 px content fit.
-- 0.8.1: Cooldowns tab grows for the Mana Consumable Reminders card.
L.SETTINGS_W = 760
L.SETTINGS_H = 720
L.SETTINGS_H_MAX = 720
L.OPTIONS_TABS = {
    { key = "home", label = "Home" },
    { key = "cooldowns", label = "Cooldowns" },
    { key = "boss", label = "Boss" },
    { key = "debuffs", label = "Debuffs" },
    { key = "range", label = "Range" },
    { key = "raid", label = "Raid Frames" },
    { key = "prot", label = "Prot" },
}

function L.OptionsTabOk(key)
    if type(key) ~= "string" then
        return false
    end
    for i = 1, #L.OPTIONS_TABS do
        if L.OPTIONS_TABS[i].key == key then
            return true
        end
    end
    return false
end

function L.SettingsRects()
    local w, h = L.SETTINGS_W, L.SETTINGS_H
    local tabs = {}
    local nTabs = #L.OPTIONS_TABS
    local tabGap = 3
    local tabX = 10
    local tabW = math.floor((L.SETTINGS_W - tabX * 2 - (nTabs - 1) * tabGap) / nTabs)
    for i = 1, #L.OPTIONS_TABS do
        tabs[i] = {
            name = "tab-" .. L.OPTIONS_TABS[i].key,
            key = L.OPTIONS_TABS[i].key,
            x = tabX + (i - 1) * (tabW + tabGap),
            y = 32,
            w = tabW,
            h = 26,
            label = L.OPTIONS_TABS[i].label,
        }
    end
    return {
        window = { name = "settings", x = 0, y = 0, w = w, h = h },
        titleBar = { name = "settingsTitleBar", x = 0, y = 0, w = w, h = 28 },
        title = { name = "settingsTitle", x = 16, y = 4, w = 260, h = 20 },
        slash = { name = "settingsSlash", x = 300, y = 6, w = w - 300 - 48, h = 16, label = "Opens with: /frf options" },
        close = { name = "settingsClose", x = w - 36, y = 6, w = 22, h = 18 },
        tabs = tabs,
        content = { name = "settingsContent", x = 12, y = 60, w = L.TAB_CONTENT_W, h = L.TAB_CONTENT_H },
        -- Home tab (coords relative to the content frame).
        homeFlash = { name = "homeFlash", x = 8, y = 12, w = 520, h = 26, label = "Cooldown & Proc alerts" },
        homeFlashSettings = { name = "homeFlashSettings", x = 540, y = 12, w = 100, h = 26, label = "Settings" },
        homeBoss = { name = "homeBoss", x = 8, y = 44, w = 520, h = 26, label = "Boss & Dungeon Callouts" },
        homeBossSettings = { name = "homeBossSettings", x = 540, y = 44, w = 100, h = 26, label = "Settings" },
        homeDebuff = { name = "homeDebuff", x = 8, y = 76, w = 520, h = 26, label = "Raid Debuff Focus" },
        homeDebuffSettings = { name = "homeDebuffSettings", x = 540, y = 76, w = 100, h = 26, label = "Settings" },
        homeRange = { name = "homeRange", x = 8, y = 108, w = 520, h = 26, label = "8-yard Range" },
        homeRangeSettings = { name = "homeRangeSettings", x = 540, y = 108, w = 100, h = 26, label = "Settings" },
        hideBgHonorBar = { name = "hideBgHonorBar", x = 8, y = 140, w = 520, h = 26, label = "Hide PvP Honor bar" },
        showBoxesOoc = { name = "showBoxesOoc", x = 8, y = 184, w = 640, h = 26, label = "Show alert boxes out of combat" },
        moveHud = { name = "moveHud", x = 8, y = 228, w = 150, h = 26, label = "Move HUD boxes" },
        testAlerts = { name = "testAlerts", x = 166, y = 228, w = 120, h = 26, label = "Test alerts" },
        resetLook = { name = "resetLook", x = 294, y = 228, w = 140, h = 26, label = "Reset alert look" },
        cmdChip = { name = "cmdChip", x = 442, y = 228, w = 150, h = 26, label = "Slash commands..." },
    }
end

function L.RaidFramesTabRects()
    return {
        showFrames = { name = "showFrames", x = 8, y = 8, w = 360, h = 26, label = "Show FRF raid frames" },
        showFramesNote = { name = "showFramesNote", x = 8, y = 36, w = 720, h = 16, label = "The remaining settings only apply when using FRF's own raid grid." },
        sizeLabel = { name = "sizeLabel", x = 8, y = 56, w = 200, h = 20, label = "Frame size" },
        compact = { name = "sizeCompact", x = 8, y = 78, w = 88, h = 26, label = "Compact" },
        normal = { name = "sizeNormal", x = 104, y = 78, w = 88, h = 26, label = "Normal" },
        sizeHelp = { name = "sizeHelp", x = 8, y = 108, w = 720, h = 16, label = "Compact is the default. This is saved on this character." },
        orderLabel = { name = "orderLabel", x = 8, y = 128, w = 200, h = 20, label = "Order" },
        raidOrder = { name = "orderRaid", x = 8, y = 150, w = 120, h = 26, label = "Raid order" },
        byClass = { name = "orderClass", x = 136, y = 150, w = 100, h = 26, label = "By class" },
        orderHelp = { name = "orderHelp", x = 8, y = 180, w = 720, h = 16, label = "By class groups squares into class blocks. The layout changes when you leave combat. This is saved on this character." },
        healthLabel = { name = "healthLabel", x = 8, y = 200, w = 200, h = 20, label = "Health text" },
        percent = { name = "healthPercent", x = 8, y = 222, w = 88, h = 26, label = "Percent" },
        deficit = { name = "healthDeficit", x = 104, y = 222, w = 88, h = 26, label = "Deficit" },
        onlyDispel = { name = "onlyDispel", x = 8, y = 254, w = 380, h = 26, label = "Show only dispellable debuffs" },
        spellBar = { name = "spellBar", x = 8, y = 282, w = 380, h = 26, label = "Spell buttons under each square (paladin)" },
        split = { name = "split", x = 8, y = 310, w = 270, h = 26, label = "Split groups (drag each group anywhere)" },
        splitReset = { name = "splitReset", x = 284, y = 310, w = 104, h = 26, label = "Reset places" },
        picker = { name = "picker", x = 8, y = 340, w = 212, h = 26, label = "Per-player buttons..." },
        cleanseOnly = { name = "cleanseOnly", x = 8, y = 368, w = 420, h = 26, label = "Only Cleanse when a debuff it removes is on a player" },
        pins = { name = "pins", x = 8, y = 396, w = 160, h = 26, label = "Pinned frames..." },
        pinLock = { name = "pinLock", x = 176, y = 396, w = 212, h = 26, label = "Lock pinned frames" },
        retOn = { name = "retOn", x = 8, y = 424, w = 360, h = 26, label = "Ret rotation bar (click-to-cast grid)" },
        retChip = { name = "retChip", x = 376, y = 424, w = 180, h = 26, label = "Ret rotation helper..." },
        pinnedOnly = { name = "pinnedOnly", x = 8, y = 452, w = 380, h = 26, label = "Pinned only (hide full raid)" },
        clickHelp = { name = "clickHelp", x = 8, y = 482, w = 720, h = 70, label = "Left-click a square to target that player. Click a spell button under a square to cast it on that player (highest rank you know). Divine Intervention needs Shift + click. Blessings: Shift + click for the Greater Blessing. Right-click a square for Pin to own frame and Set focus; Ctrl + right-click a square sets focus, also in combat. Shift + right-click a square to choose that player's spell buttons. A colored outline means that player has a debuff you can remove; with Cleanse only on, that frame shows just Cleanse. Split groups: drag a group by its name bar. Pinned frames: drag one by its name bar; each has its own spell buttons." },
    }
end

-- 0.4.1: the Slash commands window (opened by the "Slash commands..." chip in
-- options). Two columns, one row per command: the command, then what it does.
-- Row pitch 20 (a 14 px line plus a 6 px gap; 0.4.1 to 0.5.0: 22). 0.6.0 adds
-- 3 boss rows; at 20 the 26 rows keep the window at 596 (<= 600). 0.6.1 adds a
-- 4th boss row; at 19 (gap 5) the 27 rows keep the window at 589.
-- 0.6.15 adds 2 range rows; at 18 (gap 4) the 29 rows keep the window at 598.
-- 0.6.22 adds /frf honorbar. Keep 17 px rows. 0.8.0 adds /frf prot; 33 rows
-- fit under 620 by tightening the gap above the help line and the bottom pad.
L.CMD_ROW_H = 17

function L.SlashWindowRects(n)
    n = n or #L.COMMANDS
    local w = 560
    local cmdW = 190
    local y = 32
    local rows = {}
    for i = 1, n do
        local ry = y + (i - 1) * L.CMD_ROW_H
        rows[i] = {
            cmd = { name = "cmd-" .. i, x = 16, y = ry, w = cmdW, h = L.CMD_ROW_H },
            desc = { name = "cmdDesc-" .. i, x = 16 + cmdW + 12, y = ry, w = w - 32 - cmdW - 12, h = L.CMD_ROW_H },
        }
    end
    y = y + n * L.CMD_ROW_H + 2
    local help = { name = "slashHelp", x = 16, y = y, w = w - 32, h = 16, label = "/frf help lists these in chat too." }
    local h = y + 16 + 6
    return {
        window = { name = "window", x = 0, y = 0, w = w, h = h },
        titleBar = { name = "titleBar", x = 0, y = 0, w = w, h = 28 },
        close = { name = "close", x = w - 28, y = 2, w = 24, h = 24 },
        rows = rows, help = help,
    }
end

-- Every /frf command, shown in the options window (and checked against the
-- slash handler by the sim). { command, what it does }.
L.COMMANDS = {
    { "/frf options", "this window (Home or last tab)" },
    { "/frf on, off, toggle", "show or hide the frames" },
    { "/frf compact, normal", "square size" },
    { "/frf order, class", "raid order or by class" },
    { "/frf spells on, off, toggle", "spell buttons under the squares: on or off (saved)" },
    { "/frf buttons [name]", "choose spell buttons per player" },
    { "/frf cleanse on, off", "only Cleanse when it can remove a debuff" },
    { "/frf split on, off, reset", "split groups" },
    { "/frf pin [name]", "pin a player to their own frame (no name: your target)" },
    { "/frf unpin [name]", "remove a pinned frame (no name: your target)" },
    { "/frf pins", "pinned frames window" },
    { "/frf pins lock, unlock, reset", "lock pinned frames, or move them all back" },
    { "/frf pins size 50-200", "pinned frame size in percent" },
    { "/frf pins buttons [name]", "spell buttons on one pinned frame" },
    { "/frf flash", "Cooldowns tab; drag any alert at any time" },
    { "/frf flash on, off", "on or off even with the frames hidden" },
    { "/frf alerts move, reset, test", "alert look, preview, reset places" },
    { "/frf move", "Move HUD boxes; drag any shown box, then Done moving" },
    { "/frf ret", "Ret rotation helper window (all its settings)" },
    { "/frf ret on, off, toggle", "Ret rotation bar on or off (off by default)" },
    { "/frf ret lock, unlock, reset", "lock the Ret bar, or move it back" },
    { "/frf ret size 32-64, sound, log", "Ret button size, alert sound on/off, readings" },
    { "/frf boss", "Boss tab (casts, emotes, debuffs)" },
    { "/frf boss on, off, test", "cast flash on or off; testemote; announceemotes on|off" },
    { "/frf boss unlock, lock, style", "resize grips; drag alerts anytime; style" },
    { "/frf boss trash, debuffs", "trash, debuffs, emotes: on or off (each off by default)" },
    { "/frf pinned, pinned on, off", "Pinned only: hide the full raid, keep the pinned frames" },
    { "/frf range, range options", "every range reading in chat; Range tab" },
    { "/frf debuffs", "Debuffs tab (off by default)" },
    { "/frf range boss, players, marks", "on or off; also bands, sound, warn, reset" },
    { "/frf honorbar on, off", "hide Honor bar everywhere (default off)" },
    { "/frf log, log on, off, help, talents", "event log; commands in chat; talent ranks" },
    { "/frf prot, mode, lock, probe", "Prot HUD; st/aoe/ot; tanks; unlock to drag; API probe" },
}

-- 0.7.0: Range tab content. The "Drag anytime" chip is gone; the indicator
-- is always movable. Marks draw only on FRF squares and pinned squares.
function L.RangeRects()
    local w = L.TAB_CONTENT_W or 736
    local rowW = 520
    local y = 12
    local function row(name, label)
        local r = { name = name, x = 16, y = y, w = rowW, h = 26, label = label }
        y = y + 32
        return r
    end
    local t = {}
    t.window = { name = "window", x = 0, y = 0, w = w, h = 0 }
    t.boss = row("boss", "Boss 8-yard indicator (target, boss1-5)")
    t.bands = row("bands", "Show bands 0-8, 8-13, 13+")
    t.warnLabel = { name = "warnLabel", x = 16, y = y + 4, w = 50, h = 18, label = "Warn:" }
    t.warnShow = { name = "warnShow", x = 72, y = y, w = 90, h = 26, label = "Just show" }
    t.warnInside = { name = "warnInside", x = 168, y = y, w = 90, h = 26, label = "Inside 8" }
    t.warnOutside = { name = "warnOutside", x = 264, y = y, w = 92, h = 26, label = "Outside 8" }
    y = y + 32
    t.sound = row("sound", "Sound when a warning starts")
    t.players = row("players", "Player 8-yard count (spread check)")
    t.marks = row("marks", "Mark players within 8 (needs the player count)")
    t.marksNote = { name = "marksNote", x = 40, y = y - 4, w = 680, h = 16, label = "Draws only on FRF squares and pinned squares." }
    y = y + 16
    t.reset = { name = "reset", x = 16, y = y + 4, w = 120, h = 26, label = "Reset place" }
    y = y + 4 + 26 + 10
    t.help = { name = "help", x = 16, y = y, w = w - 32, h = 70, label = "Bands, not exact yards. Item ranges count the boss's size: with a big boss like Onyxia, inside 8 starts farther from her center. Player counts can show ? in combat in raids. /frf range prints every raw reading." }
    y = y + 70 + 12
    t.window.h = y
    return t
end

function L.RangeRectList()
    local t = L.RangeRects()
    local list = {}
    for _, k in ipairs({ "boss", "bands", "warnLabel", "warnShow", "warnInside", "warnOutside",
        "sound", "players", "marks", "marksNote", "reset", "help" }) do
        list[#list + 1] = t[k]
    end
    return list, t.window.w, t.window.h
end

-- Per-player spell button picker: player stepper, one check row per spell slot,
-- three buttons, help, status and the slash command line.
function L.PickerRects(n)
    n = n or L.STRIP_SLOTS
    local w = 300
    local rowH = 24
    local y = 40
    local prev = { name = "prev", x = 16, y = y, w = 28, h = 24 }
    local nameBox = { name = "player", x = 50, y = y, w = w - 100, h = 24 }
    local nextBtn = { name = "next", x = w - 44, y = y, w = 28, h = 24 }
    y = y + 24 + 8
    local rows = {}
    for i = 1, n do
        rows[i] = { name = "row-" .. i, x = 24, y = y + (i - 1) * rowH, w = w - 48, h = rowH }
    end
    y = y + n * rowH + 8
    local hideAll = { name = "hideAll", x = 16, y = y, w = 82, h = 24 }
    local reset = { name = "reset", x = 104, y = y, w = 90, h = 24 }
    local resetAll = { name = "resetAll", x = 200, y = y, w = 84, h = 24 }
    y = y + 24 + 8
    local help = { name = "help", x = 16, y = y, w = w - 32, h = 48 }
    y = y + 48 + 2
    local status = { name = "status", x = 16, y = y, w = w - 32, h = 30 }
    y = y + 30 + 2
    local slash = { name = "slash", x = 16, y = y, w = w - 32, h = 16 }
    local h = y + 16 + 12
    return {
        window = { name = "window", x = 0, y = 0, w = w, h = h },
        titleBar = { name = "titleBar", x = 0, y = 0, w = w, h = 28 },
        close = { name = "close", x = w - 28, y = 2, w = 24, h = 24 },
        prev = prev, player = nameBox, next = nextBtn, rows = rows,
        hideAll = hideAll, reset = reset, resetAll = resetAll,
        help = help, status = status, slash = slash,
    }
end

-- Icon menu (right-click on the minimap icon): 8 rows, labels <= 26 chars
-- so nothing clips inside the 186 px label slot. Left-click still shows or
-- hides the raid frames.
L.MENU_ENTRIES = {
    { key = "options", label = "Options...", slash = "/frf options" },
    { key = "flashOn", label = "Cooldown alerts: on", slash = "/frf flash on, off" },
    { key = "bossOn", label = "Boss callouts: on", slash = "/frf boss on, off" },
    { key = "debuffOn", label = "Raid Debuff Focus: on", slash = "/frf debuffs on, off" },
    { key = "rangeOn", label = "Range checks: on", slash = "/frf range boss, players" },
    { key = "honorOn", label = "Hide PvP Honor bar: on", slash = "/frf honorbar" },
    { key = "moveHud", label = "Move HUD boxes", slash = "/frf move" },
    { key = "secureButtons", label = "Raid / Pins buttons: off", slash = "/frf pinned buttons" },
}

function L.MenuRects(n)
    n = n or #L.MENU_ENTRIES
    local w, rowH, pad = 330, 22, 6
    local rows = {}
    for i = 1, n do
        rows[i] = {
            name = "menuRow-" .. i, x = pad, y = pad + (i - 1) * rowH, w = w - pad * 2, h = rowH,
            label = { name = "menuLabel-" .. i, x = pad + 6, y = pad + (i - 1) * rowH + 3, w = 186, h = 16 },
            slash = { name = "menuSlash-" .. i, x = pad + 196, y = pad + (i - 1) * rowH + 3, w = w - pad * 2 - 196 - 4, h = 16 },
        }
    end
    return { window = { name = "menu", x = 0, y = 0, w = w, h = pad * 2 + n * rowH }, rows = rows }
end

-- Place units in raid/group order, or in class blocks when order is "class".
-- No health sort. units is a list of
-- { unit = "raid3", subgroup = 1, index = 3, classFile = "MAGE" }.
-- Returns a list of { unit, col, row, index, classFile }.
function L.PlaceUnits(mode, units, order)
    local placed = {}
    if L.NormalizeOrder(order) == "class" then
        local buckets = {}
        local seenExtra = {}
        for i = 1, #units do
            local u = units[i]
            local key = L.ClassKey(u)
            if not buckets[key] then
                buckets[key] = {}
                if not L.CLASS_SHORT[key] then
                    seenExtra[#seenExtra + 1] = key
                end
            end
            buckets[key][#buckets[key] + 1] = u
        end
        local col = 0
        local function placeClass(key)
            local list = buckets[key]
            if not list or #list == 0 then
                return
            end
            col = col + 1
            for r = 1, #list do
                local u = list[r]
                placed[#placed + 1] = {
                    unit = u.unit,
                    col = col,
                    row = r,
                    index = u.index,
                    classFile = key,
                }
            end
        end
        for i = 1, #L.CLASS_ORDER do
            placeClass(L.CLASS_ORDER[i])
        end
        for i = 1, #seenExtra do
            placeClass(seenExtra[i])
        end
        placeClass("UNKNOWN")
        return placed
    end

    local cols, rows = L.GridCounts(mode)
    if mode == "raid" then
        local used = {}
        for i = 1, #units do
            local u = units[i]
            local col = tonumber(u.subgroup) or 1
            if col < 1 then col = 1 end
            if col > cols then col = cols end
            used[col] = (used[col] or 0) + 1
            local row = used[col]
            if row <= rows then
                placed[#placed + 1] = {
                    unit = u.unit,
                    col = col,
                    row = row,
                    index = u.index,
                    classFile = L.ClassKey(u),
                }
            else
                local msg = "not shown: " .. tostring(u.unit) .. " is player " .. tostring(row)
                    .. " in group " .. tostring(col) .. " (only " .. tostring(rows) .. " fit)"
                local FR = _G.ForeverRaidFrames
                if FR and FR.Log then
                    FR.Log("layout", msg)
                end
            end
        end
    else
        for i = 1, #units do
            if i <= rows then
                local u = units[i]
                placed[#placed + 1] = {
                    unit = u.unit,
                    col = 1,
                    row = i,
                    index = u.index or i,
                    classFile = L.ClassKey(u),
                }
            end
        end
    end
    return placed
end

function L.UsedExtent(placed)
    local cols, rows = 0, 0
    for i = 1, #(placed or {}) do
        local p = placed[i]
        if p.col and p.col > cols then cols = p.col end
        if p.row and p.row > rows then rows = p.row end
    end
    if cols < 1 then cols = 1 end
    if rows < 1 then rows = 1 end
    return cols, rows
end

function L.RectIssues(rects, winW, winH)
    local issues = {}
    for i = 1, #rects do
        local a = rects[i]
        if a.x < -0.5 or a.y < -0.5 or (a.x + a.w) > winW + 0.5 or (a.y + a.h) > winH + 0.5 then
            issues[#issues + 1] = "outside " .. tostring(a.name)
        end
        for j = i + 1, #rects do
            local b = rects[j]
            local overlap = not (a.x + a.w <= b.x + 0.5 or b.x + b.w <= a.x + 0.5
                or a.y + a.h <= b.y + 0.5 or b.y + b.h <= a.y + 0.5)
            if overlap then
                issues[#issues + 1] = "overlap " .. tostring(a.name) .. " " .. tostring(b.name)
            end
        end
    end
    return issues
end

function L.GridRects(frameSize, mode, visibleRows, visibleCols, order, strip)
    local w, h = L.WindowSize(frameSize, mode, visibleRows, visibleCols, order, strip)
    local cols, rows = L.GridCounts(mode)
    local isClass = L.NormalizeOrder(order) == "class"
    if visibleCols and visibleCols > 0 then
        cols = visibleCols
    end
    if visibleRows and visibleRows > 0 then
        if isClass or visibleRows < rows then
            rows = visibleRows
        end
    end
    local rects = {}
    local title = L.TitleBar(frameSize, w)
    rects[#rects + 1] = title.bar
    -- Title buttons sit on the title bar; they are not scored as overlaps with the bar.
    if isClass then
        for c = 1, cols do
            rects[#rects + 1] = L.ClassHeaderRect(frameSize, c)
        end
    end
    for c = 1, cols do
        for r = 1, rows do
            rects[#rects + 1] = L.CellRect(frameSize, c, r, order, strip)
            if strip then
                rects[#rects + 1] = L.StripRect(frameSize, c, r, order)
            end
        end
    end
    return rects, w, h
end

-- 0.4.0 pinned frames: one player each, in its own movable frame. Same look as a
-- split-group window with one row: a name bar to drag, the square, the strip.
L.MAX_PINS = 10
L.PIN_SCALE_MIN, L.PIN_SCALE_MAX, L.PIN_SCALE_STEP = 0.5, 2.0, 0.1
L.PIN_GAP = 6

function L.PinWindowSize(frameSize, strip)
    return L.GroupWindowSize(frameSize, 1, strip)
end

function L.PinRects(frameSize, strip)
    local w, h = L.PinWindowSize(frameSize, strip)
    local rects = {
        handle = L.GroupHandleRect(frameSize, 1, strip),
        cell = L.GroupCellRect(frameSize, 1, strip),
    }
    if strip then
        rects.strip = L.GroupStripRect(frameSize, 1)
    end
    rects.handle.name = "pinHandle"
    rects.cell.name = "pinCell"
    if rects.strip then
        rects.strip.name = "pinStrip"
    end
    return rects, w, h
end

function L.ClampPinScale(v)
    v = tonumber(v)
    if not v then
        return 1.0
    end
    if v < L.PIN_SCALE_MIN then v = L.PIN_SCALE_MIN end
    if v > L.PIN_SCALE_MAX then v = L.PIN_SCALE_MAX end
    return math.floor(v * 10 + 0.5) / 10
end

-- Saved place of a pinned frame. ONE stated unit: the frame's top-left corner as
-- a fraction of the screen (UIParent), measured from the bottom-left (0..1 both
-- ways). The same spot on screen whatever the UI scale or the pinned frame size.
-- Conversion to the positioned frame's own units (SetPoint offsets are in the
-- frame's units): offset = fraction * parentSize * parentEff / frameEff.
local function clamp01(v)
    if v < 0 then return 0 end
    if v > 1 then return 1 end
    return v
end
L.Clamp01 = clamp01

-- fx, fy -> SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y) offsets.
function L.PinOffsets(fx, fy, parentW, parentH, parentEff, frameEff)
    if not (fx and fy and parentW and parentH and parentEff and frameEff) or frameEff <= 0 then
        return nil
    end
    local x = clamp01(fx) * parentW * parentEff / frameEff
    local y = clamp01(fy) * parentH * parentEff / frameEff
    return x, y
end

-- The frame's GetLeft()/GetTop() (its own units) -> fractions.
function L.PinFractions(left, top, frameEff, parentW, parentH, parentEff)
    if not (left and top and frameEff and parentW and parentH and parentEff) then
        return nil
    end
    if parentW <= 0 or parentH <= 0 or parentEff <= 0 then
        return nil
    end
    local fx = left * frameEff / (parentW * parentEff)
    local fy = top * frameEff / (parentH * parentEff)
    return clamp01(fx), clamp01(fy)
end

-- Default place for pin slot n (1-based) when none is saved: a column a third of
-- the way across the screen, one frame under the other.
function L.PinDefaultSpot(slot)
    slot = tonumber(slot) or 1
    local fy = 0.80 - (slot - 1) * 0.085
    local fx = 0.32
    if fy < 0.12 then
        fx = 0.46
        fy = 0.80 - (slot - 9) * 0.085
    end
    return fx, fy
end

-- Right-click menu on a square or a pinned frame: header + up to 8 rows.
L.UNIT_MENU_W = 236
L.UNIT_MENU_ROW_H = 22
L.UNIT_MENU_PAD = 6

function L.UnitMenuRects(n)
    n = n or 8
    local w, rowH, pad = L.UNIT_MENU_W, L.UNIT_MENU_ROW_H, L.UNIT_MENU_PAD
    local header = { name = "unitMenuHeader", x = pad, y = pad, w = w - pad * 2, h = 18 }
    local rows = {}
    local y0 = pad + 18 + 2
    for i = 1, n do
        rows[i] = { name = "unitMenuRow-" .. i, x = pad, y = y0 + (i - 1) * rowH, w = w - pad * 2, h = rowH }
    end
    return { window = { name = "unitMenu", x = 0, y = 0, w = w, h = y0 + n * rowH + pad }, header = header, rows = rows }
end

-- Pinned frames window: one row per pin, then the shared controls.
function L.PinsPanelRects(n)
    n = n or L.MAX_PINS
    local w = 470
    local rowH = 24
    local y = 40
    local rows = {}
    for i = 1, n do
        local ry = y + (i - 1) * rowH
        rows[i] = {
            name = { name = "pinName-" .. i, x = 16, y = ry + 3, w = 132, h = 18, tooltip = true },
            status = { name = "pinStatus-" .. i, x = 152, y = ry + 3, w = 96, h = 18, tooltip = true },
            buttons = { name = "pinButtons-" .. i, x = 252, y = ry + 1, w = 70, h = 22 },
            place = { name = "pinPlace-" .. i, x = 326, y = ry + 1, w = 64, h = 22 },
            unpin = { name = "pinUnpin-" .. i, x = 394, y = ry + 1, w = 60, h = 22 },
        }
    end
    y = y + n * rowH + 10
    local empty = { name = "pinsEmpty", x = 16, y = 44, w = w - 32, h = 18 }
    local pinTarget = { name = "pinTarget", x = 16, y = y, w = 120, h = 24 }
    local lock = { name = "pinLockBtn", x = 142, y = y, w = 112, h = 24 }
    local resetAll = { name = "pinResetAll", x = 260, y = y, w = 194, h = 24 }
    y = y + 24 + 8
    local sizeLabel = { name = "pinSizeLabel", x = 16, y = y + 3, w = 120, h = 18 }
    local sizeDown = { name = "pinSizeDown", x = 142, y = y, w = 28, h = 24 }
    local sizeValue = { name = "pinSizeValue", x = 174, y = y + 3, w = 52, h = 18 }
    local sizeUp = { name = "pinSizeUp", x = 230, y = y, w = 28, h = 24 }
    y = y + 24 + 8
    local help = { name = "pinsHelp", x = 16, y = y, w = w - 32, h = 44 }
    y = y + 44 + 2
    local status = { name = "pinsStatus", x = 16, y = y, w = w - 32, h = 30 }
    y = y + 30 + 2
    local slash = { name = "pinsSlash", x = 16, y = y, w = w - 32, h = 16 }
    local h = y + 16 + 12
    return {
        window = { name = "window", x = 0, y = 0, w = w, h = h },
        titleBar = { name = "titleBar", x = 0, y = 0, w = w, h = 28 },
        close = { name = "close", x = w - 28, y = 2, w = 24, h = 24 },
        rows = rows, empty = empty,
        pinTarget = pinTarget, lock = lock, resetAll = resetAll,
        sizeLabel = sizeLabel, sizeDown = sizeDown, sizeValue = sizeValue, sizeUp = sizeUp,
        help = help, status = status, slash = slash,
    }
end


-- 0.4.0 fix (lesson 81): the main window and the split group windows keep their
-- place as a screen fraction too, the same unit as the pinned frames: the
-- window's top-left corner as a share of the screen (UIParent), from the
-- bottom-left. Older saves hold a SetPoint(point, UIParent, relPoint, x, y);
-- L.LegacyTopLeftFractions turns that into the same fraction, using the scale
-- and screen size at the moment of the migration, so the window stays where it
-- was on screen.
local ANCHOR_X = { TOPLEFT = 0, LEFT = 0, BOTTOMLEFT = 0, TOP = 0.5, CENTER = 0.5, BOTTOM = 0.5,
    TOPRIGHT = 1, RIGHT = 1, BOTTOMRIGHT = 1 }
local ANCHOR_Y = { BOTTOMLEFT = 0, BOTTOM = 0, BOTTOMRIGHT = 0, LEFT = 0.5, CENTER = 0.5, RIGHT = 0.5,
    TOPLEFT = 1, TOP = 1, TOPRIGHT = 1 }

function L.AnchorNeedsSize(point)
    local ax, ay = ANCHOR_X[point], ANCHOR_Y[point]
    if not ax then
        return true
    end
    return ax ~= 0 or ay ~= 1
end

-- point/relPoint/x/y (offsets in the frame's own units) -> fx, fy of the
-- frame's top-left. fw, fh: frame size in its own units (only needed when the
-- frame's own point is not TOPLEFT). parentW/parentH: UIParent size in its units.
function L.LegacyTopLeftFractions(point, relPoint, x, y, fw, fh, parentW, parentH, parentEff, frameEff)
    local ax, ay = ANCHOR_X[point], ANCHOR_Y[point]
    local rx, ry = ANCHOR_X[relPoint], ANCHOR_Y[relPoint]
    if not (ax and rx) or type(x) ~= "number" or type(y) ~= "number" then
        return nil
    end
    if not (parentW and parentH and parentEff and frameEff) then
        return nil
    end
    if parentW <= 0 or parentH <= 0 or parentEff <= 0 or frameEff <= 0 then
        return nil
    end
    if L.AnchorNeedsSize(point) and not (fw and fh) then
        return nil
    end
    fw, fh = fw or 0, fh or 0
    local k = frameEff / parentEff
    -- Top-left of the frame, in UIParent units from the bottom-left of the screen.
    local tlx = rx * parentW + x * k - ax * fw * k
    local tly = ry * parentH + y * k + (1 - ay) * fh * k
    return tlx / parentW, tly / parentH
end

return L
