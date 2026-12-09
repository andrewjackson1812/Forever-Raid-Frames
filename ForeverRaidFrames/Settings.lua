-- ForeverRaidFrames 0.2.0 — options panel. Compact is the default size.
-- Size and Order (Raid order / By class) are saved per character.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

local win, titleBar, titleText, closeBtn
local compactBtn, normalBtn, raidOrderBtn, byClassBtn, percentBtn, deficitBtn, onlyBtn, spellBtn, splitBtn
local built = false

local function SetTextIfChanged(fs, text)
    if not fs then
        return
    end
    local cur = fs.GetText and fs:GetText()
    if cur == text then
        return
    end
    fs:SetText(text or "")
end

local function PaintChip(btn, selected)
    if not btn or not btn.bg then
        return
    end
    if selected then
        btn.bg:SetColorTexture(0.16, 0.28, 0.19, 1)
        if btn.label then
            btn.label:SetTextColor(0.92, 0.92, 0.88, 1)
        end
    else
        btn.bg:SetColorTexture(0.10, 0.12, 0.15, 1)
        if btn.label then
            btn.label:SetTextColor(0.60, 0.63, 0.66, 1)
        end
    end
end

local function MakeChip(parent, name, label, onClick)
    local btn = CreateFrame("Button", name, parent)
    btn:EnableMouse(true)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.10, 0.12, 0.15, 1)
    btn.bg = bg
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlightSmall)
    fs:SetPoint("CENTER")
    SetTextIfChanged(fs, label)
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function MakeLabel(parent, text)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontNormal)
    fs:SetJustifyH("LEFT")
    SetTextIfChanged(fs, text)
    return fs
end

local function Refresh()
    if not built or not F.db then
        return
    end
    PaintChip(compactBtn, F.db.frameSize ~= "normal")
    PaintChip(normalBtn, F.db.frameSize == "normal")
    PaintChip(raidOrderBtn, F.db.order ~= "class")
    PaintChip(byClassBtn, F.db.order == "class")
    PaintChip(percentBtn, F.db.healthText ~= "deficit")
    PaintChip(deficitBtn, F.db.healthText == "deficit")
    if splitBtn and splitBtn.check then
        if F.db.split == true then
            SetTextIfChanged(splitBtn.check, "X")
        else
            SetTextIfChanged(splitBtn.check, "")
        end
    end
    if spellBtn and spellBtn.check then
        if F.db.spellBar ~= false then
            SetTextIfChanged(spellBtn.check, "X")
        else
            SetTextIfChanged(spellBtn.check, "")
        end
    end
    if onlyBtn and onlyBtn.check then
        if F.db.onlyDispellable then
            SetTextIfChanged(onlyBtn.check, "X")
        else
            SetTextIfChanged(onlyBtn.check, "")
        end
    end
end

local function Place(fs, rect)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", win, "TOPLEFT", rect.x, -rect.y)
    fs:SetSize(rect.w, rect.h)
end

