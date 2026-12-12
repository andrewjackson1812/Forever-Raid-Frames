-- ForeverRaidFrames 0.3.2 — standalone minimap-ring button (right-click: menu). No LibDBIcon.
-- Placement matches LibDBIcon / lesson 30: Minimap:GetWidth()/2 + 5
-- (and GetHeight()/2 + 5). Decorative backdrop / atlas sizes are ignored.
-- Circle-mask only the gold disc and inner disc. The bundled raid-group
-- glyph (and the drawn fallback) stay unmasked.
--
-- 0.6.4: left-click works in combat (on by default, /frf minimap combat off to
-- turn it off). In combat an addon cannot show or hide frames that hold secure
-- buttons; only a secure click can. So a SecureHandlerClickTemplate button
-- (ForeverRaidFramesMinimapSecure) is laid exactly over the icon and runs the
-- Raid toggle's restricted snippet (SecureToggle.lua). It is parented to and
-- placed on UIParent by screen position, never anchored to the icon or the
-- Minimap, so neither of those becomes protected. It is made, moved, shown and
-- hidden only out of combat. Right-click (icon menu), the tooltip and dragging
-- go through it to the icon's own code; dragging is refused in combat.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local BUTTON_NAME = "ForeverRaidFramesMinimapButton"
local TIP_NAME = "ForeverRaidFramesMinimapTip"
local BUTTON_SIZE = 32
local EDGE_OFFSET = 5
local DEFAULT_ANGLE = 5
local DEFAULT_MAP_WIDTH = 198
local CIRCLE_MASK_FILE = [[Interface\CharacterFrame\TempPortraitAlphaMask]]
-- Bundled 128x128 TGA (gold 2x2 raid-frame grid with a dark outline).
-- SetTexture of an addon file can still return true when the file is
-- missing (lesson 4); if it reports failure, DrawRaidGlyph is used.
local ICON_PATH = [[Interface\AddOns\ForeverRaidFrames\Textures\RaidGroup]]
local DISC_GOLD = { 0.84, 0.75, 0.43, 1 }
local DISC_INNER = { 0.16, 0.11, 0.04, 1 }

local TIP_BG = { 0.06, 0.06, 0.05, 0.96 }
local TIP_EDGE = { 0.78, 0.70, 0.39, 1 }
local DIM = { 0.69, 0.62, 0.49, 1 }
local GOLD = { 0.91, 0.78, 0.41, 1 }
local TEXT = { 0.97, 0.92, 0.80, 1 }

local btn, tip
local secureBtn, watch
local SECURE_NAME = "ForeverRaidFramesMinimapSecure"
local dragging = false
local dragged = false
local hookedSize = false

local function Plain(v)
    if F.Plain then
        return F.Plain(v)
    end
    if v ~= nil and type(_G.issecretvalue) == "function" and _G.issecretvalue(v) then
        return nil
    end
    return v
end

local function DB()
    if F.db then
        return F.db
    end
    if F.InitDB then
        return F.InitDB()
    end
    if type(_G.ForeverRaidFramesDB) ~= "table" then
        _G.ForeverRaidFramesDB = {}
    end
    return _G.ForeverRaidFramesDB
end

local function Angle()
    local db = DB()
    local a = db and db.minimapAngle
    a = Plain(a)
    if type(a) ~= "number" then
        a = DEFAULT_ANGLE
    end
    return a
end

local function SetAngle(a)
    local db = DB()
    if db and type(a) == "number" then
        db.minimapAngle = a
    end
end

local function Paint(tex, c)
    if tex and tex.SetColorTexture then
        tex:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    end
end

local function FrameSize(frame)
    if not frame then
        return nil, nil
    end
    local w, h
    if frame.GetWidth then
        local ok, v = pcall(frame.GetWidth, frame)
        v = Plain(v)
        if ok and type(v) == "number" and v > 0 then
            w = v
        end
    end
    if frame.GetHeight then
        local ok, v = pcall(frame.GetHeight, frame)
        v = Plain(v)
        if ok and type(v) == "number" and v > 0 then
            h = v
        end
    end
    return w, h
end

