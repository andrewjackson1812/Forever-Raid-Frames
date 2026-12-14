-- ForeverRaidFrames 0.4.0 — secure unit buttons, health, debuff icons, and the
-- "you can remove this" outline (0.2.0).
-- Buttons are SecureUnitButtonTemplate, created and re-pointed only out of combat.
-- Child textures and font strings are parented to our own buttons, never to
-- Blizzard action buttons (lesson 35).

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout
local MAX = (L and L.MAX_UNITS) or 40

local buttons = {}
-- 0.4.0 fix: defined below (used by the drag handlers above it).
local SavePlaceFraction
local SaveRootDrag
local SaveGroupDrag
local classHeaders = {}
local root, titleBar, titleText, optionsBtn, closeBtn, container

local function Plain(v)
    return F.Plain(v)
end

local function SetTextIfChanged(fs, text)
    if not fs then
        return
    end
    local nextText = text or ""
    if type(nextText) ~= "string" then
        return
    end
    local cur = fs.GetText and fs:GetText()
    if cur == nextText then
        return
    end
    fs:SetText(nextText)
end

local function EnsureRoot()
    if root then
        return root
    end
    root = CreateFrame("Frame", "ForeverRaidFramesWindow", UIParent)
    root:SetFrameStrata("MEDIUM")
    root:SetClampedToScreen(true)
    root:SetMovable(true)
    root:EnableMouse(true)
    -- Do not RegisterForDrag the whole window (lesson 31). Title bar only.

    titleBar = CreateFrame("Frame", "ForeverRaidFramesTitleBar", root)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        if F.InLockdown() then
            return
        end
        root._frfDragging = true
        root:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        root._frfDragging = false
        -- Lockdown already dropped the drag in StopFrameDrags. Do not call
        -- StopMovingOrSizing on a protected window once combat has started.
        if F.InLockdown() then
            return
        end
        if root.StopMovingOrSizing then
            root:StopMovingOrSizing()
        end
        SaveRootDrag()
    end)

    titleText = titleBar:CreateFontString(nil, "OVERLAY")
    titleText:SetFontObject(GameFontNormal)
    titleText:SetJustifyH("LEFT")
    titleText:SetWordWrap(false)
    SetTextIfChanged(titleText, "Raid frames")

    optionsBtn = CreateFrame("Button", "ForeverRaidFramesOptionsButton", titleBar)
    optionsBtn:EnableMouse(true)
    optionsBtn:SetScript("OnClick", function()
        if F.ToggleSettings then
            F.ToggleSettings()
        end
    end)
    local optText = optionsBtn:CreateFontString(nil, "OVERLAY")
    optText:SetFontObject(GameFontHighlightSmall)
    optText:SetPoint("CENTER")
    SetTextIfChanged(optText, "Options")
    optionsBtn._label = optText

    closeBtn = CreateFrame("Button", "ForeverRaidFramesCloseButton", titleBar)
    closeBtn:EnableMouse(true)
    closeBtn:SetScript("OnClick", function()
        if F.ToggleWindow then
            F.ToggleWindow(false)
        end
    end)
    local closeText = closeBtn:CreateFontString(nil, "OVERLAY")
    closeText:SetFontObject(GameFontHighlightSmall)
    closeText:SetPoint("CENTER")
    SetTextIfChanged(closeText, "Hide")
    closeBtn._label = closeText

    container = CreateFrame("Frame", "ForeverRaidFramesContainer", root)

    F.root = root
    F.titleBar = titleBar
    F.container = container
    return root
end

local function MakeDebuffIcon(button, index)
    local tex = button:CreateTexture(nil, "OVERLAY", nil)
    tex:SetDrawLayer("OVERLAY", 2)
    local border = button:CreateTexture(nil, "OVERLAY", nil)
    border:SetDrawLayer("OVERLAY", 1)
    border:SetColorTexture(0.8, 0, 0, 1)
    return { tex = tex, border = border, index = index }
end

