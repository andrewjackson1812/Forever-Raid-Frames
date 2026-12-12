-- ForeverRaidFrames 0.4.0 — spell and blessing buttons under each square (paladin).
-- Each button is a SecureActionButtonTemplate that casts one spell on that
-- square's player. The click comes from you, so it is allowed; the addon never
-- casts on its own and never presses keys. Buttons are created, re-pointed,
-- shown and hidden only out of combat (same rule as the squares).
--
-- Spells are cast by the client's own spell name (from C_Spell.GetSpellInfo),
-- which casts the highest rank you know. Divine Intervention needs Shift + click.
-- Blessings (second line): click = Blessing of X on that player,
-- Shift + click = Greater Blessing of X (that player's whole class).
--
-- 0.3.0: which buttons a player's frame shows, and how big they are.
--  * Per-player choice (db.memberHide[name][key] = true hides that button).
--    Default for anyone not customized: every button.
--  * Cleanse only: while a player has a debuff your Cleanse can remove, that
--    frame shows only the Cleanse button (db.cleanseOnly, default on).
--  * Buttons resize to how many show (LayoutPlan StripLayout). Line 1 holds the
--    spells, line 2 the blessings (as in 0.2.0); sized by the longer line.
-- Forever's secure environment has no aura access and state drivers only read
-- macro conditionals, so debuff-driven show/hide cannot run in combat. Rule:
--   out of combat: buttons are really shown, hidden, moved and resized;
--   in combat: nothing secure is touched. The buttons already on screen stay
--   where they are; the Cleanse button gets a cyan border (0.3.2) and the others dim
--   (SetAlpha and our own textures only). Anything that would need a show,
--   hide, move or resize is queued (F.pendingSecure) and applied when combat
--   ends (PLAYER_REGEN_ENABLED).

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

-- Fixed order, left to right. ids: every rank's spell id, highest first.
-- name: English fallback used only if the id lookup finds nothing.
-- Divine Intervention is last, away from the heals.
F.SPELL_SLOTS = {
    PALADIN = {
        { key = "cleanse", label = "C", name = "Cleanse", ids = { 4987 } },
        { key = "bop", label = "BoP", name = "Blessing of Protection", ids = { 10278, 5599, 1022 } },
        { key = "holylight", label = "HL", name = "Holy Light",
          ids = { 25292, 10329, 10328, 3472, 1042, 1026, 647, 639, 635 } },
        { key = "flash", label = "FoL", name = "Flash of Light", ids = { 19943, 19942, 19941, 19940, 19939, 19750 } },
        { key = "shock", label = "HS", name = "Holy Shock", ids = { 20930, 20929, 20473 } },
        { key = "layonhands", label = "LoH", name = "Lay on Hands", ids = { 10310, 2800, 633 } },
        { key = "di", label = "DI", name = "Divine Intervention", ids = { 19752 }, shiftOnly = true },
        -- Line 2: blessings. greater = the Shift + click spell.
        { key = "might", label = "BoM", name = "Blessing of Might", ids = { 25291, 19838, 19837, 19836, 19835, 19834, 19740 },
          greater = { name = "Greater Blessing of Might", ids = { 25916, 25782 } } },
        { key = "kings", label = "BoK", name = "Blessing of Kings", ids = { 20217 },
          greater = { name = "Greater Blessing of Kings", ids = { 25898 } } },
        { key = "wisdom", label = "BoW", name = "Blessing of Wisdom", ids = { 25290, 19854, 19853, 19852, 19850, 19742 },
          greater = { name = "Greater Blessing of Wisdom", ids = { 25918, 25894 } } },
    },
}

-- Debuff types each class can remove. Paladin: Cleanse (when known).
local CLASS_CURES = {
    PRIEST = { Magic = true, Disease = true },
    DRUID = { Curse = true, Poison = true },
    SHAMAN = { Poison = true, Disease = true },
    MAGE = { Curse = true },
}
local CLEANSE_CURES = { Magic = true, Disease = true, Poison = true }

F.cureSet = {}
F.resolvedSlots = nil
F.playerClass = nil

local bars = {}
F.spellBars = bars

local function Plain(v)
    return F.Plain(v)
end

-- true / false when the client can say; nil when no spellbook API answers.
local function IsKnown(id)
    local SB = _G.C_SpellBook
    if type(SB) ~= "table" then
        return nil
    end
    local fn = SB.IsSpellKnownOrInSpellBook or SB.IsSpellKnown
    if type(fn) ~= "function" then
        return nil
    end
    local ok, v = pcall(fn, id)
    if not ok then
        return nil
    end
    local p, tag = Plain(v)
    if tag ~= "ok" then
        return nil
    end
    return p == true
end

local function SpellInfo(idOrName)
    local S = _G.C_Spell
    if type(S) ~= "table" or type(S.GetSpellInfo) ~= "function" then
        return nil
    end
    local ok, info = pcall(S.GetSpellInfo, idOrName)
    if not ok or type(info) ~= "table" then
        return nil
    end
    local name, nTag = Plain(info.name)
    local id, iTag = Plain(info.spellID)
    local icon, cTag = Plain(info.iconID)
    return {
        name = (nTag == "ok" and type(name) == "string" and name ~= "") and name or nil,
        id = (iTag == "ok" and type(id) == "number") and id or nil,
        icon = (cTag == "ok" and (type(icon) == "number" or type(icon) == "string")) and icon or nil,
    }
end

-- Resolve one slot definition to { known, name, icon }.
local function ResolveDef(def)
    local anyAnswer = false
    for i = 1, #def.ids do
        local known = IsKnown(def.ids[i])
        if known ~= nil then
            anyAnswer = true
        end
        if known == true then
            local info = SpellInfo(def.ids[i]) or {}
            return { known = true, name = info.name or def.name, icon = info.icon, id = def.ids[i] }
        end
    end
    -- Forever may use different spell ids: look the spell up by name too.
    local byName = SpellInfo(def.name)
    if byName and byName.id then
        local known = IsKnown(byName.id)
        if known ~= nil then
            anyAnswer = true
        end
        if known == true then
            return { known = true, name = byName.name or def.name, icon = byName.icon, id = byName.id }
        end
    end
    if not anyAnswer then
        -- No spellbook API answered: keep the button usable; the game decides.
        return { known = true, name = def.name, icon = byName and byName.icon or nil, unverified = true }
    end
    return { known = false, name = def.name, icon = byName and byName.icon or nil }
end

local function PlayerClass()
    if not UnitClass then
        return nil
    end
    local _, file = UnitClass("player")
    local f, tag = Plain(file)
    if tag == "ok" and type(f) == "string" then
        return f
    end
    return nil
end

-- Out of combat only (called from LayoutFrames). Cheap: about 30 API calls.
function F.RefreshSpells()
    local class = PlayerClass()
    F.playerClass = class
    local defs = class and F.SPELL_SLOTS[class]
    if not defs then
        F.resolvedSlots = nil
        F.cureSet = CLASS_CURES[class or ""] or {}
        return
    end
    local out = {}
    local cures = {}
    for k = 1, #defs do
        local def = defs[k]
        local r = ResolveDef(def)
        r.def = def
        r.key = def.key
        r.label = def.label
        r.shiftOnly = def.shiftOnly == true
        if def.greater then
            r.greater = ResolveDef(def.greater)
        end
        if def.key == "cleanse" and r.known then
            cures = CLEANSE_CURES
        end
        out[k] = r
    end
    F.resolvedSlots = out
    F.cureSet = cures
end

-- Strip is shown when the setting is on and the player's class has spells.
function F.SpellBarWanted()
    local db = F.db
    if type(db) ~= "table" or db.spellBar == false then
        return false
    end
    local class = F.playerClass or PlayerClass()
    return class ~= nil and F.SPELL_SLOTS[class] ~= nil
end

local function ApplyAttributes(btn, slot)
    -- Clear every action first, then set exactly one.
    btn:SetAttribute("*type1", nil)
    btn:SetAttribute("*spell1", nil)
    btn:SetAttribute("type1", nil)
    btn:SetAttribute("spell1", nil)
    btn:SetAttribute("shift-type1", nil)
    btn:SetAttribute("shift-spell1", nil)
    if not slot or not slot.known or type(slot.name) ~= "string" then
        return
    end
    if slot.greater then
        -- Plain click: the single-player blessing. Shift + click: the Greater one.
        btn:SetAttribute("type1", "spell")
        btn:SetAttribute("spell1", slot.name)
        -- Greater not known yet: Shift + click casts the regular blessing too
        -- (set explicitly so it never depends on attribute fallback order).
        local g = slot.greater
        btn:SetAttribute("shift-type1", "spell")
        if g.known and type(g.name) == "string" then
            btn:SetAttribute("shift-spell1", g.name)
        else
            btn:SetAttribute("shift-spell1", slot.name)
        end
    elseif slot.shiftOnly then
        btn:SetAttribute("shift-type1", "spell")
        btn:SetAttribute("shift-spell1", slot.name)
    else
        btn:SetAttribute("*type1", "spell")
        btn:SetAttribute("*spell1", slot.name)
    end
end

local function PaintButton(btn, slot)
    local known = slot and slot.known
    if slot and slot.icon and btn.icon.SetTexture then
        btn.icon:SetTexture(slot.icon)
        btn.icon:Show()
        btn.text:Hide()
    else
        btn.icon:Hide()
        if btn.text.SetText then
            btn.text:SetText(slot and slot.label or "")
        end
        btn.text:Show()
    end
    if btn.icon.SetDesaturated then
        btn.icon:SetDesaturated(not known)
    end
    btn:SetAlpha(known and 1 or 0.3)
    if slot and slot.shiftOnly then
        btn.edge:SetColorTexture(0.90, 0.75, 0.20, 1)
    elseif slot and slot.greater then
        btn.edge:SetColorTexture(0.30, 0.45, 0.75, 1)
    else
        btn.edge:SetColorTexture(0.05, 0.05, 0.06, 1)
    end
end

-- 0.3.2: the Cleanse glow is cyan (0.30, 0.90, 1.00), not gold: Divine Intervention's
-- Shift-only edge is gold (0.90, 0.75, 0.20) and is always on, so a gold glow did
-- not stand out. It is 3 px instead of 2. DI's edge is unchanged.
F.CLEANSE_GLOW_COLOR = { 0.30, 0.90, 1.00 }
F.CLEANSE_GLOW_PX = 3

local function MakeSpellButton(i, k, parent, prefix)
    local btn = CreateFrame("Button", (prefix or "ForeverRaidFramesSpell") .. i .. "_" .. k, parent or F.container, "SecureActionButtonTemplate")
    btn:RegisterForClicks("AnyUp")
    -- 0.6.3 (Tim, Dec 11 2026: no spell button cast when clicked): the client runs
    -- an addon secure action button on mouse-down when the ActionButtonUseKeyDown
    -- CVar is on and on mouse-up when it is off (SecureTemplates.lua
    -- SecureActionButton_OnClick; addon buttons never get isSecureAction). With
    -- only up-clicks registered, key-down players got nothing. useOnKeyDown =
    -- false makes the click run on mouse-up whatever the CVar says, the same as a
    -- mouse click on Blizzard's own action buttons (ActionButton.lua
    -- TriggerSecureClick passes isSecureAction = true). Set once, out of combat.
    btn:SetAttribute("useOnKeyDown", false)
    local edge = btn:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(0.05, 0.05, 0.06, 1)
    btn.edge = edge
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    btn.icon = icon
    local text = btn:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(GameFontHighlightSmall)
    text:SetPoint("CENTER")
    text:SetWordWrap(false)
    btn.text = text
    -- 0.3.0: border drawn inside the button (our own textures, so it can
    -- be shown or hidden in combat). Cyan since 0.3.2 (see below). Cleanse glows while a debuff it removes
    -- is on that player.
    btn.glow = {}
    for e = 1, 4 do
        local t = btn:CreateTexture(nil, "OVERLAY")
        t:SetDrawLayer("OVERLAY", 3)
        t:SetColorTexture(F.CLEANSE_GLOW_COLOR[1], F.CLEANSE_GLOW_COLOR[2], F.CLEANSE_GLOW_COLOR[3], 1)
        t:Hide()
        btn.glow[e] = t
    end
    local g = btn.glow
    g[1]:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    g[1]:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    g[1]:SetHeight(F.CLEANSE_GLOW_PX)
    g[2]:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    g[2]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    g[2]:SetHeight(F.CLEANSE_GLOW_PX)
    g[3]:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    g[3]:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    g[3]:SetWidth(F.CLEANSE_GLOW_PX)
    g[4]:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    g[4]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    g[4]:SetWidth(F.CLEANSE_GLOW_PX)
    btn._slotIndex = k
    btn:SetScript("OnEnter", function(self)
        local slot = F.resolvedSlots and F.resolvedSlots[self._slotIndex]
        if not slot or not GameTooltip then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(slot.name or "")
        if not slot.known then
            GameTooltip:AddLine("Not known on this character.", 0.6, 0.6, 0.6)
        elseif slot.shiftOnly then
            GameTooltip:AddLine("Shift + click to cast. A plain click does nothing.", 1, 0.82, 0)
        elseif slot.greater then
            GameTooltip:AddLine("Click: this player.", 0.8, 0.8, 0.8)
            if slot.greater.known then
                GameTooltip:AddLine("Shift + click: " .. tostring(slot.greater.name) .. " (whole class).", 0.6, 0.75, 1)
            else
                GameTooltip:AddLine(tostring(slot.greater.name) .. " not known yet; Shift + click casts the regular blessing.", 0.6, 0.6, 0.6)
            end
        else
            GameTooltip:AddLine("Click to cast on this player.", 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        if GameTooltip and GameTooltip.Hide then
            GameTooltip:Hide()
        end
    end)
    return btn
end

-- 0.4.0: i is a main square index (1..40) or a pinned frame key ("pin1".."pin10").
-- A pinned frame's strip lives in that pinned frame (parent), with its own names.
local function EnsureBar(i, parent)
    if bars[i] then
        return bars[i]
    end
    local pinSlot = type(i) == "string" and i:match("^pin(%d+)$")
    local holderName = pinSlot and ("ForeverRaidFramesPinStrip" .. pinSlot) or ("ForeverRaidFramesStrip" .. i)
    local prefix = pinSlot and "ForeverRaidFramesPinSpell" or "ForeverRaidFramesSpell"
    local holder = CreateFrame("Frame", holderName, parent or F.container)
    local bg = holder:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.07, 0.08, 0.10, 1)
    holder.bg = bg
    local bar = { holder = holder, buttons = {} }
    for k = 1, L.STRIP_SLOTS do
        -- Main squares: buttons stay children of the container (as in 0.3.2).
        -- Pinned frames: children of that pinned frame.
        bar.buttons[k] = MakeSpellButton(pinSlot or i, k, pinSlot and parent or nil, prefix)
        bar.buttons[k]:Hide()
    end
    holder:Hide()
    bars[i] = bar
    return bar
