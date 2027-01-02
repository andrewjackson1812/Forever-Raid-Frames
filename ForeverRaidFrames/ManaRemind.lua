-- ForeverRaidFrames 0.8.1 — mana consumable reminders.
-- Two visual icons (Major Mana Potion 13444, Dark Rune 20520) appear when
-- mana is at or below the threshold, the item is in bags, and that item is
-- off cooldown. Default: only in combat in a party or raid, matching the
-- cooldown alerts. Textures come from the item at runtime. Icons are the
-- addon's own UIParent frames, never click-to-cast. Secret mana or cooldown
-- values hide the icon. These UIParent frames can be anchored and sized in combat.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

F.MANA_POTION_ID = 13444
F.MANA_RUNE_ID = 20520
F.MANA_REMIND_SIZE_DEFAULT = 56
F.MANA_REMIND_SIZE_MIN = 32
F.MANA_REMIND_SIZE_MAX = 80
F.MANA_REMIND_THRESHOLD_DEFAULT = 80
F.MANA_REMIND_THRESHOLD_MIN = 1
F.MANA_REMIND_THRESHOLD_MAX = 100
F.MANA_REMIND_TICK = 0.1
F.MANA_REMIND_GCD = 1.51

local ITEMS = {
    {
        key = "potion",
        id = 13444,
        name = "Major Mana Potion",
        short = "Potion",
        frameName = "ForeverRaidFramesManaPotion",
        sizeKey = "potionSize",
        onKey = "potion",
        defaultX = 320,
        defaultY = 140,
    },
    {
        key = "rune",
        id = 20520,
        name = "Dark Rune",
        short = "Dark Rune",
        frameName = "ForeverRaidFramesManaRune",
        sizeKey = "runeSize",
        onKey = "rune",
        defaultX = 400,
        defaultY = 140,
    },
}

local frames = {}
local tabUI = {}
local eventFrame
local dirty = false
local lastShown = {}
local lastTexture = {}
local lastSize = {}
local cdWaitUntil = {}
local requestedIcon = {}
local sizingKey = nil
local sizingStart = nil
local LiveTracking
local combatEdge = false
local normalizeCount = 0
local refreshCount = 0
F.manaRemindNormalizeCount = 0
F.manaRemindRefreshCount = 0

local function Plain(v)
    if F.Plain then
        return F.Plain(v)
    end
    if v == nil then
        return nil, "nil"
    end
    local secretFn = _G.issecretvalue
    if type(secretFn) == "function" and secretFn(v) then
        return nil, "secret"
    end
    return v, "ok"
end

local function Api(name)
    local fn = _G[name]
    if type(fn) == "function" then
        return fn
    end
    return nil
end

local function Clamp(v, lo, hi, fallback)
    local p, tag = Plain(v)
    if tag ~= "ok" or type(p) ~= "number" or p ~= p then
        return fallback
    end
    if p < lo then
        return lo
    end
    if p > hi then
        return hi
    end
    return p
end

local function InLockdown()
    if F.InLockdown then
        return F.InLockdown()
    end
    local fn = Api("InCombatLockdown")
    if not fn then
        return false
    end
    local ok, v = pcall(fn)
    local p, tag = Plain(v)
    if tag == "secret" then
        return true
    end
    return ok and tag == "ok" and p == true
end

local function InCombat()
    if InLockdown() then
        return true
    end
    local fn = Api("UnitAffectingCombat")
    if not fn then
        return false
    end
    local ok, v = pcall(fn, "player")
    local p, tag = Plain(v)
    return ok and tag == "ok" and p == true
end

local function InGroup()
    if F.InGroup then
        return F.InGroup()
    end
    local fn = Api("IsInGroup")
    if fn then
        local ok, v = pcall(fn)
        local p, tag = Plain(v)
        if ok and tag == "ok" then
            return p == true
        end
    end
    return false
end

local function Now()
    local fn = Api("GetTime")
    if not fn then
        return 0
    end
    local ok, v = pcall(fn)
    local p, tag = Plain(v)
    if ok and tag == "ok" and type(p) == "number" then
        return p
    end
    return 0
end

local function ItemDef(key)
    for i = 1, #ITEMS do
        if ITEMS[i].key == key then
            return ITEMS[i]
        end
    end
    return nil
end

function F.NormalizeManaRemind(db)
    if type(db) ~= "table" then
        return nil
    end
    normalizeCount = normalizeCount + 1
    F.manaRemindNormalizeCount = normalizeCount
    if type(db.manaRemind) ~= "table" then
        db.manaRemind = {}
    end
    local m = db.manaRemind
    if m.potion ~= false then
        m.potion = true
    end
    if m.rune ~= false then
        m.rune = true
    end
    if m.groupCombat ~= false then
        m.groupCombat = true
    end
    m.threshold = math.floor(Clamp(m.threshold, F.MANA_REMIND_THRESHOLD_MIN, F.MANA_REMIND_THRESHOLD_MAX, F.MANA_REMIND_THRESHOLD_DEFAULT) + 0.5)
    m.potionSize = math.floor(Clamp(m.potionSize, F.MANA_REMIND_SIZE_MIN, F.MANA_REMIND_SIZE_MAX, F.MANA_REMIND_SIZE_DEFAULT) + 0.5)
    m.runeSize = math.floor(Clamp(m.runeSize, F.MANA_REMIND_SIZE_MIN, F.MANA_REMIND_SIZE_MAX, F.MANA_REMIND_SIZE_DEFAULT) + 0.5)
    for i = 1, #ITEMS do
        local def = ITEMS[i]
        local posKey = def.key .. "Pos"
        local pos = m[posKey]
        if type(pos) ~= "table" then
            pos = {}
            m[posKey] = pos
        end
        if type(pos.point) ~= "string" then
            pos.point = "CENTER"
        end
        if type(pos.relPoint) ~= "string" then
            pos.relPoint = "CENTER"
        end
        if type(pos.x) ~= "number" then
            pos.x = def.defaultX
        end
        if type(pos.y) ~= "number" then
            pos.y = def.defaultY
        end
    end
    return m
