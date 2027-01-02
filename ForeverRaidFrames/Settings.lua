-- ForeverRaidFrames 0.8.1 — unified 7-tab opaque options window (760 x 720).
-- Tabs: Home, Cooldowns, Boss, Debuffs, Range, Raid Frames, Prot. Each tab is built
-- the first time it is shown. Slash commands stay in their own 560 x 604 window.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

local win, titleBar, titleText, closeBtn
local slashWin
local built = false
local currentTab = "home"
local tabButtons = {}
local tabFrames = {}
local tabBuilt = {}
local homeUI = {}
local raidUI = {}
local doneBtn
local movingHud = false
local moveWatch
local reopenAfterMove = false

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

local function PaintTab(btn, selected)
    if not btn or not btn.bg then
        return
    end
    if selected then
        btn.bg:SetColorTexture(0.42, 0.30, 0.08, 1)
        if btn.label then
            btn.label:SetTextColor(0.96, 0.92, 0.78, 1)
        end
    else
        btn.bg:SetColorTexture(0.10, 0.12, 0.15, 1)
        if btn.label then
            btn.label:SetTextColor(0.70, 0.72, 0.76, 1)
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

local function MakeCheck(parent, name, rect, label, onClick)
    local btn = CreateFrame("Button", name, parent)
    btn:EnableMouse(true)
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    btn:SetSize(rect.w, rect.h)
    local box = btn:CreateTexture(nil, "ARTWORK")
    box:SetSize(16, 16)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    box:SetColorTexture(0.18, 0.20, 0.24, 1)
    local check = btn:CreateFontString(nil, "OVERLAY")
    check:SetFontObject(GameFontHighlight)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    btn.check = check
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontNormal)
    fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
    fs:SetWidth(rect.w - 28)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    SetTextIfChanged(fs, label or "")
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function SetCheck(btn, on)
    if btn and btn.check then
        SetTextIfChanged(btn.check, on and "X" or "")
    end
end

local function PlaceOn(parent, obj, rect)
    obj:ClearAllPoints()
    obj:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    obj:SetSize(rect.w, rect.h)
end

local function Dim(widget, on)
    if not widget then
        return
    end
    if widget.SetAlpha then
        widget:SetAlpha(on and 1 or 0.45)
    end
    if widget.EnableMouse then
        widget:EnableMouse(on and true or false)
    end
end

local function ClearTabFocus(key)
    if key == "boss" and F.ClearBossEditFocus then
        F.ClearBossEditFocus()
    end
    if key == "debuffs" and F.ClearRaidDebuffEditFocus then
        F.ClearRaidDebuffEditFocus()
    end
end

local function CancelPreviewOnLeave()
    if F.alertPreview and F.CancelAlertPreview then
        F.CancelAlertPreview()
        print("Forever Raid Frames: cooldown preview canceled.")
    end
end

local function SaveOptionsTab(key)
    if F.db then
        F.db.optionsTab = key
        if F.Save then
            F.Save()
        end
    end
end

local function RefreshHome()
    if not tabBuilt.home then
        return
    end
    local fdb = F.FlashDB and F.FlashDB()
    SetCheck(homeUI.flash, fdb and fdb.enabled == true)
    SetCheck(homeUI.boss, F.BossOn and F.BossOn())
    SetCheck(homeUI.debuff, F.RaidDebuffOn and F.RaidDebuffOn())
    SetCheck(homeUI.range, F.RangeOn and F.RangeOn())
    SetCheck(homeUI.honor, F.HideBgHonorBarOn and F.HideBgHonorBarOn())
    SetCheck(homeUI.ooc, F.FlashShowBoxesOoc and F.FlashShowBoxesOoc())
end