end

function F.HideSpellBar(i)
    local bar = bars[i]
    if not bar then
        return
    end
    if F.InLockdown() then
        return
    end
    for k = 1, #bar.buttons do
        local b = bar.buttons[k]
        b:SetAttribute("unit", nil)
        b:Hide()
    end
    bar.holder:Hide()
    bar.root = nil
    bar.applied = nil
    bar.cure = nil
end

local function CleanseOnlyOn()
    return not (F.db and F.db.cleanseOnly == false)
end

local function SameList(a, b)
    if a == b then
        return true
    end
    if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then
        return false
    end
    for i = 1, #a do
        if a[i] ~= b[i] then
            return false
        end
    end
    return true
end

-- Slot indices this player's frame should show right now, and whether the
-- Cleanse-only rule is active for them.
local function Desired(bar)
    local slots = F.resolvedSlots or {}
    local keys = {}
    for k = 1, #slots do
        keys[k] = slots[k].key
    end
    local cureOn = bar.cure ~= nil and CleanseOnlyOn()
    -- 0.4.0: a pinned frame uses its own saved choice (F.PinHidden), never the
    -- main square's choice for that player.
    local hidden
    if bar.pin then
        hidden = F.PinHidden and F.PinHidden(bar.pin) or nil
    else
        hidden = F.MemberHidden and F.MemberHidden(bar.name) or nil
    end
    return L.VisibleSlots(keys, hidden, cureOn, "cleanse"), cureOn