-- 0.4.0: one maker for the main squares and the pinned frames' squares.
-- index: 1..40 for the main squares, "pin1".."pin10" for pinned frames.
local function MakeButton(i, parent, frameName)
    local btn = CreateFrame("Button", frameName or ("ForeverRaidFramesUnit" .. i), parent or container, "SecureUnitButtonTemplate")
    btn:RegisterForClicks("AnyUp")
    btn._index = i
    if not F.InLockdown() then
        btn:SetAttribute("*type1", "target")
        -- 0.4.0: Ctrl + right-click sets focus through the secure template's own
        -- "focus" action (works in combat; the addon never sets focus itself).
        btn:SetAttribute("ctrl-type2", "focus")
        btn:SetAttribute("unit", nil)
    end
    -- Do not set OnClick; the secure template handles targeting.
    -- Do not call TargetUnit from addon code.
    -- 0.3.0: Shift + right-click opens the per-player spell button picker.
    -- 0.4.0: a plain right-click opens our own menu (Pin to own frame, Set focus).
    -- A post-hook (HookScript) only: the secure click is untouched, a plain
    -- right-click has no secure action, and our windows open a frame later
    -- (MemberPick.lua, UnitMenu.lua).
    btn:HookScript("OnClick", function(self, mouseButton)
        if F.OnSquareClick then
            F.OnSquareClick(self, mouseButton)
        end
    end)

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.09, 0.11, 0.13, 1)
    btn.bg = bg

    local bar = CreateFrame("StatusBar", nil, btn)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    local barTex = bar:CreateTexture(nil, "ARTWORK")
    barTex:SetColorTexture(0.25, 0.75, 0.30, 1)
    if bar.SetStatusBarTexture then
        bar:SetStatusBarTexture(barTex)
    end
    bar.fill = barTex
    btn.healthBar = bar

    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(0.07, 0.08, 0.09, 1)
    btn.healthBarBg = barBg

    local nameFS = btn:CreateFontString(nil, "OVERLAY")
    nameFS:SetFontObject(GameFontHighlightSmall)
    nameFS:SetJustifyH("LEFT")
    nameFS:SetWordWrap(false)
    btn.nameText = nameFS

    local pctFS = btn:CreateFontString(nil, "OVERLAY")
    pctFS:SetFontObject(GameFontHighlightSmall)
    pctFS:SetJustifyH("RIGHT")
    pctFS:SetWordWrap(false)
    btn.pctText = pctFS

    btn.debuffs = {}
    for d = 1, 4 do
        btn.debuffs[d] = MakeDebuffIcon(btn, d)
    end

    -- 0.2.0: outline shown when the player has a debuff you can remove.
    btn.cureEdges = {}
    for e = 1, 4 do
        local t = btn:CreateTexture(nil, "OVERLAY")
        t:SetDrawLayer("OVERLAY", 3)
        t:Hide()
        btn.cureEdges[e] = t
    end
    local ce = btn.cureEdges
    ce[1]:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    ce[1]:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    ce[1]:SetHeight(2)
    ce[2]:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    ce[2]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    ce[2]:SetHeight(2)
    ce[3]:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    ce[3]:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    ce[3]:SetWidth(2)
    ce[4]:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    ce[4]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    ce[4]:SetWidth(2)

    -- 0.6.15: range mark (player within 8 yards), our own texture on our own
    -- square, made here out of combat; Range.lua only shows or hides it.
    local rangeMark = btn:CreateTexture(nil, "OVERLAY")
    rangeMark:SetDrawLayer("OVERLAY", 6)
    rangeMark:SetSize(7, 7)
    rangeMark:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    rangeMark:SetColorTexture(1.00, 0.55, 0.10, 1)
    rangeMark:Hide()
    btn.rangeMark = rangeMark

    local classBar = btn:CreateTexture(nil, "ARTWORK")
    classBar:SetColorTexture(0.60, 0.63, 0.66, 1)
    classBar:Hide()
    btn.classBar = classBar

    btn:SetScript("OnEnter", function(self)
        local unit = self._unit
        if not unit or not F.ShowOwnTip then
            return
        end
        local name, nTag = Plain(UnitName(unit))
        if nTag == "ok" and type(name) == "string" then
            local lines = {
                name,
                { "Right-click: pin, focus", 0.6, 0.75, 1 },
                { "Ctrl + right-click: set focus", 0.6, 0.75, 1 },
            }
            if F.stripShown then
                lines[#lines + 1] = { "Shift + right-click: choose spell buttons", 0.6, 0.75, 1 }
            end
            F.ShowOwnTip(self, lines)
        end
    end)
    btn:SetScript("OnLeave", function()
        if F.HideOwnTip then
            F.HideOwnTip()
        end
    end)

    return btn
end
F.MakeUnitButton = MakeButton

function F.BuildFrames()
    if F.InLockdown() then
        F.pendingSecure = true
        F.Log("lockdown", "queued build")
        return
    end
    EnsureRoot()
    if F.built then
        return
    end
    for i = 1, MAX do
        buttons[i] = MakeButton(i)
        buttons[i]:Hide()
    end
    F.buttons = buttons
    F.built = true
    F.Log("build", tostring(MAX) .. " buttons")
end

local function HealthColor(pct)
    if type(pct) ~= "number" then
        return 0.25, 0.75, 0.30
    end
    if pct <= 25 then
        return 0.85, 0.20, 0.15
    end
    if pct <= 60 then
        return 0.90, 0.70, 0.15
    end
    return 0.25, 0.75, 0.30
end

local function DispelColor(dispelName)
    local colors = L and L.DISPEL_COLORS
    local key = dispelName
    if type(key) ~= "string" or not (colors and colors[key]) then
        key = "None"
    end
    local c = colors and colors[key]
    if not c then
        return 0.80, 0.00, 0.00
    end
    return c[1], c[2], c[3]
end

local function IsDispellable(dispelName)
    local t = L and L.DISPELLABLE
    return type(dispelName) == "string" and t and t[dispelName] == true
end

local function SetBarValue(bar, health, maxH)
    if not bar then
        return
    end
    -- StatusBar SetMinMaxValues / SetValue accept secret BarValue arguments.
    if maxH ~= nil then
        bar:SetMinMaxValues(0, maxH)
    else
        bar:SetMinMaxValues(0, 1)
    end
    if health ~= nil then
        bar:SetValue(health)
    else
        bar:SetValue(0)
    end
end

local function LayoutButtonChildren(btn, frameSize, order, classFile)
    local inner = L.CellInner(frameSize)
    local m = L.Metrics(frameSize)
    local barW = 0
    if L.NormalizeOrder(order) == "class" and btn.classBar then
        barW = m.classBarW or 2
        btn.classBar:ClearAllPoints()
        btn.classBar:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        btn.classBar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
        btn.classBar:SetWidth(barW)
        local c = L.ClassColor(classFile)
        btn.classBar:SetColorTexture(c[1], c[2], c[3], 1)
        btn.classBar:Show()
    elseif btn.classBar then
        btn.classBar:Hide()
    end
    local nameX = inner.name.x + barW
    btn.nameText:ClearAllPoints()
    btn.nameText:SetPoint("TOPLEFT", btn, "TOPLEFT", nameX, -inner.name.y)
    btn.nameText:SetPoint("RIGHT", btn, "RIGHT", -inner.innerPad - 28, 0)
    btn.nameText:SetHeight(inner.name.h)
    btn.pctText:ClearAllPoints()
    btn.pctText:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -inner.innerPad, -inner.name.y)
    btn.pctText:SetHeight(inner.name.h)
    btn.healthBar:ClearAllPoints()
    btn.healthBar:SetPoint("TOPLEFT", btn, "TOPLEFT", inner.bar.x + barW, -inner.bar.y)
    btn.healthBar:SetSize(inner.bar.w - barW, inner.bar.h)
    for d = 1, 4 do
        local icon = btn.debuffs[d]
        local x = inner.innerPad + (d - 1) * (inner.iconS + inner.iconGap)
        icon.border:ClearAllPoints()
        icon.border:SetPoint("TOPLEFT", btn, "TOPLEFT", x, -inner.iconY)
        icon.border:SetSize(inner.iconS, inner.iconS)
        icon.tex:ClearAllPoints()
        icon.tex:SetPoint("TOPLEFT", icon.border, "TOPLEFT", 1, -1)
        icon.tex:SetPoint("BOTTOMRIGHT", icon.border, "BOTTOMRIGHT", -1, 1)
        if d > m.iconMax then
            icon.border:Hide()
            icon.tex:Hide()
        end
    end