end

function F.ManaRemindDB()
    local db = F.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.manaRemind) ~= "table" then
        return F.NormalizeManaRemind(db)
    end
    return db.manaRemind
end

function F.ManaRemindOn()
    local m = F.ManaRemindDB()
    return m ~= nil and (m.potion == true or m.rune == true)
end

local function ItemIcon(id)
    local cItem = _G.C_Item
    if type(cItem) == "table" and type(cItem.GetItemIconByID) == "function" then
        local ok, icon = pcall(cItem.GetItemIconByID, id)
        local p, tag = Plain(icon)
        if ok and tag == "ok" and p ~= nil then
            return p
        end
    end
    local getIcon = Api("GetItemIcon")
    if getIcon then
        local ok, icon = pcall(getIcon, id)
        local p, tag = Plain(icon)
        if ok and tag == "ok" and p ~= nil then
            return p
        end
    end
    if type(cItem) == "table" and type(cItem.RequestLoadItemDataByID) == "function" and not requestedIcon[id] then
        requestedIcon[id] = true
        pcall(cItem.RequestLoadItemDataByID, id)
    end
    return nil
end

local function ItemCount(id)
    local cItem = _G.C_Item
    local fn
    if type(cItem) == "table" and type(cItem.GetItemCount) == "function" then
        fn = cItem.GetItemCount
    else
        fn = Api("GetItemCount")
    end
    if not fn then
        return nil, "nil"
    end
    local ok, n = pcall(fn, id)
    if not ok then
        return nil, "nil"
    end
    local p, tag = Plain(n)
    if tag ~= "ok" or type(p) ~= "number" then
        return nil, tag
    end
    return p, "ok"
end

local function ItemCooldown(id)
    local start, duration, enable
    local cItem = _G.C_Item
    if type(cItem) == "table" and type(cItem.GetItemCooldown) == "function" then
        local ok, a, b, c = pcall(cItem.GetItemCooldown, id)
        if ok then
            if type(a) == "table" then
                start, duration, enable = a.startTime or a.start, a.duration, a.isEnabled
                if enable == nil then
                    enable = a.enable
                end
            else
                start, duration, enable = a, b, c
            end
        end
    end
    if start == nil and duration == nil then
        local fn = Api("GetItemCooldown")
        if fn then
            local ok, a, b, c = pcall(fn, id)
            if ok then
                start, duration, enable = a, b, c
            end
        end
    end
    return start, duration, enable
end

-- true = ready, false = on cooldown, nil = unknown / secret (hide).
function F.ManaRemindItemReady(id)
    local start, duration, enable = ItemCooldown(id)
    local s, sTag = Plain(start)
    local d, dTag = Plain(duration)
    local e, eTag = Plain(enable)
    if sTag == "secret" or dTag == "secret" or eTag == "secret" then
        return nil, "secret"
    end
    if eTag == "ok" and e == false then
        return false, "disabled"
    end
    if eTag == "ok" and e == 0 then
        return false, "disabled"
    end
    if dTag ~= "ok" or type(d) ~= "number" then
        if dTag == "nil" and (sTag == "nil" or s == 0) then
            return true, "ready"
        end
        return nil, dTag
    end
    if d <= F.MANA_REMIND_GCD then
        return true, "ready"
    end
    if sTag ~= "ok" or type(s) ~= "number" then
        return nil, sTag
    end
    local now = Now()
    local left = (s + d) - now
    if left > 0 then
        return false, "cooldown", left
    end
    return true, "ready"
end

function F.ManaRemindManaPct()
    local unitPower = Api("UnitPower")
    local unitPowerMax = Api("UnitPowerMax")
    if not unitPower or not unitPowerMax then
        return nil, "nil"
    end
    local ok, cur = pcall(unitPower, "player", 0)
    local ok2, maxv = pcall(unitPowerMax, "player", 0)
    if not ok or not ok2 then
        return nil, "nil"
    end
    local c, cTag = Plain(cur)
    local m, mTag = Plain(maxv)
    if cTag == "secret" or mTag == "secret" then
        return nil, "secret"
    end
    if cTag ~= "ok" or mTag ~= "ok" or type(c) ~= "number" or type(m) ~= "number" or m <= 0 then
        return nil, "nil"
    end
    return (c / m) * 100, "ok"
end

local function MovePreviewWanted()
    if InCombat() then
        return false
    end
    if F.hudMoving then
        return F.ManaRemindOn()
    end
    if F.alertPreview then
        return false
    end
    if F.FlashShowBoxesOoc and F.FlashShowBoxesOoc() then
        return F.ManaRemindOn()
    end
    return false
end

function F.ManaRemindShouldShow(key)
    local def = ItemDef(key)
    local m = F.ManaRemindDB()
    if not def or not m then
        return false, "off"
    end
    if m[def.onKey] ~= true then
        return false, "off"
    end
    if m.groupCombat == true then
        if not InCombat() and not combatEdge then
            return false, "ooc"
        end
        if not InGroup() then
            return false, "solo"
        end
    end
    local pct, pctTag = F.ManaRemindManaPct()
    if pctTag ~= "ok" or type(pct) ~= "number" then
        return false, pctTag or "mana"
    end
    if pct > m.threshold then
        return false, "mana"
    end
    local count, countTag = ItemCount(def.id)
    if countTag ~= "ok" or type(count) ~= "number" or count <= 0 then
        return false, countTag == "secret" and "secret" or "missing"
    end
    local ready, why, left = F.ManaRemindItemReady(def.id)
    if ready ~= true then
        return false, why or "cooldown", left
    end
    return true, "ready"
end