end

-- Looks only: alpha, desaturation and our own border textures. Allowed in combat.
-- 0.3.1: the Cleanse look (glow on Cleanse, dim the rest) is only painted when the
-- Cleanse button is really on this frame. If Cleanse is hidden for this player and
-- a removable debuff appears in combat there is no Cleanse button to point at, so
-- the buttons keep their normal look (no dim) until combat ends and the frame
-- switches to Cleanse only (ApplyBar queues that).
local function PaintLook(bar, cureOn)
    local slots = F.resolvedSlots
    -- 0.4.0: a pinned frame whose player is not on that unit any more (roster
    -- changed in combat): every button dim, no glow, until combat ends.
    if bar.stale then
        for k = 1, #bar.buttons do
            local b = bar.buttons[k]
            b:SetAlpha(0.15)
            if b.icon.SetDesaturated then
                b.icon:SetDesaturated(true)
            end
            for e = 1, 4 do
                b.glow[e]:Hide()
            end
        end
        return
    end
    local set = {}
    for _, k in ipairs(bar.applied or {}) do
        set[k] = true
    end
    if cureOn then
        local onFrame = false
        for k = 1, #bar.buttons do
            if set[k] and slots and slots[k] and slots[k].key == "cleanse" then
                onFrame = true
            end
        end
        cureOn = onFrame
    end
    for k = 1, #bar.buttons do
        local b = bar.buttons[k]
        local slot = slots and slots[k]
        local glow = false
        if set[k] and slot then
            local known = slot.known
            if cureOn then
                if slot.key == "cleanse" then
                    glow = true
                    b:SetAlpha(1)
                    if b.icon.SetDesaturated then
                        b.icon:SetDesaturated(not known)
                    end
                else
                    b:SetAlpha(known and 0.22 or 0.12)
                    if b.icon.SetDesaturated then
                        b.icon:SetDesaturated(true)
                    end
                end
            else
                b:SetAlpha(known and 1 or 0.3)
                if b.icon.SetDesaturated then
                    b.icon:SetDesaturated(not known)
                end
            end
        end
        for e = 1, 4 do
            if glow then
                b.glow[e]:Show()
            else
                b.glow[e]:Hide()
            end
        end
    end