end

local function SetCureOutline(btn, dispelName)
    local edges = btn.cureEdges
    if not edges then
        return
    end
    if not dispelName then
        for e = 1, 4 do
            edges[e]:Hide()
        end
        return
    end
    local r, g, b = DispelColor(dispelName)
    for e = 1, 4 do
        edges[e]:SetColorTexture(r, g, b, 1)
        edges[e]:Show()
    end
end
F.SetCureOutline = SetCureOutline

local function HideDebuffs(btn)
    for d = 1, 4 do
        btn.debuffs[d].tex:Hide()
        btn.debuffs[d].border:Hide()
    end
    SetCureOutline(btn, nil)
end

-- Aura access (0.1.6, lesson 37). Forever marks some auras secret (combat,
-- encounters, and spells flagged always-secret). For a tainted (addon) caller,
-- C_UnitAuras.GetDebuffDataByIndex on a secret index does not return a secret:
-- it raises "Auras cannot be accessed when secret while tainted"
-- (RequiresUnitAuraAccess, FailureMode Error). So ask C_Secrets first and never
-- query a secret index. The pcall is only a backstop: one failure stops every
-- aura read until combat ends or the next loading screen.
local AURA_SCAN_MAX = 16
local HARMFUL = "HARMFUL"
F.auraBlocked = false
F.auraErrors = 0
F.auraSecretSkips = 0

local function AuraIndexSecret(unit, index, filter)
    local S = _G.C_Secrets
    local fn = S and S.ShouldUnitAuraIndexBeSecret
    if type(fn) ~= "function" then
        return nil
    end
    local ok, isSecret = pcall(fn, unit, index, filter or HARMFUL)
    if not ok then
        return true
    end
    local v, tag = Plain(isSecret)
    if tag ~= "ok" then
        return true
    end
    return v == true
end

function F.ClearAuraBlock()
    F.auraBlocked = false
end

-- 0.2.0: the same rule for the player's own buffs (proc alerts).
-- Returns "ok", aura | "secret" | "end" | "error" | "blocked".
function F.ReadPlayerBuff(index)
    if F.auraBlocked then
        return "blocked"
    end
    if not C_UnitAuras or not C_UnitAuras.GetBuffDataByIndex then
        return "end"
    end
    local secret = AuraIndexSecret("player", index, "HELPFUL")
    if secret == true then
        F.auraSecretSkips = F.auraSecretSkips + 1
        return "secret"
    end
    local ok, aura = pcall(C_UnitAuras.GetBuffDataByIndex, "player", index)
    if not ok then
        F.auraErrors = F.auraErrors + 1
        F.auraBlocked = true
        F.Log("aura_error", "buff index " .. tostring(index) .. " blocked until combat ends")
        return "error"
    end
    if aura == nil then
        return "end"
    end
    local _, auraTag = Plain(aura)
    if auraTag == "secret" then
        F.auraSecretSkips = F.auraSecretSkips + 1
        return "secret"
    end
    return "ok", aura
end

local function ReadDebuff(unit, index)
    local secret = AuraIndexSecret(unit, index, HARMFUL)
    if secret == true then
        F.auraSecretSkips = F.auraSecretSkips + 1
        return "secret"
    end
    local ok, aura = pcall(C_UnitAuras.GetDebuffDataByIndex, unit, index)
    if not ok then
        F.auraErrors = F.auraErrors + 1
        F.auraBlocked = true
        F.Log("aura_error", "index " .. tostring(index) .. " blocked until combat ends")
        return "error"
    end
    if aura == nil then
        return "end"
    end
    local _, auraTag = Plain(aura)
    if auraTag == "secret" then
        F.auraSecretSkips = F.auraSecretSkips + 1
        return "secret"
    end
    return "ok", aura
end

local function ScanDebuffs(btn, unit)
    HideDebuffs(btn)
    if F.IsOn and not F.IsOn() then
        return nil
    end
    if F.auraBlocked then
        return nil
    end
    if not unit or not C_UnitAuras or not C_UnitAuras.GetDebuffDataByIndex then
        return nil
    end
    local only = F.db and F.db.onlyDispellable
    local m = L.Metrics(F.db and F.db.frameSize)
    local shown = 0
    local cure = nil
    for i = 1, AURA_SCAN_MAX do
        -- Keep reading past the shown icons only until a removable debuff is found.
        if shown >= m.iconMax and cure then
            break
        end
        local state, aura = ReadDebuff(unit, i)
        if state == "end" or state == "error" then
            break
        end
        if state == "ok" then
            local dispel, dTag = Plain(aura.dispelName)
            local icon, iTag = Plain(aura.icon)
            if not cure and dTag == "ok" and F.CanCure and F.CanCure(dispel) then
                cure = dispel
            end
            local skip = only and not IsDispellable((dTag == "ok") and dispel or nil)
            if shown >= m.iconMax then
                skip = true
            end
            if not skip then
                shown = shown + 1
                local slot = btn.debuffs[shown]
                local r, g, b = DispelColor((dTag == "ok") and dispel or nil)
                slot.border:SetColorTexture(r, g, b, 1)
                slot.border:Show()
                if iTag == "ok" and (type(icon) == "string" or type(icon) == "number") then
                    slot.tex:SetTexture(icon)
                    slot.tex:Show()
                else
                    slot.tex:SetColorTexture(r, g, b, 0.35)
                    slot.tex:Show()
                end
            end
        end
        -- state == "secret": skip this index, keep reading the plain ones.
    end
    SetCureOutline(btn, cure)
    return cure
end

