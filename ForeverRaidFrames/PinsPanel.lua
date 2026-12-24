-- ForeverRaidFrames 0.4.2 — the Pinned frames window.
-- Lists every pinned frame (up to 10) with its status and, per row: its own
-- spell buttons, reset its place, unpin. Below: pin your target, lock or unlock
-- every pinned frame, move them all back, and the pinned frame size.
-- Opens with /frf pins, "Pinned frames..." in the options window, the minimap
-- icon menu or the right-click menu. Our own insecure window; closes on Escape.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

local PANEL = "ForeverRaidFramesPinsPanel"
local MAX = (L and L.MAX_PINS) or 10

local panel, rowsUI, emptyFS, lockBtn, sizeFS, statusFS
local lowerUI = {} -- 0.4.1: the controls under the pin rows, re-placed when the row count changes
local shownRows
local built = false

local function Plain(v)
    return F.Plain(v)
end

local function SetText(fs, text)
    if fs and fs.GetText and fs:GetText() ~= text then
        fs:SetText(text or "")
    end
end

local function MakeButton(parent, name, rect, text, onClick)
    local b = CreateFrame("Button", name, parent)
    b:EnableMouse(true)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    b:SetSize(rect.w, rect.h)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.18, 0.21, 0.27, 1)
    local hi = b:CreateTexture(nil, "HIGHLIGHT")
    hi:SetAllPoints()
    hi:SetColorTexture(1, 0.85, 0.4, 0.15)
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlightSmall)
    fs:SetPoint("CENTER")
    fs:SetWordWrap(false)
    fs:SetText(text)
    b.label = fs
    b:SetScript("OnClick", onClick)
    return b
end