end

-- Move, size, show and hide the buttons of bar i for what it should show now.
-- In combat only the looks change; the rest is queued for PLAYER_REGEN_ENABLED.
local function ApplyBar(i)
    local bar = bars[i]
    if not bar or not bar.root or not F.resolvedSlots then
        return
    end
    local desired, cureOn = Desired(bar)
    if F.InLockdown() then
        PaintLook(bar, cureOn)
        if not SameList(desired, bar.applied) then
            F.pendingSecure = true
        end
        return
    end
    local slots = F.resolvedSlots
    -- Line 1 = spells, line 2 = blessings, after per-player hiding (0.3.1).
    local nSpells, nBless = 0, 0
    for p = 1, #desired do
        if L.SlotLine(desired[p]) == 1 then
            nSpells = nSpells + 1
        else
            nBless = nBless + 1
        end
    end
    local rects = L.StripLayout(bar.size, nSpells, nBless)
    local pos = {}
    for p = 1, #desired do
        pos[desired[p]] = rects[p]
    end
    for k = 1, #bar.buttons do
        local b = bar.buttons[k]
        local r = pos[k]
        if r and slots[k] then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", bar.root, "TOPLEFT", bar.rect.x + r.x, -(bar.rect.y + r.y))
            b:SetSize(r.w, r.h)
            b:Show()
        else
            b:Hide()
        end
    end
    bar.applied = desired
    PaintLook(bar, cureOn)