local function RefreshRaid()
    if not tabBuilt.raid or not F.db then
        return
    end
    SetCheck(raidUI.showFrames, F.db.shown ~= false)
    PaintChip(raidUI.compact, F.db.frameSize ~= "normal")
    PaintChip(raidUI.normal, F.db.frameSize == "normal")
    PaintChip(raidUI.raidOrder, F.db.order ~= "class")
    PaintChip(raidUI.byClass, F.db.order == "class")
    PaintChip(raidUI.percent, F.db.healthText ~= "deficit")
    PaintChip(raidUI.deficit, F.db.healthText == "deficit")
    SetCheck(raidUI.only, F.db.onlyDispellable)
    SetCheck(raidUI.spell, F.db.spellBar ~= false)
    SetCheck(raidUI.split, F.db.split == true)
    SetCheck(raidUI.cleanse, F.db.cleanseOnly ~= false)
    SetCheck(raidUI.pinLock, F.db.pinLock == true)
    SetCheck(raidUI.pinned, F.PinnedOnly and F.PinnedOnly())
    SetCheck(raidUI.ret, F.RetOn and F.RetOn())
    local gridOn = F.db.shown ~= false
    Dim(raidUI.sizeLabel, gridOn)
    Dim(raidUI.compact, gridOn)
    Dim(raidUI.normal, gridOn)
    Dim(raidUI.orderLabel, gridOn)
    Dim(raidUI.raidOrder, gridOn)
    Dim(raidUI.byClass, gridOn)
    Dim(raidUI.healthLabel, gridOn)
    Dim(raidUI.percent, gridOn)
    Dim(raidUI.deficit, gridOn)
    Dim(raidUI.only, gridOn)
    Dim(raidUI.spell, gridOn)
    Dim(raidUI.split, gridOn)
    Dim(raidUI.splitReset, gridOn)
    Dim(raidUI.picker, gridOn)
    Dim(raidUI.cleanse, gridOn)
    Dim(raidUI.pins, gridOn)
    Dim(raidUI.pinLock, gridOn)
    Dim(raidUI.pinned, gridOn)
end

local function Refresh()
    if not built or not F.db then
        return
    end
    RefreshHome()
    RefreshRaid()
    if currentTab == "cooldowns" then
        if F.RefreshFlashPanel then
            F.RefreshFlashPanel()
        end
        if F.RefreshManaRemindTab then
            F.RefreshManaRemindTab()
        end
    elseif currentTab == "boss" and F.RefreshBossPanel then
        F.RefreshBossPanel()
    elseif currentTab == "debuffs" and F.RefreshRaidDebuffPanel then
        F.RefreshRaidDebuffPanel()
    elseif currentTab == "range" and F.RefreshRangePanel then
        F.RefreshRangePanel()
    elseif currentTab == "prot" and F.RefreshProtTab then
        F.RefreshProtTab()
    end
end