local function MakeText(parent, rect, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(font or GameFontHighlightSmall)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    fs:SetSize(rect.w, rect.h)
    return fs
end

-- Status of one pinned player for the list.
function F.PinStatusText(name)
    local st = F.PinState and F.PinState(name) or nil
    if not st or not st.slot then
        return "After combat"
    end
    if not st.unit then
        return "Not in group"
    end
    if st.stale then
        return "After combat"
    end
    if UnitIsConnected then
        local c, tag = Plain(UnitIsConnected(st.unit))
        if tag == "ok" and not c then
            return "Offline"
        end
    end
    return "In group"
end

-- 0.4.1 (Claude review of 0.4.0, smaller note 3): the window is as tall as the
-- pins it lists (at least one row, for the "No pinned frames" line), not always
-- 10 rows. The top edge stays where it is when the height changes.
local function FitToPins(n)
    local rows = math.max(1, math.min(n, MAX))
    if rows == shownRows then
        return
    end
    shownRows = rows
    local r = L.PinsPanelRects(rows)
    local top, left
    if panel:IsShown() then
        top, left = panel:GetTop(), panel:GetLeft()
    end
    panel:SetHeight(r.window.h)
    if top and left then
        -- 0.4.2 (Claude review of 0.4.1, small note 2, lesson 81 direction):
        -- GetLeft()/GetTop() are already in this frame's own units, and SetPoint
        -- offsets are in the positioned frame's own units, so they are passed as
        -- they are. 0.4.1 used left * e / pe (UIParent units), which only matches
        -- while the panel has no scale of its own (e == pe).
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    for _, item in ipairs(lowerUI) do
        local rect = r[item.key]
        item.obj:ClearAllPoints()
        item.obj:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
    end
end

local function Refresh()
    if not built then
        return
    end
    local names = F.PinNames()
    FitToPins(#names)
    for i = 1, MAX do
        local ui = rowsUI[i]
        local name = names[i]
        ui.name = name
        if name then
            SetText(ui.nameFS, name)
            SetText(ui.statusFS, F.PinStatusText(name))
            ui.nameFS:Show()
            ui.statusFS:Show()
            ui.buttons:Show()
            ui.place:Show()
            ui.unpin:Show()
        else
            ui.nameFS:Hide()
            ui.statusFS:Hide()
            ui.buttons:Hide()
            ui.place:Hide()
            ui.unpin:Hide()
        end
    end
    if #names == 0 then
        emptyFS:Show()
    else
        emptyFS:Hide()
    end
    local locked = F.db and F.db.pinLock
    SetText(lockBtn.label, locked and "Unlock frames" or "Lock frames")
    local scale = (F.db and F.db.pinScale) or 1
    SetText(sizeFS, math.floor(scale * 100 + 0.5) .. "%")
    local line = #names .. " of " .. MAX .. " pinned."
    if locked then
        line = line .. " Locked: name bars do not drag."
    end
    if F.InLockdown() then
        line = line .. " In combat: changes apply when combat ends."
    end
    SetText(statusFS, line)
end
F.RefreshPinsPanel = function()
    if panel and panel:IsShown() then
        Refresh()
    end
end

local function Build()
    if built then
        return
    end
    local r = L.PinsPanelRects(MAX)
    panel = CreateFrame("Frame", PANEL, UIParent)
    panel:SetFrameStrata("DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(panel)
    end
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetSize(r.window.w, r.window.h)
    panel:SetPoint("CENTER", UIParent, "CENTER", 240, 0)
    panel:Hide()
    if type(_G.UISpecialFrames) == "table" then
        local frames, found = _G.UISpecialFrames, false
        for i = 1, #frames do
            if frames[i] == PANEL then
                found = true
                break
            end
        end
        if not found then
            frames[#frames + 1] = PANEL
        end
    end
    local titleBar = CreateFrame("Frame", PANEL .. "Title", panel)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        panel:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        panel:StopMovingOrSizing()
        if F.MarkOptionsMoved then
            F.MarkOptionsMoved(panel)
        end
    end)
    titleBar:SetPoint("TOPLEFT", panel, "TOPLEFT", r.titleBar.x, -r.titleBar.y)
    titleBar:SetSize(r.titleBar.w, r.titleBar.h)
    if F.PaintOptionsChrome then
        F.PaintOptionsChrome(panel, titleBar)
    else
        local bg = panel:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.07, 0.08, 0.11, 1)
        local tbg = titleBar:CreateTexture(nil, "ARTWORK")
        tbg:SetAllPoints()
        tbg:SetColorTexture(0.11, 0.13, 0.16, 1)
    end
    local title = titleBar:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(GameFontNormal)
    title:SetPoint("LEFT", titleBar, "LEFT", 12, 0)
    title:SetText("Pinned frames")
    -- Close: child of the title bar, a higher frame level so the drag bar
    -- cannot eat the click.
    local closeBtn = CreateFrame("Button", PANEL .. "Close", titleBar)
    closeBtn:EnableMouse(true)
    if type(closeBtn.RegisterForClicks) == "function" then
        closeBtn:RegisterForClicks("LeftButtonUp")
    end
    if type(closeBtn.SetFrameLevel) == "function" and type(titleBar.GetFrameLevel) == "function" then
        closeBtn:SetFrameLevel((titleBar:GetFrameLevel() or 1) + 5)
    end
    closeBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", r.close.x, -r.close.y)
    closeBtn:SetSize(r.close.w, r.close.h)
    local cfs = closeBtn:CreateFontString(nil, "OVERLAY")
    cfs:SetFontObject(GameFontHighlight)
    cfs:SetPoint("CENTER")
    cfs:SetText("X")
    closeBtn:SetScript("OnClick", function()
        panel:Hide()
    end)
    F.pinsPanelClose = closeBtn

    rowsUI = {}
    for i = 1, MAX do
        local rr = r.rows[i]
        local ui = {}
        ui.nameFS = MakeText(panel, rr.name, GameFontNormal)
        ui.nameFS:SetWordWrap(false)
        ui.statusFS = MakeText(panel, rr.status, GameFontDisableSmall)
        ui.statusFS:SetWordWrap(false)
        ui.buttons = MakeButton(panel, PANEL .. "Buttons" .. i, rr.buttons, "Buttons", function()
            if ui.name then
                F.OpenPinPicker(ui.name)
            end
        end)
        ui.place = MakeButton(panel, PANEL .. "Place" .. i, rr.place, "Re-place", function()
            if ui.name then
                F.ResetPinPlace(ui.name)
                Refresh()
            end
        end)
        ui.unpin = MakeButton(panel, PANEL .. "Unpin" .. i, rr.unpin, "Unpin", function()
            if ui.name then
                F.Unpin(ui.name)
                Refresh()
            end
        end)
        rowsUI[i] = ui
    end
    emptyFS = MakeText(panel, r.empty, GameFontDisableSmall)
    emptyFS:SetText("No pinned frames. Right-click a player's square and choose Pin to own frame.")

    lowerUI[#lowerUI + 1] = { key = "pinTarget", obj = MakeButton(panel, PANEL .. "PinTarget", r.pinTarget, "Pin my target", function()
        F.PinCommand("pin", nil)
        Refresh()
    end) }
    lockBtn = MakeButton(panel, PANEL .. "Lock", r.lock, "Lock frames", function()
        F.SetPinLock(not (F.db and F.db.pinLock))
        Refresh()
    end)
    lowerUI[#lowerUI + 1] = { key = "lock", obj = lockBtn }
    lowerUI[#lowerUI + 1] = { key = "resetAll", obj = MakeButton(panel, PANEL .. "ResetAll", r.resetAll, "Move all back to first spots", function()
        F.ResetAllPinPlaces()
        Refresh()
    end) }
    local sizeLabel = MakeText(panel, r.sizeLabel, GameFontHighlightSmall)
    sizeLabel:SetText("Pinned frame size")
    lowerUI[#lowerUI + 1] = { key = "sizeLabel", obj = sizeLabel }
    lowerUI[#lowerUI + 1] = { key = "sizeDown", obj = MakeButton(panel, PANEL .. "SizeDown", r.sizeDown, "-", function()
        F.SetPinScale(((F.db and F.db.pinScale) or 1) - L.PIN_SCALE_STEP)
        Refresh()
    end) }
    sizeFS = MakeText(panel, r.sizeValue, GameFontHighlightSmall, "CENTER")
    lowerUI[#lowerUI + 1] = { key = "sizeValue", obj = sizeFS }
    lowerUI[#lowerUI + 1] = { key = "sizeUp", obj = MakeButton(panel, PANEL .. "SizeUp", r.sizeUp, "+", function()
        F.SetPinScale(((F.db and F.db.pinScale) or 1) + L.PIN_SCALE_STEP)
        Refresh()
    end) }
    local help = MakeText(panel, r.help, GameFontDisableSmall)
    help:SetWordWrap(true)
    help:SetText("Drag a pinned frame by its name bar. Each pinned frame keeps its own spell buttons (Buttons); the player's square in the main frames does not change. A player who leaves or goes offline stays pinned, grayed out.")
    lowerUI[#lowerUI + 1] = { key = "help", obj = help }
    statusFS = MakeText(panel, r.status, GameFontHighlightSmall)
    lowerUI[#lowerUI + 1] = { key = "status", obj = statusFS }
    statusFS:SetWordWrap(true)
    local slash = MakeText(panel, r.slash, GameFontDisableSmall)
    slash:SetText("Opens with: /frf pins")
    lowerUI[#lowerUI + 1] = { key = "slash", obj = slash }
    F.pinsPanel = panel
    built = true
end

function F.OpenPinsPanel()
    Build()
    Refresh()
    if F.PlaceConfigSubWindow then
        local placed = F.PlaceConfigSubWindow(panel)
        if placed == "default" and not panel._frfUserMoved then
            panel:ClearAllPoints()
            panel:SetPoint("CENTER", UIParent, "CENTER", 240, 0)
        end
    end
    panel:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(panel)
    elseif panel.Raise then
        panel:Raise()
    end
end

function F.TogglePinsPanel()
    if panel and panel:IsShown() then
        panel:Hide()
        return
    end
    F.OpenPinsPanel()
end