-- 0.3.0: the removable debuff type (nil = none) also drives which spell
-- buttons show on this player's frame (SpellBar.lua).
local function UpdateDebuffs(btn, unit)
    local cure = ScanDebuffs(btn, unit)
    if F.SetMemberCure and btn._index then
        F.SetMemberCure(btn._index, cure)
    end
end

local function UnitCall(fn, unit)
    if type(fn) ~= "function" then
        return nil
    end
    return fn(unit)
end

local function SetPinCatcher(btn, on)
    local catcher = btn and btn._catcher
    if not catcher then
        return
    end
    if on then
        if catcher.SetFrameLevel and btn.GetFrameLevel then
            local lvl = btn:GetFrameLevel()
            if type(lvl) == "number" then
                catcher:SetFrameLevel(lvl + 40)
            end
        end
        catcher:Show()
    else
        catcher:Hide()
    end
end
F.SetPinCatcher = SetPinCatcher

local function FittedName(name)
    if type(name) ~= "string" then
        return ""
    end
    local bar = 0
    if L.NormalizeOrder(F.db and F.db.order) == "class" then
        local m = L.Metrics(F.db and F.db.frameSize)
        bar = m.classBarW or 0
    end
    local width, fontPx = L.NameBudget(F.db and F.db.frameSize, bar)
    return L.FitName(name, width, fontPx)
end

-- withDebuffs: false skips the aura scan (health ticks). Nil and true scan.
local function UpdateOne(btn, withDebuffs)
    local unit = btn._unit
    if not unit then
        SetTextIfChanged(btn.nameText, "")
        SetTextIfChanged(btn.pctText, "")
        SetBarValue(btn.healthBar, 0, 1)
        HideDebuffs(btn)
        if F.SetMemberCure and btn._index then
            F.SetMemberCure(btn._index, nil)
        end
        return
    end
    local name, nTag = Plain(UnitName(unit))
    if nTag == "secret" then
        F.Log("secret", "UnitName " .. tostring(unit))
        SetTextIfChanged(btn.nameText, "")
    elseif nTag == "ok" and type(name) == "string" then
        SetTextIfChanged(btn.nameText, FittedName(name))
    else
        SetTextIfChanged(btn.nameText, "")
    end
    -- 0.4.0: a pinned frame belongs to one player. If its unit now holds someone
    -- else (the group changed in combat), gray it out and keep its name until
    -- combat ends and the pinned frame is pointed at the right unit again.
    -- 0.6.10: a plain name or a plain GUID that does not match the pin blocks
    -- clicks with an insecure overlay. The secure unit attribute stays put.
    if btn._pinName then
        local known = (nTag == "ok" and type(name) == "string" and name ~= "") and name or nil
        local guid, gTag = Plain(UnitCall(UnitGUID, unit))
        local nameMismatch = (known ~= nil and known ~= btn._pinName)
        local guidMismatch = (type(btn._pinGUID) == "string" and gTag == "ok" and type(guid) == "string" and guid ~= "" and guid ~= btn._pinGUID)
        local nameMatch = (known ~= nil and known == btn._pinName)
        local guidMatch = (type(btn._pinGUID) == "string" and gTag == "ok" and type(guid) == "string" and guid == btn._pinGUID)
        if nameMismatch or guidMismatch then
            if not btn._stale then
                btn._stale = true
                F.Log("pin", "unit changed in combat: " .. tostring(btn._pinName))
                F.pendingSecure = true
            end
        elseif nameMatch or guidMatch then
            btn._stale = nil
        end
        if F.SetBarStale then
            F.SetBarStale(btn._index, btn._stale)
        end
        SetPinCatcher(btn, btn._stale == true)
        if btn._stale then
            SetTextIfChanged(btn.nameText, FittedName(btn._pinName))
            SetTextIfChanged(btn.pctText, "After combat")
            SetBarValue(btn.healthBar, 0, 1)
            HideDebuffs(btn)
            if F.SetMemberCure then
                F.SetMemberCure(btn._index, nil)
            end
            return
        end
    end
    -- 0.3.0: the player's saved button choice follows the name.
    if not btn._pinName then
        local known = (nTag == "ok" and type(name) == "string" and name ~= "") and name or nil
        if btn._name ~= known then
            btn._name = known
            if F.SetMemberName and btn._index then
                F.SetMemberName(btn._index, known)
            end
        end
    end

    local connected = true
    if UnitIsConnected then
        local c, cTag = Plain(UnitIsConnected(unit))
        if cTag == "ok" then
            connected = c and true or false
        end
    end
    local dead = false
    if UnitIsDead then
        local d, dTag = Plain(UnitIsDead(unit))
        if dTag == "ok" then
            dead = d and true or false
        end
    end
    if (not dead) and UnitIsGhost then
        local g, gTag = Plain(UnitIsGhost(unit))
        if gTag == "ok" and g then
            dead = true
        end
    end

    -- Pass health values through to the status bar even when secret.
    -- Call, then Plain. Never truth-test the raw return (or / ==).
    local health = UnitCall(UnitHealth, unit)
    local maxH = UnitCall(UnitHealthMax, unit)
    local healthPlain, hTag = Plain(health)
    local maxPlain, mTag = Plain(maxH)
    if hTag == "nil" then
        health, healthPlain, hTag = 0, 0, "ok"
    end
    if mTag == "nil" then
        maxH, maxPlain, mTag = 1, 1, "ok"
    end
    if hTag == "secret" or mTag == "secret" then
        F.Log("secret", "health " .. tostring(unit))
        local barH = healthPlain
        local barM = maxPlain
        if hTag == "secret" then
            barH = health
        end
        if mTag == "secret" then
            barM = maxH
        end
        SetBarValue(btn.healthBar, barH, barM)
    else
        SetBarValue(btn.healthBar, healthPlain, maxPlain)
    end

    if not connected then
        SetTextIfChanged(btn.pctText, "Offline")
        if btn.healthBar.fill and btn.healthBar.fill.SetColorTexture then
            btn.healthBar.fill:SetColorTexture(0.27, 0.29, 0.31, 1)
        end
    elseif dead then
        SetTextIfChanged(btn.pctText, "Dead")
        if btn.healthBar.fill and btn.healthBar.fill.SetColorTexture then
            btn.healthBar.fill:SetColorTexture(0.35, 0.35, 0.36, 1)
        end
        local deadMax = 1
        if mTag == "secret" then
            deadMax = maxH
        elseif mTag == "ok" and type(maxPlain) == "number" then
            deadMax = maxPlain
        end
        SetBarValue(btn.healthBar, 0, deadMax)
    else
        local mode = (F.db and F.db.healthText == "deficit") and "deficit" or "percent"
        local pct, pTag = Plain(UnitCall(UnitHealthPercent, unit))
        if mode == "deficit" and type(UnitHealthMissing) == "function" then
            local miss, missTag = Plain(UnitCall(UnitHealthMissing, unit))
            if missTag == "ok" and type(miss) == "number" then
                if miss > 0 then
                    SetTextIfChanged(btn.pctText, "-" .. tostring(math.floor(miss + 0.5)))
                else
                    SetTextIfChanged(btn.pctText, "")
                end
            else
                if missTag == "secret" then
                    F.Log("secret", "UnitHealthMissing " .. tostring(unit))
                end
                SetTextIfChanged(btn.pctText, "")
            end
        else
            if pTag == "ok" and type(pct) == "number" then
                SetTextIfChanged(btn.pctText, tostring(math.ceil(pct)) .. "%")
                local r, g, b = HealthColor(pct)
                if btn.healthBar.fill and btn.healthBar.fill.SetColorTexture then
                    btn.healthBar.fill:SetColorTexture(r, g, b, 1)
                end
            else
                if pTag == "secret" then
                    F.Log("secret", "UnitHealthPercent " .. tostring(unit))
                end
                SetTextIfChanged(btn.pctText, "")
            end
        end
        if pTag == "ok" and type(pct) == "number" and mode == "deficit" then
            local r, g, b = HealthColor(pct)
            if btn.healthBar.fill and btn.healthBar.fill.SetColorTexture then
                btn.healthBar.fill:SetColorTexture(r, g, b, 1)
            end
        end
    end

    if withDebuffs ~= false then
        UpdateDebuffs(btn, unit)
    end