local function BuildHome(parent)
    local r = L.SettingsRects()
    homeUI.flash = MakeCheck(parent, "ForeverRaidFramesFlashOn", r.homeFlash, r.homeFlash.label, function()
        local fdb = F.FlashDB and F.FlashDB()
        if F.SetFlashEnabled then
            F.SetFlashEnabled(not (fdb and fdb.enabled == true))
        end
        Refresh()
    end)
    homeUI.flashSettings = MakeChip(parent, "ForeverRaidFramesHomeFlashSettings", "Settings", function()
        F.OpenOptionsTab("cooldowns")
    end)
    PlaceOn(parent, homeUI.flashSettings, r.homeFlashSettings)
    homeUI.boss = MakeCheck(parent, "ForeverRaidFramesBossOn", r.homeBoss, r.homeBoss.label, function()
        if F.SetBossEnabled then
            F.SetBossEnabled(not (F.BossOn and F.BossOn()))
        end
        Refresh()
    end)
    homeUI.bossSettings = MakeChip(parent, "ForeverRaidFramesHomeBossSettings", "Settings", function()
        F.OpenOptionsTab("boss")
    end)
    PlaceOn(parent, homeUI.bossSettings, r.homeBossSettings)
    homeUI.debuff = MakeCheck(parent, "ForeverRaidFramesHomeDebuff", r.homeDebuff, r.homeDebuff.label, function()
        if F.SetRaidDebuffEnabled then
            F.SetRaidDebuffEnabled(not (F.RaidDebuffOn and F.RaidDebuffOn()))
        end
        Refresh()
    end)
    homeUI.debuffSettings = MakeChip(parent, "ForeverRaidFramesHomeDebuffSettings", "Settings", function()
        F.OpenOptionsTab("debuffs")
    end)
    PlaceOn(parent, homeUI.debuffSettings, r.homeDebuffSettings)
    homeUI.range = MakeCheck(parent, "ForeverRaidFramesHomeRange", r.homeRange, r.homeRange.label, function()
        if F.RangeToggleMaster then
            F.RangeToggleMaster()
        elseif F.RangeSet then
            local on = not (F.RangeOn and F.RangeOn())
            F.RangeSet("boss", on)
            F.RangeSet("players", false)
        end
        Refresh()
    end)
    homeUI.rangeSettings = MakeChip(parent, "ForeverRaidFramesHomeRangeSettings", "Settings", function()
        F.OpenOptionsTab("range")
    end)
    PlaceOn(parent, homeUI.rangeSettings, r.homeRangeSettings)
    homeUI.honor = MakeCheck(parent, "ForeverRaidFramesHideBgHonorBar", r.hideBgHonorBar, r.hideBgHonorBar.label, function()
        if F.SetHideBgHonorBar then
            F.SetHideBgHonorBar(not (F.HideBgHonorBarOn and F.HideBgHonorBarOn()))
        end
        Refresh()
    end)
    homeUI.honor:SetScript("OnEnter", function(self)
        if F.ShowOwnTip then
            F.ShowOwnTip(self, {
                "Hide PvP Honor bar",
                "Hides WoW Forever's Honor 0 / 5500 Status Bar 1 everywhere. Restores it when you turn this off or open Edit Mode.",
            })
        end
    end)
    homeUI.honor:SetScript("OnLeave", function()
        if F.HideOwnTip then
            F.HideOwnTip()
        end
    end)
    homeUI.ooc = MakeCheck(parent, "ForeverRaidFramesHomeOoc", r.showBoxesOoc, r.showBoxesOoc.label, function()
        if F.SetFlashShowBoxesOoc then
            F.SetFlashShowBoxesOoc(not (F.FlashShowBoxesOoc and F.FlashShowBoxesOoc()))
        end
        Refresh()
    end)
    homeUI.ooc:SetScript("OnEnter", function(self)
        if F.ShowOwnTip then
            F.ShowOwnTip(self, {
                "Show alert boxes out of combat",
                "Shows the Available box, the On CD box, Boss callouts, Debuffs on me if that is on, and the Raid Debuff Focus box.",
                "Does not show the Range indicator or the Proc popup.",
            })
        end
    end)
    homeUI.ooc:SetScript("OnLeave", function()
        if F.HideOwnTip then
            F.HideOwnTip()
        end
    end)
    homeUI.moveHud = MakeChip(parent, "ForeverRaidFramesMoveHud", r.moveHud.label, function()
        if F.StartHudMove then
            F.StartHudMove()
        end
    end)
    PlaceOn(parent, homeUI.moveHud, r.moveHud)
    homeUI.testAlerts = MakeChip(parent, "ForeverRaidFramesHomeTest", r.testAlerts.label, function()
        if F.AlertsCommand then
            F.AlertsCommand("test")
        end
    end)
    PlaceOn(parent, homeUI.testAlerts, r.testAlerts)
    homeUI.resetLook = MakeChip(parent, "ForeverRaidFramesHomeResetLook", r.resetLook.label, function()
        if F.AlertsCommand then
            F.AlertsCommand("reset")
        end
    end)
    PlaceOn(parent, homeUI.resetLook, r.resetLook)
    homeUI.cmdChip = MakeChip(parent, "ForeverRaidFramesSlashOpen", r.cmdChip.label, function()
        F.ToggleSlashWindow()
    end)
    PlaceOn(parent, homeUI.cmdChip, r.cmdChip)
    F.settingsSlashChip = homeUI.cmdChip
    tabBuilt.home = true
    RefreshHome()
end