local function PaintBorder(frame, on)
    if not frame then
        return
    end
    if on and not frame.oocBorder then
        local t = {}
        local sides = { "TOP", "BOTTOM", "LEFT", "RIGHT" }
        for i = 1, #sides do
            local side = sides[i]
            local tex = frame:CreateTexture(nil, "BORDER")
            if side == "TOP" or side == "BOTTOM" then
                tex:SetPoint(side .. "LEFT", frame, side .. "LEFT", -4, 0)
                tex:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", 4, 0)
                tex:SetHeight(2)
            else
                tex:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, 4)
                tex:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, 0, -4)
                tex:SetWidth(2)
            end
            tex:SetColorTexture(0.35, 0.90, 0.40, 0.95)
            t[i] = tex
        end
        frame.oocBorder = t
    end
    if frame.oocBorder then
        for i = 1, #frame.oocBorder do
            if on then
                frame.oocBorder[i]:Show()
            else
                frame.oocBorder[i]:Hide()
            end
        end
    end
    if frame.grip then
        if on then
            frame.grip:Show()
        else
            frame.grip:Hide()
        end
    end
    if frame.tag then
        if on then
            frame.tag:Show()
        else
            frame.tag:Hide()
        end
    end
end

local function FrameHasAnchor(frame)
    if not frame or not frame.GetPoint then
        return false
    end
    local ok, point = pcall(frame.GetPoint, frame, 1)
    if not ok then
        return false
    end
    local p, tag = Plain(point)
    return tag == "ok" and type(p) == "string"
end

-- These are the addon's own UIParent frames, so SetPoint and SetSize are
-- allowed in combat. Always anchor and size them, including the first show.
local function PlaceFrame(frame, def, size)
    if not frame or not def then
        return
    end
    local m = F.ManaRemindDB()
    local pos = m and m[def.key .. "Pos"]
    if frame.SetSize and lastSize[def.key] ~= size then
        frame:SetSize(size + 16, size + 30)
        if frame.icon then
            frame.icon:SetSize(size, size)
        end
        if frame.text and frame.text.SetWidth then
            frame.text:SetWidth(size + 16)
        end
        lastSize[def.key] = size
    end
    if frame.isDragging or sizingKey == def.key then
        return
    end
    if pos and frame.ClearAllPoints and frame.SetPoint then
        frame:ClearAllPoints()
        frame:SetPoint(pos.point, _G.UIParent, pos.relPoint, pos.x, pos.y)
    end
end

local function PlaceMissingFrames()
    local m = F.ManaRemindDB()
    for i = 1, #ITEMS do
        local def = ITEMS[i]
        local frame = frames[def.key]
        if frame and not FrameHasAnchor(frame) then
            local size = m and m[def.sizeKey] or F.MANA_REMIND_SIZE_DEFAULT
            lastSize[def.key] = nil
            PlaceFrame(frame, def, size)
        end
    end
end

function F.SaveManaRemindPlace(key, frame)
    local def = ItemDef(key)
    local m = F.ManaRemindDB()
    if not def or not m or not frame then
        return false
    end
    if F.ReadAlertPoint then
        local p, rp, px, py = F.ReadAlertPoint(frame)
        if p then
            local pos = m[key .. "Pos"]
            pos.point, pos.relPoint, pos.x, pos.y = p, rp, px, py
            if F.Save then
                F.Save()
            end
            return true
        end
    end
    if frame.GetPoint then
        local p, _, rp, px, py = frame:GetPoint(1)
        local pp, pTag = Plain(p)
        local rpp, rpTag = Plain(rp)
        local pxx, xTag = Plain(px)
        local pyy, yTag = Plain(py)
        if pTag == "ok" and rpTag == "ok" and xTag == "ok" and yTag == "ok"
            and type(pp) == "string" and type(rpp) == "string"
            and type(pxx) == "number" and type(pyy) == "number" then
            local pos = m[key .. "Pos"]
            pos.point, pos.relPoint, pos.x, pos.y = pp, rpp, pxx, pyy
            if F.Save then
                F.Save()
            end
            return true
        end
    end
    return false
end

local function ApplySizeNow(key, size)
    local def = ItemDef(key)
    local m = F.ManaRemindDB()
    if not def or not m then
        return
    end
    size = math.floor(Clamp(size, F.MANA_REMIND_SIZE_MIN, F.MANA_REMIND_SIZE_MAX, F.MANA_REMIND_SIZE_DEFAULT) + 0.5)
    m[def.sizeKey] = size
    local frame = frames[key]
    if frame then
        lastSize[key] = nil
        PlaceFrame(frame, def, size)
    end
end

function F.SetManaRemindSize(key, size)
    local def = ItemDef(key)
    if not def then
        return
    end
    ApplySizeNow(key, size)
    if F.db then
        F.NormalizeManaRemind(F.db)
    end
    if F.Save then
        F.Save()
    end
    if F.RefreshManaRemindTab then
        F.RefreshManaRemindTab()
    end
end

function F.ResetManaRemindPositions()
    local m = F.ManaRemindDB()
    if not m then
        return
    end
    for i = 1, #ITEMS do
        local def = ITEMS[i]
        m[def.key .. "Pos"] = {
            point = "CENTER",
            relPoint = "CENTER",
            x = def.defaultX,
            y = def.defaultY,
        }
        lastSize[def.key] = nil
    end
    if F.Save then
        F.Save()
    end
    F.ManaRemindRefresh()
end