end

-- Out of combat only. root: the window; rect: this square's strip rect.
-- 0.4.0 opts (pinned frames): { name = player name, pin = pinned name, parent = frame }.
function F.LayoutSpellBar(i, root, size, rect, unit, opts)
    if F.InLockdown() then
        F.pendingSecure = true
        return
    end
    local slots = F.resolvedSlots
    if not slots then
        F.HideSpellBar(i)
        return
    end
    local bar = EnsureBar(i, opts and opts.parent or nil)
    local name
    if opts then
        name = opts.name
    else
        local sq = F.buttons and F.buttons[i]
        name = sq and sq._name or nil
    end
    if bar.unit ~= unit or bar.name ~= name then
        bar.cure = nil
    end
    bar.root, bar.size, bar.rect, bar.unit, bar.name = root, size, rect, unit, name
    bar.pin = opts and opts.pin or nil
    bar.stale = nil
    bar.holder:ClearAllPoints()
    bar.holder:SetPoint("TOPLEFT", root, "TOPLEFT", rect.x, -rect.y)
    bar.holder:SetSize(rect.w, rect.h)
    bar.holder:Show()
    for k = 1, #bar.buttons do
        local b = bar.buttons[k]
        local slot = slots[k]
        b:SetAttribute("unit", unit)
        ApplyAttributes(b, slot)
        PaintButton(b, slot)
    end
    bar.applied = nil
    ApplyBar(i)
