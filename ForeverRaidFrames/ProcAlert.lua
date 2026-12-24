-- ForeverRaidFrames 0.2.0 — proc alerts (paladin).
-- While a watched proc buff is on you (Infusion of Light: Holy Shock or Flash of
-- Light crits cut the next Holy Light's cast time), its icon and name stay on
-- screen, gently pulsing, until the buff is used or ends.
-- Same rules as the cooldown flash: only in combat, only in a party or raid.
-- 0.6.12: the raid frames being hidden does not stop this. The master switch
-- does. Buffs are read with the aura rule from 0.1.6
-- (lesson 37): C_Secrets predicate first, pcall backstop, stop on a raise.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

-- Matched by buff name (Forever's own spell ids are not confirmed).
F.PROC_WATCH = {
    PALADIN = {
        { key = "infusion", name = "Infusion of Light", on = true },
    },
}

local BUFF_SCAN_MAX = 40
local PULSE_TIME = 0.8

local function Plain(v)
    return F.Plain(v)
end

local function Field(t, k)
    if t == nil then
        return nil
    end
    local ok, v = pcall(function()
        return t[k]
    end)
    if not ok then
        return nil
    end
    local p, tag = Plain(v)
    if tag == "ok" then
        return p
    end
    return nil
end

function F.ProcList()
    if not UnitClass then
        return nil
    end
    local _, file = UnitClass("player")
    local f, tag = Plain(file)
    if tag ~= "ok" or type(f) ~= "string" then
        return nil
    end
    return F.PROC_WATCH[f]
end

function F.ProcOn(key)
    local fdb = F.FlashDB and F.FlashDB()
    if not fdb then
        return false
    end
    if type(fdb.procs) ~= "table" then
        fdb.procs = {}
    end
    local v = fdb.procs[key]
    if v ~= nil then
        return v == true
    end
    local list = F.ProcList() or {}
    for i = 1, #list do
        if list[i].key == key then
            return list[i].on == true
        end
    end
    return false
end

function F.SetProcOn(key, on)
    local fdb = F.FlashDB and F.FlashDB()
    if not fdb then
        return
    end
    if type(fdb.procs) ~= "table" then
        fdb.procs = {}
    end
    fdb.procs[key] = on and true or false
    F.Save()
    F.ScanProcs()
end

-- ---------------------------------------------------------------- popup
local popup

local function EnsurePopup()
    if popup then
        return popup
    end
    popup = CreateFrame("Frame", "ForeverRaidFramesProcAlert", UIParent)
    popup:SetFrameStrata("HIGH")
    popup:SetSize(240, 84)
    popup:SetPoint("CENTER", UIParent, "CENTER", 0, 250) -- moved by F.ApplyAlertLook
    popup:SetMovable(true)
    popup:SetClampedToScreen(true)
    if F.ArmAlertDrag then
        F.ArmAlertDrag(popup, function(self)
            if F.SaveLiveAlertPlace then
                F.SaveLiveAlertPlace("proc", self, 0)
            end
        end)
    else
        popup:EnableMouse(true)
    end
    local glow = popup:CreateTexture(nil, "BACKGROUND")
    glow:SetSize(52, 52)
    glow:SetPoint("TOP", popup, "TOP", 0, 2)
    glow:SetColorTexture(0.45, 0.80, 1.00, 0.95)
    popup.glow = glow
    local icon = popup:CreateTexture(nil, "ARTWORK")
    icon:SetSize(44, 44)
    icon:SetPoint("CENTER", glow, "CENTER", 0, 0)
    popup.icon = icon
    local text = popup:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(GameFontNormalLarge)
    text:SetPoint("TOP", glow, "BOTTOM", 0, -6)
    text:SetWordWrap(false)
    text:SetTextColor(0.55, 0.85, 1.00, 1)
    popup.text = text
    popup:Hide()
    return popup
end
F.EnsureProcFrame = EnsurePopup

local function HidePopup()
    if F.alertPreview then
        return -- the preview is showing this frame
    end
    if popup then
        popup:SetScript("OnUpdate", nil)
        if F.FinishAlertDrag then
            F.FinishAlertDrag(popup, function(self)
                if F.SaveLiveAlertPlace then
                    F.SaveLiveAlertPlace("proc", self, 0)
                end
            end)
        end
        popup:Hide()
    end
    F.procShown = nil
end

local function ShowPopup(name, icon)
    if F.alertPreview then
        return -- the preview is open: leave the sample alone
    end
    local p = EnsurePopup()
    if F.ArmAlertDrag then
        F.ArmAlertDrag(p, function(self)
            if F.SaveLiveAlertPlace then
                F.SaveLiveAlertPlace("proc", self, 0)
            end
        end)
    elseif p.EnableMouse then
        p:EnableMouse(true)
    end
    if F.procShown == name and p:IsShown() then
        return
    end
    local look = F.ApplyAlertLook and F.ApplyAlertLook("proc", p) or 1
    if icon then
        p.icon:SetTexture(icon)
        p.icon:Show()
    else
        p.icon:Hide()
    end
    p.text:SetText(name or "")
    p.t = 0
    p:SetAlpha(look)
    p:Show()
    p:SetScript("OnUpdate", function(self, dt)
        self.t = ((self.t or 0) + (dt or 0)) % (PULSE_TIME * 2)
        local x = self.t / PULSE_TIME
        if x > 1 then
            x = 2 - x
        end
        self:SetAlpha((0.65 + 0.35 * x) * look)
    end)
    F.procShown = name
    F.procShowCount = (F.procShowCount or 0) + 1
    F.Log("proc", tostring(name))
end

-- Test button: show for a moment whatever the rules.
function F.TestProcPopup()
    local list = F.ProcList() or {}
    local name = list[1] and list[1].name or "Infusion of Light"
    local icon
    local S = _G.C_Spell
    if type(S) == "table" and type(S.GetSpellInfo) == "function" then
        local ok, info = pcall(S.GetSpellInfo, name)
        if ok and info ~= nil then
            icon = Field(info, "iconID")
            local id = Field(info, "spellID")
            if not icon and F.SpellTexture then
                icon = F.SpellTexture(id)
            end
        end
    end
    ShowPopup(name, icon)
end

-- ---------------------------------------------------------------- scan
function F.ProcActive()
    if not F.FlashActive or not F.FlashActive() then
        return false -- off, solo, master switch off, or no list for this class
    end
    if not (F.FlashInCombat and F.FlashInCombat()) then
        return false
    end
    return F.ProcList() ~= nil
end

function F.ScanProcs()
    if not F.ProcActive() then
        HidePopup()
        return
    end
    local list = F.ProcList()
    local want = {}
    local any = false
    for i = 1, #list do
        if F.ProcOn(list[i].key) then
            want[list[i].name] = true
            any = true
        end
    end
    if not any then
        HidePopup()
        return
    end
    local found, foundIcon
    for i = 1, BUFF_SCAN_MAX do
        local st, aura = F.ReadPlayerBuff(i)
        if st == "end" or st == "error" or st == "blocked" then
            break
        end
        if st == "ok" then
            local name = Field(aura, "name")
            if type(name) == "string" and want[name] then
                found = name
                foundIcon = Field(aura, "icon")
                break
            end
        end
        -- "secret": skip this index, keep reading the plain ones.
    end
    if found then
        ShowPopup(found, foundIcon)
    else
        HidePopup()
    end
end

function F.StopProcAlerts()
    HidePopup()
end