local function EnsureGrip(frame, key)
    if frame.grip then
        return frame.grip
    end
    local grip = _G.CreateFrame("Button", frame._name and (frame._name .. "Grip") or nil, frame)
    grip:SetSize(12, 12)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)
    grip:EnableMouse(true)
    local tex = grip:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetColorTexture(0.25, 0.90, 0.35, 1)
    grip.tex = tex
    grip:SetScript("OnMouseDown", function()
        if InLockdown() or InCombat() then
            return
        end
        sizingKey = key
        local cursor = Api("GetCursorPosition")
        local x = 0
        if cursor then
            local ok, cx = pcall(cursor)
            local p, tag = Plain(cx)
            if ok and tag == "ok" and type(p) == "number" then
                x = p
            end
        end
        local m = F.ManaRemindDB()
        local def = ItemDef(key)
        local scale = 1
        local ui = _G.UIParent
        if ui and ui.GetEffectiveScale then
            local ok, s = pcall(ui.GetEffectiveScale, ui)
            local p, tag = Plain(s)
            if ok and tag == "ok" and type(p) == "number" and p > 0 then
                scale = p
            end
        end
        sizingStart = {
            x = x,
            size = (m and def and m[def.sizeKey]) or F.MANA_REMIND_SIZE_DEFAULT,
            scale = scale,
        }
        grip:SetScript("OnUpdate", function()
            if sizingKey ~= key or not sizingStart then
                return
            end
            local nowX = sizingStart.x
            if cursor then
                local ok, cx = pcall(cursor)
                local p, tag = Plain(cx)
                if ok and tag == "ok" and type(p) == "number" then
                    nowX = p
                end
            end
            -- Screen pixels to UI units, then double because the box grows from its center.
            local uiDelta = (nowX - sizingStart.x) / (sizingStart.scale or 1)
            local nextSize = sizingStart.size + uiDelta * 2
            ApplySizeNow(key, nextSize)
        end)
    end)
    grip:SetScript("OnMouseUp", function()
        grip:SetScript("OnUpdate", nil)
        if sizingKey == key then
            sizingKey = nil
            sizingStart = nil
            if F.Save then
                F.Save()
            end
            if F.RefreshManaRemindTab then
                F.RefreshManaRemindTab()
            end
        end
    end)
    grip:Hide()
    frame.grip = grip
    return grip
end

local function EnsureFrame(def)
    if frames[def.key] then
        return frames[def.key]
    end
    local frame = _G.CreateFrame("Frame", def.frameName, _G.UIParent)
    frame._name = def.frameName
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    if frame.SetDontSavePosition then
        frame:SetDontSavePosition(true)
    end
    frame:EnableMouse(false)
    local glow = frame:CreateTexture(nil, "BACKGROUND")
    glow:SetColorTexture(1.0, 0.85, 0.35, 0.9)
    frame.glow = glow
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOP", frame, "TOP", 0, 0)
    frame.icon = icon
    glow:SetPoint("TOPLEFT", icon, "TOPLEFT", -4, 4)
    glow:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 4, -4)
    local text = frame:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(_G.GameFontNormalSmall or _G.GameFontNormal)
    text:SetPoint("TOP", icon, "BOTTOM", 0, -4)
    if text.SetWidth then
        text:SetWidth(F.MANA_REMIND_SIZE_DEFAULT + 16)
    end
    if text.SetWordWrap then
        text:SetWordWrap(true)
    end
    if text.SetMaxLines then
        text:SetMaxLines(2)
    end
    text:SetText(def.name)
    frame.text = text
    frame._labelText = def.name
    local tag = frame:CreateFontString(nil, "OVERLAY")
    tag:SetFontObject(_G.GameFontHighlightSmall or _G.GameFontNormal)
    tag:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 2)
    tag:SetText(def.short)
    tag:Hide()
    frame.tag = tag
    EnsureGrip(frame, def.key)
    if F.ArmAlertDrag then
        F.ArmAlertDrag(frame, function(self)
            F.SaveManaRemindPlace(def.key, self)
        end)
        -- ArmAlertDrag enables mouse; live reminders stay click-through until move mode.
        frame:EnableMouse(false)
    else
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", function(self)
            if not MovePreviewWanted() then
                return
            end
            self.isDragging = true
            self:StartMoving()
        end)
        frame:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            self.isDragging = false
            F.SaveManaRemindPlace(def.key, self)
        end)
    end
    frame:Hide()
    frames[def.key] = frame
    F["manaRemind" .. def.key:gsub("^%l", string.upper)] = frame
    return frame
end

local function SetMouseForMove(frame, on)
    if not frame then
        return
    end
    if frame.EnableMouse then
        frame:EnableMouse(on and true or false)
    end
    if frame.grip and frame.grip.EnableMouse then
        frame.grip:EnableMouse(on and true or false)
    end
end

local function ClearMoveState(frame)
    if not frame then
        return
    end
    if F.FinishAlertDrag then
        F.FinishAlertDrag(frame, frame.frfSavePlace)
    end
    frame.isDragging = false
    if frame.grip then
        frame.grip:SetScript("OnUpdate", nil)
    end
    if sizingKey and frames[sizingKey] == frame then
        sizingKey = nil
        sizingStart = nil
    end
end

local function HideIcon(def)
    local frame = frames[def.key]
    if not frame then
        lastShown[def.key] = false
        return
    end
    if lastShown[def.key] == false and not frame:IsShown() then
        return
    end
    ClearMoveState(frame)
    PaintBorder(frame, false)
    SetMouseForMove(frame, false)
    frame:Hide()
    lastShown[def.key] = false
end

local function ClearAllMoveState()
    for i = 1, #ITEMS do
        ClearMoveState(frames[ITEMS[i].key])
    end
    sizingKey = nil
    sizingStart = nil
end

function F.ManaRemindClearMoveState()
    ClearAllMoveState()
end

