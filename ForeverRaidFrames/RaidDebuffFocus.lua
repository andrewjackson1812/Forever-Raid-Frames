-- ForeverRaidFrames 0.6.20 — Raid Debuff Focus window, options, and scan.
-- Off by default. Spell ids and names may be secret in combat on Forever
-- 1.60.1: never compare a secret. Plain values filter against the checked
-- list. Secret values fall back to HARMFUL|RAID_IN_COMBAT and go straight
-- to SetText / SetTexture.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local RD = _G.ForeverRaidFrames_RaidDebuffData

local PREFIX = "ForeverRaidFramesRaidDebuff"
local PANEL = "ForeverRaidFramesRaidDebuffPanel"
local FALLBACK_ICON = 134400

local ev = CreateFrame("Frame", PREFIX .. "Events")
F.raidDebuffEventFrame = ev

local S = {
    eventsOn = false,
    dirty = false,
    ooc = false,
    shown = 0,
    fallback = false,
    page = 1,
    frame = nil,
    rows = {},
}
F.raidDebuffState = S

local panel, ui

local function Plain(v)
    return F.Plain(v)
end

local function SecretFlag(v)
    local fn = _G.issecretvalue
    if type(fn) ~= "function" then
        return false
    end
    local ok, flag = pcall(fn, v)
    return ok and flag == true
end

local function Field(t, k)
    local ok, v = pcall(function()
        return t[k]
    end)
    if not ok then
        return nil, false
    end
    return v, true
end

local function SafeSetText(fs, value)
    if not fs or not fs.SetText then
        return
    end
    if SecretFlag(value) then
        pcall(fs.SetText, fs, value)
        return
    end
    if value == nil then
        fs:SetText("")
        return
    end
    fs:SetText(value)
end

local function SafeSetTexture(tex, value)
    if not tex or not tex.SetTexture then
        return
    end
    if SecretFlag(value) then
        pcall(tex.SetTexture, tex, value)
        return
    end
    local p, tag = Plain(value)
    if tag == "ok" and (type(p) == "string" or type(p) == "number") then
        tex:SetTexture(p)
        return
    end
    tex:SetTexture(FALLBACK_ICON)
end

local function Now()
    if type(GetTime) ~= "function" then
        return 0
    end
    local t = GetTime()
    local p, tag = Plain(t)
    if tag == "ok" and type(p) == "number" then
        return p
    end
    return 0
end

local function InCombat()
    if F.FlashInCombat then
        return F.FlashInCombat()
    end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then
        return true
    end
    if type(UnitAffectingCombat) == "function" then
        local v, tag = Plain(UnitAffectingCombat("player"))
        return tag == "ok" and v == true
    end
    return false
end

function F.RaidDebuffDB()
    local db = F.db
    if type(db) ~= "table" then
        return RD.Defaults()
    end
    if type(db.raidDebuffs) ~= "table" then
        db.raidDebuffs = RD.NormalizeDB(nil)
    end
    return db.raidDebuffs
end

function F.NormalizeRaidDebuffs(db)
    db = db or F.db
    if type(db) ~= "table" then
        return
    end
    db.raidDebuffs = RD.NormalizeDB(db.raidDebuffs)
end

function F.RaidDebuffOn()
    return F.RaidDebuffDB().enabled == true
end

local function Save()
    if F.Save then
        F.Save()
    end
end

local function RefreshPanel()
    if F.RefreshRaidDebuffPanel then
        F.RefreshRaidDebuffPanel()
    end
end

-- ---------------------------------------------------------------- units
local function UnitExistsPlain(unit)
    if type(UnitExists) ~= "function" then
        return unit == "player"
    end
    local ok, v = pcall(UnitExists, unit)
    if not ok then
        return false
    end
    local p, tag = Plain(v)
    return tag == "ok" and p == true
end