local function BuildRaid(parent)
    local r = L.RaidFramesTabRects()
    raidUI.showFrames = MakeCheck(parent, "ForeverRaidFramesShowFrames", r.showFrames, r.showFrames.label, function()
        if F.ToggleWindow then
            F.ToggleWindow(F.db.shown == false)
        end
        Refresh()
    end)
    local note = parent:CreateFontString(nil, "OVERLAY")
    note:SetFontObject(GameFontDisableSmall)
    note:SetJustifyH("LEFT")
    PlaceOn(parent, note, r.showFramesNote)
    SetTextIfChanged(note, r.showFramesNote.label)
    raidUI.showFramesNote = note

    local sizeLabel = parent:CreateFontString(nil, "OVERLAY")
    sizeLabel:SetFontObject(GameFontNormal)
    sizeLabel:SetJustifyH("LEFT")
    PlaceOn(parent, sizeLabel, r.sizeLabel)
    SetTextIfChanged(sizeLabel, r.sizeLabel.label)
    raidUI.sizeLabel = sizeLabel

    raidUI.compact = MakeChip(parent, "ForeverRaidFramesSizeCompact", "Compact", function()
        if F.InLockdown() then
            print("Forever Raid Frames: size changes when you leave combat.")
        end
        F.SetFrameSize("compact")
        Refresh()
    end)
    PlaceOn(parent, raidUI.compact, r.compact)
    raidUI.normal = MakeChip(parent, "ForeverRaidFramesSizeNormal", "Normal", function()
        if F.InLockdown() then
            print("Forever Raid Frames: size changes when you leave combat.")
        end
        F.SetFrameSize("normal")
        Refresh()
    end)
    PlaceOn(parent, raidUI.normal, r.normal)

    local sizeHelp = parent:CreateFontString(nil, "OVERLAY")
    sizeHelp:SetFontObject(GameFontDisableSmall)
    sizeHelp:SetJustifyH("LEFT")
    PlaceOn(parent, sizeHelp, r.sizeHelp)
    SetTextIfChanged(sizeHelp, r.sizeHelp.label)

    local orderLabel = parent:CreateFontString(nil, "OVERLAY")
    orderLabel:SetFontObject(GameFontNormal)
    orderLabel:SetJustifyH("LEFT")
    PlaceOn(parent, orderLabel, r.orderLabel)
    SetTextIfChanged(orderLabel, r.orderLabel.label)
    raidUI.orderLabel = orderLabel

    raidUI.raidOrder = MakeChip(parent, "ForeverRaidFramesOrderRaid", "Raid order", function()
        if F.InLockdown() then
            print("Forever Raid Frames: order changes when you leave combat.")
        end
        F.SetOrder("raid")
        Refresh()
    end)
    PlaceOn(parent, raidUI.raidOrder, r.raidOrder)
    raidUI.byClass = MakeChip(parent, "ForeverRaidFramesOrderClass", "By class", function()
        if F.InLockdown() then
            print("Forever Raid Frames: order changes when you leave combat.")
        end
        F.SetOrder("class")
        Refresh()
    end)
    PlaceOn(parent, raidUI.byClass, r.byClass)

    local orderHelp = parent:CreateFontString(nil, "OVERLAY")
    orderHelp:SetFontObject(GameFontDisableSmall)
    orderHelp:SetJustifyH("LEFT")
    orderHelp:SetWordWrap(true)
    PlaceOn(parent, orderHelp, r.orderHelp)
    SetTextIfChanged(orderHelp, r.orderHelp.label)

    local healthLabel = parent:CreateFontString(nil, "OVERLAY")
    healthLabel:SetFontObject(GameFontNormal)
    healthLabel:SetJustifyH("LEFT")
    PlaceOn(parent, healthLabel, r.healthLabel)
    SetTextIfChanged(healthLabel, r.healthLabel.label)
    raidUI.healthLabel = healthLabel

    raidUI.percent = MakeChip(parent, "ForeverRaidFramesHealthPercent", "Percent", function()
        F.SetHealthText("percent")
        Refresh()
    end)
    PlaceOn(parent, raidUI.percent, r.percent)
    raidUI.deficit = MakeChip(parent, "ForeverRaidFramesHealthDeficit", "Deficit", function()
        F.SetHealthText("deficit")
        Refresh()
    end)
    PlaceOn(parent, raidUI.deficit, r.deficit)

    raidUI.only = MakeCheck(parent, "ForeverRaidFramesOnlyDispel", r.onlyDispel, r.onlyDispel.label, function()
        F.SetOnlyDispellable(not F.db.onlyDispellable)
        Refresh()
    end)
    raidUI.spell = MakeCheck(parent, "ForeverRaidFramesSpellBarToggle", r.spellBar, r.spellBar.label, function()
        if F.InLockdown() then
            print("Forever Raid Frames: spell buttons change when you leave combat.")
        end
        F.SetSpellBar(F.db.spellBar == false)
        Refresh()
    end)
    raidUI.split = MakeCheck(parent, "ForeverRaidFramesSplitToggle", r.split, r.split.label, function()
        if F.InLockdown() then
            print("Forever Raid Frames: group windows change when you leave combat.")
        end
        F.SetSplit(F.db.split ~= true)
        Refresh()
    end)
    raidUI.splitReset = MakeChip(parent, "ForeverRaidFramesSplitReset", "Reset places", function()
        if F.InLockdown() then
            print("Forever Raid Frames: group windows change when you leave combat.")
        end
        if F.ResetGroupPositions then
            F.ResetGroupPositions()
        end
    end)
    PlaceOn(parent, raidUI.splitReset, r.splitReset)
    raidUI.picker = MakeChip(parent, "ForeverRaidFramesPickerOpen", r.picker.label, function()
        if F.OpenMemberPicker then
            F.OpenMemberPicker()
        end
    end)
    PlaceOn(parent, raidUI.picker, r.picker)
    raidUI.cleanse = MakeCheck(parent, "ForeverRaidFramesCleanseOnly", r.cleanseOnly, r.cleanseOnly.label, function()
        if F.InLockdown() then
            print("Forever Raid Frames: in combat the other buttons only dim; they hide when combat ends.")
        end
        if F.SetCleanseOnly then
            F.SetCleanseOnly(F.db.cleanseOnly == false)
        end
        Refresh()
    end)
    raidUI.pins = MakeChip(parent, "ForeverRaidFramesPinsOpen", r.pins.label, function()
        if F.TogglePinsPanel then
            F.TogglePinsPanel()
        end
    end)
    PlaceOn(parent, raidUI.pins, r.pins)
    raidUI.pinLock = MakeCheck(parent, "ForeverRaidFramesPinLock", r.pinLock, r.pinLock.label, function()
        if F.SetPinLock then
            F.SetPinLock(F.db.pinLock ~= true)
        end
        Refresh()
    end)
    raidUI.ret = MakeCheck(parent, "ForeverRaidFramesRetOn", r.retOn, r.retOn.label, function()
        if F.RetCommand then
            F.RetCommand((F.RetOn and F.RetOn()) and "off" or "on")
        end
        Refresh()
    end)
    raidUI.retChip = MakeChip(parent, "ForeverRaidFramesRetOpen", r.retChip.label, function()
        if F.ToggleRetPanel then
            F.ToggleRetPanel()
        end
    end)
    PlaceOn(parent, raidUI.retChip, r.retChip)
    raidUI.pinned = MakeCheck(parent, "ForeverRaidFramesPinnedOnly", r.pinnedOnly, r.pinnedOnly.label, function()
        if F.SetPinnedOnly then
            F.SetPinnedOnly(not (F.PinnedOnly and F.PinnedOnly()))
        end
        Refresh()
    end)
    local clickHelp = parent:CreateFontString(nil, "OVERLAY")
    clickHelp:SetFontObject(GameFontDisableSmall)
    clickHelp:SetJustifyH("LEFT")
    clickHelp:SetWordWrap(true)
    clickHelp:SetJustifyV("TOP")
    PlaceOn(parent, clickHelp, r.clickHelp)
    SetTextIfChanged(clickHelp, r.clickHelp.label)
    tabBuilt.raid = true
    RefreshRaid()
