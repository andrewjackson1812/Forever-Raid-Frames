-- ForeverRaidFrames 0.2.0 — layout numbers. Pure Lua, no WoW APIs.
-- 0.2.0: optional spell-button strip under each square (strip = true).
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
        cellW = 100,
        cellH = 32,
        gap = 2,
        pad = 8,
        titleH = 22,
        nameSize = 11,
        pctSize = 10,
        barH = 4,
        iconS = 9,
        iconMax = 3,
        innerPad = 4,
        nameY = 2,
        barGap = 1,
        iconGap = 2,
        titleBtnW = 56,
        titleBtnH = 16,
        classHeaderH = 12,
        classBarW = 2,
        stripH = 15,
        stripBtn = 13,
        stripGap = 1,
        stripPad = 2,
    },
    normal = {
        cellW = 140,
        cellH = 52,
        gap = 4,
        pad = 10,
        titleH = 26,
        nameSize = 14,
        pctSize = 13,
        barH = 7,
        iconS = 14,
        iconMax = 4,
        innerPad = 6,
        nameY = 4,
        barGap = 3,
        iconGap = 3,
        titleBtnW = 64,
        titleBtnH = 18,
        classHeaderH = 16,
        classBarW = 3,
        stripH = 20,
        stripBtn = 17,
        stripGap = 2,
        stripPad = 3,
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

-- Button k (1-based) inside a strip, relative to the strip's top-left.
function L.StripButtonRect(frameSize, k)
    local m = L.Metrics(frameSize)
    local line, col = 1, k
    while L.STRIP_LINES[line] and col > L.STRIP_LINES[line] do
        col = col - L.STRIP_LINES[line]
        line = line + 1
    end
    local x = m.stripPad + (col - 1) * (m.stripBtn + m.stripGap)
    local y = (line - 1) * m.stripH + math.floor((m.stripH - m.stripBtn) / 2)
    return { name = "spell-" .. k, x = x, y = y, w = m.stripBtn, h = m.stripBtn, line = line }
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

-- 0.2.0 cooldown-flash panel: master toggle, one row per spell, a Test button.
function L.FlashPanelRects(count, procCount)
    local w = 300
    local rowH = 24
    local y = 40
    local master = { name = "master", x = 16, y = y, w = w - 32, h = rowH }
    y = y + rowH + 6
    local cdHeader = { name = "cdHeader", x = 16, y = y, w = w - 32, h = 18 }
    y = y + 20
    local rows = {}
    for i = 1, (count or 0) do
        rows[i] = { name = "row-" .. i, x = 28, y = y + (i - 1) * rowH, w = w - 44, h = rowH }
    end
    y = y + (count or 0) * rowH + 8
    local procHeader = { name = "procHeader", x = 16, y = y, w = w - 32, h = 18 }
    y = y + 20
    local procRows = {}
    for i = 1, (procCount or 0) do
        procRows[i] = { name = "proc-" .. i, x = 28, y = y + (i - 1) * rowH, w = w - 44, h = rowH }
    end
    y = y + (procCount or 0) * rowH + 8
    -- Look: one line per alert with a Size and an Opacity stepper.
    local lookHeader = { name = "lookHeader", x = 16, y = y, w = w - 32, h = 18 }
    local sizeHead = { name = "sizeHead", x = 128, y = y, w = 70, h = 18 }
    local alphaHead = { name = "alphaHead", x = 208, y = y, w = 76, h = 18 }
    y = y + 22
    local lookRows = {}
    for i = 1, 2 do
        local ry = y + (i - 1) * 26
        lookRows[i] = {
            label = { name = "lookLabel-" .. i, x = 28, y = ry, w = 96, h = 22 },
            sizeMinus = { name = "sizeMinus-" .. i, x = 128, y = ry, w = 18, h = 22 },
            sizeValue = { name = "sizeValue-" .. i, x = 148, y = ry, w = 36, h = 22 },
            sizePlus = { name = "sizePlus-" .. i, x = 186, y = ry, w = 18, h = 22 },
            alphaMinus = { name = "alphaMinus-" .. i, x = 212, y = ry, w = 18, h = 22 },
            alphaValue = { name = "alphaValue-" .. i, x = 232, y = ry, w = 36, h = 22 },
            alphaPlus = { name = "alphaPlus-" .. i, x = 270, y = ry, w = 18, h = 22 },
        }
    end
    y = y + 2 * 26 + 6
    local move = { name = "move", x = 16, y = y, w = 130, h = 24 }
    local resetLook = { name = "resetLook", x = 154, y = y, w = 130, h = 24 }
    y = y + 24 + 12
    local test = { name = "test", x = 16, y = y, w = 100, h = 24 }
    local help = { name = "help", x = 16, y = y + 32, w = w - 32, h = 36 }
    local h = y + 32 + 36 + 12
    return {
        window = { name = "window", x = 0, y = 0, w = w, h = h },
        titleBar = { name = "titleBar", x = 0, y = 0, w = w, h = 28 },
        close = { name = "close", x = w - 28, y = 2, w = 24, h = 24 },
        master = master,
        cdHeader = cdHeader,
        rows = rows,
        procHeader = procHeader,
        procRows = procRows,
        lookHeader = lookHeader,
        sizeHead = sizeHead,
        alphaHead = alphaHead,
        lookRows = lookRows,
        move = move,
        resetLook = resetLook,
        test = test,
        help = help,
    }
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

function L.TitleBar(frameSize, windowW)
    local m = L.Metrics(frameSize)
    return {
        bar = { name = "titleBar", x = 0, y = 0, w = windowW, h = m.titleH },
        options = { name = "optionsBtn", x = windowW - m.pad - m.titleBtnW * 2 - 6, y = (m.titleH - m.titleBtnH) / 2, w = m.titleBtnW, h = m.titleBtnH },
        close = { name = "closeBtn", x = windowW - m.pad - m.titleBtnW, y = (m.titleH - m.titleBtnH) / 2, w = m.titleBtnW, h = m.titleBtnH },
        title = { name = "titleText", x = 8, y = 2, w = (windowW - m.pad - m.titleBtnW * 2 - 6) - 8 - 6, h = m.titleH - 4, tooltip = true },
    }
end

-- Settings panel packing (fixed window).
L.SETTINGS_W = 420
L.SETTINGS_H = 596

function L.SettingsRects()
    local w, h = L.SETTINGS_W, L.SETTINGS_H
    return {
        window = { name = "settings", x = 0, y = 0, w = w, h = h },
        titleBar = { name = "settingsTitleBar", x = 0, y = 0, w = w, h = 28 },
        title = { name = "settingsTitle", x = 16, y = 4, w = 260, h = 20 },
        close = { name = "settingsClose", x = w - 36, y = 6, w = 22, h = 18 },
        sizeLabel = { name = "sizeLabel", x = 20, y = 48, w = 200, h = 20, label = "Frame size" },
        compact = { name = "sizeCompact", x = 20, y = 74, w = 88, h = 26, label = "Compact" },
        normal = { name = "sizeNormal", x = 116, y = 74, w = 88, h = 26, label = "Normal" },
        sizeHelp = { name = "sizeHelp", x = 20, y = 106, w = 380, h = 28, label = "Compact is the default. This is saved on this character." },
        orderLabel = { name = "orderLabel", x = 20, y = 140, w = 200, h = 20, label = "Order" },
        raidOrder = { name = "orderRaid", x = 20, y = 166, w = 120, h = 26, label = "Raid order" },
        byClass = { name = "orderClass", x = 148, y = 166, w = 100, h = 26, label = "By class" },
        orderHelp = { name = "orderHelp", x = 20, y = 198, w = 380, h = 32, label = "By class groups squares into class blocks. The layout changes when you leave combat." },
        healthLabel = { name = "healthLabel", x = 20, y = 238, w = 200, h = 20, label = "Health text" },
        percent = { name = "healthPercent", x = 20, y = 264, w = 88, h = 26, label = "Percent" },
        deficit = { name = "healthDeficit", x = 116, y = 264, w = 88, h = 26, label = "Deficit" },
        onlyDispel = { name = "onlyDispel", x = 20, y = 306, w = 380, h = 36, label = "Show only dispellable debuffs" },
        spellBar = { name = "spellBar", x = 20, y = 348, w = 380, h = 36, label = "Spell buttons under each square (paladin)" },
        split = { name = "split", x = 20, y = 388, w = 270, h = 36, label = "Split groups (drag each group anywhere)" },
        splitReset = { name = "splitReset", x = 296, y = 393, w = 104, h = 26, label = "Reset places" },
        flash = { name = "flash", x = 20, y = 432, w = 160, h = 26, label = "Cooldown flash..." },
        clickHelp = { name = "clickHelp", x = 20, y = 468, w = 380, h = 108, label = "Left-click a square to target that player. Click a spell button to cast it on that player. Divine Intervention needs Shift + click. Blessings: Shift + click for the Greater Blessing." },
    }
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

return L