end
F.UpdateUnitButton = UpdateOne
F.SetUnitButtonText = SetTextIfChanged
F.SetUnitButtonBar = SetBarValue
F.HideUnitButtonDebuffs = HideDebuffs
F.LayoutUnitButtonChildren = LayoutButtonChildren

function F.UpdateUnit(unit, mode)
    if not F.IsOn() then
        return
    end
    local u, uTag = Plain(unit)
    if uTag ~= "ok" or type(u) ~= "string" then
        return
    end
    local debuffs = mode ~= "health"
    -- 0.4.0: no early return. A pinned player's unit is on a main square and
    -- on that player's pinned frame.
    -- 0.5.0: Pinned only: hidden main squares do no work (no health or aura reads).
    if not (F.PinnedOnly and F.PinnedOnly()) then
        for i = 1, #buttons do
            local btn = buttons[i]
            if btn and btn._unit == u then
                UpdateOne(btn, debuffs)
            end
        end
    end
    if F.UpdatePinUnit then
        F.UpdatePinUnit(u, debuffs)
    end
end

function F.UpdateDisplays()
    if not F.IsOn() then
        return
    end
    if not (F.PinnedOnly and F.PinnedOnly()) then
        for i = 1, #buttons do
            if buttons[i] then
                UpdateOne(buttons[i])
            end
        end
    end
    if F.UpdatePins then
        F.UpdatePins()
    end
end

-- 0.2.0 split groups: one small movable window per column (raid group, or class
-- block in By class). Group windows are children of the main window, so hiding
-- the main window (off) hides them too; each is anchored to UIParent where you
-- drag it. They hold secure buttons, so they move and resize only out of combat.
local groupWins = {}
F.groupWins = groupWins

-- PLAYER_REGEN_DISABLED, while a drag is still allowed to stop. Matches
-- Pins.lua StopPinDrags: do not call StopMovingOrSizing once lockdown is on.
-- The place is saved the same way a mouse-up would, so the window does not
-- jump back when combat ends.
function F.StopFrameDrags()
    if root and root._frfDragging then
        root._frfDragging = false
        if not F.InLockdown() then
            if root.StopMovingOrSizing then
                root:StopMovingOrSizing()
            end
            if SaveRootDrag then
                SaveRootDrag()
            end
        end
    end
    for _, gw in pairs(groupWins) do
        if gw._frfDragging then
            gw._frfDragging = false
            if not F.InLockdown() then
                if gw.StopMovingOrSizing then
                    gw:StopMovingOrSizing()
                end
                if SaveGroupDrag then
                    SaveGroupDrag(gw)
                end
            end
        end
    end
end

local function GroupKey(mode, order, col, classFile)
    if order == "class" then
        return "c:" .. tostring(classFile or "UNKNOWN")
    end
    if mode == "raid" then
        return "g" .. tostring(col)
    end
    return "party"
end

local function GroupLabel(mode, order, col, classFile)
    if order == "class" then
        return (L.CLASS_LABELS and L.CLASS_LABELS[classFile or "UNKNOWN"]) or tostring(classFile)
    end
    if mode == "raid" then
        return "Group " .. tostring(col)
    end
    return "Party"
end

local function EnsureGroupWindow(col)
    local gw = groupWins[col]
    if gw then
        return gw
    end
    gw = CreateFrame("Frame", "ForeverRaidFramesGroup" .. col, root)
    gw:SetFrameStrata("MEDIUM")
    gw:SetClampedToScreen(true)
    gw:SetMovable(true)
    local bg = gw:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.08, 0.09, 0.12, 0.85)
    gw.bg = bg
    local handle = CreateFrame("Frame", "ForeverRaidFramesGroupHandle" .. col, gw)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    local hbg = handle:CreateTexture(nil, "ARTWORK")
    hbg:SetAllPoints()
    hbg:SetColorTexture(0.16, 0.19, 0.24, 1)
    handle.bg = hbg
    local label = handle:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(GameFontHighlightSmall)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    label:SetPoint("LEFT", handle, "LEFT", 4, 0)
    handle.label = label
    handle:SetScript("OnDragStart", function()
        if F.InLockdown() then
            return
        end
        gw._frfDragging = true
        gw:StartMoving()
    end)
    handle:SetScript("OnDragStop", function()
        gw._frfDragging = false
        if F.InLockdown() then
            return
        end
        if gw.StopMovingOrSizing then
            gw:StopMovingOrSizing()
        end
        SaveGroupDrag(gw)
    end)
    gw.handle = handle
    groupWins[col] = gw
    return gw