local function ShowIcon(def, preview)
    local m = F.ManaRemindDB()
    local frame = EnsureFrame(def)
    local size = m and m[def.sizeKey] or F.MANA_REMIND_SIZE_DEFAULT
    if not preview then
        ClearMoveState(frame)
    end
    PlaceFrame(frame, def, size)
    local icon = ItemIcon(def.id)
    if icon ~= nil and lastTexture[def.key] ~= icon then
        frame.icon:SetTexture(icon)
        lastTexture[def.key] = icon
        if lastTexture.potion ~= nil and lastTexture.rune ~= nil
            and eventFrame and eventFrame.UnregisterEvent then
            pcall(eventFrame.UnregisterEvent, eventFrame, "GET_ITEM_INFO_RECEIVED")
        end
    end
    if frame.text and frame._labelText ~= def.name then
        frame.text:SetText(def.name)
        frame._labelText = def.name
    end
    PaintBorder(frame, preview and true or false)
    SetMouseForMove(frame, preview and true or false)
    if lastShown[def.key] ~= true or not frame:IsShown() then
        frame:Show()
        lastShown[def.key] = true
    end
end

local function ScheduleCooldownWait(key, left)
    if type(left) ~= "number" or left <= 0 then
        return
    end
    local untilTime = Now() + left
    local prev = cdWaitUntil[key]
    if type(prev) == "number" and prev <= untilTime and prev > Now() then
        return
    end
    cdWaitUntil[key] = untilTime
    local timer = _G.C_Timer
    if type(timer) == "table" and type(timer.After) == "function" then
        pcall(timer.After, left + 0.05, function()
            cdWaitUntil[key] = nil
            F.ManaRemindMarkDirty()
        end)
    end
end

function F.ManaRemindRefresh()
    dirty = false
    refreshCount = refreshCount + 1
    F.manaRemindRefreshCount = refreshCount
    -- Safety net: a frame created before it was placed must still get an anchor.
    PlaceMissingFrames()
    local preview = MovePreviewWanted()
    for i = 1, #ITEMS do
        local def = ITEMS[i]
        local m = F.ManaRemindDB()
        if preview and m and m[def.onKey] == true then
            ShowIcon(def, true)
        else
            local show, why, left = F.ManaRemindShouldShow(def.key)
            if show then
                cdWaitUntil[def.key] = nil
                ShowIcon(def, false)
            else
                HideIcon(def)
                if why == "cooldown" and LiveTracking() then
                    ScheduleCooldownWait(def.key, left)
                end
            end
        end
    end
    F.ManaRemindSyncTicker()
end

function F.ManaRemindMarkDirty()
    dirty = true
    F.ManaRemindSyncTicker()
end

function F.ManaRemindSyncTicker()
    if not eventFrame then
        return
    end
    if dirty then
        if not eventFrame._ticking then
            eventFrame._acc = 0
            eventFrame._ticking = true
            eventFrame:SetScript("OnUpdate", function(self, dt)
                self._acc = (self._acc or 0) + (dt or 0)
                if self._acc < F.MANA_REMIND_TICK then
                    return
                end
                self._acc = 0
                local now = Now()
                for i = 1, #ITEMS do
                    local key = ITEMS[i].key
                    local untilTime = cdWaitUntil[key]
                    if type(untilTime) == "number" and untilTime <= now then
                        cdWaitUntil[key] = nil
                        dirty = true
                    end
                end
                if dirty then
                    F.ManaRemindRefresh()
                else
                    self._ticking = false
                    self:SetScript("OnUpdate", nil)
                end
            end)
        end
    elseif eventFrame._ticking then
        eventFrame._ticking = false
        eventFrame:SetScript("OnUpdate", nil)
    end
end

local IDLE_EVENTS = {
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "GROUP_ROSTER_UPDATE",
    "PLAYER_ENTERING_WORLD",
}
local LIVE_EVENTS = {
    "BAG_UPDATE_COOLDOWN",
    "BAG_UPDATE_DELAYED",
    "SPELL_UPDATE_COOLDOWN",
}

local function PlayerHasMana()
    local fn = Api("UnitPowerMax")
    if not fn then
        return true
    end
    local ok, maxv = pcall(fn, "player", 0)
    if not ok then
        return true
    end
    local p, tag = Plain(maxv)
    if tag == "secret" then
        return true
    end
    if tag == "ok" and type(p) == "number" then
        return p > 0
    end
    return true
end

function LiveTracking()
    if not F.ManaRemindOn() or not PlayerHasMana() then
        return false
    end
    local m = F.ManaRemindDB()
    if m and m.groupCombat == true then
        return (InCombat() or combatEdge) and InGroup()
    end
    return true
end

local function BothTexturesCached()
    return lastTexture.potion ~= nil and lastTexture.rune ~= nil
end

local function SetEvent(name, on)
    if not eventFrame then
        return
    end
    if on then
        pcall(eventFrame.RegisterEvent, eventFrame, name)
    elseif eventFrame.UnregisterEvent then
        pcall(eventFrame.UnregisterEvent, eventFrame, name)
    end
end

local function SyncEvents()
    if not eventFrame then
        return
    end
    local live = LiveTracking() or MovePreviewWanted()
    -- Combat end must stay registered while a reminder is on, or while live
    -- events are on, so PLAYER_REGEN_ENABLED can always drop the live events.
    local hearCombatEnd = F.ManaRemindOn() or live or combatEdge
    for i = 1, #IDLE_EVENTS do
        local name = IDLE_EVENTS[i]
        if name == "PLAYER_REGEN_ENABLED" then
            SetEvent(name, hearCombatEnd)
        else
            SetEvent(name, F.ManaRemindOn() or MovePreviewWanted() or combatEdge)
        end
    end
    for i = 1, #LIVE_EVENTS do
        SetEvent(LIVE_EVENTS[i], live)
    end
    if live then
        if eventFrame.RegisterUnitEvent then
            pcall(eventFrame.RegisterUnitEvent, eventFrame, "UNIT_POWER_UPDATE", "player")
            pcall(eventFrame.RegisterUnitEvent, eventFrame, "UNIT_POWER_FREQUENT", "player")
        else
            SetEvent("UNIT_POWER_UPDATE", true)
            SetEvent("UNIT_POWER_FREQUENT", true)
        end
        SetEvent("GET_ITEM_INFO_RECEIVED", not BothTexturesCached())
    else
        if eventFrame.UnregisterEvent then
            pcall(eventFrame.UnregisterEvent, eventFrame, "UNIT_POWER_UPDATE")
            pcall(eventFrame.UnregisterEvent, eventFrame, "UNIT_POWER_FREQUENT")
        end
        SetEvent("GET_ITEM_INFO_RECEIVED", false)
    end