end

local function EnsureTab(key)
    if tabBuilt[key] then
        return tabFrames[key]
    end
    local parent = tabFrames[key]
    if not parent then
        return nil
    end
    if key == "home" then
        BuildHome(parent)
    elseif key == "raid" then
        BuildRaid(parent)
    elseif key == "cooldowns" then
        if F.BuildFlashTab then
            F.BuildFlashTab(parent)
        end
        if F.BuildManaRemindTab then
            F.BuildManaRemindTab(parent)
        end
        tabBuilt.cooldowns = true
    elseif key == "boss" and F.BuildBossTab then
        F.BuildBossTab(parent)
        tabBuilt.boss = true
    elseif key == "debuffs" and F.BuildRaidDebuffTab then
        F.BuildRaidDebuffTab(parent)
        tabBuilt.debuffs = true
    elseif key == "range" and F.BuildRangeTab then
        F.BuildRangeTab(parent)
        tabBuilt.range = true
    elseif key == "prot" and F.BuildProtTab then
        F.BuildProtTab(parent)
        tabBuilt.prot = true
    end
    return parent
end

local function ShowTab(key)
    if not L.OptionsTabOk(key) then
        key = "home"
    end
    if currentTab == "cooldowns" and key ~= "cooldowns" then
        CancelPreviewOnLeave()
    end
    if currentTab ~= key then
        ClearTabFocus(currentTab)
        if tabFrames[currentTab] then
            tabFrames[currentTab]:Hide()
        end
    end
    currentTab = key
    EnsureTab(key)
    for i = 1, #L.OPTIONS_TABS do
        local t = L.OPTIONS_TABS[i]
        PaintTab(tabButtons[t.key], t.key == key)
        if tabFrames[t.key] then
            if t.key == key then
                tabFrames[t.key]:Show()
            else
                tabFrames[t.key]:Hide()
            end
        end
    end
    SaveOptionsTab(key)
    F.optionsTab = key
    Refresh()