end

-- 0.4.0 fix (lesson 81): saved places of the main window and the split group
-- windows as a screen fraction, the same unit as the pinned frames: the
-- window's top-left corner as a share of the screen (UIParent), from the
-- bottom-left. entry.fx/fy hold it. Windows with no fraction yet (an old save
-- whose frame point is not TOPLEFT) are placed the old way once, then the
-- fraction is read from where the window really is, so nothing jumps.
local function ScreenMetrics()
    local W = UIParent.GetWidth and Plain(UIParent:GetWidth())
    local H = UIParent.GetHeight and Plain(UIParent:GetHeight())
    local pe = UIParent.GetEffectiveScale and Plain(UIParent:GetEffectiveScale())
    return W, H, pe
end

local function FrameEff(f)
    local e, eTag = Plain(f.GetEffectiveScale and f:GetEffectiveScale())
    if eTag ~= "ok" or type(e) ~= "number" or e <= 0 then
        return nil
    end
    return e
end

local function FrameTopLeftFractions(f)
    local left, lTag = Plain(f.GetLeft and f:GetLeft())
    local top, tTag = Plain(f.GetTop and f:GetTop())
    local e = FrameEff(f)
    if lTag == "ok" and tTag == "ok" and type(left) == "number" and type(top) == "number" and e then
        local W, H, pe = ScreenMetrics()
        return L.PinFractions(left, top, e, W, H, pe)
    end
    -- No GetLeft/GetTop (not laid out yet): work it out from the anchor instead.
    if not f.GetPoint then
        return nil
    end
    local point, relTo, relPoint, x, y = f:GetPoint(1)
    local p, pTag = Plain(point)
    local rp, rpTag = Plain(relPoint)
    local px, xTag = Plain(x)
    local py, yTag = Plain(y)
    if pTag ~= "ok" or rpTag ~= "ok" or xTag ~= "ok" or yTag ~= "ok" or relTo ~= UIParent then
        return nil
    end
    local fw = Plain(f.GetWidth and f:GetWidth())
    local fh = Plain(f.GetHeight and f:GetHeight())
    local W, H, pe = ScreenMetrics()
    return L.LegacyTopLeftFractions(p, rp, px, py, fw, fh, W, H, pe, e)
end

SavePlaceFraction = function(f, entry)
    local fx, fy = FrameTopLeftFractions(f)
    if fx then
        entry.fx, entry.fy = fx, fy
        F.Log("place", string.format("fraction %.4f %.4f", fx, fy))
    else
        entry.fx, entry.fy = nil, nil
    end
end

-- Where a drag let go. Shared by mouse-up and by combat cancelling the drag.
SaveRootDrag = function()
    if not root or not F.db or not root.GetPoint then
        return
    end
    local point, _, relPoint, x, y = root:GetPoint(1)
    local p, pTag = Plain(point)
    local rp, rpTag = Plain(relPoint)
    local px, xTag = Plain(x)
    local py, yTag = Plain(y)
    if pTag == "ok" and rpTag == "ok" and xTag == "ok" and yTag == "ok" then
        F.db.point = p
        F.db.relPoint = rp
        F.db.x = px
        F.db.y = py
        F.db.mainPos = {}
        SavePlaceFraction(root, F.db.mainPos)
        F.Save()
    end
end

SaveGroupDrag = function(gw)
    if not gw or not gw._key or not gw.GetPoint or not F.db then
        return
    end
    local point, _, relPoint, x, y = gw:GetPoint(1)
    local p, pTag = Plain(point)
    local rp, rpTag = Plain(relPoint)
    local px, xTag = Plain(x)
    local py, yTag = Plain(y)
    if pTag == "ok" and rpTag == "ok" and xTag == "ok" and yTag == "ok"
        and type(px) == "number" and type(py) == "number" then
        F.db.groupPos = F.db.groupPos or {}
        local entry = { point = p, relPoint = rp, x = px, y = py }
        F.db.groupPos[gw._key] = entry
        SavePlaceFraction(gw, entry)
        F.Save()
        F.Log("group", "moved " .. gw._key)
    end
end

-- Out of combat. entry: table holding fx/fy (may be empty).
local function PlaceSaved(f, entry, point, relPoint, x, y)
    if not (entry.fx and entry.fy) then
        -- Old-style place: put it where 0.3.2 put it, then remember that spot.
        f:ClearAllPoints()
        f:SetPoint(point, UIParent, relPoint, x, y)
        SavePlaceFraction(f, entry)
        if entry.fx then
            F.Save()
        end
    end
    if entry.fx and entry.fy then
        local W, H, pe = ScreenMetrics()
        local e = Plain(f.GetEffectiveScale and f:GetEffectiveScale())
        local ox, oy = L.PinOffsets(entry.fx, entry.fy, W, H, pe, e)
        if ox then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", ox, oy)
            return
        end
    end
    f:ClearAllPoints()
    f:SetPoint(point, UIParent, relPoint, x, y)
end

-- After a UI scale or screen change: same spot on screen.
function F.PlaceMainAndGroups()
    if F.InLockdown() then
        -- Secure children: move the windows when combat ends (ApplySecure).
        F.pendingSecure = true
        return
    end
    if not root then
        return
    end
    local db = F.db
    if not db then
        return
    end
    db.mainPos = (type(db.mainPos) == "table") and db.mainPos or {}
    root:ClearAllPoints()
    PlaceSaved(root, db.mainPos, db.point or "TOPLEFT", db.relPoint or "TOPLEFT", db.x or 20, db.y or -200)
    for _, gw in pairs(groupWins) do
        local saved = gw._key and db.groupPos and db.groupPos[gw._key]
        if type(saved) == "table" and gw:IsShown() then
            gw:ClearAllPoints()
            PlaceSaved(gw, saved, saved.point, saved.relPoint, saved.x, saved.y)
        end
    end