-- Half-axes in Minimap-local pixels plus EDGE_OFFSET (LibDBIcon default).
local function RingAxes()
    local mw, mh = FrameSize(_G.Minimap)
    mw = mw or DEFAULT_MAP_WIDTH
    mh = mh or mw
    return mw / 2 + EDGE_OFFSET, mh / 2 + EDGE_OFFSET
end

local function Place()
    if not btn or not _G.Minimap then
        return
    end
    local a = math.rad(Angle())
    local rx, ry = RingAxes()
    if btn.ClearAllPoints then
        btn:ClearAllPoints()
    end
    btn:SetPoint("CENTER", _G.Minimap, "CENTER", math.cos(a) * rx, math.sin(a) * ry)
    if F.PlaceMinimapSecure then
        F.PlaceMinimapSecure()
    end
end

F.PlaceMinimapButton = Place

local function ApplyCircleMask(owner, tex)
    if not owner or not tex or not owner.CreateMaskTexture then
        return
    end
    local ok, mask = pcall(owner.CreateMaskTexture, owner)
    if not ok or not mask then
        return
    end
    if mask.SetAllPoints then
        pcall(mask.SetAllPoints, mask, tex)
    end
    if mask.SetTexture then
        pcall(mask.SetTexture, mask, CIRCLE_MASK_FILE)
    end
    if tex.AddMaskTexture then
        pcall(tex.AddMaskTexture, tex, mask)
    end
    return mask
end

local function TooltipLines()
    return {
        "ForeverRaidFrames " .. tostring(F.VERSION or ""),
        ((not F.SecureMinimapOn) or F.SecureMinimapOn()) and "Left-click: show or hide the frames (works in combat)"
            or "Left-click: show or hide the frames",
        "Right-click: options menu (spell buttons, alerts)",
        "Drag: move around the minimap",
    }
end

local function LayoutTip()
    if not tip then
        return
    end
    local lines = TooltipLines()
    local fonts = tip._lines or {}
    tip._lines = fonts
    local y = -8
    local width = 80
    for i = 1, #fonts do
        fonts[i]:SetText("")
        fonts[i]:Hide()
    end
    for i = 1, #lines do
        local fs = fonts[i]
        if not fs then
            fs = tip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fonts[i] = fs
        end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 10, y)
        fs:SetJustifyH("LEFT")
        fs:SetText(lines[i])
        if i == 1 then
            fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        elseif lines[i] == "" then
            fs:SetTextColor(DIM[1], DIM[2], DIM[3])
        else
            fs:SetTextColor(TEXT[1], TEXT[2], TEXT[3])
        end
        fs:Show()
        local w = (fs.GetStringWidth and fs:GetStringWidth()) or 200
        if type(w) == "number" and w > width then
            width = w
        end
        local h = 16
        if lines[i] == "" then
            h = 6
        end
        y = y - h
    end
    tip:SetSize(width + 20, -y + 10)
end

-- Geometry read. pcall so a getter that errors is skipped; Plain so a secret
-- value is never compared. PlaceMinimapSecure uses this same helper.
local function Num(frame, method)
    if not frame or type(frame[method]) ~= "function" then
        return nil
    end
    local ok, a, b = pcall(frame[method], frame)
    if not ok then
        return nil
    end
    a, b = Plain(a), Plain(b)
    return a, b
end

local function ParentUnits(v, k)
    if type(v) ~= "number" then
        return nil
    end
    return v * k
end