end

local function ScaleToScreen()
    if not win then
        return
    end
    local ui = _G.UIParent
    local h = ui and ui.GetHeight and ui:GetHeight()
    local need = ((L and L.SETTINGS_H) or 720) + 40
    if type(h) == "number" and h > 0 and h < need then
        win:SetScale(h / need)
    elseif win.SetScale then
        win:SetScale(1)
    end
end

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
    AddSpecial("ForeverRaidFramesSettings")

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
    PlaceOn(win, titleBar, r.titleBar)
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

    local slashHint = titleBar:CreateFontString(nil, "OVERLAY")
    slashHint:SetFontObject(GameFontDisableSmall)
    slashHint:SetJustifyH("RIGHT")
    slashHint:SetWordWrap(false)
    slashHint:SetPoint("TOPLEFT", win, "TOPLEFT", r.slash.x, -r.slash.y)
    slashHint:SetSize(r.slash.w, r.slash.h)
    SetTextIfChanged(slashHint, r.slash.label)

    closeBtn = CreateFrame("Button", "ForeverRaidFramesSettingsClose", titleBar)
    closeBtn:EnableMouse(true)
    if type(closeBtn.RegisterForClicks) == "function" then
        closeBtn:RegisterForClicks("LeftButtonUp")
    end
    if type(closeBtn.SetFrameLevel) == "function" and type(titleBar.GetFrameLevel) == "function" then
        closeBtn:SetFrameLevel((titleBar:GetFrameLevel() or 1) + 5)
    end
    PlaceOn(win, closeBtn, r.close)
    local closeFS = closeBtn:CreateFontString(nil, "OVERLAY")
    closeFS:SetFontObject(GameFontHighlight)
    closeFS:SetPoint("CENTER")
    SetTextIfChanged(closeFS, "X")
    closeBtn:SetScript("OnClick", function()
        win:Hide()
    end)
    local function onHide()
        ClearTabFocus("boss")
        ClearTabFocus("debuffs")
        if currentTab == "cooldowns" then
            CancelPreviewOnLeave()
        end
        if slashWin and slashWin:IsShown() then
            slashWin:Hide()
        end
        if tabFrames[currentTab] then
            tabFrames[currentTab]:Hide()
        end
    end
    if win.HookScript then
        win:HookScript("OnHide", onHide)
    else
        win:SetScript("OnHide", onHide)
    end
    F.settingsClose = closeBtn

    for i = 1, #L.OPTIONS_TABS do
        local t = L.OPTIONS_TABS[i]
        local rect = r.tabs[i]
        local btn = MakeChip(win, "ForeverRaidFramesTab" .. t.key, t.label, function()
            ShowTab(t.key)
        end)
        PlaceOn(win, btn, rect)
        tabButtons[t.key] = btn
        if t.key == "prot" then
            local classFile
            local unitClass = _G.UnitClass
            if type(unitClass) == "function" then
                local ok, _, file = pcall(unitClass, "player")
                if ok and F.Plain then
                    local p, tag = F.Plain(file)
                    if tag == "ok" and type(p) == "string" then
                        classFile = p
                    end
                end
            end
            if classFile ~= nil and classFile ~= "PALADIN" and btn.Hide then
                btn:Hide()
            end
        end
        local body = CreateFrame("Frame", "ForeverRaidFramesTabBody" .. t.key, win)
        PlaceOn(win, body, r.content)
        body:Hide()
        tabFrames[t.key] = body
    end
    -- Keep the old panel frame names pointing at the tab bodies so tests and
    -- shims can still find them. These are not standalone windows.
    F.flashPanel = tabFrames.cooldowns
    F.bossPanel = tabFrames.boss
    F.raidDebuffPanel = tabFrames.debuffs
    F.rangePanel = tabFrames.range
    F.protPanel = tabFrames.prot
    if tabFrames.cooldowns then
        tabFrames.cooldowns._frfName = "ForeverRaidFramesFlashPanel"
        _G.ForeverRaidFramesFlashPanel = tabFrames.cooldowns
    end
    if tabFrames.boss then
        _G.ForeverRaidFramesBossPanel = tabFrames.boss
    end
    if tabFrames.debuffs then
        _G.ForeverRaidFramesRaidDebuffPanel = tabFrames.debuffs
    end
    if tabFrames.range then
        _G.ForeverRaidFramesRangePanel = tabFrames.range
    end

    F.settings = win
    built = true
    ScaleToScreen()
    local start = "home"
    if F.db and L.OptionsTabOk(F.db.optionsTab) then
        start = F.db.optionsTab
    end
    ShowTab(start)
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