local function Build()
    if built then
        return
    end
    local r = L.SettingsRects()
    win = CreateFrame("Frame", "ForeverRaidFramesSettings", UIParent)
    win:SetFrameStrata("DIALOG")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:SetSize(r.window.w, r.window.h)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    win:Hide()
    -- Escape closes this window, not the game menu (lesson 1).
    if type(_G.UISpecialFrames) == "table" then
        local frames = _G.UISpecialFrames
        local found = false
        for i = 1, #frames do
            if frames[i] == "ForeverRaidFramesSettings" then
                found = true
                break
            end
        end
        if not found then
            frames[#frames + 1] = "ForeverRaidFramesSettings"
        end
    end

    local bg = win:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.08, 0.09, 0.12, 0.96)

    titleBar = CreateFrame("Frame", "ForeverRaidFramesSettingsTitle", win)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        win:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
    end)
    Place(titleBar, r.titleBar)

    titleText = titleBar:CreateFontString(nil, "OVERLAY")
    titleText:SetFontObject(GameFontNormal)
    titleText:SetPoint("LEFT", titleBar, "LEFT", 16, 0)
    SetTextIfChanged(titleText, "Raid frames")

    -- Parent the close button to the title bar and raise its frame level.
    -- The title bar is a full-width mouse-enabled drag frame; as a sibling at
    -- the same frame level it ate left-clicks on the X (Esc still worked via
    -- UISpecialFrames). A child with a higher frame level receives the click.
    -- Place() still anchors to the window, so the X keeps its layout slot;
    -- clicks on the rest of the title bar still drag the window.
    closeBtn = CreateFrame("Button", "ForeverRaidFramesSettingsClose", titleBar)
    closeBtn:EnableMouse(true)
    if type(closeBtn.RegisterForClicks) == "function" then
        closeBtn:RegisterForClicks("LeftButtonUp")
    end
    if type(closeBtn.SetFrameLevel) == "function" and type(titleBar.GetFrameLevel) == "function" then
        closeBtn:SetFrameLevel((titleBar:GetFrameLevel() or 1) + 5)
    end
    Place(closeBtn, r.close)
    local closeFS = closeBtn:CreateFontString(nil, "OVERLAY")
    closeFS:SetFontObject(GameFontHighlight)
    closeFS:SetPoint("CENTER")
    SetTextIfChanged(closeFS, "X")
    closeBtn:SetScript("OnClick", function()
        win:Hide()
    end)
    F.settingsClose = closeBtn

    local sizeLabel = MakeLabel(win, "Frame size")
    Place(sizeLabel, r.sizeLabel)

    compactBtn = MakeChip(win, "ForeverRaidFramesSizeCompact", "Compact", function()
        if F.InLockdown() then
            print("Forever Raid Frames: size changes when you leave combat.")
        end
        F.SetFrameSize("compact")
        Refresh()
    end)
    Place(compactBtn, r.compact)

    normalBtn = MakeChip(win, "ForeverRaidFramesSizeNormal", "Normal", function()
        if F.InLockdown() then
            print("Forever Raid Frames: size changes when you leave combat.")
        end
        F.SetFrameSize("normal")
        Refresh()
    end)
    Place(normalBtn, r.normal)

    local sizeHelp = win:CreateFontString(nil, "OVERLAY")
    sizeHelp:SetFontObject(GameFontDisableSmall)
    sizeHelp:SetJustifyH("LEFT")
    sizeHelp:SetWordWrap(true)
    SetTextIfChanged(sizeHelp, "Compact is the default. This is saved on this character.")
    Place(sizeHelp, r.sizeHelp)

    local orderLabel = MakeLabel(win, "Order")
    Place(orderLabel, r.orderLabel)

    raidOrderBtn = MakeChip(win, "ForeverRaidFramesOrderRaid", "Raid order", function()
        if F.InLockdown() then
            print("Forever Raid Frames: order changes when you leave combat.")
        end
        F.SetOrder("raid")
        Refresh()
    end)
    Place(raidOrderBtn, r.raidOrder)

    byClassBtn = MakeChip(win, "ForeverRaidFramesOrderClass", "By class", function()
        if F.InLockdown() then
            print("Forever Raid Frames: order changes when you leave combat.")
        end
        F.SetOrder("class")
        Refresh()
    end)
    Place(byClassBtn, r.byClass)

    local orderHelp = win:CreateFontString(nil, "OVERLAY")
    orderHelp:SetFontObject(GameFontDisableSmall)
    orderHelp:SetJustifyH("LEFT")
    orderHelp:SetWordWrap(true)
    SetTextIfChanged(orderHelp, "By class groups squares into class blocks. The layout changes when you leave combat. This is saved on this character.")
    Place(orderHelp, r.orderHelp)

    local healthLabel = MakeLabel(win, "Health text")
    Place(healthLabel, r.healthLabel)

    percentBtn = MakeChip(win, "ForeverRaidFramesHealthPercent", "Percent", function()
        F.SetHealthText("percent")
        Refresh()
    end)
    Place(percentBtn, r.percent)

    deficitBtn = MakeChip(win, "ForeverRaidFramesHealthDeficit", "Deficit", function()
        F.SetHealthText("deficit")
        Refresh()
    end)
    Place(deficitBtn, r.deficit)

    onlyBtn = CreateFrame("Button", "ForeverRaidFramesOnlyDispel", win)
    onlyBtn:EnableMouse(true)
    Place(onlyBtn, r.onlyDispel)
    local box = onlyBtn:CreateTexture(nil, "ARTWORK")
    box:SetSize(16, 16)
    box:SetPoint("LEFT", onlyBtn, "LEFT", 0, 0)
    box:SetColorTexture(0.18, 0.20, 0.24, 1)
    local check = onlyBtn:CreateFontString(nil, "OVERLAY")
    check:SetFontObject(GameFontHighlight)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    onlyBtn.check = check
    local onlyLabel = onlyBtn:CreateFontString(nil, "OVERLAY")
    onlyLabel:SetFontObject(GameFontNormal)
    onlyLabel:SetPoint("LEFT", box, "RIGHT", 8, 0)
    SetTextIfChanged(onlyLabel, "Show only dispellable debuffs")
    onlyBtn:SetScript("OnClick", function()
        F.SetOnlyDispellable(not F.db.onlyDispellable)
        Refresh()
    end)

    spellBtn = CreateFrame("Button", "ForeverRaidFramesSpellBarToggle", win)
    spellBtn:EnableMouse(true)
    Place(spellBtn, r.spellBar)
    local sbox = spellBtn:CreateTexture(nil, "ARTWORK")
    sbox:SetSize(16, 16)
    sbox:SetPoint("LEFT", spellBtn, "LEFT", 0, 0)
    sbox:SetColorTexture(0.18, 0.20, 0.24, 1)
    local scheck = spellBtn:CreateFontString(nil, "OVERLAY")
    scheck:SetFontObject(GameFontHighlight)
    scheck:SetPoint("CENTER", sbox, "CENTER", 0, 0)
    spellBtn.check = scheck
    local spellLabel = spellBtn:CreateFontString(nil, "OVERLAY")
    spellLabel:SetFontObject(GameFontNormal)
    spellLabel:SetPoint("LEFT", sbox, "RIGHT", 8, 0)
    SetTextIfChanged(spellLabel, "Spell buttons under each square (paladin)")
    spellBtn:SetScript("OnClick", function()
        if F.InLockdown() then
            print("Forever Raid Frames: spell buttons change when you leave combat.")
        end
        F.SetSpellBar(F.db.spellBar == false)
        Refresh()
    end)

    splitBtn = CreateFrame("Button", "ForeverRaidFramesSplitToggle", win)
    splitBtn:EnableMouse(true)
    Place(splitBtn, r.split)
    local gbox = splitBtn:CreateTexture(nil, "ARTWORK")
    gbox:SetSize(16, 16)
    gbox:SetPoint("LEFT", splitBtn, "LEFT", 0, 0)
    gbox:SetColorTexture(0.18, 0.20, 0.24, 1)
    local gcheck = splitBtn:CreateFontString(nil, "OVERLAY")
    gcheck:SetFontObject(GameFontHighlight)
    gcheck:SetPoint("CENTER", gbox, "CENTER", 0, 0)
    splitBtn.check = gcheck
    local splitLabel = splitBtn:CreateFontString(nil, "OVERLAY")
    splitLabel:SetFontObject(GameFontNormal)
    splitLabel:SetPoint("LEFT", gbox, "RIGHT", 8, 0)
    SetTextIfChanged(splitLabel, "Split groups (drag each group anywhere)")
    splitBtn:SetScript("OnClick", function()
        if F.InLockdown() then
            print("Forever Raid Frames: group windows change when you leave combat.")
        end
        F.SetSplit(F.db.split ~= true)
        Refresh()
    end)

    local resetBtn = MakeChip(win, "ForeverRaidFramesSplitReset", "Reset places", function()
        if F.InLockdown() then
            print("Forever Raid Frames: group windows change when you leave combat.")
        end
        if F.ResetGroupPositions then
            F.ResetGroupPositions()
        end
    end)
    Place(resetBtn, r.splitReset)

    local flashBtn = MakeChip(win, "ForeverRaidFramesFlashOpen", "Cooldown flash...", function()
        if F.ToggleFlashPanel then
            F.ToggleFlashPanel()
        end
    end)
    Place(flashBtn, r.flash)

    local clickHelp = win:CreateFontString(nil, "OVERLAY")
    clickHelp:SetFontObject(GameFontDisableSmall)
    clickHelp:SetJustifyH("LEFT")
    clickHelp:SetWordWrap(true)
    SetTextIfChanged(clickHelp, "Left-click a square to target that player. Click a spell button under a square to cast it on that player (highest rank you know). Divine Intervention needs Shift + click. Blessings: click for that player, Shift + click for the Greater Blessing. With Split groups on, drag a group by its name bar; places are saved on this character. A colored outline means that player has a debuff you can remove.")
    Place(clickHelp, r.clickHelp)

    F.settings = win
    built = true
    Refresh()
end

function F.ToggleSettings()
    Build()
    Refresh()
    if win:IsShown() then
        win:Hide()
    else
        win:Show()
    end
end

F.RefreshSettings = Refresh
