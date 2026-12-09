-- ForeverRaidFrames 0.3.2 — standalone minimap-ring button (right-click: menu). No LibDBIcon.
-- Placement matches LibDBIcon / lesson 30: Minimap:GetWidth()/2 + 5
-- (and GetHeight()/2 + 5). Decorative backdrop / atlas sizes are ignored.
-- Circle-mask only the gold disc and inner disc. The bundled raid-group
-- glyph (and the drawn fallback) stay unmasked.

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
        "Left-click: show or hide the frames",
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

local function ShowTip()
    if not tip or dragging then
        return
    end
    LayoutTip()
    tip:ClearAllPoints()
    if btn then
        tip:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 8, -4)
    end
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