function F.RaidDebuffUnits()
    local units = { "player" }
    local inRaid = false
    if type(IsInRaid) == "function" then
        local v, tag = Plain(IsInRaid())
        inRaid = tag == "ok" and v == true
    end
    if inRaid then
        for i = 1, 40 do
            local u = "raid" .. i
            if UnitExistsPlain(u) then
                units[#units + 1] = u
            end
        end
        return units
    end
    local inGroup = false
    if type(IsInGroup) == "function" then
        local v, tag = Plain(IsInGroup())
        inGroup = tag == "ok" and v == true
    elseif F.InGroup then
        inGroup = F.InGroup() == true
    end
    if inGroup then
        for i = 1, 4 do
            local u = "party" .. i
            if UnitExistsPlain(u) then
                units[#units + 1] = u
            end
        end
    end
    return units
end

-- ---------------------------------------------------------------- aura reads
local function ReadAuraList(unit, filter)
    local CU = _G.C_UnitAuras
    if type(CU) ~= "table" then
        return nil, "noapi"
    end
    if type(CU.GetUnitAuras) == "function" then
        local ok, list = pcall(CU.GetUnitAuras, unit, filter, 40)
        if not ok then
            return nil, "error"
        end
        local _, tag = Plain(list)
        if tag == "secret" then
            return nil, "secret"
        end
        if tag == "ok" and type(list) == "table" then
            return list, "ok"
        end
        return {}, "ok"
    end
    local byIndex = CU.GetDebuffDataByIndex or CU.GetAuraDataByIndex
    if type(byIndex) ~= "function" then
        return nil, "noapi"
    end
    local list = {}
    for i = 1, 40 do
        local ok, aura = pcall(byIndex, unit, i, filter)
        if not ok then
            return nil, "error"
        end
        if aura == nil then
            break
        end
        local _, tag = Plain(aura)
        if tag == "secret" then
            return nil, "secret"
        end
        list[#list + 1] = aura
    end
    return list, "ok"
end

local function AuraSecretIdentity(aura)
    local spellId = Field(aura, "spellId")
    local name = Field(aura, "name")
    local _, idTag = Plain(spellId)
    local _, nameTag = Plain(name)
    return idTag == "secret" or nameTag == "secret"
end

local function CollectFromList(list, unit, db, forceShow, out, zoneRaid)
    if type(list) ~= "table" then
        return false
    end
    local sawSecret = false
    for i = 1, 40 do
        local aura, okf = Field(list, i)
        if not okf then
            break
        end
        local _, auraTag = Plain(aura)
        if auraTag == "nil" then
            break
        end
        if auraTag == "secret" then
            sawSecret = true
        elseif auraTag == "ok" and type(aura) == "table" then
            if forceShow then
                -- Fallback path: SetText / SetTexture accept secret values.
                out[#out + 1] = { unit = unit, aura = aura, fallback = true }
            elseif AuraSecretIdentity(aura) then
                sawSecret = true
            else
                local spellId = Field(aura, "spellId")
                local name = Field(aura, "name")
                local idPlain = Plain(spellId)
                local namePlain = Plain(name)
                if RD.MatchAnyChecked(db, idPlain, namePlain, zoneRaid) then
                    out[#out + 1] = { unit = unit, aura = aura, fallback = false }
                end
            end
        end
        if #out >= 40 then
            break
        end
    end
    return sawSecret
end

function F.RaidDebuffScan()
    S.dirty = false
    S.scans = (S.scans or 0) + 1
    local db = F.RaidDebuffDB()
    local found = {}
    local usedFallback = false
    local units = F.RaidDebuffUnits()
    local zoneRaid = F.RaidDebuffZoneKey and F.RaidDebuffZoneKey() or nil
    for u = 1, #units do
        local unit = units[u]
        local list, state = ReadAuraList(unit, RD.FILTER_HARMFUL)
        local needFallback = state ~= "ok"
        if state == "ok" then
            local before = #found
            local sawSecret = CollectFromList(list, unit, db, false, found, zoneRaid)
            if sawSecret then
                needFallback = true
                -- Drop any rows we just added for this unit; the fallback
                -- list is the one we can show without comparing secrets.
                for i = #found, before + 1, -1 do
                    found[i] = nil
                end
            end
        end
        if needFallback then
            usedFallback = true
            local raidList, raidState = ReadAuraList(unit, RD.FILTER_RAID)
            if raidState == "ok" then
                CollectFromList(raidList, unit, db, true, found, zoneRaid)
            end
        end
        if #found >= db.maxRows then
            break
        end
    end
    S.fallback = usedFallback
    F.RaidDebuffShowRows(found, false)
    return usedFallback and "fallback" or "ok"
end

-- ---------------------------------------------------------------- window
local function PaintBorder(row, dispel)
    local c = RD.DISPEL_COLORS[dispel] or RD.DISPEL_COLORS.None
    if row.border then
        row.border:SetColorTexture(c[1], c[2], c[3], 1)
    end
end

local function MakeFocusRow(parent, i)
    local rect = RD.FocusRowRect(i)
    local row = CreateFrame("Frame", PREFIX .. "Row" .. i, parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    row:SetSize(rect.w, rect.h)
    row.border = row:CreateTexture(nil, "BACKGROUND")
    row.border:SetAllPoints()
    -- S2: dark inner fill inset 2 px so the dispel color reads as a border.
    row.bg = row:CreateTexture(nil, "BORDER")
    row.bg:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -2)
    row.bg:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -2, 2)
    row.bg:SetColorTexture(0.06, 0.07, 0.09, 0.95)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("LEFT", row, "LEFT", 3, 0)
    row.icon:SetSize(20, 20)
    row.nameText = row:CreateFontString(nil, "OVERLAY")
    row.nameText:SetFontObject(GameFontHighlightSmall or GameFontNormal)
    row.nameText:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.nameText:SetWidth(110)
    row.nameText:SetJustifyH("LEFT")
    row.onText = row:CreateFontString(nil, "OVERLAY")
    row.onText:SetFontObject(GameFontHighlightSmall or GameFontNormal)
    row.onText:SetPoint("LEFT", row, "LEFT", 140, 0)
    row.onText:SetWidth(100)
    row.onText:SetJustifyH("LEFT")
    row.timeText = row:CreateFontString(nil, "OVERLAY")
    row.timeText:SetFontObject(GameFontHighlightSmall or GameFontNormal)
    row.timeText:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.timeText:SetWidth(36)
    row.timeText:SetJustifyH("RIGHT")
    row:Hide()
    return row
end

local function PlaceFocus(f)
    local db = F.RaidDebuffDB()
    f:ClearAllPoints()
    local p = db.pos
    if type(p) == "table" and type(p.point) == "string" then
        f:SetPoint(p.point, UIParent, p.relPoint or p.point, p.x or 0, p.y or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", -280, 40)
    end
end

local function SaveFocusPlace(f)
    if not f or not f.GetPoint then
        return
    end
    local point, _, relPoint, x, y = f:GetPoint(1)
    local db = F.RaidDebuffDB()
    if type(point) == "string" and type(x) == "number" and type(y) == "number" then
        db.pos = { point = point, relPoint = relPoint or point, x = x, y = y }
        Save()
    end
end

local function ArmFocus(f)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    if f.SetDontSavePosition then
        f:SetDontSavePosition(true)
    end
    f:SetScript("OnDragStart", function(self)
        self.isDragging = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.isDragging = false
        SaveFocusPlace(self)
    end)
    f:SetScript("OnHide", function(self)
        if self.isDragging then
            self:StopMovingOrSizing()
            self.isDragging = false
            SaveFocusPlace(self)
        end
    end)
end

local function BuildFocus()
    local f = CreateFrame("Frame", PREFIX .. "Focus", UIParent)
    f:SetFrameStrata("HIGH")
    local w, h = RD.FocusSize(F.RaidDebuffDB().maxRows)
    f:SetSize(w, h)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.07, 0.09, 0.88)
    f.bg = bg
    f.title = f:CreateFontString(nil, "OVERLAY")
    f.title:SetFontObject(GameFontNormal)
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -4)
    f.title:SetText("Raid Debuff Focus")
    f.rows = {}
    for i = 1, RD.ROWS_MAX do
        f.rows[i] = MakeFocusRow(f, i)
    end
    ArmFocus(f)
    f:Hide()
    S.frame = f
    PlaceFocus(f)
    return f
end

local function FocusFrame()
    return S.frame or BuildFocus()
end

function F.RaidDebuffFrame()
    return S.frame
end

local function SizeFocus(f)
    local db = F.RaidDebuffDB()
    local w, h = RD.FocusSize(db.maxRows)
    f:SetSize(w, h)
    f:SetScale(db.scale)
end

local function UnitLabel(unit)
    if type(UnitName) ~= "function" then
        return unit
    end
    local ok, name = pcall(UnitName, unit)
    if not ok then
        return unit
    end
    return name
end

local function FillLiveRow(row, item)
    local aura = item.aura
    local name = Field(aura, "name")
    local icon = Field(aura, "icon")
    local dur = Field(aura, "duration")
    local exp = Field(aura, "expirationTime")
    local dispel = Field(aura, "dispelName")
    SafeSetText(row.nameText, name)
    SafeSetTexture(row.icon, icon)
    local who = UnitLabel(item.unit)
    if SecretFlag(who) then
        pcall(row.onText.SetText, row.onText, who)
    else
        local plainWho = Plain(who)
        if type(plainWho) == "string" then
            row.onText:SetText("On: " .. plainWho)
        else
            row.onText:SetText("On:")
        end
    end
    local d, dTag = Plain(dur)
    local x, xTag = Plain(exp)
    if dTag == "ok" and xTag == "ok" and type(d) == "number" and type(x) == "number" and x > 0 then
        local left = x - Now()
        if left < 0 then
            left = 0
        end
        row.timeText:SetText(string.format("%.0fs", left))
        row.endAt = x
    else
        row.timeText:SetText("")
        row.endAt = nil
    end
    local dispelPlain, dispelTag = Plain(dispel)
    if dispelTag == "ok" and type(dispelPlain) == "string" then
        PaintBorder(row, dispelPlain)
    else
        PaintBorder(row, "Boss")
    end
    row:Show()
end

function F.RaidDebuffTickTimes()
    local f = S.frame
    if not f or not f.rows then
        return
    end
    local now = Now()
    for i = 1, RD.ROWS_MAX do
        local row = f.rows[i]
        if row and row:IsShown() and type(row.endAt) == "number" then
            local left = row.endAt - now
            if left < 0 then
                left = 0
            end
            row.timeText:SetText(string.format("%.0fs", left))
        end
    end
end

function F.RaidDebuffZoneKey()
    local name
    if type(_G.GetInstanceInfo) == "function" then
        local ok, n = pcall(_G.GetInstanceInfo)
        if ok then
            name = Plain(n)
        end
    end
    local key = RD.RaidFromZone(name)
    if key then
        return key
    end
    -- N1: instance name missed the table; try the zone text.
    if type(_G.GetRealZoneText) == "function" then
        local ok, n = pcall(_G.GetRealZoneText)
        if ok then
            key = RD.RaidFromZone(Plain(n))
        end
    end
    return key
end

function F.RaidDebuffDetectRaid()
    local key = F.RaidDebuffZoneKey()
    if not key then
        return
    end
    local db = F.RaidDebuffDB()
    if db.raid ~= key then
        db.raid = key
        S.page = 1
        Save()
        RefreshPanel()
    end
end

function F.RaidDebuffShowRows(found, sample)
    local f = FocusFrame()
    SizeFocus(f)
    if not f.isDragging then
        PlaceFocus(f)
    end
    local db = F.RaidDebuffDB()
    local n = 0
    local maxRows = db.maxRows
    if type(found) == "table" then
        for i = 1, #found do
            if n >= maxRows then
                break
            end
            n = n + 1
            FillLiveRow(f.rows[n], found[i])
        end
    end
    for i = n + 1, RD.ROWS_MAX do
        f.rows[i]:Hide()
    end
    S.shown = n
    if sample then
        f.title:SetText("Raid Debuff Focus — drag to move")
    else
        f.title:SetText("Raid Debuff Focus")
    end
    if n == 0 and not sample then
        f:Hide()
        return
    end
    f:Show()
end

local SAMPLES = {
    { name = "Living Bomb", who = "Sampletank", left = "8s", dispel = "Magic", icon = 135826 },
    { name = "Entangling Roots", who = "Sampleheal", left = "6s", dispel = "Magic", icon = 136100 },
    { name = "Mycosis", who = "Sampledps", left = "12s", dispel = "Disease", icon = 136066 },
}

function F.ShowRaidDebuffOocBox()
    local f = FocusFrame()
    SizeFocus(f)
    if not f.isDragging then
        PlaceFocus(f)
    end
    f.title:SetText("Raid Debuff Focus — drag to move")
    local db = F.RaidDebuffDB()
    local n = math.min(3, db.maxRows)
    for i = 1, n do
        local s = SAMPLES[i]
        local row = f.rows[i]
        row.nameText:SetText(s.name)
        row.icon:SetTexture(s.icon)
        row.onText:SetText("On: " .. s.who)
        row.timeText:SetText(s.left)
        PaintBorder(row, s.dispel)
        row:Show()
    end
    for i = n + 1, RD.ROWS_MAX do
        f.rows[i]:Hide()
    end
    S.ooc = true
    S.shown = n
    f:Show()
end

function F.HideRaidDebuffOocBox()
    if not S.ooc then
        return
    end
    S.ooc = false
    if S.frame then
        S.frame:Hide()
    end
end

function F.RefreshRaidDebuffOoc()
    local want = F.FlashShowBoxesOoc and F.FlashShowBoxesOoc()
    if want and F.alertPreview then
        want = false
    end
    if want and InCombat() then
        want = false
    end
    if want then
        F.ShowRaidDebuffOocBox()
    else
        F.HideRaidDebuffOocBox()
    end
end

-- ---------------------------------------------------------------- events
local function WantEvents()
    if F.RaidDebuffOn() then
        return true
    end
    if F.FlashShowBoxesOoc and F.FlashShowBoxesOoc() then
        return true
    end
    return false
end

local function StopTicker()
    ev:SetScript("OnUpdate", nil)
end

local function OnTick(self, elapsed)
    S.accum = (S.accum or 0) + (elapsed or 0)
    -- SG1 / F3: re-read auras only when dirty, and at most once per RD.TICK.
    if S.dirty and S.accum >= RD.TICK then
        S.accum = 0
        if F.RaidDebuffOn() and (InCombat() or S.forceScan) then
            F.RaidDebuffScan()
        else
            S.dirty = false
        end
    elseif (not S.dirty) and S.accum >= 1 then
        S.accum = 0
        if F.RaidDebuffTickTimes then
            F.RaidDebuffTickTimes()
        end
    end
    if not F.RaidDebuffOn() or (not InCombat() and not S.forceScan) then
        if not S.dirty then
            self:SetScript("OnUpdate", nil)
        end
    end
end

local function StartTicker()
    ev:SetScript("OnUpdate", OnTick)
end

function F.RaidDebuffApply()
    if not WantEvents() then
        ev:UnregisterAllEvents()
        StopTicker()
        S.eventsOn = false
        if not S.ooc and S.frame then
            S.frame:Hide()
        end
        F.RefreshRaidDebuffOoc()
        return
    end
    ev:RegisterEvent("UNIT_AURA")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:RegisterEvent("RAID_ROSTER_UPDATE")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    S.eventsOn = true
    if InCombat() and F.RaidDebuffOn() then
        F.HideRaidDebuffOocBox()
        StartTicker()
        F.RaidDebuffScan()
    else
        StopTicker()
        if S.frame and not S.ooc then
            S.frame:Hide()
        end
        F.RefreshRaidDebuffOoc()
    end
end

ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_REGEN_DISABLED" then
        F.HideRaidDebuffOocBox()
        if F.RaidDebuffOn() then
            StartTicker()
            F.RaidDebuffScan()
        end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then
        if event == "PLAYER_ENTERING_WORLD" and F.RaidDebuffDetectRaid then
            F.RaidDebuffDetectRaid()
        end
        StopTicker()
        if S.frame and not (F.FlashShowBoxesOoc and F.FlashShowBoxesOoc() and not InCombat()) then
            S.frame:Hide()
        end
        F.RefreshRaidDebuffOoc()
        if InCombat() and F.RaidDebuffOn() then
            S.dirty = true
            StartTicker()
        end
        return
    end
    if event == "UNIT_AURA" then
        local _, tag = Plain(arg1)
        if tag == "secret" or tag == "ok" then
            S.dirty = true
        end
        if F.RaidDebuffOn() and InCombat() then
            StartTicker()
        end
        return
    end
    if F.RaidDebuffOn() and InCombat() then
        S.dirty = true
        StartTicker()
    end
end)

function F.RaidDebuffStart()
    F.NormalizeRaidDebuffs()
    F.RaidDebuffApply()
end

-- ---------------------------------------------------------------- settings
function F.SetRaidDebuffEnabled(on)
    local db = F.RaidDebuffDB()
    db.enabled = on and true or false
    Save()
    F.RaidDebuffApply()
    RefreshPanel()
end

function F.SetRaidDebuffRaid(key)
    if not RD.IsRaid(key) then
        return
    end
    F.RaidDebuffDB().raid = key
    S.page = 1
    Save()
    RefreshPanel()
    if F.RaidDebuffOn() and InCombat() then
        F.RaidDebuffScan()
    end
end

function F.SetRaidDebuffChecked(raid, key, on)
    local db = F.RaidDebuffDB()
    if type(db.checked[raid]) ~= "table" then
        db.checked[raid] = {}
    end
    db.checked[raid][key] = on and true or false
    Save()
    RefreshPanel()
    if F.RaidDebuffOn() and InCombat() then
        F.RaidDebuffScan()
    end
end

function F.SetRaidDebuffScale(v)
    F.RaidDebuffDB().scale = RD.ClampScale(v)
    Save()
    if S.frame then
        SizeFocus(S.frame)
    end
    RefreshPanel()
end

function F.SetRaidDebuffMaxRows(v)
    F.RaidDebuffDB().maxRows = RD.ClampRows(v)
    Save()
    if S.frame then
        SizeFocus(S.frame)
    end
    RefreshPanel()
    if S.ooc then
        F.ShowRaidDebuffOocBox()
    elseif F.RaidDebuffOn() and InCombat() then
        F.RaidDebuffScan()
    end
end

function F.ResetRaidDebuffPlace()
    F.RaidDebuffDB().pos = nil
    Save()
    if S.frame then
        PlaceFocus(S.frame)
    end
    RefreshPanel()
end

local function SpellNameFromId(id)
    if type(GetSpellInfo) == "function" then
        local ok, name = pcall(GetSpellInfo, id)
        if ok then
            local p, tag = Plain(name)
            if tag == "ok" and type(p) == "string" and p ~= "" then
                return p
            end
        end
    end
    local CS = _G.C_Spell
    if type(CS) == "table" and type(CS.GetSpellInfo) == "function" then
        local ok, info = pcall(CS.GetSpellInfo, id)
        if ok and type(info) == "table" then
            local p, tag = Plain(info.name)
            if tag == "ok" and type(p) == "string" then
                return p
            end
        end
    end
    return nil
end

function F.AddRaidDebuffCustom(text)
    if type(text) ~= "string" then
        return false
    end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then
        return false
    end
    local db = F.RaidDebuffDB()
    local raid = db.raid
    if type(db.custom[raid]) ~= "table" then
        db.custom[raid] = {}
    end
    local entry
    local asId = tonumber(text)
    if asId and asId > 0 and tostring(math.floor(asId)) == text then
        asId = math.floor(asId)
        entry = {
            id = asId,
            name = SpellNameFromId(asId) or ("Spell " .. tostring(asId)),
            boss = "Custom",
            dispel = "Boss",
            custom = true,
        }
    else
        entry = {
            name = text,
            boss = "Custom",
            dispel = "Boss",
            custom = true,
        }
    end
    entry.key = RD.DebuffKey(entry)
    db.custom[raid][#db.custom[raid] + 1] = entry
    db.checked[raid][entry.key] = true
    Save()
    RefreshPanel()
    return true
end

function F.RemoveRaidDebuffCustom(raid, key)
    local db = F.RaidDebuffDB()
    local list = db.custom[raid]
    if type(list) ~= "table" then
        return
    end
    for i = #list, 1, -1 do
        if list[i].key == key then
            table.remove(list, i)
        end
    end
    if db.checked[raid] then
        db.checked[raid][key] = nil
    end
    Save()
    RefreshPanel()
end

-- ---------------------------------------------------------------- panel
local function Place(widget, rect)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
    widget:SetSize(rect.w, rect.h)
end

local function SetCheck(btn, on)
    if btn and btn.check then
        btn.check:SetText(on and "X" or "")
    end
end

local function MakeCheck(name, rect, onClick)
    local btn = CreateFrame("Button", name, panel)
    btn:EnableMouse(true)
    Place(btn, rect)
    local box = btn:CreateTexture(nil, "ARTWORK")
    box:SetSize(16, 16)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    box:SetColorTexture(0.18, 0.20, 0.24, 1)
    local mark = btn:CreateFontString(nil, "OVERLAY")
    mark:SetFontObject(GameFontHighlight)
    mark:SetPoint("CENTER", box, "CENTER", 0, 0)
    btn.check = mark
    local label = btn:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(GameFontNormal)
    label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    label:SetWidth(rect.w - 28)
    label:SetJustifyH("LEFT")
    label:SetText(rect.label or "")
    btn.label = label
    btn:SetScript("OnClick", onClick)
    return btn
end

local function MakeButton(name, rect, onClick)
    local btn = CreateFrame("Button", name, panel)
    btn:EnableMouse(true)
    Place(btn, rect)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.12, 0.14, 0.18, 1)
    btn.bg = bg
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlightSmall or GameFontNormal)
    fs:SetPoint("CENTER")
    fs:SetText(rect.label or "")
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function PaintTab(btn, on)
    if not btn or not btn.bg then
        return
    end
    if on then
        btn.bg:SetColorTexture(0.42, 0.30, 0.08, 1)
    else
        btn.bg:SetColorTexture(0.12, 0.14, 0.18, 1)
    end
end

function F.RefreshRaidDebuffPanel()
    if not panel or not ui then
        return
    end
    local db = F.RaidDebuffDB()
    SetCheck(ui.enable, db.enabled == true)
    SetCheck(ui.showOoc, F.FlashShowBoxesOoc and F.FlashShowBoxesOoc())
    for i = 1, #ui.tabs do
        PaintTab(ui.tabs[i], ui.tabs[i].raidKey == db.raid)
    end
    local entries = RD.RaidEntries(db, db.raid)
    local pages = math.max(1, math.ceil(#entries / RD.PAGE_SIZE))
    if S.page > pages then
        S.page = pages
    end
    if S.page < 1 then
        S.page = 1
    end
    ui.page:SetText("Page " .. tostring(S.page) .. " / " .. tostring(pages))
    local start = (S.page - 1) * RD.PAGE_SIZE
    for i = 1, RD.PAGE_SIZE do
        local row = ui.rows[i]
        local entry = entries[start + i]
        if entry then
            row.entryKey = RD.DebuffKey(entry)
            row.custom = entry.custom == true
            SetCheck(row.check, RD.IsChecked(db, db.raid, entry))
            row.name:SetText(entry.name or "")
            row.boss:SetText(entry.boss or "")
            row.badge:SetText(entry.dispel or "Boss")
            row:Show()
            if row.check then
                row.check:Show()
            end
            if row.remove then
                if row.custom then
                    row.remove:Show()
                else
                    row.remove:Hide()
                end
            end
        else
            row.entryKey = nil
            row:Hide()
            if row.check then
                row.check:Hide()
            end
            if row.remove then
                row.remove:Hide()
            end
        end
    end
    ui.scaleValue:SetText(string.format("%.0f%%", db.scale * 100))
    ui.rowsValue:SetText(tostring(db.maxRows))
end

local function BuildPanel()
    if panel then
        return panel
    end
    local r = RD.PanelRects()
    panel = CreateFrame("Frame", PANEL, UIParent)
    panel:SetSize(r.window.w, r.window.h)
    panel:SetPoint("CENTER", UIParent, "CENTER", 40, 20)
    panel:SetFrameStrata("DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(panel)
    end
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetClampedToScreen(true)
    if panel.SetDontSavePosition then
        panel:SetDontSavePosition(true)
    end
    local titleBar = CreateFrame("Frame", PANEL .. "Title", panel)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        panel:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        panel:StopMovingOrSizing()
        if F.MarkOptionsMoved then
            F.MarkOptionsMoved(panel)
        end
    end)
    Place(titleBar, r.titleBar)
    if F.PaintOptionsChrome then
        F.PaintOptionsChrome(panel, titleBar)
    else
        local bg = panel:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.07, 0.08, 0.11, 1)
        local tbg = titleBar:CreateTexture(nil, "ARTWORK")
        tbg:SetAllPoints()
        tbg:SetColorTexture(0.11, 0.13, 0.16, 1)
    end
    local title = titleBar:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(GameFontNormal)
    title:SetPoint("LEFT", titleBar, "LEFT", 12, 0)
    title:SetText("Raid Debuff Focus")
    ui = { tabs = {}, rows = {} }
    ui.close = MakeButton(PANEL .. "Close", r.close, function()
        panel:Hide()
    end)
    ui.enable = MakeCheck(PANEL .. "Enable", r.enable, function()
        F.SetRaidDebuffEnabled(not F.RaidDebuffOn())
    end)
    ui.showOoc = MakeCheck(PANEL .. "ShowOoc", r.showOoc, function()
        if F.SetFlashShowBoxesOoc then
            F.SetFlashShowBoxesOoc(not (F.FlashShowBoxesOoc and F.FlashShowBoxesOoc()))
        end
        F.RefreshRaidDebuffPanel()
    end)
    for i = 1, #r.tabs do
        local rect = r.tabs[i]
        local btn = MakeButton(PANEL .. "Tab" .. i, rect, function()
            F.SetRaidDebuffRaid(rect.key)
        end)
        btn.raidKey = rect.key
        ui.tabs[i] = btn
    end
    ui.prev = MakeButton(PANEL .. "Prev", r.prev, function()
        S.page = S.page - 1
        F.RefreshRaidDebuffPanel()
    end)
    ui.nextBtn = MakeButton(PANEL .. "Next", r.nextBtn, function()
        S.page = S.page + 1
        F.RefreshRaidDebuffPanel()
    end)
    ui.page = panel:CreateFontString(nil, "OVERLAY")
    Place(ui.page, r.page)
    ui.page:SetFontObject(GameFontHighlightSmall or GameFontNormal)
    ui.page:SetJustifyH("LEFT")
    for i = 1, RD.PAGE_SIZE do
        local rect = r.rows[i]
        local row = CreateFrame("Frame", PANEL .. "Row" .. i, panel)
        Place(row, rect)
        local check = MakeCheck(PANEL .. "Debuff" .. i, { x = rect.x, y = rect.y, w = 18, h = rect.h, label = "" }, function()
            local key = row.entryKey
            if not key then
                return
            end
            local db = F.RaidDebuffDB()
            local on = not RD.IsChecked(db, db.raid, { key = key })
            F.SetRaidDebuffChecked(db.raid, key, on)
        end)
        if check.SetParent then
            check:SetParent(row)
        end
        check:ClearAllPoints()
        check:SetPoint("LEFT", row, "LEFT", 0, 0)
        check:SetSize(18, rect.h)
        if check.label and check.label.SetWidth then
            check.label:SetWidth(1)
        end
        row.check = check
        row.name = row:CreateFontString(nil, "OVERLAY")
        row.name:SetFontObject(GameFontHighlightSmall or GameFontNormal)
        row.name:SetPoint("LEFT", row, "LEFT", 20, 0)
        row.name:SetWidth(130)
        row.name:SetJustifyH("LEFT")
        row.boss = row:CreateFontString(nil, "OVERLAY")
        row.boss:SetFontObject(GameFontDisableSmall or GameFontHighlightSmall)
        row.boss:SetPoint("LEFT", row, "LEFT", 152, 0)
        row.boss:SetWidth(90)
        row.boss:SetJustifyH("LEFT")
        row.badge = row:CreateFontString(nil, "OVERLAY")
        row.badge:SetFontObject(GameFontHighlightSmall or GameFontNormal)
        row.badge:SetPoint("LEFT", row, "LEFT", 242, 0)
        row.badge:SetWidth(40)
        row.remove = MakeButton(PANEL .. "Remove" .. i, { x = rect.x + 278, y = rect.y, w = 20, h = rect.h, label = "x" }, function()
            if row.entryKey then
                F.RemoveRaidDebuffCustom(F.RaidDebuffDB().raid, row.entryKey)
            end
        end)
        if row.remove.SetParent then
            row.remove:SetParent(row)
        end
        row.remove:ClearAllPoints()
        row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.remove:Hide()
        row:Hide()
        ui.rows[i] = row
    end
    local customLabel = panel:CreateFontString(nil, "OVERLAY")
    Place(customLabel, r.customLabel)
    customLabel:SetFontObject(GameFontNormal)
    customLabel:SetJustifyH("LEFT")
    customLabel:SetText(r.customLabel.label)
    local edit = CreateFrame("EditBox", PANEL .. "CustomEdit", panel)
    Place(edit, r.customEdit)
    edit:SetAutoFocus(false)
    if edit.SetFontObject then
        edit:SetFontObject(GameFontHighlightSmall or GameFontNormal)
    end
    if edit.SetTextInsets then
        edit:SetTextInsets(4, 4, 2, 2)
    end
    local ebg = edit:CreateTexture(nil, "BACKGROUND")
    ebg:SetAllPoints()
    ebg:SetColorTexture(0.05, 0.06, 0.08, 1)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    edit:SetScript("OnEnterPressed", function(self)
        F.AddRaidDebuffCustom(self:GetText())
        self:SetText("")
        self:ClearFocus()
    end)
    ui.edit = edit
    ui.add = MakeButton(PANEL .. "Add", r.customAdd, function()
        F.AddRaidDebuffCustom(edit:GetText())
        edit:SetText("")
    end)
    local scaleLabel = panel:CreateFontString(nil, "OVERLAY")
    Place(scaleLabel, r.scaleLabel)
    scaleLabel:SetFontObject(GameFontNormal)
    scaleLabel:SetText(r.scaleLabel.label)
    ui.scaleMinus = MakeButton(PANEL .. "ScaleMinus", r.scaleMinus, function()
        F.SetRaidDebuffScale(F.RaidDebuffDB().scale - RD.SCALE_STEP)
    end)
    ui.scaleValue = panel:CreateFontString(nil, "OVERLAY")
    Place(ui.scaleValue, r.scaleValue)
    ui.scaleValue:SetFontObject(GameFontHighlightSmall or GameFontNormal)
    ui.scalePlus = MakeButton(PANEL .. "ScalePlus", r.scalePlus, function()
        F.SetRaidDebuffScale(F.RaidDebuffDB().scale + RD.SCALE_STEP)
    end)
    local rowsLabel = panel:CreateFontString(nil, "OVERLAY")
    Place(rowsLabel, r.rowsLabel)
    rowsLabel:SetFontObject(GameFontNormal)
    rowsLabel:SetText(r.rowsLabel.label)
    ui.rowsMinus = MakeButton(PANEL .. "RowsMinus", r.rowsMinus, function()
        F.SetRaidDebuffMaxRows(F.RaidDebuffDB().maxRows - 1)
    end)
    ui.rowsValue = panel:CreateFontString(nil, "OVERLAY")
    Place(ui.rowsValue, r.rowsValue)
    ui.rowsValue:SetFontObject(GameFontHighlightSmall or GameFontNormal)
    ui.rowsPlus = MakeButton(PANEL .. "RowsPlus", r.rowsPlus, function()
        F.SetRaidDebuffMaxRows(F.RaidDebuffDB().maxRows + 1)
    end)
    ui.reset = MakeButton(PANEL .. "Reset", r.reset, function()
        F.ResetRaidDebuffPlace()
    end)
    local note = panel:CreateFontString(nil, "OVERLAY")
    Place(note, r.note)
    note:SetFontObject(GameFontDisableSmall or GameFontHighlightSmall)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    note:SetText(RD.NOTE)
    panel:Hide()
    if type(_G.UISpecialFrames) == "table" then
        local frames = _G.UISpecialFrames
        frames[#frames + 1] = PANEL
    end
    F.raidDebuffPanel = panel
    F.raidDebuffUI = ui
    return panel
end

function F.OpenRaidDebuffPanel()
    BuildPanel()
    F.RefreshRaidDebuffPanel()
    if F.PlaceConfigSubWindow then
        local placed = F.PlaceConfigSubWindow(panel)
        if placed == "default" and not panel._frfUserMoved then
            panel:ClearAllPoints()
            panel:SetPoint("CENTER", UIParent, "CENTER", 40, 20)
        end
    end
    panel:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(panel)
    elseif panel.Raise then
        panel:Raise()
    end
end

function F.ToggleRaidDebuffPanel()
    if panel and panel:IsShown() then
        panel:Hide()
        return
    end
    F.OpenRaidDebuffPanel()
end

function F.RaidDebuffCommand(rest)
    rest = rest or ""
    if rest == "" then
        F.ToggleRaidDebuffPanel()
        return
    end
    if rest == "on" then
        F.SetRaidDebuffEnabled(true)
        print("Forever Raid Frames: Raid Debuff Focus on.")
        return
    end
    if rest == "off" then
        F.SetRaidDebuffEnabled(false)
        print("Forever Raid Frames: Raid Debuff Focus off.")
        return
    end
    if rest == "reset" then
        F.ResetRaidDebuffPlace()
        print("Forever Raid Frames: Raid Debuff Focus place reset.")
        return
    end
    print("Forever Raid Frames: unknown debuffs command. Try /frf debuffs, on, off, reset.")
end

-- Wrap the 0.6.19 out-of-combat boxes so this placeholder stays in sync.
local origRefreshOoc = F.RefreshOocBoxes
function F.RefreshOocBoxes()
    if origRefreshOoc then
        origRefreshOoc()
    end
    F.RefreshRaidDebuffOoc()
end

local origHideOoc = F.HideOocBoxes
function F.HideOocBoxes()
    if origHideOoc then
        origHideOoc()
    end
    F.HideRaidDebuffOocBox()
    if InCombat() and F.RaidDebuffOn() then
        StartTicker()
        F.RaidDebuffScan()
    end
end

local origShowOoc = F.ShowOocBoxes
function F.ShowOocBoxes()
    if origShowOoc then
        origShowOoc()
    end
    F.RefreshRaidDebuffOoc()
end