-- 0.6.9: the tooltip used to grow rightward from the button and run off the
-- right edge of the window. Open left when the button is on the right half
-- (or a rightward tip would pass the window edge), and open upward when a
-- downward tip would pass the bottom. Button coordinates are in the button's
-- effective scale (the minimap's); the window and the tooltip are in
-- UIParent's. Convert with the same scale ratio PlaceMinimapSecure uses, and
-- treat a missing, secret, or zero scale as 1. Missing or secret coordinates
-- fall back to opening left, which fits the default minimap in the top-right.
local function AnchorTip()
    tip:ClearAllPoints()
    if not btn then
        return
    end
    local parent = _G.UIParent
    local bs = Num(btn, "GetEffectiveScale")
    local us = Num(parent, "GetEffectiveScale")
    local k = 1
    if type(bs) == "number" and type(us) == "number" and bs > 0 and us > 0 then
        k = bs / us
    end
    local cx = ParentUnits(Num(btn, "GetCenter"), k)
    local left = ParentUnits(Num(btn, "GetLeft"), k)
    local right = ParentUnits(Num(btn, "GetRight"), k)
    local bottom = ParentUnits(Num(btn, "GetBottom"), k)
    local top = ParentUnits(Num(btn, "GetTop"), k)
    local sw = Num(parent, "GetWidth")
    local sh = Num(parent, "GetHeight")
    local tw = Num(tip, "GetWidth")
    local th = Num(tip, "GetHeight")
    if type(sw) ~= "number" then sw = nil end
    if type(sh) ~= "number" then sh = nil end
    if type(tw) ~= "number" then tw = nil end
    if type(th) ~= "number" then th = nil end
    local known = cx ~= nil and left ~= nil and right ~= nil and bottom ~= nil
        and top ~= nil and sw ~= nil and sw > 0 and sh ~= nil and sh > 0
        and tw ~= nil and th ~= nil
    local openLeft = true
    local flipUp = false
    if known then
        local overflowsRight = (left + 8 + tw) > sw
        openLeft = (cx > sw / 2) or overflowsRight
        flipUp = (bottom - 4 - th) < 0
    end
    if openLeft then
        if flipUp then
            tip:SetPoint("BOTTOMRIGHT", btn, "TOPRIGHT", -8, 4)
        else
            tip:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", -8, -4)
        end
    elseif flipUp then
        tip:SetPoint("BOTTOMLEFT", btn, "TOPLEFT", 8, 4)
    else
        tip:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 8, -4)
    end
end

local function ShowTip()
    if not tip or dragging then
        return
    end
    LayoutTip()
    AnchorTip()
    tip:Show()
end

local function HideTip()
    if tip then
        tip:Hide()
    end
end