end

local function UnregisterEvents()
    if not eventFrame then
        return
    end
    eventFrame:UnregisterAllEvents()
    eventFrame:SetScript("OnUpdate", nil)
    eventFrame._ticking = false
end

local function NeedEvents()
    if not PlayerHasMana() then
        return false
    end
    if F.ManaRemindOn() then
        return true
    end
    if MovePreviewWanted() then
        return true
    end
    -- Reminders can be turned off during the combat-start edge. Keep listening
    -- until PLAYER_REGEN_ENABLED clears that edge.
    if combatEdge then
        return true
    end
    return false
end

function F.ApplyManaRemindEvents(assumeCombat)
    if assumeCombat == true then
        combatEdge = true
    elseif InCombat() then
        combatEdge = false
    end
    if NeedEvents() then
        SyncEvents()
        F.ManaRemindRefresh()
    else
        UnregisterEvents()
        for i = 1, #ITEMS do
            HideIcon(ITEMS[i])
        end
    end
end

function F.ManaRemindStart()
    if not eventFrame then
        eventFrame = _G.CreateFrame("Frame", "ForeverRaidFramesManaRemindEvents", _G.UIParent)
        eventFrame:SetScript("OnEvent", function(_, event, arg1)
            if event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" then
                local unit, tag = Plain(arg1)
                if tag == "ok" and unit ~= "player" then
                    return
                end
            end
            if event == "GET_ITEM_INFO_RECEIVED" then
                local id, tag = Plain(arg1)
                if tag == "ok" and id ~= F.MANA_POTION_ID and id ~= F.MANA_RUNE_ID then
                    return
                end
            end
            if event == "PLAYER_REGEN_DISABLED" then
                ClearAllMoveState()
                -- PLAYER_REGEN_DISABLED can fire before UnitAffectingCombat is true.
                F.ApplyManaRemindEvents(true)
                local timer = _G.C_Timer
                if timer and type(timer.After) == "function" then
                    timer.After(0, function()
                        F.ApplyManaRemindEvents()
                    end)
                end
                return
            end
            if event == "PLAYER_REGEN_ENABLED" then
                ClearAllMoveState()
                combatEdge = false
                cdWaitUntil.potion = nil
                cdWaitUntil.rune = nil
            end
            if event == "PLAYER_REGEN_ENABLED"
                or event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
                F.ApplyManaRemindEvents()
                return
            end
            if not LiveTracking() and not MovePreviewWanted() then
                return
            end
            F.ManaRemindMarkDirty()
        end)
        F.manaRemindEventFrame = eventFrame
    end
    F.ApplyManaRemindEvents()
end

function F.SetManaRemind(key, value)
    local m = F.ManaRemindDB()
    if not m then
        return
    end
    if key == "potion" or key == "rune" or key == "groupCombat" then
        m[key] = value and true or false
    elseif key == "threshold" then
        m.threshold = math.floor(Clamp(value, F.MANA_REMIND_THRESHOLD_MIN, F.MANA_REMIND_THRESHOLD_MAX, F.MANA_REMIND_THRESHOLD_DEFAULT) + 0.5)
    elseif key == "potionSize" or key == "runeSize" then
        local itemKey = key == "potionSize" and "potion" or "rune"
        ApplySizeNow(itemKey, value)
    else
        return
    end
    if F.db then
        F.NormalizeManaRemind(F.db)
    end
    if F.Save then
        F.Save()
    end
    F.ApplyManaRemindEvents()
    if F.RefreshManaRemindTab then
        F.RefreshManaRemindTab()
    end
end

function F.ShowManaRemindMoveBoxes()
    F.ManaRemindRefresh()
end

function F.HideManaRemindMoveBoxes()
    F.ManaRemindRefresh()
end

-- ---------------------------------------------------------------- settings card
local function SetCheck(btn, on)
    if btn and btn.check then
        btn.check:SetText(on and "X" or "")
    end
end

local function MakeCheck(parent, name, rect, label, onClick)
    local btn = _G.CreateFrame("Button", name, parent)
    btn:EnableMouse(true)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    btn:SetSize(rect.w, rect.h)
    local box = btn:CreateTexture(nil, "ARTWORK")
    box:SetSize(14, 14)
    btn.box = box
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    box:SetColorTexture(0.18, 0.20, 0.24, 1)
    local check = btn:CreateFontString(nil, "OVERLAY")
    check:SetFontObject(_G.GameFontHighlight)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    btn.check = check
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(_G.GameFontNormal)
    fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(label or "")
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function MakeChip(parent, name, rect, label, onClick)
    local btn = _G.CreateFrame("Button", name, parent)
    btn:EnableMouse(true)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    btn:SetSize(rect.w, rect.h)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.10, 0.12, 0.15, 1)
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(_G.GameFontHighlightSmall or _G.GameFontNormal)
    fs:SetPoint("CENTER")
    fs:SetText(label or "")
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function MakeSlider(parent, name, rect, lo, hi, step, onChange)
    local s = _G.CreateFrame("Slider", name, parent)
    s:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    s:SetSize(rect.w, rect.h)
    s:EnableMouse(true)
    if s.SetOrientation then
        s:SetOrientation("HORIZONTAL")
    end
    if s.SetMinMaxValues then
        s:SetMinMaxValues(lo, hi)
    end
    if s.SetValueStep then
        s:SetValueStep(step)
    end
    if s.SetObeyStepOnDrag then
        s:SetObeyStepOnDrag(true)
    end
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", s, "LEFT", 0, 0)
    track:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    track:SetHeight(6)
    track:SetColorTexture(0.22, 0.22, 0.26, 1)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 12)
    thumb:SetColorTexture(0.94, 0.86, 0.58, 1)
    s.thumb = thumb
    if s.SetThumbTexture then
        s:SetThumbTexture(thumb)
    end
    s:SetScript("OnValueChanged", function(_, value)
        if tabUI.refreshing then
            return
        end
        local v = Plain(value)
        if type(v) == "number" then
            onChange(v)
        end
    end)
    return s