function F.OptionsTab()
    return currentTab
end

function F.OpenOptionsTab(key)
    if movingHud then
        F.EndHudMove("options")
    end
    Build()
    if not L.OptionsTabOk(key) then
        key = "home"
    end
    ShowTab(key)
    ScaleToScreen()
    win:Show()
    if tabFrames[currentTab] then
        tabFrames[currentTab]:Show()
    end
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(win)
    elseif win.Raise then
        win:Raise()
    end
    return true
end

-- A tab opener closes the window only if it is already open on that same tab;
-- if it is open on another tab it switches; if closed it opens on that tab.
function F.ToggleOptionsTab(key)
    Build()
    if not L.OptionsTabOk(key) then
        key = "home"
    end
    if win:IsShown() and currentTab == key then
        win:Hide()
        return false
    end
    F.OpenOptionsTab(key)
    return true
end

function F.ToggleSettings()
    if movingHud then
        F.EndHudMove("options")
    end
    Build()
    Refresh()
    if win:IsShown() then
        win:Hide()
    else
        local start = "home"
        if F.db and L.OptionsTabOk(F.db.optionsTab) then
            start = F.db.optionsTab
        end
        ShowTab(start)
        ScaleToScreen()
        win:Show()
        if tabFrames[currentTab] then
            tabFrames[currentTab]:Show()
        end
        if F.RaiseOptionsWindow then
            F.RaiseOptionsWindow(win)
        elseif win.Raise then
            win:Raise()
        end
    end
end