local function BuildTip()
    if tip or type(_G.CreateFrame) ~= "function" then
        return tip
    end
    tip = _G.CreateFrame("Frame", TIP_NAME, _G.UIParent)
    tip:SetSize(240, 120)
    tip:SetFrameStrata("TOOLTIP")
    tip:EnableMouse(false)
    if tip.SetClampedToScreen then
        tip:SetClampedToScreen(true)
    end
    tip:Hide()
    local bg = tip:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    Paint(bg, TIP_BG)
    local function edgeLine(a, b, w, h)
        local e = tip:CreateTexture(nil, "BORDER")
        e:SetPoint(a)
        e:SetPoint(b)
        if w then e:SetWidth(w) end
        if h then e:SetHeight(h) end
        Paint(e, TIP_EDGE)
    end
    edgeLine("TOPLEFT", "TOPRIGHT", nil, 1)
    edgeLine("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    edgeLine("TOPLEFT", "BOTTOMLEFT", 1, nil)
    edgeLine("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
    return tip
end

local function StopDrag(self)
    if self and self.SetScript then
        self:SetScript("OnUpdate", nil)
    end
    dragging = false
end

local function OnDragUpdate(self)
    local mm = _G.Minimap
    if not mm or type(_G.GetCursorPosition) ~= "function" then
        return
    end
    local okC, mx, my = pcall(mm.GetCenter, mm)
    mx, my = Plain(mx), Plain(my)
    if not okC or type(mx) ~= "number" or type(my) ~= "number" then
        return
    end
    local okP, px, py = pcall(_G.GetCursorPosition)
    px, py = Plain(px), Plain(py)
    if not okP or type(px) ~= "number" or type(py) ~= "number" then
        return
    end
    local scale = 1
    if mm.GetEffectiveScale then
        local okS, sc = pcall(mm.GetEffectiveScale, mm)
        sc = Plain(sc)
        if okS and type(sc) == "number" and sc > 0 then
            scale = sc
        end
    end
    px, py = px / scale, py / scale
    dragged = true
    SetAngle(math.deg(math.atan2(py - my, px - mx)))
    Place()
end

local function HookMinimapSize()
    if hookedSize then
        return
    end
    local mm = _G.Minimap
    if not mm or type(mm.HookScript) ~= "function" then
        return
    end
    -- HookScript only (post-hook). Do not SetScript on the Minimap.
    pcall(mm.HookScript, mm, "OnSizeChanged", function()
        -- Off means do nothing (0.1.6). Placed again when turned on.
        if F.IsOn and not F.IsOn() then
            return
        end
        Place()
    end)
    hookedSize = true
end

local function DrawRaidGlyph(parent)
    -- Unmasked color textures: a 2x2 raid-frame grid. Used when the
    -- bundled TGA is missing (SetTexture reported failure).
    local function cell(ox, oy)
        local t = parent:CreateTexture(nil, "ARTWORK")
        t:SetSize(8, 8)
        t:SetPoint("CENTER", ox, oy)
        t:SetColorTexture(0.84, 0.75, 0.43, 1)
        return t
    end
    cell(-5, 5)
    cell(5, 5)
    cell(-5, -5)
    cell(5, -5)
end

local function TrySetIcon(tex)
    if not tex or type(tex.SetTexture) ~= "function" then
        return false
    end
    local ok, applied = pcall(tex.SetTexture, tex, ICON_PATH)
    if ok and applied then
        return true
    end
    ok, applied = pcall(tex.SetTexture, tex, ICON_PATH .. ".tga")
    return (ok and applied) and true or false
end

local function ApplyIcon(parent)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    if TrySetIcon(icon) then
        return icon
    end
    if icon.Hide then
        icon:Hide()
    end
    DrawRaidGlyph(parent)
    return icon
end

local function BuildButton()
    if btn or type(_G.CreateFrame) ~= "function" or not _G.Minimap then
        return btn
    end
    local ok, frame = pcall(_G.CreateFrame, "Button", BUTTON_NAME, _G.Minimap)
    if not ok or not frame then
        return nil
    end
    btn = frame
    btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    if btn.SetFrameStrata then
        pcall(btn.SetFrameStrata, btn, "MEDIUM")
    end
    if btn.SetFrameLevel and _G.Minimap.GetFrameLevel then
        local okL, ml = pcall(_G.Minimap.GetFrameLevel, _G.Minimap)
        ml = Plain(ml)
        if okL and type(ml) == "number" then
            pcall(btn.SetFrameLevel, btn, ml + 8)
        end
    end
    if btn.SetClampedToScreen then
        btn:SetClampedToScreen(true)
    end
    pcall(btn.RegisterForClicks, btn, "LeftButtonUp", "RightButtonUp")
    pcall(btn.RegisterForDrag, btn, "LeftButton")
    btn:EnableMouse(true)

    -- Gold disc and inner disc, circle-masked. The icon sits on ARTWORK,
    -- unmasked. If SetTexture fails, hide that layer and draw the 2x2
    -- color-texture grid instead (those parts also stay unmasked).
    local gold = btn:CreateTexture(nil, "BACKGROUND")
    gold:SetAllPoints()
    gold:SetColorTexture(DISC_GOLD[1], DISC_GOLD[2], DISC_GOLD[3], DISC_GOLD[4])
    ApplyCircleMask(btn, gold)

    local inner = btn:CreateTexture(nil, "BORDER")
    inner:SetPoint("TOPLEFT", 2, -2)
    inner:SetPoint("BOTTOMRIGHT", -2, 2)
    inner:SetColorTexture(DISC_INNER[1], DISC_INNER[2], DISC_INNER[3], DISC_INNER[4])
    ApplyCircleMask(btn, inner)

    ApplyIcon(btn)

    local hi = btn:CreateTexture(nil, "HIGHLIGHT")
    hi:SetAllPoints()
    hi:SetColorTexture(1, 0.85, 0.4, 0.22)
    ApplyCircleMask(btn, hi)

    btn:SetScript("OnEnter", function()
        if not dragging then
            ShowTip()
        end
    end)
    btn:SetScript("OnLeave", function()
        HideTip()
    end)
    btn:SetScript("OnClick", function(_, button)
        if dragged then
            dragged = false
            return
        end
        button = Plain(button)
        if button == "RightButton" then
            HideTip()
            if F.ToggleIconMenu then
                F.ToggleIconMenu()
            elseif F.ToggleSettings then
                F.ToggleSettings()
            end
            return
        end
        HideTip()
        if F.ToggleWindow then
            F.ToggleWindow()
        end
    end)
    btn:SetScript("OnDragStart", function(self)
        dragging = true
        dragged = false
        HideTip()
        self:SetScript("OnUpdate", OnDragUpdate)
    end)
    btn:SetScript("OnDragStop", function(self)
        StopDrag(self)
        Place()
    end)
    return btn
end

local function InLockdown()
    return F.InLockdown and F.InLockdown() or false
end

-- 0.6.4: put the secure button exactly over the icon, in UIParent units, and
-- show it only while the icon is visible and the setting is on. Out of combat
-- only (the secure button is protected); in combat it waits for combat end.
function F.PlaceMinimapSecure()
    if not secureBtn then
        return
    end
    F.MinimapWatchSync()
    if InLockdown() then
        -- SecureCombatEnd (PLAYER_REGEN_ENABLED) places it again.
        F.minimapSecureLater = true
        return
    end
    F.minimapSecureLater = nil
    local on = (not F.SecureMinimapOn) or F.SecureMinimapOn()
    local cx, cy = Num(btn, "GetCenter")
    local bs = Num(btn, "GetEffectiveScale")
    local us = Num(_G.UIParent, "GetEffectiveScale")
    local visible = btn ~= nil and Num(btn, "IsVisible") == true
    if not on or not visible or type(cx) ~= "number" or type(cy) ~= "number"
        or type(bs) ~= "number" or type(us) ~= "number" or us <= 0 then
        secureBtn:Hide()
        return
    end
    local k = bs / us
    secureBtn:ClearAllPoints()
    secureBtn:SetPoint("CENTER", _G.UIParent, "BOTTOMLEFT", cx * k, cy * k)
    secureBtn:SetSize(BUTTON_SIZE * k, BUTTON_SIZE * k)
    local lvl = Num(btn, "GetFrameLevel")
    if type(lvl) == "number" then
        secureBtn:SetFrameLevel(lvl + 2)
    end
    secureBtn:Show()
end

-- 0.6.5 (Claude's 0.6.4 review SF1 and N1). The secure button is placed by screen
-- position, so it must be placed again when the screen layout changes
-- (UI_SCALE_CHANGED, DISPLAY_SIZE_CHANGED: the icon follows the Minimap, the
-- button does not) and as each fight starts (PLAYER_REGEN_DISABLED fires just
-- before the lockdown, so the move is still allowed; if the lockdown is already
-- on, PlaceMinimapSecure defers to combat end). A drag released just before
-- combat leaves frfdrag set and the 0.2 s timer cannot clear it in combat, so it
-- is cleared here too, or the first in-combat left-click would be swallowed.
-- These three events live on their own small frame (not on the main event
-- frame, which is unregistered while the frames are off) and only exist while
-- the secure button does and the setting is on. Nothing is read; no unit data.
local WATCH_EVENTS = { "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_REGEN_DISABLED" }

local function ClearDragMark()
    -- 0.6.7 (Claude's 0.6.6 review, SF2): back to the 0.6.5 form. Releasing a drag
    -- does not fire OnClick, so a mark left set would swallow the first real
    -- in-combat left-click; clear it at combat start even if a drag is held.
    dragged = false
    if secureBtn and not InLockdown() and secureBtn:GetAttribute("frfdrag") then
        secureBtn:SetAttribute("frfdrag", nil)
    end
end

local function OnWatchEvent(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        ClearDragMark()
    end
    F.PlaceMinimapSecure()
    if event ~= "PLAYER_REGEN_DISABLED" and _G.C_Timer and type(_G.C_Timer.After) == "function" then
        -- The Minimap may settle a moment after the event.
        _G.C_Timer.After(0.5, function()
            F.PlaceMinimapSecure()
        end)
    end
end

-- Register the three events while the secure button exists and is wanted.
function F.MinimapWatchSync()
    local want = secureBtn ~= nil and ((not F.SecureMinimapOn) or F.SecureMinimapOn())
    if want and not watch and type(_G.CreateFrame) == "function" then
        watch = _G.CreateFrame("Frame", "ForeverRaidFramesMinimapWatch", _G.UIParent)
        watch:SetScript("OnEvent", OnWatchEvent)
        F.minimapWatch = watch
    end
    if not watch then
        return
    end
    for i = 1, #WATCH_EVENTS do
        if want then
            watch:RegisterEvent(WATCH_EVENTS[i])
        else
            watch:UnregisterEvent(WATCH_EVENTS[i])
        end
    end
end

-- 0.6.4: called from SecureToggle.lua (EnsureSecureToggles), out of combat.
-- snippet is the restricted _onclick body. Returns the button or nil.
function F.MakeMinimapSecure(snippet)
    if secureBtn then
        return secureBtn
    end
    if InLockdown() or not btn or type(snippet) ~= "string" then
        return nil
    end
    local ok, b = pcall(_G.CreateFrame, "Button", SECURE_NAME, _G.UIParent, "SecureHandlerClickTemplate")
    if not ok or not b then
        return nil
    end
    secureBtn = b
    b:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    b:SetFrameStrata("MEDIUM")
    b:EnableMouse(true)
    -- Up clicks only: SecureHandler_OnClick runs the snippet on every delivered
    -- click, so a down click would toggle twice.
    pcall(b.RegisterForClicks, b, "LeftButtonUp", "RightButtonUp")
    pcall(b.RegisterForDrag, b, "LeftButton")
    b:SetAttribute("_onclick", snippet)
    b:SetScript("OnEnter", function()
        if btn and btn.LockHighlight then
            pcall(btn.LockHighlight, btn)
        end
        if not dragging then
            ShowTip()
        end
    end)
    b:SetScript("OnLeave", function()
        if btn and btn.UnlockHighlight then
            pcall(btn.UnlockHighlight, btn)
        end
        HideTip()
    end)
    b:SetScript("OnDragStart", function(self)
        if InLockdown() or not btn then
            return
        end
        -- The release that ends this drag must not toggle (snippet reads it).
        self:SetAttribute("frfdrag", true)
        dragging = true
        dragged = false
        HideTip()
        btn:SetScript("OnUpdate", OnDragUpdate)
    end)
    b:SetScript("OnDragStop", function(self)
        StopDrag(btn)
        Place()
        local function clear()
            if not InLockdown() and self:GetAttribute("frfdrag") then
                self:SetAttribute("frfdrag", nil)
            end
            dragged = false
        end
        if _G.C_Timer and type(_G.C_Timer.After) == "function" then
            _G.C_Timer.After(0.2, clear)
        else
            clear()
        end
    end)
    -- After the secure snippet. Right-click: the icon menu. Left-click: the
    -- same read back / in-combat sync as the Raid toggle button.
    b:HookScript("PostClick", function(self, button)
        button = Plain(button)
        HideTip()
        if button == "RightButton" then
            if F.ToggleIconMenu then
                F.ToggleIconMenu()
            elseif F.ToggleSettings then
                F.ToggleSettings()
            end
            return
        end
        if button ~= "LeftButton" or dragged then
            return
        end
        F.secureClicked = true
        if InLockdown() then
            if F.SecureClickInCombat then
                F.SecureClickInCombat(self)
            end
            return
        end
        if F.SyncSecureToggles then
            F.SyncSecureToggles("click")
        end
    end)
    b:Hide()
    -- Follow the icon if something else shows or hides it.
    if btn.HookScript then
        pcall(btn.HookScript, btn, "OnShow", function() F.PlaceMinimapSecure() end)
        pcall(btn.HookScript, btn, "OnHide", function() F.PlaceMinimapSecure() end)
    end
    F.PlaceMinimapSecure()
    -- The icon's screen position may not be known until the first layout pass.
    if _G.C_Timer and type(_G.C_Timer.After) == "function" then
        _G.C_Timer.After(1, function()
            F.PlaceMinimapSecure()
        end)
    end
    return b
end

function F.MinimapSecureFrame()
    return secureBtn
end

local function Ensure()
    BuildTip()
    if not btn then
        BuildButton()
    end
    -- Hook the Minimap only while the addon is on (hooks cannot be removed).
    if btn and not (F.IsOn and not F.IsOn()) then
        HookMinimapSize()
    end
    if btn then
        btn:Show()
        Place()
    end
    return btn
end

F.EnsureMinimapButton = Ensure

function F.MinimapButtonFrame()
    return btn
end

function F.MinimapTipFrame()
    return tip
end
