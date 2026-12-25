-- ForeverRaidFrames 0.7.0 — the minimap icon's right-click menu.
-- Eight rows: Options, four HUD toggles, Hide PvP Honor bar, Move HUD boxes,
-- and Raid / Pins buttons. Left-click on the icon still shows or hides the raid frames.
-- Closes on a click anywhere else (GLOBAL_MOUSE_DOWN is registered only while it
-- is shown), on Escape (UISpecialFrames), and when a row is used.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

local NAME = "ForeverRaidFramesIconMenu"
local menu, watcher
local built = false

local function StateLabel(prefix, on)
    return prefix .. (on and "on" or "off")
end

local ACTIONS = {
    options = function()
        if F.ToggleSettings then
            F.ToggleSettings()
        end
    end,
    flashOn = function()
        local fdb = F.FlashDB and F.FlashDB()
        local on = not (fdb and fdb.enabled == true)
        if F.SetFlashEnabled then
            F.SetFlashEnabled(on)
        end
        if F.SayFlashState then
            F.SayFlashState(on)
        end
    end,
    bossOn = function()
        local on = not (F.BossOn and F.BossOn())
        if F.SetBossEnabled then
            F.SetBossEnabled(on)
        end
        print("Forever Raid Frames: Boss callouts " .. (on and "on." or "off."))
    end,
    debuffOn = function()
        local on = not (F.RaidDebuffOn and F.RaidDebuffOn())
        if F.SetRaidDebuffEnabled then
            F.SetRaidDebuffEnabled(on)
        end
        print("Forever Raid Frames: Raid Debuff Focus " .. (on and "on." or "off."))
    end,
    rangeOn = function()
        local on
        if F.RangeToggleMaster then
            on = F.RangeToggleMaster()
        elseif F.RangeSet then
            on = not (F.RangeOn and F.RangeOn())
            F.RangeSet("boss", on)
            F.RangeSet("players", false)
        else
            on = false
        end
        print("Forever Raid Frames: Range checks " .. (on and "on." or "off."))
    end,
    honorOn = function()
        local on = not (F.HideBgHonorBarOn and F.HideBgHonorBarOn())
        if F.SetHideBgHonorBar then
            F.SetHideBgHonorBar(on)
        end
        print("Forever Raid Frames: Hide PvP Honor bar " .. (on and "on." or "off."))
    end,
    moveHud = function()
        if F.StartHudMove then
            F.StartHudMove()
        end
    end,
    -- 0.6.6: show or hide the two floating Raid / Pins buttons (hidden by
    -- default). Same path as /frf pinned buttons.
    secureButtons = function()
        if F.ToggleSecureButtons then
            F.ToggleSecureButtons()
        end
    end,
}

local function MouseOver(frame)
    return frame and frame.IsMouseOver and frame:IsMouseOver() == true
end

local function Build()
    if built then
        return
    end
    local entries = L.MENU_ENTRIES
    local r = L.MenuRects(#entries)
    menu = CreateFrame("Frame", NAME, UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(menu, { strata = "FULLSCREEN_DIALOG" })
    end
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:SetSize(r.window.w, r.window.h)
    menu:Hide()
    if type(_G.UISpecialFrames) == "table" then
        local frames = _G.UISpecialFrames
        local found = false
        for i = 1, #frames do
            if frames[i] == NAME then
                found = true
                break
            end
        end
        if not found then
            frames[#frames + 1] = NAME
        end
    end
    local bg = menu:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.07, 0.08, 0.11, 1)
    menu._frfBg = bg
    local border = menu:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", menu, "TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.78, 0.70, 0.39, 1)

    menu.rows = {}
    for i = 1, #entries do
        local e, rect = entries[i], r.rows[i]
        local row = CreateFrame("Button", NAME .. "Row" .. i, menu)
        row:EnableMouse(true)
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", rect.x, -rect.y)
        row:SetSize(rect.w, rect.h)
        local hi = row:CreateTexture(nil, "HIGHLIGHT")
        hi:SetAllPoints()
        hi:SetColorTexture(1, 0.85, 0.4, 0.18)
        local label = row:CreateFontString(nil, "OVERLAY")
        label:SetFontObject(GameFontHighlightSmall)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        label:SetPoint("TOPLEFT", menu, "TOPLEFT", rect.label.x, -rect.label.y)
        label:SetSize(rect.label.w, rect.label.h)
        label:SetText(e.label)
        row.label = label
        local slash = row:CreateFontString(nil, "OVERLAY")
        slash:SetFontObject(GameFontDisableSmall)
        slash:SetJustifyH("RIGHT")
        slash:SetWordWrap(false)
        slash:SetPoint("TOPLEFT", menu, "TOPLEFT", rect.slash.x, -rect.slash.y)
        slash:SetSize(rect.slash.w, rect.slash.h)
        slash:SetText(e.slash)
        row._key = e.key
        row:SetScript("OnClick", function(self)
            menu:Hide()
            local fn = ACTIONS[self._key]
            if fn then
                fn()
            end
        end)
        menu.rows[i] = row
    end

    watcher = CreateFrame("Frame", NAME .. "Watch", UIParent)
    watcher:SetScript("OnEvent", function(_, event)
        if event ~= "GLOBAL_MOUSE_DOWN" or not menu:IsShown() then
            return
        end
        if MouseOver(menu) then
            return
        end
        local icon = F.MinimapButtonFrame and F.MinimapButtonFrame()
        if MouseOver(icon) then
            return
        end
        menu:Hide()
    end)
    menu:SetScript("OnShow", function()
        pcall(watcher.RegisterEvent, watcher, "GLOBAL_MOUSE_DOWN")
    end)
    menu:SetScript("OnHide", function()
        pcall(watcher.UnregisterEvent, watcher, "GLOBAL_MOUSE_DOWN")
    end)
    F.iconMenu = menu
    built = true
end

function F.ToggleIconMenu()
    Build()
    if menu:IsShown() then
        menu:Hide()
        return
    end
    menu:ClearAllPoints()
    local icon = F.MinimapButtonFrame and F.MinimapButtonFrame()
    if icon then
        menu:SetPoint("TOPRIGHT", icon, "BOTTOMRIGHT", 0, -2)
    else
        menu:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    for i = 1, #menu.rows do
        local row = menu.rows[i]
        if row._key == "flashOn" and row.label then
            local fdb = F.FlashDB and F.FlashDB()
            local on = fdb and fdb.enabled == true
            row.label:SetText(StateLabel("Cooldown alerts: ", on))
        elseif row._key == "bossOn" and row.label then
            row.label:SetText(StateLabel("Boss callouts: ", F.BossOn and F.BossOn()))
        elseif row._key == "debuffOn" and row.label then
            row.label:SetText(StateLabel("Raid Debuff Focus: ", F.RaidDebuffOn and F.RaidDebuffOn()))
        elseif row._key == "rangeOn" and row.label then
            row.label:SetText(StateLabel("Range checks: ", F.RangeOn and F.RangeOn()))
        elseif row._key == "honorOn" and row.label then
            row.label:SetText(StateLabel("Hide PvP Honor bar: ", F.HideBgHonorBarOn and F.HideBgHonorBarOn()))
        elseif row._key == "secureButtons" and row.label then
            local on = F.SecureButtonsShown and F.SecureButtonsShown() or false
            row.label:SetText("Raid / Pins buttons: " .. (on and "on" or "off"))
        end
    end
    menu:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(menu)
    elseif menu.Raise then
        menu:Raise()
    end
end