end

-- Out of combat only (called from LayoutFrames).
local function PlaceGroupWindow(col, key, label, rows, size, order, strip, classFile)
    local gw = EnsureGroupWindow(col)
    local db = F.db
    local w, h = L.GroupWindowSize(size, rows, strip)
    gw._key = key
    gw:ClearAllPoints()
    local saved = db.groupPos and db.groupPos[key]
    gw:SetSize(w, h)
    if type(saved) == "table" then
        PlaceSaved(gw, saved, saved.point, saved.relPoint, saved.x, saved.y)
    else
        -- First time: where this column sat in the joined window.
        local bx, by = 20, -200
        if db.point == "TOPLEFT" and db.relPoint == "TOPLEFT" and type(db.x) == "number" and type(db.y) == "number" then
            bx, by = db.x, db.y
        end
        -- 0.4.0 fix: the main window's place as a screen fraction, turned back
        -- into TOPLEFT offsets for this group window (same scale as the main one).
        local mp = db.mainPos
        if type(mp) == "table" and mp.fx and mp.fy then
            local W, H, pe = ScreenMetrics()
            local e = Plain(gw.GetEffectiveScale and gw:GetEffectiveScale())
            local ox, oy = L.PinOffsets(mp.fx, mp.fy, W, H, pe, e)
            if ox and H and pe and e and e > 0 then
                bx, by = ox, oy - H * pe / e
            end
        end
        local m = L.Metrics(size)
        local cell = L.CellRect(size, col, 1, "raid", strip)
        gw:SetPoint("TOPLEFT", UIParent, "TOPLEFT", bx + cell.x - L.GROUP_PAD, by - (m.titleH + 4))
    end
    local hr = L.GroupHandleRect(size, rows, strip)
    gw.handle:ClearAllPoints()
    gw.handle:SetPoint("TOPLEFT", gw, "TOPLEFT", hr.x, -hr.y)
    gw.handle:SetSize(hr.w, hr.h)
    SetTextIfChanged(gw.handle.label, label)
    if order == "class" then
        local c = L.ClassColor(classFile)
        gw.handle.bg:SetColorTexture(c[1], c[2], c[3], 0.90)
        local tr, tg, tb = L.ClassHeaderTextColor(classFile)
        gw.handle.label:SetTextColor(tr, tg, tb, 1)
    else
        gw.handle.bg:SetColorTexture(0.16, 0.19, 0.24, 1)
        gw.handle.label:SetTextColor(0.92, 0.92, 0.88, 1)
    end
    gw:Show()
    -- 0.5.0 review: "this group has a place in the split layout", kept apart from
    -- the shown flag (a secure hide clears that one; SecureToggle reads this).
    gw.frfLaid = true
    return gw
end

local function HideGroupWindowsFrom(usedCols)
    for col, gw in pairs(groupWins) do
        if not usedCols[col] then
            gw:Hide()
            gw.frfLaid = false
        end
    end
end

-- Forget every saved group place (they go back next to the main bar).
function F.ResetGroupPositions()
    if F.db then
        F.db.groupPos = {}
        F.Save()
    end
    if F.ApplySecure then
        F.ApplySecure()
    end
end