end

function F.RefreshManaRemindTab()
    if not tabUI.built then
        return
    end
    local m = F.ManaRemindDB()
    if not m then
        return
    end
    tabUI.refreshing = true
    SetCheck(tabUI.potion, m.potion == true)
    SetCheck(tabUI.rune, m.rune == true)
    SetCheck(tabUI.groupCombat, m.groupCombat == true)
    if tabUI.threshold and tabUI.threshold.SetValue then
        tabUI.threshold:SetValue(m.threshold)
    end
    if tabUI.thresholdValue then
        tabUI.thresholdValue:SetText(tostring(m.threshold) .. "%")
    end
    if tabUI.potionSize and tabUI.potionSize.SetValue then
        tabUI.potionSize:SetValue(m.potionSize)
    end
    if tabUI.potionSizeValue then
        tabUI.potionSizeValue:SetText(tostring(m.potionSize))
    end
    if tabUI.runeSize and tabUI.runeSize.SetValue then
        tabUI.runeSize:SetValue(m.runeSize)
    end
    if tabUI.runeSizeValue then
        tabUI.runeSizeValue:SetText(tostring(m.runeSize))
    end
    tabUI.refreshing = false
end

function F.BuildManaRemindTab(parent)
    if tabUI.built or not parent then
        return
    end
    local flashH = 4
    if F.FlashList and F.FlashList() and L and L.FlashPanelRects then
        local list = F.FlashList() or {}
        local plist = (F.ProcList and F.ProcList()) or {}
        flashH = L.FlashPanelRects(#list, #plist).window.h
    end
    local r = L and L.ManaRemindRects and L.ManaRemindRects(flashH + 2)
    if not r then
        return
    end
    local header = parent:CreateFontString(nil, "OVERLAY")
    header:SetFontObject(_G.GameFontHighlightSmall or _G.GameFontNormal)
    header:SetJustifyH("LEFT")
    header:SetPoint("TOPLEFT", parent, "TOPLEFT", r.header.x, -r.header.y)
    header:SetSize(r.header.w, r.header.h)
    header:SetTextColor(0.93, 0.78, 0.35, 1)
    header:SetText("Mana Consumable Reminders")
    tabUI.header = header
    tabUI.potion = MakeCheck(parent, "ForeverRaidFramesManaPotionOn", r.potion, r.potion.label, function()
        local m = F.ManaRemindDB()
        F.SetManaRemind("potion", not (m and m.potion == true))
    end)
    tabUI.rune = MakeCheck(parent, "ForeverRaidFramesManaRuneOn", r.rune, r.rune.label, function()
        local m = F.ManaRemindDB()
        F.SetManaRemind("rune", not (m and m.rune == true))
    end)
    tabUI.groupCombat = MakeCheck(parent, "ForeverRaidFramesManaGroupCombat", r.groupCombat, r.groupCombat.label, function()
        local m = F.ManaRemindDB()
        F.SetManaRemind("groupCombat", not (m and m.groupCombat == true))
    end)
    local function SliderLabel(rect, text)
        local fs = parent:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(_G.GameFontNormalSmall or _G.GameFontNormal)
        fs:SetJustifyH("LEFT")
        fs:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
        fs:SetSize(rect.w, rect.h)
        fs:SetText(text)
        return fs
    end
    local function GoldValue(rect, text)
        local fs = SliderLabel(rect, text)
        if fs.SetTextColor then
            fs:SetTextColor(0.93, 0.78, 0.35, 1)
        end
        if fs.SetJustifyH then
            fs:SetJustifyH("RIGHT")
        end
        return fs
    end
    tabUI.thresholdLabel = SliderLabel(r.thresholdLabel, r.thresholdLabel.label)
    tabUI.threshold = MakeSlider(parent, "ForeverRaidFramesManaThreshold", r.threshold, F.MANA_REMIND_THRESHOLD_MIN, F.MANA_REMIND_THRESHOLD_MAX, 1, function(v)
        F.SetManaRemind("threshold", v)
    end)
    tabUI.thresholdValue = GoldValue(r.thresholdValue, "80%")
    tabUI.potionSizeLabel = SliderLabel(r.potionSizeLabel, r.potionSizeLabel.label)
    tabUI.potionSize = MakeSlider(parent, "ForeverRaidFramesManaPotionSize", r.potionSize, F.MANA_REMIND_SIZE_MIN, F.MANA_REMIND_SIZE_MAX, 1, function(v)
        F.SetManaRemind("potionSize", v)
    end)
    tabUI.potionSizeValue = GoldValue(r.potionSizeValue, "56")
    tabUI.runeSizeLabel = SliderLabel(r.runeSizeLabel, r.runeSizeLabel.label)
    tabUI.runeSize = MakeSlider(parent, "ForeverRaidFramesManaRuneSize", r.runeSize, F.MANA_REMIND_SIZE_MIN, F.MANA_REMIND_SIZE_MAX, 1, function(v)
        F.SetManaRemind("runeSize", v)
    end)
    tabUI.runeSizeValue = GoldValue(r.runeSizeValue, "56")
    tabUI.moveHud = MakeChip(parent, "ForeverRaidFramesManaMoveHud", r.moveHud, r.moveHud.label, function()
        if F.ToggleHudMove then
            F.ToggleHudMove()
        elseif F.StartHudMove then
            F.StartHudMove()
        end
    end)
    tabUI.resetPos = MakeChip(parent, "ForeverRaidFramesManaResetPos", r.resetPos, r.resetPos.label, function()
        F.ResetManaRemindPositions()
    end)
    local help = parent:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(_G.GameFontDisableSmall or _G.GameFontHighlightSmall or _G.GameFontNormal)
    help:SetJustifyH("LEFT")
    help:SetPoint("TOPLEFT", parent, "TOPLEFT", r.help.x, -r.help.y)
    help:SetSize(r.help.w, r.help.h)
    if help.SetWordWrap then
        help:SetWordWrap(false)
    end
    help:SetText(r.help.label)
    tabUI.help = help
    tabUI.built = true
    F.manaRemindTab = tabUI
    F.RefreshManaRemindTab()
end

-- Default reminder rects in CENTER coordinates, plus the HUD boxes they must clear.
function F.ManaRemindDefaultRects(screenW, screenH)
    screenW = screenW or 1920
    screenH = screenH or 1080
    local size = F.MANA_REMIND_SIZE_DEFAULT
    local fw, fh = size + 16, size + 30
    local function centerRect(name, x, y, w, h)
        return { name = name, x = x - w / 2, y = y - h / 2, w = w, h = h }
    end
    local potionDef, runeDef = ITEMS[1], ITEMS[2]
    local rects = {
        potion = centerRect("potion", potionDef.defaultX, potionDef.defaultY, fw, fh),
        rune = centerRect("rune", runeDef.defaultX, runeDef.defaultY, fw, fh),
        flash = centerRect("flash", 0, 140, 220, 96),
        proc = centerRect("proc", 0, 250, 240, 84),
        range = centerRect("range", 0, 160, 220, 58),
    }
    for n = 1, 4 do
        local ow = (n - 1) * 56 + 48
        -- On CD sits 6 px under the flash: flash bottom is y 92, holder top 86, height 68.
        rects["oncd" .. n] = { name = "oncd" .. n, x = -ow / 2, y = 18, w = ow, h = 68 }
    end
    local PP = _G.ForeverRaidFrames_ProtPlan
    local sizes = {
        strip = { 280, 88 }, buffs = { 320, 36 }, holyshield = { 150, 78 },
        defensives = { 420, 56 }, threat = { 360, 52 }, alert = { 420, 56 },
        mana = { 320, 36 }, tot = { 220, 36 }, prepull = { 240, 200 },
        summary = { 520, 32 },
    }
    -- The priority strip is resized from the default icon size after it is built.
    if PP and PP.StripLayout and PP.ICON_DEFAULT then
        local lay = PP.StripLayout(PP.ICON_DEFAULT)
        if lay and type(lay.width) == "number" and type(lay.height) == "number" then
            sizes.strip = { lay.width, lay.height }
        end
    end
    if PP and PP.DEFAULT_POS then
        for key, pos in pairs(PP.DEFAULT_POS) do
            local sz = sizes[key]
            if sz then
                -- ProtHud anchors TOPLEFT at this fraction, so the rect hangs down by its height.
                local left = pos.fx * screenW - screenW / 2
                local top = pos.fy * screenH - screenH / 2
                rects["prot-" .. key] = { name = "prot-" .. key, x = left, y = top - sz[2], w = sz[1], h = sz[2] }
            end
        end
    end
    -- Boss cast alerts: banner, compact and edge. Slot 1 is the saved center;
    -- later slots stack from BP.SlotCenters. Centers are pixels from the bottom left.
    local BP = _G.ForeverRaidFrames_BossPlan
    if BP and BP.STYLES and BP.SlotCenters and BP.DEFAULT_POS and BP.Size then
        for s = 1, #BP.STYLES do
            local style = BP.STYLES[s]
            local pos = BP.DEFAULT_POS[style]
            if pos then
                local w, h = BP.Size(style, 1)
                local centers = BP.SlotCenters(style, 1, pos.fx, pos.fy, screenW, screenH)
                for i = 1, #centers do
                    local cx = centers[i].x - screenW / 2
                    local cy = centers[i].y - screenH / 2
                    local name = "boss-" .. style .. i
                    rects[name] = centerRect(name, cx, cy, w, h)
                end
            end
        end
    end
    return rects
end

function F.ManaRemindRectsOverlap(a, b)
    if not a or not b then
        return false
    end
    return not (a.x + a.w <= b.x + 0.5 or b.x + b.w <= a.x + 0.5
        or a.y + a.h <= b.y + 0.5 or b.y + b.h <= a.y + 0.5)
end

-- Gap between two rects. Negative means they overlap.
function F.ManaRemindRectGap(a, b)
    if not a or not b then
        return 0
    end
    local dx = math.max(0, math.max(a.x - (b.x + b.w), b.x - (a.x + a.w)))
    local dy = math.max(0, math.max(a.y - (b.y + b.h), b.y - (a.y + a.h)))
    if dx == 0 and dy == 0 then
        local ox = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
        local oy = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
        return -math.min(ox, oy)
    end
    if dx == 0 then
        return dy
    end
    if dy == 0 then
        return dx
    end
    return math.sqrt(dx * dx + dy * dy)
end

-- Wrap the shared out-of-combat box refresh so reminder placeholders follow it.
local origRefreshOoc = F.RefreshOocBoxes
function F.RefreshOocBoxes()
    if origRefreshOoc then
        origRefreshOoc()
    end
    if F.ManaRemindRefresh then
        F.ManaRemindRefresh()
    end
end

local origShowHud = F.ShowHudMoveBoxes
function F.ShowHudMoveBoxes()
    if origShowHud then
        origShowHud()
    end
    F.ShowManaRemindMoveBoxes()
end

local origHideHud = F.HideHudMoveBoxes
function F.HideHudMoveBoxes()
    if origHideHud then
        origHideHud()
    end
    F.HideManaRemindMoveBoxes()
end
