-- ForeverRaidFrames 0.4.0 — the minimap icon's right-click menu.
-- Every window the addon has opens from here (and from its slash command, shown
-- beside each row). Our own insecure frame: it opens and works in combat.
-- Closes on a click anywhere else (GLOBAL_MOUSE_DOWN is registered only while it
-- is shown), on Escape (UISpecialFrames), and when a row is used.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

local NAME = "ForeverRaidFramesIconMenu"
local menu, watcher
local built = false

local ACTIONS = {
    toggle = function()
        if F.ToggleWindow then
            F.ToggleWindow()
        end
    end,
    options = function()
        if F.ToggleSettings then
            F.ToggleSettings()
        end
    end,
    spells = function()
        -- 0.3.2: toggle the whole strip. In combat the change is saved and queued
        -- (F.SetSpellBar -> F.ApplySecure) and applied on PLAYER_REGEN_ENABLED.
        local on = not (F.db and F.db.spellBar ~= false)
        if F.InLockdown() then
            print("Forever Raid Frames: spell buttons change when you leave combat.")
        end
        if F.SetSpellBar then
            F.SetSpellBar(on)
        end
        print("Forever Raid Frames: spell buttons " .. (on and "on." or "off."))
    end,
    picker = function()
        if F.OpenMemberPicker then
            F.OpenMemberPicker()
        end
    end,
    -- 0.4.0: pinned frames.
    pins = function()
        if F.OpenPinsPanel then
            F.OpenPinsPanel()
        end
    end,
    pin = function()
        -- Pin or unpin your target (in combat: saved now, shown after combat).
        if F.PinCommand then
            local t = F.MemberName and F.MemberName("target") or nil
            if t and F.IsPinned and F.IsPinned(t) then
                F.PinCommand("unpin", nil)
            else
                F.PinCommand("pin", nil)
            end
        end
    end,
    flash = function()
        if F.OpenFlashPanel then
            F.OpenFlashPanel()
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
    move = function()
        if F.OpenFlashPanel then
            F.OpenFlashPanel("preview")
        elseif F.AlertsCommand then
            F.AlertsCommand("move")
        end
    end,
    reset = function()
        if F.AlertsCommand then
            F.AlertsCommand("reset")
        end
    end,
    test = function()
        if F.AlertsCommand then
            F.AlertsCommand("test")
        end
    end,
    -- 0.5.0: Ret rotation helper.
    ret = function()
        if F.RetCommand then
            F.RetCommand("toggle")
        end
    end,
    -- 0.5.0: Pinned only.
    pinnedOnly = function()
        if F.PinnedCommand then
            F.PinnedCommand("")
        end
    end,
    retPanel = function()
        if F.OpenRetPanel then
            F.OpenRetPanel()
        end
    end,
    -- 0.6.6: show or hide the two floating Raid / Pins buttons (hidden by
    -- default). Same path as /frf pinned buttons: in combat the change is saved
    -- and applied when combat ends.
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
    -- the gold outline sits one sublevel under the dark fill, so only a 1 px rim shows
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
        -- pcall: an unknown event name must never break the menu's OnShow.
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
        if row._key == "spells" and row.label then
            local on = not (F.db and F.db.spellBar == false)
            row.label:SetText("Spell buttons: " .. (on and "on" or "off"))
        elseif row._key == "pinnedOnly" and row.label then
            local on = F.PinnedOnly and F.PinnedOnly() or false
            row.label:SetText("Pinned only: " .. (on and "on" or "off"))
        elseif row._key == "flashOn" and row.label then
            local fdb = F.FlashDB and F.FlashDB()
            local on = fdb and fdb.enabled == true
            row.label:SetText("Cooldown alerts: " .. (on and "on" or "off"))
        elseif row._key == "secureButtons" and row.label then
            local on = F.SecureButtonsShown and F.SecureButtonsShown() or false
            row.label:SetText("Raid / Pins buttons: " .. (on and "on" or "off"))
        elseif row._key == "ret" and row.label then
            local on = F.RetOn and F.RetOn() or false
            row.label:SetText("Ret rotation bar: " .. (on and "on" or "off"))
        end
    end
    menu:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(menu)
    elseif menu.Raise then
        menu:Raise()
    end
end