function F.LayoutFrames()
    if F.InLockdown() then
        F.pendingSecure = true
        F.Log("lockdown", "queued layout")
        return
    end
    EnsureRoot()
    F.BuildFrames()
    local db = F.db or F.InitDB()
    local size = L.NormalizeSize(db.frameSize)
    local order = L.NormalizeOrder(db.order)
    local mode, units = F.CollectUnits()
    local placed = L.PlaceUnits(mode, units, order)
    local visibleCols, visibleRows = L.UsedExtent(placed)
    if F.RefreshSpells then
        F.RefreshSpells()
    end
    local strip = (F.SpellBarWanted and F.SpellBarWanted() and F.resolvedSlots ~= nil) and true or false
    F.stripShown = strip
    local split = db.split == true
    F.splitShown = split
    local w, h = L.WindowSize(size, mode, visibleRows, visibleCols, order, strip)
    if split then
        -- The main window shrinks to its title bar (title, Options, Hide).
        w, h = L.MinWindowWidth(size), L.Metrics(size).titleH
    end
    root:SetSize(w, h)
    root:ClearAllPoints()
    db.mainPos = (type(db.mainPos) == "table") and db.mainPos or {}
    PlaceSaved(root, db.mainPos, db.point or "TOPLEFT", db.relPoint or "TOPLEFT", db.x or 20, db.y or -200)

    local title = L.TitleBar(size, w)
    titleBar:ClearAllPoints()
    titleBar:SetPoint("TOPLEFT", root, "TOPLEFT", title.bar.x, -title.bar.y)
    titleBar:SetSize(title.bar.w, title.bar.h)
    titleText:ClearAllPoints()
    titleText:SetPoint("LEFT", titleBar, "LEFT", title.title.x, 0)
    titleText:SetSize(title.title.w, title.title.h)
    SetTextIfChanged(titleText, (mode == "raid") and "Raid frames" or "Party frames")
    optionsBtn:ClearAllPoints()
    optionsBtn:SetPoint("TOPLEFT", root, "TOPLEFT", title.options.x, -title.options.y)
    optionsBtn:SetSize(title.options.w, title.options.h)
    closeBtn:ClearAllPoints()
    closeBtn:SetPoint("TOPLEFT", root, "TOPLEFT", title.close.x, -title.close.y)
    closeBtn:SetSize(title.close.w, title.close.h)

    container:ClearAllPoints()
    container:SetAllPoints(root)

    -- Class headers are ordinary textures on our window, created and placed only out of combat.
    local headerCount = 0
    if order == "class" and not split then
        headerCount = visibleCols
        for c = 1, headerCount do
            local hdr = classHeaders[c]
            if not hdr then
                hdr = CreateFrame("Frame", "ForeverRaidFramesClassHeader" .. c, root)
                local bg = hdr:CreateTexture(nil, "ARTWORK")
                bg:SetAllPoints()
                hdr.bg = bg
                local fs = hdr:CreateFontString(nil, "OVERLAY")
                fs:SetFontObject(GameFontHighlightSmall)
                fs:SetJustifyH("CENTER")
                fs:SetPoint("CENTER")
                fs:SetWordWrap(false)
                hdr.label = fs
                classHeaders[c] = hdr
            end
            local rect = L.ClassHeaderRect(size, c)
            hdr:ClearAllPoints()
            hdr:SetPoint("TOPLEFT", root, "TOPLEFT", rect.x, -rect.y)
            hdr:SetSize(rect.w, rect.h)
            local classFile
            for i = 1, #placed do
                if placed[i].col == c then
                    classFile = placed[i].classFile
                    break
                end
            end
            local color = L.ClassColor(classFile)
            hdr.bg:SetColorTexture(color[1], color[2], color[3], 0.90)
            local label = L.ClassShort(classFile)
            if hdr.label then
                local tr, tg, tb = L.ClassHeaderTextColor(classFile)
                hdr.label:SetTextColor(tr, tg, tb, 1)
                SetTextIfChanged(hdr.label, label)
            end
            hdr:Show()
        end
    end
    for c = headerCount + 1, #classHeaders do
        if classHeaders[c] then
            classHeaders[c]:Hide()
        end
    end

    local used = {}
    local usedCols = {}
    local colRows = {}
    for i = 1, #placed do
        local c = placed[i].col
        if (colRows[c] or 0) < placed[i].row then
            colRows[c] = placed[i].row
        end
    end
    for i = 1, #placed do
        local p = placed[i]
        local btn = buttons[i]
        if btn then
            local anchor = root
            local rect, stripRect
            if split then
                if usedCols[p.col] then
                    anchor = groupWins[p.col]
                else
                    anchor = PlaceGroupWindow(p.col, GroupKey(mode, order, p.col, p.classFile),
                        GroupLabel(mode, order, p.col, p.classFile), colRows[p.col] or 1, size, order, strip, p.classFile)
                    usedCols[p.col] = true
                end
                rect = L.GroupCellRect(size, p.row, strip)
                stripRect = L.GroupStripRect(size, p.row)
            else
                rect = L.CellRect(size, p.col, p.row, order, strip)
                stripRect = L.StripRect(size, p.col, p.row, order)
            end
            btn:SetSize(rect.w, rect.h)
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", anchor, "TOPLEFT", rect.x, -rect.y)
            btn:SetAttribute("unit", p.unit)
            btn._unit = p.unit
            btn._classFile = p.classFile
            btn._name = F.MemberName and F.MemberName(p.unit) or nil
            LayoutButtonChildren(btn, size, order, p.classFile)
            btn:Show()
            if strip and F.LayoutSpellBar then
                F.LayoutSpellBar(i, anchor, size, stripRect, p.unit)
            elseif F.HideSpellBar then
                F.HideSpellBar(i)
            end
            used[i] = true
        end
    end
    for i = 1, MAX do
        if buttons[i] and not used[i] then
            buttons[i]:SetAttribute("unit", nil)
            buttons[i]._unit = nil
            buttons[i]._classFile = nil
            buttons[i]._name = nil
            if buttons[i].classBar then
                buttons[i].classBar:Hide()
            end
            buttons[i]:Hide()
            if F.HideSpellBar then
                F.HideSpellBar(i)
            end
        end
    end

    HideGroupWindowsFrom(split and usedCols or {})

    if db.shown == false then
        root:Hide()
    elseif F.PinnedOnly and F.PinnedOnly() then
        -- 0.5.0: Pinned only hides the full raid window and its split groups
        -- (the groups are children of the main window).
        root:Hide()
    else
        root:Show()
    end
    F.Log("layout", size .. " " .. mode .. " " .. order .. " n=" .. tostring(#placed) .. (strip and " spells" or "") .. (split and " split" or ""))
end

-- Hide the window when the addon is turned off. Out of combat only (the
-- window holds secure unit buttons).
function F.HideFrames()
    if root and not F.InLockdown() then
        root:Hide()
    end
    -- 0.4.0: pinned frames are their own windows (children of UIParent).
    if F.HidePins then
        F.HidePins()
    end
end

-- On/off is the saved "shown" flag (Hide button, minimap left-click, /frf on|off).
-- Off means the raid frames do nothing: no frame events, no frame updates, no
-- raid aura reads. Cooldown and proc alerts keep their own switch (0.6.12).
function F.ToggleWindow(show)
    local db = F.db or F.InitDB()
    if show == nil then
        show = not F.IsOn()
    end
    db.shown = show and true or false
    F.Save()
    if F.InLockdown() then
        if F.SecureLatestWins then
            F.SecureLatestWins()
        end
        if root or db.shown then
            F.pendingSecure = true
        end
        if F.ApplyEventState then
            F.ApplyEventState()
        end
        F.Log("lockdown", "queued show " .. tostring(db.shown))
        if F.pendingSecure then
            print("Forever Raid Frames: visibility changes when you leave combat.")
        end
        if F.AfterToggleWindow then
            F.AfterToggleWindow(db.shown)
        end
        return
    end
    if F.ApplyEventState then
        F.ApplyEventState()
    end
    if db.shown then
        if F.EnsureMinimapButton then
            F.EnsureMinimapButton()
        end
        F.ApplySecure()
        EnsureRoot()
        root:Show()
        if F.AfterToggleWindow then
            F.AfterToggleWindow(true)
        end
    else
        F.pendingSecure = false
        F.HideFrames()
        if F.ApplyEventState then
            F.ApplyEventState()
        end
        if F.AfterToggleWindow then
            F.AfterToggleWindow(false)
        end
    end
end