-- Move HUD boxes: hide the options window, show only tools that are on, save
-- each drag at once, refuse preview/combat, and end on combat start.
local function EnsureDoneButton()
    if doneBtn then
        return doneBtn
    end
    doneBtn = CreateFrame("Button", "ForeverRaidFramesDoneMoving", UIParent)
    doneBtn:SetFrameStrata("DIALOG")
    doneBtn:SetSize(140, 28)
    doneBtn:SetPoint("TOP", UIParent, "TOP", 0, -40)
    doneBtn:EnableMouse(true)
    doneBtn:SetClampedToScreen(true)
    local bg = doneBtn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.16, 0.28, 0.19, 1)
    local fs = doneBtn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlight)
    fs:SetPoint("CENTER")
    fs:SetText("Done moving")
    doneBtn:SetScript("OnClick", function()
        F.EndHudMove()
    end)
    AddSpecial("ForeverRaidFramesDoneMoving")
    doneBtn:Hide()
    -- Set OnHide after the initial Hide so creating the button cannot end move mode.
    doneBtn:SetScript("OnHide", function()
        if movingHud then
            F.EndHudMove()
        end
    end)
    F.doneMovingBtn = doneBtn
    return doneBtn
end

local function EnsureMoveWatch()
    if moveWatch then
        return
    end
    moveWatch = CreateFrame("Frame", "ForeverRaidFramesHudMoveWatch", UIParent)
    moveWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
    moveWatch:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" and movingHud then
            F.EndHudMove("combat")
        end
    end)
end

function F.HudMoveActive()
    return movingHud == true
end

function F.StartHudMove()
    if F.alertPreview then
        print("Forever Raid Frames: finish or cancel the cooldown preview before moving HUD boxes.")
        return false
    end
    if F.InLockdown and F.InLockdown() then
        print("Forever Raid Frames: Move HUD boxes works out of combat.")
        return false
    end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        print("Forever Raid Frames: Move HUD boxes works out of combat.")
        return false
    end
    local flashOn = false
    if F.FlashDB then
        local fdb = F.FlashDB()
        flashOn = fdb ~= nil and fdb.enabled == true
    end
    local bossOn = F.BossOn and F.BossOn()
    local debuffOn = F.RaidDebuffOn and F.RaidDebuffOn()
    local rangeOn = F.RangeOn and F.RangeOn()
    local manaOn = F.ManaRemindOn and F.ManaRemindOn()
    if not flashOn and not bossOn and not debuffOn and not rangeOn and not manaOn then
        print("Forever Raid Frames: No HUD tools are on.")
        return false
    end
    Build()
    reopenAfterMove = win and win:IsShown() and true or false
    if win and win:IsShown() then
        win:Hide()
    end
    movingHud = true
    F.hudMoving = true
    EnsureMoveWatch()
    EnsureDoneButton():Show()
    if F.ShowHudMoveBoxes then
        F.ShowHudMoveBoxes()
    end
    print("Forever Raid Frames: drag any shown HUD box. Click Done moving when finished.")
    print("Forever Raid Frames: the Proc popup moves in the Cooldowns preview.")
    return true
end

function F.ToggleHudMove()
    if movingHud then
        F.EndHudMove()
        return false
    end
    return F.StartHudMove()
end

function F.EndHudMove(reason)
    local reopen = reopenAfterMove
    reopenAfterMove = false
    if not movingHud then
        if doneBtn then
            doneBtn:Hide()
        end
        return
    end
    movingHud = false
    F.hudMoving = false
    if doneBtn then
        doneBtn:Hide()
    end
    if F.HideHudMoveBoxes then
        F.HideHudMoveBoxes()
    elseif F.RefreshOocBoxes then
        F.RefreshOocBoxes()
    end
    if reason == "combat" then
        print("Forever Raid Frames: Move HUD boxes ended because combat started.")
        return
    end
    if reason == "options" or not reopen then
        return
    end
    Build()
    ScaleToScreen()
    win:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(win)
    elseif win.Raise then
        win:Raise()
    end
end

F.RefreshSettings = Refresh