end

-- Called by Frames.lua for every aura read: the removable debuff type on this
-- player's square (nil = none, or auras not readable).
function F.SetMemberCure(i, cure)
    local bar = bars[i]
    if not bar or not bar.root then
        return
    end
    if cure ~= nil and not F.CanCure(cure) then
        cure = nil
    end
    if bar.cure == cure then
        return
    end
    bar.cure = cure
    ApplyBar(i)
end

-- A square's name arrived or changed.
function F.SetMemberName(i, name)
    local bar = bars[i]
    if not bar or not bar.root or bar.name == name then
        return
    end
    bar.name = name
    ApplyBar(i)
end

-- A player's choice changed (picker, reset): redo every frame with that name.
function F.ApplyMember(name)
    for i, bar in pairs(bars) do
        if bar.root and not bar.pin and bar.name == name then
            ApplyBar(i)
        end
    end
end

-- 0.4.0: a pinned frame's own choice changed: redo that pinned frame only.
function F.ApplyPin(pinName)
    for i, bar in pairs(bars) do
        if bar.root and bar.pin == pinName then
            ApplyBar(i)
        end
    end
end

-- 0.4.0: mark a pinned frame's strip as pointing at the wrong player (roster
-- changed in combat) or fine again. Looks only, so allowed in combat.
function F.SetBarStale(i, stale)
    local bar = bars[i]
    if not bar or not bar.root then
        return
    end
    stale = stale and true or nil
    if bar.stale == stale then
        return
    end
    bar.stale = stale
    PaintLook(bar, bar.cure ~= nil and CleanseOnlyOn())
end

-- Cleanse-only setting changed, or everything reset.
function F.ApplyAllBars()
    for i, bar in pairs(bars) do
        if bar.root then
            ApplyBar(i)
        end
    end
end

-- What a player's frame is showing and why (for /frf log and the sim).
function F.BarState(i)
    local bar = bars[i]
    if not bar then
        return nil
    end
    return { applied = bar.applied, cure = bar.cure, name = bar.name, size = bar.size, pin = bar.pin, stale = bar.stale, unit = bar.unit }
end

-- Dispel highlight: true when this debuff type is one you can remove.
function F.CanCure(dispelName)
    return type(dispelName) == "string" and F.cureSet and F.cureSet[dispelName] == true
end
