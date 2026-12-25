-- ForeverRaidFrames 0.4.1 — options panel. Compact is the default size.
-- Size and Order (Raid order / By class) are saved per character.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

local win, titleBar, titleText, closeBtn
local slashWin -- 0.4.1: the Slash commands window
local compactBtn, normalBtn, raidOrderBtn, byClassBtn, percentBtn, deficitBtn, onlyBtn, spellBtn, splitBtn, cleanseBtn, pinLockBtn
local retBtn -- 0.5.0
local bossBtn -- 0.6.0
local flashOnBtn -- 0.6.12
local pinnedBtn -- 0.5.0
local honorBtn -- 0.6.22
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
    if cleanseBtn and cleanseBtn.check then
        if F.db.cleanseOnly ~= false then
            SetTextIfChanged(cleanseBtn.check, "X")
        else
            SetTextIfChanged(cleanseBtn.check, "")
        end
    end
    if pinLockBtn and pinLockBtn.check then
        if F.db.pinLock == true then
            SetTextIfChanged(pinLockBtn.check, "X")
        else
            SetTextIfChanged(pinLockBtn.check, "")
        end
    end
    if pinnedBtn and pinnedBtn.check then
        if F.PinnedOnly and F.PinnedOnly() then
            SetTextIfChanged(pinnedBtn.check, "X")
        else
            SetTextIfChanged(pinnedBtn.check, "")
        end
    end
    if retBtn and retBtn.check then
        if F.RetOn and F.RetOn() then
            SetTextIfChanged(retBtn.check, "X")
        else
            SetTextIfChanged(retBtn.check, "")
        end
    end
    if bossBtn and bossBtn.check then
        if F.BossOn and F.BossOn() then
            SetTextIfChanged(bossBtn.check, "X")
        else
            SetTextIfChanged(bossBtn.check, "")
        end
    end
    if flashOnBtn and flashOnBtn.check then
        local fdb = F.FlashDB and F.FlashDB()
        if fdb and fdb.enabled == true then
            SetTextIfChanged(flashOnBtn.check, "X")
        else
            SetTextIfChanged(flashOnBtn.check, "")
        end
    end
    if onlyBtn and onlyBtn.check then
        if F.db.onlyDispellable then
            SetTextIfChanged(onlyBtn.check, "X")
        else
            SetTextIfChanged(onlyBtn.check, "")
        end
    end
    if honorBtn and honorBtn.check then
        if F.HideBgHonorBarOn and F.HideBgHonorBarOn() then
            SetTextIfChanged(honorBtn.check, "X")
        else
            SetTextIfChanged(honorBtn.check, "")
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
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(win)
    end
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

    titleBar = CreateFrame("Frame", "ForeverRaidFramesSettingsTitle", win)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        win:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
        if F.MarkOptionsMoved then
            F.MarkOptionsMoved(win)
        end
    end)
    Place(titleBar, r.titleBar)
    if F.PaintOptionsChrome then
        F.PaintOptionsChrome(win, titleBar)
    else
        local bg = win:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.07, 0.08, 0.11, 1)
    end

    titleText = titleBar:CreateFontString(nil, "OVERLAY")
    titleText:SetFontObject(GameFontNormal)
    titleText:SetPoint("LEFT", titleBar, "LEFT", 16, 0)
    SetTextIfChanged(titleText, "ForeverRaidFrames " .. tostring(F.VERSION or ""))

    -- The slash command that opens this window, always visible.
    local slashHint = titleBar:CreateFontString(nil, "OVERLAY")
    slashHint:SetFontObject(GameFontDisableSmall)
    slashHint:SetJustifyH("RIGHT")
    slashHint:SetWordWrap(false)
    slashHint:SetPoint("TOPLEFT", win, "TOPLEFT", r.slash.x, -r.slash.y)
    slashHint:SetSize(r.slash.w, r.slash.h)
    SetTextIfChanged(slashHint, r.slash.label)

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
    -- 0.4.1: the Slash commands window belongs to this window; it closes with it
    -- (Escape goes through UISpecialFrames, which hides this window too).
    win:HookScript("OnHide", function()
        if slashWin and slashWin:IsShown() then
            slashWin:Hide()
        end
        -- 0.6.15: the Range checks window closes with it too.
        local rp = F.rangePanel
        if rp and rp:IsShown() then
            rp:Hide()
        end
        -- 0.6.20: the Raid Debuff Focus options close with it too.
        local dp = F.raidDebuffPanel
        if dp and dp:IsShown() then
            dp:Hide()
        end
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

    flashOnBtn = CreateFrame("Button", "ForeverRaidFramesFlashOn", win)
    flashOnBtn:EnableMouse(true)
    Place(flashOnBtn, r.flashOn)
    local fbox = flashOnBtn:CreateTexture(nil, "ARTWORK")
    fbox:SetSize(16, 16)
    fbox:SetPoint("LEFT", flashOnBtn, "LEFT", 0, 0)
    fbox:SetColorTexture(0.18, 0.20, 0.24, 1)
    local fcheck = flashOnBtn:CreateFontString(nil, "OVERLAY")
    fcheck:SetFontObject(GameFontHighlight)
    fcheck:SetPoint("CENTER", fbox, "CENTER", 0, 0)
    flashOnBtn.check = fcheck
    local flashOnLabel = flashOnBtn:CreateFontString(nil, "OVERLAY")
    flashOnLabel:SetFontObject(GameFontNormal)
    flashOnLabel:SetPoint("LEFT", fbox, "RIGHT", 8, 0)
    flashOnLabel:SetWidth(r.flashOn.w - 28)
    flashOnLabel:SetJustifyH("LEFT")
    flashOnLabel:SetWordWrap(false)
    SetTextIfChanged(flashOnLabel, r.flashOn.label)
    flashOnBtn:SetScript("OnClick", function()
        local fdb = F.FlashDB and F.FlashDB()
        if F.SetFlashEnabled then
            F.SetFlashEnabled(not (fdb and fdb.enabled == true))
        end
        Refresh()
    end)

    local pickerBtn = MakeChip(win, "ForeverRaidFramesPickerOpen", "Per-player buttons...", function()
        if F.OpenMemberPicker then
            F.OpenMemberPicker()
        end
    end)
    Place(pickerBtn, r.picker)

    cleanseBtn = CreateFrame("Button", "ForeverRaidFramesCleanseOnly", win)
    cleanseBtn:EnableMouse(true)
    Place(cleanseBtn, r.cleanseOnly)
    local cbox = cleanseBtn:CreateTexture(nil, "ARTWORK")
    cbox:SetSize(16, 16)
    cbox:SetPoint("LEFT", cleanseBtn, "LEFT", 0, 0)
    cbox:SetColorTexture(0.18, 0.20, 0.24, 1)
    local ccheck = cleanseBtn:CreateFontString(nil, "OVERLAY")
    ccheck:SetFontObject(GameFontHighlight)
    ccheck:SetPoint("CENTER", cbox, "CENTER", 0, 0)
    cleanseBtn.check = ccheck
    local cleanseLabel = cleanseBtn:CreateFontString(nil, "OVERLAY")
    cleanseLabel:SetFontObject(GameFontNormal)
    cleanseLabel:SetPoint("LEFT", cbox, "RIGHT", 8, 0)
    cleanseLabel:SetWidth(r.cleanseOnly.w - 28)
    cleanseLabel:SetJustifyH("LEFT")
    cleanseLabel:SetWordWrap(false)
    SetTextIfChanged(cleanseLabel, r.cleanseOnly.label)
    cleanseBtn:SetScript("OnClick", function()
        if F.InLockdown() then
            print("Forever Raid Frames: in combat the other buttons only dim; they hide when combat ends.")
        end
        if F.SetCleanseOnly then
            F.SetCleanseOnly(F.db.cleanseOnly == false)
        end
        Refresh()
    end)

    -- 0.4.0: pinned frames.
    local pinsBtn = MakeChip(win, "ForeverRaidFramesPinsOpen", r.pins.label, function()
        if F.TogglePinsPanel then
            F.TogglePinsPanel()
        end
    end)
    Place(pinsBtn, r.pins)

    pinLockBtn = CreateFrame("Button", "ForeverRaidFramesPinLock", win)
    pinLockBtn:EnableMouse(true)
    Place(pinLockBtn, r.pinLock)
    local lbox = pinLockBtn:CreateTexture(nil, "ARTWORK")
    lbox:SetSize(16, 16)
    lbox:SetPoint("LEFT", pinLockBtn, "LEFT", 0, 0)
    lbox:SetColorTexture(0.18, 0.20, 0.24, 1)
    local lcheck = pinLockBtn:CreateFontString(nil, "OVERLAY")
    lcheck:SetFontObject(GameFontHighlight)
    lcheck:SetPoint("CENTER", lbox, "CENTER", 0, 0)
    pinLockBtn.check = lcheck
    local lockLabel = pinLockBtn:CreateFontString(nil, "OVERLAY")
    lockLabel:SetFontObject(GameFontNormal)
    lockLabel:SetPoint("LEFT", lbox, "RIGHT", 8, 0)
    SetTextIfChanged(lockLabel, r.pinLock.label)
    pinLockBtn:SetScript("OnClick", function()
        if F.SetPinLock then
            F.SetPinLock(F.db.pinLock ~= true)
        end
        Refresh()
    end)

    local clickHelp = win:CreateFontString(nil, "OVERLAY")
    clickHelp:SetFontObject(GameFontDisableSmall)
    clickHelp:SetJustifyH("LEFT")
    clickHelp:SetWordWrap(true)
    clickHelp:SetJustifyV("TOP")
    SetTextIfChanged(clickHelp, r.clickHelp.label)
    Place(clickHelp, r.clickHelp)

    -- 0.4.1: the command list is in its own small window, opened by this chip.
    local cmdChip = MakeChip(win, "ForeverRaidFramesSlashOpen", r.cmdChip.label, function()
        F.ToggleSlashWindow()
    end)
    Place(cmdChip, r.cmdChip)
    F.settingsSlashChip = cmdChip

    -- 0.5.0: Ret rotation helper: on/off here, everything else in its own window.
    retBtn = CreateFrame("Button", "ForeverRaidFramesRetOn", win)
    retBtn:EnableMouse(true)
    Place(retBtn, r.retOn)
    local rbox = retBtn:CreateTexture(nil, "ARTWORK")
    rbox:SetSize(16, 16)
    rbox:SetPoint("LEFT", retBtn, "LEFT", 0, 0)
    rbox:SetColorTexture(0.18, 0.20, 0.24, 1)
    local rcheck = retBtn:CreateFontString(nil, "OVERLAY")
    rcheck:SetFontObject(GameFontHighlight)
    rcheck:SetPoint("CENTER", rbox, "CENTER", 0, 0)
    retBtn.check = rcheck
    local retLabel = retBtn:CreateFontString(nil, "OVERLAY")
    retLabel:SetFontObject(GameFontNormal)
    retLabel:SetPoint("LEFT", rbox, "RIGHT", 8, 0)
    retLabel:SetWidth(r.retOn.w - 28)
    retLabel:SetJustifyH("LEFT")
    retLabel:SetWordWrap(false)
    SetTextIfChanged(retLabel, r.retOn.label)
    retBtn:SetScript("OnClick", function()
        if F.RetCommand then
            F.RetCommand((F.RetOn and F.RetOn()) and "off" or "on")
        end
        Refresh()
    end)
    local retChip = MakeChip(win, "ForeverRaidFramesRetOpen", r.retChip.label, function()
        if F.ToggleRetPanel then
            F.ToggleRetPanel()
        end
    end)
    Place(retChip, r.retChip)

    -- 0.6.0: boss cast flash: on/off here, everything else in its own window.
    bossBtn = CreateFrame("Button", "ForeverRaidFramesBossOn", win)
    bossBtn:EnableMouse(true)
    Place(bossBtn, r.bossOn)
    local bbox = bossBtn:CreateTexture(nil, "ARTWORK")
    bbox:SetSize(16, 16)
    bbox:SetPoint("LEFT", bossBtn, "LEFT", 0, 0)
    bbox:SetColorTexture(0.18, 0.20, 0.24, 1)
    local bcheck = bossBtn:CreateFontString(nil, "OVERLAY")
    bcheck:SetFontObject(GameFontHighlight)
    bcheck:SetPoint("CENTER", bbox, "CENTER", 0, 0)
    bossBtn.check = bcheck
    local bossLabel = bossBtn:CreateFontString(nil, "OVERLAY")
    bossLabel:SetFontObject(GameFontNormal)
    bossLabel:SetPoint("LEFT", bbox, "RIGHT", 8, 0)
    bossLabel:SetWidth(r.bossOn.w - 28)
    bossLabel:SetJustifyH("LEFT")
    bossLabel:SetWordWrap(false)
    SetTextIfChanged(bossLabel, r.bossOn.label)
    bossBtn:SetScript("OnClick", function()
        if F.SetBossEnabled then
            F.SetBossEnabled(not (F.BossOn and F.BossOn()))
        end
        Refresh()
    end)
    local bossChip = MakeChip(win, "ForeverRaidFramesBossOpen", r.bossChip.label, function()
        if F.ToggleBossPanel then
            F.ToggleBossPanel()
        end
    end)
    Place(bossChip, r.bossChip)

    -- 0.6.15: range checks: everything in their own window.
    local rangeChip = MakeChip(win, "ForeverRaidFramesRangeOpen", r.rangeChip.label, function()
        if F.ToggleRangePanel then
            F.ToggleRangePanel()
        end
    end)
    Place(rangeChip, r.rangeChip)

    -- 0.6.20: Raid Debuff Focus window.
    local debuffChip = MakeChip(win, "ForeverRaidFramesDebuffOpen", r.debuffChip.label, function()
        if F.ToggleRaidDebuffPanel then
            F.ToggleRaidDebuffPanel()
        end
    end)
    Place(debuffChip, r.debuffChip)

    -- 0.5.0: Pinned only (hide the full raid, keep the pinned frames).
    pinnedBtn = CreateFrame("Button", "ForeverRaidFramesPinnedOnly", win)
    pinnedBtn:EnableMouse(true)
    Place(pinnedBtn, r.pinnedOnly)
    local pbox = pinnedBtn:CreateTexture(nil, "ARTWORK")
    pbox:SetSize(16, 16)
    pbox:SetPoint("LEFT", pinnedBtn, "LEFT", 0, 0)
    pbox:SetColorTexture(0.18, 0.20, 0.24, 1)
    local pcheck = pinnedBtn:CreateFontString(nil, "OVERLAY")
    pcheck:SetFontObject(GameFontHighlight)
    pcheck:SetPoint("CENTER", pbox, "CENTER", 0, 0)
    pinnedBtn.check = pcheck
    local pinnedLabel = pinnedBtn:CreateFontString(nil, "OVERLAY")
    pinnedLabel:SetFontObject(GameFontNormal)
    pinnedLabel:SetPoint("LEFT", pbox, "RIGHT", 8, 0)
    pinnedLabel:SetWidth(r.pinnedOnly.w - 28)
    pinnedLabel:SetJustifyH("LEFT")
    pinnedLabel:SetWordWrap(false)
    SetTextIfChanged(pinnedLabel, r.pinnedOnly.label)
    pinnedBtn:SetScript("OnClick", function()
        if F.SetPinnedOnly then
            F.SetPinnedOnly(not (F.PinnedOnly and F.PinnedOnly()))
        end
        Refresh()
    end)

    -- 0.6.22: hide WoW Forever's Honor Status Bar 1 inside battlegrounds.
    honorBtn = CreateFrame("Button", "ForeverRaidFramesHideBgHonorBar", win)
    honorBtn:EnableMouse(true)
    Place(honorBtn, r.hideBgHonorBar)
    local hbox = honorBtn:CreateTexture(nil, "ARTWORK")
    hbox:SetSize(16, 16)
    hbox:SetPoint("LEFT", honorBtn, "LEFT", 0, 0)
    hbox:SetColorTexture(0.18, 0.20, 0.24, 1)
    local hcheck = honorBtn:CreateFontString(nil, "OVERLAY")
    hcheck:SetFontObject(GameFontHighlight)
    hcheck:SetPoint("CENTER", hbox, "CENTER", 0, 0)
    honorBtn.check = hcheck
    local honorLabel = honorBtn:CreateFontString(nil, "OVERLAY")
    honorLabel:SetFontObject(GameFontNormal)
    honorLabel:SetPoint("LEFT", hbox, "RIGHT", 8, 0)
    honorLabel:SetWidth(r.hideBgHonorBar.w - 28)
    honorLabel:SetJustifyH("LEFT")
    honorLabel:SetWordWrap(false)
    SetTextIfChanged(honorLabel, r.hideBgHonorBar.label)
    honorBtn:SetScript("OnClick", function()
        if F.SetHideBgHonorBar then
            F.SetHideBgHonorBar(not (F.HideBgHonorBarOn and F.HideBgHonorBarOn()))
        end
        Refresh()
    end)
    honorBtn:SetScript("OnEnter", function(self)
        if F.ShowOwnTip then
            F.ShowOwnTip(self, {
                "Hide BG Honor bar",
                "Hides WoW Forever's Honor 0 / 5500 Status Bar 1 inside battlegrounds and arenas and restores it when you leave.",
            })
        end
    end)
    honorBtn:SetScript("OnLeave", function()
        if F.HideOwnTip then
            F.HideOwnTip()
        end
    end)

    F.settings = win
    built = true
    Refresh()
end

-- 0.4.1: the Slash commands window. Lists every /frf command (L.COMMANDS) in two
-- columns with a gap between rows. Our own insecure window; closes on Escape
-- (UISpecialFrames), its X, its chip, or when the options window closes.
local function AddSpecial(name)
    if type(_G.UISpecialFrames) ~= "table" then
        return
    end
    local frames = _G.UISpecialFrames
    for i = 1, #frames do
        if frames[i] == name then
            return
        end
    end
    frames[#frames + 1] = name
end

local function BuildSlashWindow()
    if slashWin then
        return
    end
    local r = L.SlashWindowRects(#L.COMMANDS)
    slashWin = CreateFrame("Frame", "ForeverRaidFramesSlashWindow", UIParent)
    slashWin:SetFrameStrata("DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(slashWin)
    end
    slashWin:SetClampedToScreen(true)
    slashWin:SetMovable(true)
    slashWin:EnableMouse(true)
    slashWin:SetSize(r.window.w, r.window.h)
    slashWin:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    slashWin:Hide()
    AddSpecial("ForeverRaidFramesSlashWindow")
    local titleBar2 = CreateFrame("Frame", "ForeverRaidFramesSlashWindowTitle", slashWin)
    titleBar2:EnableMouse(true)
    titleBar2:RegisterForDrag("LeftButton")
    titleBar2:SetScript("OnDragStart", function()
        slashWin:StartMoving()
    end)
    titleBar2:SetScript("OnDragStop", function()
        slashWin:StopMovingOrSizing()
        if F.MarkOptionsMoved then
            F.MarkOptionsMoved(slashWin)
        end
    end)
    titleBar2:SetPoint("TOPLEFT", slashWin, "TOPLEFT", r.titleBar.x, -r.titleBar.y)
    titleBar2:SetSize(r.titleBar.w, r.titleBar.h)
    if F.PaintOptionsChrome then
        F.PaintOptionsChrome(slashWin, titleBar2)
    else
        local bg = slashWin:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.07, 0.08, 0.11, 1)
        local tbg = titleBar2:CreateTexture(nil, "ARTWORK")
        tbg:SetAllPoints()
        tbg:SetColorTexture(0.11, 0.13, 0.16, 1)
    end
    local title = titleBar2:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(GameFontNormal)
    title:SetPoint("LEFT", titleBar2, "LEFT", 12, 0)
    title:SetText("Slash commands")
    -- Close: child of the title bar with a higher frame level (lesson 36).
    local close2 = CreateFrame("Button", "ForeverRaidFramesSlashWindowClose", titleBar2)
    close2:EnableMouse(true)
    if type(close2.RegisterForClicks) == "function" then
        close2:RegisterForClicks("LeftButtonUp")
    end
    if type(close2.SetFrameLevel) == "function" and type(titleBar2.GetFrameLevel) == "function" then
        close2:SetFrameLevel((titleBar2:GetFrameLevel() or 1) + 5)
    end
    close2:SetPoint("TOPLEFT", slashWin, "TOPLEFT", r.close.x, -r.close.y)
    close2:SetSize(r.close.w, r.close.h)
    local cfs = close2:CreateFontString(nil, "OVERLAY")
    cfs:SetFontObject(GameFontHighlight)
    cfs:SetPoint("CENTER")
    cfs:SetText("X")
    close2:SetScript("OnClick", function()
        slashWin:Hide()
    end)
    F.slashWindowClose = close2
    for i = 1, #L.COMMANDS do
        local rr = r.rows[i]
        local c = slashWin:CreateFontString(nil, "OVERLAY")
        c:SetFontObject(GameFontHighlightSmall)
        c:SetJustifyH("LEFT")
        c:SetWordWrap(false)
        c:SetPoint("TOPLEFT", slashWin, "TOPLEFT", rr.cmd.x, -rr.cmd.y)
        c:SetSize(rr.cmd.w, rr.cmd.h)
        c:SetText("|cffe8c768" .. L.COMMANDS[i][1] .. "|r")
        local d = slashWin:CreateFontString(nil, "OVERLAY")
        d:SetFontObject(GameFontHighlightSmall)
        d:SetJustifyH("LEFT")
        d:SetWordWrap(false)
        d:SetPoint("TOPLEFT", slashWin, "TOPLEFT", rr.desc.x, -rr.desc.y)
        d:SetSize(rr.desc.w, rr.desc.h)
        d:SetText(L.COMMANDS[i][2])
    end
    local help = slashWin:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(GameFontDisableSmall)
    help:SetJustifyH("LEFT")
    help:SetPoint("TOPLEFT", slashWin, "TOPLEFT", r.help.x, -r.help.y)
    help:SetSize(r.help.w, r.help.h)
    help:SetText(r.help.label)
    F.slashWindow = slashWin
end

function F.ToggleSlashWindow()
    BuildSlashWindow()
    if slashWin:IsShown() then
        slashWin:Hide()
        return
    end
    -- Beside the options window when it is shown, else centered.
    if F.PlaceConfigSubWindow then
        local placed = F.PlaceConfigSubWindow(slashWin)
        if placed == "default" then
            slashWin:ClearAllPoints()
            slashWin:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
    else
        slashWin:ClearAllPoints()
        if win and win:IsShown() then
            slashWin:SetPoint("TOPLEFT", win, "TOPRIGHT", 8, 0)
        else
            slashWin:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
    end
    slashWin:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(slashWin)
    elseif slashWin.Raise then
        slashWin:Raise()
    end
end

function F.ToggleSettings()
    Build()
    Refresh()
    if win:IsShown() then
        win:Hide()
    else
        win:Show()
        if F.RaiseOptionsWindow then
            F.RaiseOptionsWindow(win)
        elseif win.Raise then
            win:Raise()
        end
    end
end

F.RefreshSettings = Refresh
