-- ForeverRaidFrames 0.2.0 — spell and blessing buttons under each square (paladin).
-- Each button is a SecureActionButtonTemplate that casts one spell on that
-- square's player. The click comes from you, so it is allowed; the addon never
-- casts on its own and never presses keys. Buttons are created, re-pointed,
-- shown and hidden only out of combat (same rule as the squares).
--
-- Spells are cast by the client's own spell name (from C_Spell.GetSpellInfo),
-- which casts the highest rank you know. Divine Intervention needs Shift + click.
-- Blessings (second line): click = Blessing of X on that player,
-- Shift + click = Greater Blessing of X (that player's whole class).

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

local function MakeSpellButton(i, k)
    local btn = CreateFrame("Button", "ForeverRaidFramesSpell" .. i .. "_" .. k, F.container, "SecureActionButtonTemplate")
    btn:RegisterForClicks("AnyUp")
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

local function EnsureBar(i)
    if bars[i] then
        return bars[i]
    end
    local holder = CreateFrame("Frame", "ForeverRaidFramesStrip" .. i, F.container)
    local bg = holder:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.07, 0.08, 0.10, 1)
    holder.bg = bg
    local bar = { holder = holder, buttons = {} }
    for k = 1, L.STRIP_SLOTS do
        bar.buttons[k] = MakeSpellButton(i, k)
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
end

-- Out of combat only. root: the window; rect: this square's strip rect.
function F.LayoutSpellBar(i, root, size, rect, unit)
    if F.InLockdown() then
        F.pendingSecure = true
        return
    end
    local slots = F.resolvedSlots
    if not slots then
        F.HideSpellBar(i)
        return
    end
    local bar = EnsureBar(i)
    bar.holder:ClearAllPoints()
    bar.holder:SetPoint("TOPLEFT", root, "TOPLEFT", rect.x, -rect.y)
    bar.holder:SetSize(rect.w, rect.h)
    bar.holder:Show()
    for k = 1, #bar.buttons do
        local b = bar.buttons[k]
        local slot = slots[k]
        local br = L.StripButtonRect(size, k)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", root, "TOPLEFT", rect.x + br.x, -(rect.y + br.y))
        b:SetSize(br.w, br.h)
        b:SetAttribute("unit", unit)
        ApplyAttributes(b, slot)
        PaintButton(b, slot)
        if slot then
            b:Show()
        else
            b:Hide()
        end
    end
end

-- Dispel highlight: true when this debuff type is one you can remove.
function F.CanCure(dispelName)
    return type(dispelName) == "string" and F.cureSet and F.cureSet[dispelName] == true
end
