-- ForeverRaidFrames 0.8.0 — Protection Paladin HUD (plain UIParent frames).
-- Visual reminders only. The addon never casts, never clicks, and never presses keys.
--
-- Rules:
--  * Paladin only. Other classes build nothing, register nothing, and pay no cost.
--  * Off, or not shown, means zero events and no OnUpdate.
--  * Every HUD piece is a standalone frame on UIParent. Nameplate markers are our
--    own frames; we may parent them to a nameplate, and we never write nameplate
--    CVars or protected plate settings.
--  * Drag and scale only while unlocked and out of combat. A change asked for in
--    combat waits for PLAYER_REGEN_ENABLED.
--  * Every unit, aura, threat and skill read is in pcall and goes through F.Plain.
--  * No COMBAT_LOG_EVENT_UNFILTERED.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local PP = _G.ForeverRaidFrames_ProtPlan

local TICK = 0.2
local PLATE_TICK = 0.15
local SAMPLE = 0.25
local BUFF_SCAN_MAX = 40
local SOUND_GAP = 2.0

local protEv = CreateFrame("Frame", "ForeverRaidFramesProtEvents")
F.protEventFrame = protEv

local frames = {}
local plates = {} -- unit -> marker frame
local plateUnits = {} -- unit -> true
local resolved = {}
local S = {
    built = false, eventsOn = false, inCombat = false, unlocked = false,
    pending = {}, acc = 0, plateAcc = 0, sampleAcc = 0,
    summary = nil, fightStart = nil, bubbleAt = nil, hsStrikes = 0, hsUp = false,
    lastAggro = false, soundAt = {}, evals = 0, paladin = false,
}
F.protState = S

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

local function Say(msg)
    print("Forever Raid Frames: " .. msg)
end

local function ClassFile()
    if type(UnitClass) ~= "function" then
        return nil
    end
    local ok, _, file = pcall(UnitClass, "player")
    if not ok then
        return nil
    end
    local p, tag = Plain(file)
    if tag == "ok" and type(p) == "string" then
        return p
    end
    return nil
end

function F.ProtDB()
    local db = F.db
    if type(db) ~= "table" or not PP then
        return nil
    end
    db.prot = PP.NormalizeDB(db.prot)
    return db.prot
end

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

local function ResolveKey(key)
    local def = PP.SPELLS[key]
    if not def then
        return { known = false, name = key }
    end
    for i = 1, #def.ids do
        if IsKnown(def.ids[i]) == true then
            return { known = true, id = def.ids[i], name = def.name }
        end
    end
    return { known = false, id = def.ids[1], name = def.name }
end

local function ResolveAll()
    resolved = {}
    for key in pairs(PP.SPELLS) do
        resolved[key] = ResolveKey(key)
    end
    F.protResolved = resolved
end

local function CooldownReady(id)
    local Sapi = _G.C_Spell
    if id == nil or type(Sapi) ~= "table" or type(Sapi.GetSpellCooldown) ~= "function" then
        return nil
    end
    local ok, info = pcall(Sapi.GetSpellCooldown, id)
    if not ok or info == nil then
        return nil
    end
    local duration = Field(info, "duration")
    if type(duration) == "number" then
        return duration <= PP.GCD_MAX
    end
    local active = Field(info, "isActive")
    local onGCD = Field(info, "isOnGCD")
    if active == false or onGCD == true then
        return true
    end
    if active == true then
        return false
    end
    return nil
end

local function ScanPlayerAuras()
    local found = {
        rf = false, rfLeft = nil, aura = false, auraName = nil,
        seal = nil, sealLeft = nil, holyShield = false, hsCharges = nil, hsLeft = nil,
        iron = false, forbearance = false, forbLeft = nil, divineShield = false,
        flask = false, mongoose = false, wellfed = false, chili = false, rum = false,
        readable = true, durationOk = not S.inCombat,
    }
    if not F.ReadPlayerBuff then
        found.readable = false
        return found
    end
    local now = Now()
    for i = 1, BUFF_SCAN_MAX do
        local st, aura = F.ReadPlayerBuff(i)
        if st == "end" then
            break
        end
        if st == "error" or st == "blocked" then
            found.readable = false
            break
        end
        if st == "secret" then
            found.readable = false
        elseif st == "ok" then
            local name = Field(aura, "name")
            local sid = Field(aura, "spellId")
            local apps = Field(aura, "applications")
            local exp = Field(aura, "expirationTime")
            local left
            if type(exp) == "number" and exp > 0 and now > 0 then
                left = exp - now
            else
                found.durationOk = false
            end
            local function isId(key)
                local def = PP.SPELLS[key]
                if type(sid) == "number" and def then
                    for j = 1, #def.ids do
                        if def.ids[j] == sid then
                            return true
                        end
                    end
                end
                return type(name) == "string" and def and name == def.name
            end
            if isId("righteousfury") then
                found.rf, found.rfLeft = true, left
            elseif isId("fury") then
                found.seal, found.sealLeft = "fury", left
            elseif isId("righteousness") then
                found.seal, found.sealLeft = "righteousness", left
            elseif type(name) == "string" then
                for a = 1, #PP.AURA_NAMES do
                    if name == PP.AURA_NAMES[a] then
                        found.aura, found.auraName = true, name
                    end
                end
                for c = 1, #PP.SEAL_NAMES do
                    if name == PP.SEAL_NAMES[c] and not found.seal then
                        found.seal, found.sealLeft = "other", left
                    end
                end
                if name == "Flask of the Titans" or name == "Elixir of the Phalanx" then
                    found.flask = true
                elseif name == "Elixir of the Mongoose" then
                    found.mongoose = true
                elseif name == "Well Fed" then
                    found.wellfed = true
                elseif name == "Dragonbreath Chili" then
                    found.chili = true
                elseif name:find("Rumsey Rum", 1, true) then
                    found.rum = true
                end
            end
            if isId("holyshield") or name == PP.HOLY_SHIELD_NAME then
                found.holyShield = true
                found.hsLeft = left
                if type(apps) == "number" then
                    found.hsCharges = apps
                end
            end
            if sid == PP.IRON_CREED_ID or name == PP.IRON_CREED_NAME then
                found.iron = true
            end
            if isId("divineshield") then
                found.divineShield = true
            end
        end
    end
    if F.ReadPlayerDebuff then
        for i = 1, BUFF_SCAN_MAX do
            local st, aura = F.ReadPlayerDebuff(i)
            if st == "end" or st == "error" or st == "blocked" then
                break
            end
            if st == "ok" then
                local name = Field(aura, "name")
                local sid = Field(aura, "spellId")
                local exp = Field(aura, "expirationTime")
                if sid == PP.FORBEARANCE_ID or name == PP.FORBEARANCE_NAME then
                    found.forbearance = true
                    if type(exp) == "number" and now > 0 then
                        found.forbLeft = exp - now
                    end
                end
            end
        end
    end
    return found
end

-- Debuff reader: reuse the buff path's secret rules with GetDebuffDataByIndex.
function F.ReadPlayerDebuff(index)
    if not C_UnitAuras or not C_UnitAuras.GetDebuffDataByIndex then
        return "end"
    end
    local ok, aura = pcall(C_UnitAuras.GetDebuffDataByIndex, "player", index)
    if not ok then
        return "error"
    end
    if aura == nil then
        return "end"
    end
    local _, tag = Plain(aura)
    if tag == "secret" then
        return "secret"
    end
    return "ok", aura
end

local function ManaPct()
    if type(UnitPower) ~= "function" or type(UnitPowerMax) ~= "function" then
        return nil, nil, nil
    end
    local ok, cur = pcall(UnitPower, "player", 0)
    local ok2, maxv = pcall(UnitPowerMax, "player", 0)
    if not ok or not ok2 then
        return nil, nil, nil
    end
    local c, cTag = Plain(cur)
    local m, mTag = Plain(maxv)
    if cTag ~= "ok" or mTag ~= "ok" or type(c) ~= "number" or type(m) ~= "number" or m <= 0 then
        return nil, nil, nil
    end
    return (c / m) * 100, c, m
end

local function InRaid()
    if type(IsInRaid) ~= "function" then
        return false
    end
    local ok, v = pcall(IsInRaid)
    if not ok then
        return false
    end
    local p, tag = Plain(v)
    return tag == "ok" and p == true
end

local function InParty()
    if InRaid() then
        return false
    end
    if type(IsInGroup) ~= "function" then
        return false
    end
    local ok, v = pcall(IsInGroup)
    if not ok then
        return false
    end
    local p, tag = Plain(v)
    return tag == "ok" and p == true
end

function F.ProtGroupUnits()
    return PP.GroupUnits(InRaid(), InParty())
end

local function UnitRole(unit)
    if type(UnitGroupRolesAssigned) == "function" then
        local ok, role = pcall(UnitGroupRolesAssigned, unit)
        if ok then
            local p, tag = Plain(role)
            if tag == "ok" and type(p) == "string" and p ~= "" and p ~= "NONE" then
                return p
            end
        end
    end
    return nil
end

local function UnitClassFile(unit)
    if type(UnitClass) ~= "function" then
        return nil
    end
    local ok, _, file = pcall(UnitClass, unit)
    if not ok then
        return nil
    end
    local p, tag = Plain(file)
    if tag == "ok" then
        return p
    end
    return nil
end

local function UnitNamePlain(unit)
    if type(UnitName) ~= "function" then
        return nil
    end
    local ok, name = pcall(UnitName, unit)
    if not ok then
        return nil
    end
    local p, tag = Plain(name)
    if tag == "ok" and type(p) == "string" then
        return p
    end
    return nil
end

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

local function IsPlayerUnit(unit)
    if unit == "player" then
        return true
    end
    if type(UnitIsUnit) ~= "function" then
        return false
    end
    local ok, v = pcall(UnitIsUnit, unit, "player")
    if not ok then
        return false
    end
    local p, tag = Plain(v)
    return tag == "ok" and p == true
end

function F.ProtIsHealer(unit)
    return PP.IsHealer(UnitRole(unit), UnitClassFile(unit))
end

local function ThreatOn(unit, mob)
    local status
    if type(UnitThreatSituation) == "function" then
        local ok, v
        if mob then
            ok, v = pcall(UnitThreatSituation, unit, mob)
        else
            ok, v = pcall(UnitThreatSituation, unit)
        end
        if ok then
            local p, tag = Plain(v)
            if tag == "ok" and type(p) == "number" then
                status = p
            elseif tag == "secret" then
                return nil, "secret"
            end
        end
    end
    return status, status and "ok" or "nil"
end

local function DetailedThreat(unit, mob)
    if type(UnitDetailedThreatSituation) ~= "function" or not mob then
        return nil
    end
    local ok, tanking, status, scaled, raw, value = pcall(UnitDetailedThreatSituation, unit, mob)
    if not ok then
        return nil
    end
    local t, tTag = Plain(tanking)
    local s, sTag = Plain(status)
    local sc, scTag = Plain(scaled)
    local r, rTag = Plain(raw)
    if tTag == "secret" or sTag == "secret" or scTag == "secret" or rTag == "secret" then
        return { secret = true }
    end
    return {
        tanking = tTag == "ok" and t == true,
        status = (sTag == "ok" and type(s) == "number") and s or nil,
        scaled = (scTag == "ok" and type(sc) == "number") and sc or nil,
        raw = (rTag == "ok" and type(r) == "number") and r or nil,
        value = value,
    }
end

local function ScanMembers()
    local units = F.ProtGroupUnits()
    local members = {}
    for i = 1, #units do
        local u = units[i]
        if UnitExistsPlain(u) then
            local threat = ThreatOn(u)
            members[#members + 1] = {
                unit = u,
                name = UnitNamePlain(u),
                classFile = UnitClassFile(u),
                role = UnitRole(u),
                threat = threat,
                isPlayer = IsPlayerUnit(u),
            }
        end
    end
    return members
end

local function TargetThreat()
    if not UnitExistsPlain("target") then
        return { usable = false }
    end
    local det = DetailedThreat("player", "target")
    if not det or det.secret or det.status == nil then
        local st = ThreatOn("player", "target")
        if st == nil then
            return { usable = false }
        end
        det = { status = st, tanking = st >= 2, scaled = (st >= 2) and 100 or 0 }
    end
    local nextPct, nextName = 0, nil
    local units = F.ProtGroupUnits()
    for i = 1, #units do
        local u = units[i]
        if UnitExistsPlain(u) and not IsPlayerUnit(u) then
            local d = DetailedThreat(u, "target")
            local pct = d and (d.raw or d.scaled)
            if type(pct) == "number" and pct > nextPct then
                nextPct = pct
                nextName = UnitNamePlain(u)
            end
        end
    end
    return {
        usable = true, status = det.status, tanking = det.tanking,
        youPct = det.scaled or det.raw or 0, nextPct = nextPct, nextName = nextName,
    }
end

local function ProtSpec()
    if IsKnown(20925) == true or IsKnown(1239570) == true then
        return true
    end
    local SI = _G.C_SpecializationInfo
    if type(SI) == "table" and type(SI.GetSpecialization) == "function" then
        local ok, spec = pcall(SI.GetSpecialization)
        if ok then
            local p = Plain(spec)
            if p == 2 then
                return true
            end
        end
    end
    return false
end

local function ReadDefense()
    if type(UnitDefense) ~= "function" then
        return nil
    end
    local ok, base, mod = pcall(UnitDefense, "player")
    if not ok then
        return nil
    end
    local b, bTag = Plain(base)
    local m, mTag = Plain(mod)
    if bTag ~= "ok" or type(b) ~= "number" then
        return nil
    end
    if mTag == "ok" and type(m) == "number" then
        return b + m
    end
    return b
end

local function ReadWeaponSkill()
    -- Try C_SkillInfo, then GetSkillLineInfo. Hide quietly if neither answers.
    -- C_SkillInfo line ids are not confirmed on Forever 1.60.1; the indexed
    -- GetSkillLineInfo list is the fallback the probe also prints.
    local n = 0
    if type(GetNumSkillLines) == "function" then
        local ok, v = pcall(GetNumSkillLines)
        if ok then
            local p, tag = Plain(v)
            if tag == "ok" and type(p) == "number" then
                n = p
            end
        end
    end
    local best, cap
    for i = 1, n do
        if type(GetSkillLineInfo) == "function" then
            local ok, name, isHeader, _, rank, _, _, maxRank = pcall(GetSkillLineInfo, i)
            if ok then
                local nm, nTag = Plain(name)
                local hd, hTag = Plain(isHeader)
                local rk, rTag = Plain(rank)
                local mx, mTag = Plain(maxRank)
                if nTag == "ok" and hTag == "ok" and hd ~= true and rTag == "ok" and type(rk) == "number"
                    and type(nm) == "string" then
                    if nm:find("Swords", 1, true) or nm:find("Maces", 1, true) or nm:find("Axes", 1, true)
                        or nm == "Daggers" or nm == "Polearms" or nm == "Staves" or nm == "Fist Weapons" then
                        if not best or rk < best then
                            best = rk
                            cap = (mTag == "ok" and type(mx) == "number") and mx or 300
                        end
                    end
                end
            end
        end
    end
    return best, cap
end

local function ShieldEquipped()
    if type(GetInventoryItemLink) ~= "function" then
        return nil
    end
    local ok, link = pcall(GetInventoryItemLink, "player", 17)
    if not ok then
        return nil
    end
    local p, tag = Plain(link)
    if tag ~= "ok" then
        return nil
    end
    return type(p) == "string" and p ~= ""
end

local function ItemCount(id)
    if type(id) ~= "number" or id <= 0 then
        return nil
    end
    local CI = _G.C_Item
    local fn = (type(CI) == "table" and CI.GetItemCount) or _G.GetItemCount
    if type(fn) ~= "function" then
        return nil
    end
    local ok, n = pcall(fn, id)
    if not ok then
        return nil
    end
    local p, tag = Plain(n)
    if tag == "ok" and type(p) == "number" then
        return p
    end
    return nil
end

-- ---------------------------------------------------------------- frames
local function PaintBg(frame, r, g, b, a)
    if not frame.bg then
        frame.bg = frame:CreateTexture(nil, "BACKGROUND")
        frame.bg:SetAllPoints()
    end
    frame.bg:SetColorTexture(r, g, b, a or 0.92)
end

local function MakePiece(key, w, h)
    local name = "ForeverRaidFramesProt_" .. key
    local f = CreateFrame("Frame", name, UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetSize(w, h)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:Hide()
    PaintBg(f, 0.06, 0.07, 0.10, 0.92)
    local title = f:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(GameFontHighlightSmall)
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -4)
    title:SetText(PP.PIECE_LABEL[key] or key)
    f.title = title
    local body = f:CreateFontString(nil, "OVERLAY")
    body:SetFontObject(GameFontHighlightSmall)
    body:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -18)
    body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 4)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    f.body = body
    f._key = key
    f:SetScript("OnDragStart", function(self)
        local db = F.ProtDB()
        if F.InLockdown() then
            S.pending[#S.pending + 1] = { kind = "move", key = self._key }
            Say("Prot HUD moves when you leave combat.")
            return
        end
        if db and db.locked then
            return
        end
        self:StartMoving()
        self.isDragging = true
    end)
    f:SetScript("OnDragStop", function(self)
        if self.StopMovingOrSizing then
            self:StopMovingOrSizing()
        end
        self.isDragging = false
        F.ProtSavePlace(self._key)
    end)
    frames[key] = f
    return f
end

local function ScreenSize()
    local W = UIParent and Plain(UIParent:GetWidth())
    local H = UIParent and Plain(UIParent:GetHeight())
    W = (type(W) == "number" and W > 0) and W or 1024
    H = (type(H) == "number" and H > 0) and H or 768
    return W, H
end

function F.ProtSavePlace(key)
    local f = frames[key]
    local db = F.ProtDB()
    if not f or not db then
        return
    end
    if F.InLockdown() then
        S.pending[#S.pending + 1] = { kind = "save", key = key }
        return
    end
    local left, lTag = Plain(f.GetLeft and f:GetLeft())
    local top, tTag = Plain(f.GetTop and f:GetTop())
    local W, H = ScreenSize()
    if lTag ~= "ok" or tTag ~= "ok" or type(left) ~= "number" or type(top) ~= "number" then
        return
    end
    db.pos[key] = {
        fx = math.max(0, math.min(1, left / W)),
        fy = math.max(0, math.min(1, top / H)),
    }
    F.Save()
end

local function PlacePiece(key)
    local f = frames[key]
    local db = F.ProtDB()
    if not f or not db then
        return
    end
    if F.InLockdown() then
        S.pending[#S.pending + 1] = { kind = "place", key = key }
        return
    end
    local W, H = ScreenSize()
    local pos = db.pos[key]
    local fx, fy
    if pos then
        fx, fy = pos.fx, pos.fy
    else
        fx, fy = PP.DefaultPos(key)
    end
    local scale = db.scale[key] or 1
    if f.SetScale then
        f:SetScale(scale)
    end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", fx * W, fy * H)
end

local SIZES = {
    strip = { 280, 78 }, buffs = { 320, 36 }, holyshield = { 140, 78 },
    defensives = { 420, 52 }, threat = { 360, 48 }, alert = { 420, 48 },
    mana = { 320, 32 }, tot = { 220, 36 }, prepull = { 240, 200 },
    summary = { 520, 32 },
}

local function Build()
    if S.built then
        return true
    end
    if F.InLockdown() then
        S.pending[#S.pending + 1] = { kind = "build" }
        return false
    end
    for i = 1, #PP.PIECES do
        local key = PP.PIECES[i]
        local sz = SIZES[key]
        MakePiece(key, sz[1], sz[2])
        PlacePiece(key)
    end
    S.built = true
    F.protFrames = frames
    return true
end

local function HideAll()
    for _, f in pairs(frames) do
        if f.Hide then
            f:Hide()
        end
    end
    for unit, mk in pairs(plates) do
        if mk.Hide then
            mk:Hide()
        end
        plates[unit] = mk
    end
end

local function ShowPiece(key, on, text)
    local f = frames[key]
    if not f then
        return
    end
    if on then
        if text and f.body then
            f.body:SetText(text)
        end
        f:Show()
    else
        f:Hide()
    end
end

local function PlayAlert(kind)
    local db = F.ProtDB()
    if not db or not db.sound then
        return
    end
    local t = Now()
    if S.soundAt[kind] and t - S.soundAt[kind] < SOUND_GAP then
        return
    end
    S.soundAt[kind] = t
    local kit = (_G.SOUNDKIT and _G.SOUNDKIT.RAID_WARNING) or 8959
    if PlaySound then
        pcall(PlaySound, kit)
    end
end

-- ---------------------------------------------------------------- nameplates
local function PlateFrame(unit)
    local NP = _G.C_NamePlate
    if type(NP) == "table" and type(NP.GetNamePlateForUnit) == "function" then
        local ok, plate = pcall(NP.GetNamePlateForUnit, unit)
        if ok and plate ~= nil then
            local _, tag = Plain(plate)
            if tag == "ok" then
                return plate
            end
        end
    end
    return nil
end

local function EnsureMarker(unit)
    if plates[unit] then
        return plates[unit]
    end
    local parent = PlateFrame(unit) or UIParent
    local mk = CreateFrame("Frame", "ForeverRaidFramesProtPlate_" .. unit, parent)
    mk:SetSize(16, 16)
    mk:EnableMouse(false)
    local dot = mk:CreateTexture(nil, "OVERLAY")
    dot:SetAllPoints()
    dot:SetColorTexture(0.24, 0.86, 0.42, 1)
    mk.dot = dot
    local pct = mk:CreateFontString(nil, "OVERLAY")
    pct:SetFontObject(GameFontHighlightSmall)
    mk.pct = pct
    local who = mk:CreateFontString(nil, "OVERLAY")
    who:SetFontObject(GameFontHighlightSmall)
    mk.who = who
    mk:Hide()
    plates[unit] = mk
    return mk
end

local function ColorDot(tex, color)
    if color == "amber" then
        tex:SetColorTexture(1.00, 0.69, 0.13, 1)
    elseif color == "red" then
        tex:SetColorTexture(1.00, 0.23, 0.23, 1)
    else
        tex:SetColorTexture(0.24, 0.86, 0.42, 1)
    end
end

local function MobInCombat(unit)
    if type(UnitAffectingCombat) ~= "function" then
        return false
    end
    local ok, v = pcall(UnitAffectingCombat, unit)
    if not ok then
        return false
    end
    local p, tag = Plain(v)
    return tag == "ok" and p == true
end

local function RunnerUpOn(mob)
    local best = nil
    local units = F.ProtGroupUnits()
    for i = 1, #units do
        local u = units[i]
        if UnitExistsPlain(u) and not IsPlayerUnit(u) then
            local d = DetailedThreat(u, mob)
            local pct = d and not d.secret and (d.raw or d.scaled)
            if type(pct) == "number" and (not best or pct > best) then
                best = pct
            end
        end
    end
    return best
end

local function HolderOf(mob)
    local tok = mob .. "target"
    if not UnitExistsPlain(tok) then
        return nil, false
    end
    local name = UnitNamePlain(tok)
    local healer = PP.IsHealer(UnitRole(tok), UnitClassFile(tok))
    -- nameplate target may not have a role; class Priest still counts.
    if not healer then
        healer = UnitClassFile(tok) == "PRIEST"
    end
    return name, healer
end

function F.ProtReadPlate(unit)
    local db = F.ProtDB()
    if not db or not db.plateDot then
        return { show = false }
    end
    if not UnitExistsPlain(unit) then
        return { show = false }
    end
    local hostile = false
    if type(UnitCanAttack) == "function" then
        local ok, v = pcall(UnitCanAttack, "player", unit)
        if ok then
            local p, tag = Plain(v)
            hostile = tag == "ok" and p == true
        end
    end
    if not hostile then
        return { show = false }
    end
    local det = DetailedThreat("player", unit)
    local status = det and not det.secret and det.status
    if status == nil then
        status = ThreatOn("player", unit)
    end
    local pct = det and not det.secret and (det.scaled or det.raw) or nil
    local holder, healer = HolderOf(unit)
    return PP.PlateThreat({
        usable = status ~= nil,
        inCombat = MobInCombat(unit),
        status = status,
        pct = pct,
        runnerUp = RunnerUpOn(unit),
        warn = db.plateWarn,
        holder = holder,
        holderHealer = healer,
        showWho = db.plateWho,
    })
end

local function PaintPlate(unit)
    local db = F.ProtDB()
    local mk = EnsureMarker(unit)
    local info = F.ProtReadPlate(unit)
    if not info.show then
        mk:Hide()
        return
    end
    local size = db.plateSize or PP.DOT_DEFAULT
    mk:SetSize(size, size)
    ColorDot(mk.dot, info.color)
    local plate = PlateFrame(unit)
    mk:ClearAllPoints()
    if plate then
        if PP.PlateSide(db.plateSide) == "left" then
            mk:SetPoint("RIGHT", plate, "LEFT", -4, 0)
            mk.pct:ClearAllPoints()
            mk.pct:SetPoint("RIGHT", mk, "LEFT", -4, 0)
        else
            mk:SetPoint("LEFT", plate, "RIGHT", 4, 0)
            mk.pct:ClearAllPoints()
            mk.pct:SetPoint("LEFT", mk, "RIGHT", 4, 0)
        end
    else
        mk:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    end
    if db.platePct and info.pctText then
        mk.pct:SetText(info.pctText)
        mk.pct:Show()
    else
        mk.pct:SetText("")
        mk.pct:Hide()
    end
    if db.plateWho and info.color == "red" then
        mk.who:SetText(info.line or "")
        mk.who:ClearAllPoints()
        mk.who:SetPoint("TOP", mk, "BOTTOM", 0, -2)
        mk.who:Show()
    else
        mk.who:SetText("")
        mk.who:Hide()
    end
    mk:Show()
end

local function RefreshPlates()
    if not F.ProtActive() then
        return
    end
    for unit in pairs(plateUnits) do
        PaintPlate(unit)
    end
end

function F.ProtPlateAdded(unit)
    local u, tag = Plain(unit)
    if tag ~= "ok" or type(u) ~= "string" then
        return
    end
    plateUnits[u] = true
    if F.ProtActive() then
        PaintPlate(u)
    end
end

function F.ProtPlateRemoved(unit)
    local u, tag = Plain(unit)
    if tag ~= "ok" or type(u) ~= "string" then
        return
    end
    plateUnits[u] = nil
    local mk = plates[u]
    if mk then
        mk:Hide()
    end
end

-- ---------------------------------------------------------------- evaluate
local function WantShow()
    local db = F.ProtDB()
    if not db or not PP then
        return false
    end
    local auras = S.auras or {}
    return PP.ShowHud({
        classFile = ClassFile(),
        enabled = db.enabled,
        force = db.force,
        protSpec = ProtSpec(),
        righteousFury = auras.rf == true,
    })
end

function F.ProtActive()
    return S.paladin == true and WantShow()
end

local function ReadyMap()
    local known, ready = {}, {}
    for key, res in pairs(resolved) do
        if res and res.known then
            known[key] = true
            local st = CooldownReady(res.id)
            if st == false then
                ready[key] = false
            elseif st == true then
                ready[key] = true
            end
        end
    end
    return known, ready
end

local function TargetInfo()
    if not UnitExistsPlain("target") then
        return false, nil, nil
    end
    local hp
    if type(UnitHealth) == "function" and type(UnitHealthMax) == "function" then
        local ok, v = pcall(UnitHealth, "target")
        local ok2, m = pcall(UnitHealthMax, "target")
        if ok and ok2 then
            local p, tag = Plain(v)
            local q, tag2 = Plain(m)
            if tag == "ok" and tag2 == "ok" and type(p) == "number" and type(q) == "number" and q > 0 then
                hp = (p / q) * 100
            end
        end
    end
    local creature
    if type(UnitCreatureType) == "function" then
        local ok, name, id = pcall(UnitCreatureType, "target")
        if ok then
            local n, nTag = Plain(name)
            local i, iTag = Plain(id)
            if nTag ~= "secret" and iTag ~= "secret" then
                creature = PP.ClassifyCreature(n, i)
            end
        end
    end
    return true, hp, creature
end

local function TotInfo(auras)
    if type(UnitIsUnit) ~= "function" then
        return { plain = false }
    end
    if not UnitExistsPlain("target") or not UnitExistsPlain("targettarget") then
        return { plain = true }
    end
    local ok, same = pcall(UnitIsUnit, "targettarget", "player")
    if not ok then
        return { plain = false }
    end
    local p, tag = Plain(same)
    if tag == "secret" then
        return { plain = false }
    end
    if tag == "ok" and p == true then
        return { plain = true, isYou = true }
    end
    local name = UnitNamePlain("targettarget")
    local role = UnitRole("targettarget")
    local tank = PP.IsTank(role, nil)
    return { plain = name ~= nil, isYou = false, isTank = tank, name = name, seal = auras.seal }
end

function F.ProtEvaluate()
    if not F.ProtActive() or not S.built then
        HideAll()
        return
    end
    S.evals = S.evals + 1
    local db = F.ProtDB()
    local auras = ScanPlayerAuras()
    S.auras = auras
    local known, ready = ReadyMap()
    local manaPct = ManaPct()
    local hasTarget, hp, creature = TargetInfo()
    local preview = db.showOoc or S.unlocked
    local inFight = S.inCombat

    -- Priority strip
    if db.priority and (inFight or preview) then
        local plan = PP.Priority({
            mode = db.mode, manaPct = manaPct or 100, manaGate = db.manaGate,
            hasTarget = hasTarget, targetHpPct = hp, creature = creature,
            seal = auras.seal, sealLeft = auras.sealLeft, known = known, ready = ready,
            holyShieldUp = auras.holyShield,
        })
        local bits = { PP.MODE_LABEL[db.mode] or db.mode }
        for i = 1, #plan.icons do
            local ic = plan.icons[i]
            local label = (PP.SPELLS[ic.key] and PP.SPELLS[ic.key].name) or ic.key
            if ic.tag then
                label = ic.tag .. " " .. label
            end
            if ic.taunt then
                label = label .. " " .. ic.taunt
            end
            if ic.dim then
                label = label .. " (hold)"
            end
            bits[#bits + 1] = label
        end
        if plan.tauntWarn and db.tauntGuard then
            bits[#bits + 1] = "SWAP TO SEAL OF RIGHTEOUSNESS"
        end
        ShowPiece("strip", true, table.concat(bits, "  ·  "))
        if frames.strip then
            frames.strip:SetSize((db.iconSize or 40) * 6, 78)
        end
    else
        ShowPiece("strip", preview, "Priority strip")
    end

    if db.buffs and (inFight or preview or not inFight) then
        local chips = PP.BuffGuard({
            mode = db.mode, rf = auras.rf, rfLeft = auras.rfLeft, durationOk = auras.durationOk,
            inCombat = inFight, aura = auras.aura, auraName = auras.auraName,
            seal = auras.seal, sealLeft = auras.sealLeft, rfWarn = db.rfWarn,
            auraWarn = db.auraWarn, tauntGuard = db.tauntGuard,
        })
        local bits = {}
        for i = 1, #chips do
            bits[#bits + 1] = chips[i].text
        end
        ShowPiece("buffs", true, table.concat(bits, "   "))
    else
        ShowPiece("buffs", false)
    end

    if db.holyShield and (inFight or preview) then
        local hs = PP.HolyShieldState({
            up = auras.holyShield, charges = auras.hsCharges, left = auras.hsLeft,
            strikes = S.hsStrikes, ready = ready.holyshield,
        })
        if hs.show or preview then
            local line = "Holy Shield"
            if hs.left then
                line = line .. "  " .. string.format("%.1fs", hs.left)
            end
            if hs.chargesText then
                line = line .. "  Charges " .. hs.chargesText
            end
            line = line .. "  HS Window " .. tostring(hs.strikes) .. "/" .. tostring(hs.goal)
            ShowPiece("holyshield", true, line)
        else
            ShowPiece("holyshield", preview, "Holy Shield")
        end
    else
        ShowPiece("holyshield", false)
    end

    if db.defensives and (inFight or preview) then
        local rows = PP.DefensiveState({
            forbearance = auras.forbearance, forbearanceLeft = auras.forbLeft,
            forbearanceOn = db.forbearance, ready = ready,
        })
        local bits = {}
        for i = 1, #rows do
            bits[#bits + 1] = rows[i].name .. " " .. rows[i].stat
        end
        ShowPiece("defensives", true, table.concat(bits, "  ·  "))
    else
        ShowPiece("defensives", false)
    end

    if db.threat and (inFight or preview) then
        local th = TargetThreat()
        local lead = PP.ThreatLead({
            usable = th.usable, youPct = th.youPct, nextPct = th.nextPct,
            nextName = th.nextName, status = th.status, tanking = th.tanking,
            warn = db.plateWarn,
        })
        if lead.show then
            local line = lead.text .. "  You " .. tostring(math.floor((lead.youPct or 0) + 0.5)) .. "%"
            if lead.nextName then
                line = line .. "  Next: " .. lead.nextName .. " " .. tostring(math.floor((lead.nextPct or 0) + 0.5)) .. "%"
            end
            ShowPiece("threat", true, line)
            if lead.color == "red" and not S.lastAggro then
                PP.SummaryNoteAggro(S.summary)
                PlayAlert("aggro")
            end
            S.lastAggro = lead.color == "red"
        else
            ShowPiece("threat", preview, "Threat lead (waiting for a plain reading)")
        end
    else
        ShowPiece("threat", false)
    end

    if db.healerAlert and (inFight or preview) then
        local hit = PP.MobOnHealer(ScanMembers())
        if hit.show then
            local extra = ""
            if ready.judgement then
                extra = extra .. "  TAUNT READY"
            end
            if ready.bop then
                extra = extra .. "  BoP ready"
            end
            ShowPiece("alert", true, hit.title .. extra)
            PlayAlert("healer")
        else
            ShowPiece("alert", preview, "Mob on healer")
        end
    else
        ShowPiece("alert", false)
    end

    if db.mana and (inFight or preview) then
        local ms = PP.ManaState({ pct = manaPct or 100, gate = db.manaGate, low = db.manaLow })
        ShowPiece("mana", true, ms.text .. (ms.note ~= "" and ("  " .. ms.note) or ""))
    else
        ShowPiece("mana", false)
    end

    if db.tot and (inFight or preview) then
        local tot = PP.TargetOfTarget(TotInfo(auras))
        local line = tot.show and tot.text or "Target of target"
        if S.bubbleAt then
            local bub = PP.BubbleTaunt(Now() - S.bubbleAt)
            if bub.show then
                line = line .. "  " .. bub.text
            else
                S.bubbleAt = nil
            end
        end
        ShowPiece("tot", tot.show or preview or S.bubbleAt ~= nil, line)
    else
        ShowPiece("tot", false)
    end

    if db.prepull and not inFight then
        local skill, cap = ReadWeaponSkill()
        local pull = PP.PrePull({
            rf = auras.rf, rfLeft = auras.rfLeft, aura = auras.aura, auraName = auras.auraName,
            flask = auras.flask, mongoose = auras.mongoose, wellfed = auras.wellfed,
            chili = auras.chili, rum = auras.rum, stoneshield = ItemCount(13455),
            shield = ShieldEquipped(), defense = db.defenseWarn and ReadDefense() or nil,
            weaponSkill = db.weaponWarn and skill or nil, weaponCap = cap,
        })
        local bits = { "Pre-Pull Checklist" }
        if pull.weapon.show then
            bits[#bits + 1] = pull.weapon.text
        end
        for i = 1, #pull.rows do
            bits[#bits + 1] = pull.rows[i].label .. ": " .. pull.rows[i].value
        end
        ShowPiece("prepull", true, table.concat(bits, "\n"))
    else
        ShowPiece("prepull", preview and not inFight, "Pre-Pull Checklist")
    end

    RefreshPlates()
end

local function SampleFight()
    if not S.inCombat or not S.summary then
        return
    end
    local auras = S.auras or ScanPlayerAuras()
    PP.SummarySample(S.summary, {
        readable = auras.readable, holyShield = auras.holyShield,
        seal = auras.seal ~= nil, iron = auras.iron,
    })
end

local function FinishFight()
    local db = F.ProtDB()
    if not db or not db.summary or not S.fightStart or not S.summary then
        S.summary, S.fightStart = nil, nil
        return
    end
    local dur = Now() - S.fightStart
    local text = PP.SummaryText(S.summary, dur)
    S.summary, S.fightStart = nil, nil
    if not text then
        return
    end
    print("Forever Raid Frames: " .. text)
    if S.built then
        ShowPiece("summary", true, text)
        if C_Timer and C_Timer.After then
            pcall(C_Timer.After, 8, function()
                if frames.summary then
                    frames.summary:Hide()
                end
            end)
        end
    end
end

local function OnTick(_, elapsed)
    S.acc = S.acc + (elapsed or 0)
    S.plateAcc = S.plateAcc + (elapsed or 0)
    S.sampleAcc = S.sampleAcc + (elapsed or 0)
    if S.acc >= TICK then
        S.acc = 0
        F.ProtEvaluate()
    end
    if S.plateAcc >= PLATE_TICK then
        S.plateAcc = 0
        RefreshPlates()
    end
    if S.sampleAcc >= SAMPLE then
        S.sampleAcc = 0
        SampleFight()
    end
end

-- ---------------------------------------------------------------- events
local PLAIN_EVENTS = {
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
    "SPELL_UPDATE_COOLDOWN", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE",
    "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE",
    "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
    "PLAYER_EQUIPMENT_CHANGED", "SKILL_LINES_CHANGED", "UNIT_POWER_UPDATE",
}

local function RegisterAll()
    for i = 1, #PLAIN_EVENTS do
        pcall(protEv.RegisterEvent, protEv, PLAIN_EVENTS[i])
    end
    if type(protEv.RegisterUnitEvent) == "function" then
        pcall(protEv.RegisterUnitEvent, protEv, "UNIT_AURA", "player")
        pcall(protEv.RegisterUnitEvent, protEv, "UNIT_SPELLCAST_SUCCEEDED", "player")
    else
        protEv:RegisterEvent("UNIT_AURA")
        protEv:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    end
    S.eventsOn = true
end

local function StartTicker()
    S.acc, S.plateAcc, S.sampleAcc = 0, 0, 0
    protEv:SetScript("OnUpdate", OnTick)
end

local function StopTicker()
    protEv:SetScript("OnUpdate", nil)
end

local function ApplyPending()
    if F.InLockdown() then
        return
    end
    local q = S.pending
    S.pending = {}
    for i = 1, #q do
        local c = q[i]
        if c.kind == "build" then
            Build()
        elseif c.kind == "place" or c.kind == "scale" then
            PlacePiece(c.key)
        elseif c.kind == "save" then
            F.ProtSavePlace(c.key)
        elseif c.kind == "reset" then
            F.ProtResetPositions(true)
        elseif c.kind == "icon" and frames.strip then
            local db = F.ProtDB()
            frames.strip:SetSize((db.iconSize or 40) * 6, 78)
        end
    end
    for i = 1, #PP.PIECES do
        PlacePiece(PP.PIECES[i])
    end
end

local function Enable()
    if not F.started then
        return
    end
    S.paladin = ClassFile() == "PALADIN"
    if not S.paladin then
        protEv:UnregisterAllEvents()
        StopTicker()
        S.eventsOn = false
        HideAll()
        return
    end
    protEv:UnregisterAllEvents()
    RegisterAll()
    ResolveAll()
    S.inCombat = F.InLockdown()
    if S.inCombat then
        S.pending[#S.pending + 1] = { kind = "build" }
        StartTicker()
    else
        Build()
        ApplyPending()
        F.ProtEvaluate()
        if S.inCombat or (F.ProtDB() and (F.ProtDB().showOoc or not F.ProtDB().locked)) then
            StartTicker()
        else
            StartTicker()
        end
    end
end

local function Disable()
    StopTicker()
    protEv:UnregisterAllEvents()
    S.eventsOn = false
    S.pending = {}
    HideAll()
end

function F.ProtStart()
    S.paladin = ClassFile() == "PALADIN"
    if not S.paladin then
        return
    end
    local db = F.ProtDB()
    if db and db.enabled ~= false then
        Enable()
    end
end

protEv:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
    if ClassFile() ~= "PALADIN" then
        Disable()
        return
    end
    local db = F.ProtDB()
    if not db or db.enabled == false then
        if event == "PLAYER_REGEN_ENABLED" then
            ApplyPending()
        end
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        S.inCombat = true
        S.fightStart = Now()
        S.summary = PP.SummaryNew()
        S.hsStrikes = 0
        StartTicker()
        F.ProtEvaluate()
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        S.inCombat = false
        ApplyPending()
        FinishFight()
        F.ProtEvaluate()
        return
    end
    if event == "NAME_PLATE_UNIT_ADDED" then
        F.ProtPlateAdded(arg1)
        return
    end
    if event == "NAME_PLATE_UNIT_REMOVED" then
        F.ProtPlateRemoved(arg1)
        return
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        local sid, tag = Plain(arg3)
        if tag == "ok" and type(sid) == "number" then
            local hs = PP.SPELLS.holystrike
            for i = 1, #hs.ids do
                if hs.ids[i] == sid and S.auras and S.auras.holyShield then
                    S.hsStrikes = math.min(PP.HOLY_STRIKE_GOAL, (S.hsStrikes or 0) + 1)
                end
            end
            local con = PP.SPELLS.consecration
            for i = 1, #con.ids do
                if con.ids[i] == sid then
                    PP.SummaryNoteCast(S.summary, "consecration")
                end
            end
            local ds = PP.SPELLS.divineshield
            for i = 1, #ds.ids do
                if ds.ids[i] == sid then
                    S.bubbleAt = Now()
                end
            end
            if PP.SPELLS.holyshield.ids[1] == sid or sid == 20925 or sid == 20927 or sid == 20928 or sid == 1239570 then
                S.hsStrikes = 0
            end
        end
        F.ProtEvaluate()
        return
    end
    if event == "UNIT_AURA" then
        local u, tag = Plain(arg1)
        if tag == "ok" and u ~= "player" then
            return
        end
        F.ProtEvaluate()
        return
    end
    F.ProtEvaluate()
end)

-- ---------------------------------------------------------------- settings / slash
function F.SetProt(key, value)
    local db = F.ProtDB()
    if not db then
        return
    end
    db[key] = value
    db = PP.NormalizeDB(db)
    F.db.prot = db
    F.Save()
    if key == "enabled" then
        if db.enabled == false then
            Disable()
        else
            Enable()
        end
    elseif F.ProtActive() then
        if not F.InLockdown() then
            ApplyPending()
        end
        F.ProtEvaluate()
    end
    if F.RefreshSettings then
        F.RefreshSettings()
    end
    if F.RefreshProtTab then
        F.RefreshProtTab()
    end
end

function F.SetProtScale(key, value)
    local db = F.ProtDB()
    if not db or not db.scale then
        return
    end
    db.scale[key] = PP.ClampScale(value)
    F.Save()
    if F.InLockdown() then
        S.pending[#S.pending + 1] = { kind = "scale", key = key }
        Say("Prot HUD size changes when you leave combat.")
        return
    end
    PlacePiece(key)
    if F.RefreshProtTab then
        F.RefreshProtTab()
    end
end

function F.ProtResetPositions(fromQueue)
    local db = F.ProtDB()
    if not db then
        return
    end
    if F.InLockdown() and not fromQueue then
        S.pending[#S.pending + 1] = { kind = "reset" }
        Say("Prot HUD positions reset when you leave combat.")
        return
    end
    db.pos = {}
    F.Save()
    if S.built then
        for i = 1, #PP.PIECES do
            PlacePiece(PP.PIECES[i])
        end
    end
end

function F.SetProtLocked(locked)
    local db = F.ProtDB()
    if not db then
        return
    end
    if F.InLockdown() then
        S.pending[#S.pending + 1] = { kind = "lock", locked = locked }
        db.locked = locked and true or false
        F.Save()
        Say(locked and "Prot HUD locks when you leave combat." or "Prot HUD unlocks when you leave combat.")
        return
    end
    db.locked = locked and true or false
    S.unlocked = not db.locked
    F.Save()
    if S.unlocked then
        Build()
        for i = 1, #PP.PIECES do
            ShowPiece(PP.PIECES[i], true, PP.PIECE_LABEL[PP.PIECES[i]] .. " — drag to move")
        end
    else
        F.ProtEvaluate()
    end
end

local function ProbeLine(label, ...)
    local n = select("#", ...)
    local bits = { label }
    for i = 1, n do
        local v = select(i, ...)
        local p, tag = Plain(v)
        if tag == "secret" then
            bits[#bits + 1] = "secret"
        elseif tag == "nil" then
            bits[#bits + 1] = "nil"
        else
            bits[#bits + 1] = tostring(p)
        end
    end
    print("  " .. table.concat(bits, " | "))
end

function F.ProtProbe()
    print("Forever Raid Frames Prot probe:")
    local auras = ScanPlayerAuras()
    print("  Holy Shield up=" .. tostring(auras.holyShield) .. " charges=" .. tostring(auras.hsCharges)
        .. " left=" .. tostring(auras.hsLeft) .. " readable=" .. tostring(auras.readable))
    if F.ReadPlayerBuff then
        for i = 1, 8 do
            local st, aura = F.ReadPlayerBuff(i)
            if st == "end" then
                break
            end
            if st == "ok" then
                ProbeLine("buff " .. i, Field(aura, "name"), Field(aura, "spellId"),
                    Field(aura, "applications"), Field(aura, "expirationTime"))
            else
                print("  buff " .. i .. " " .. tostring(st))
            end
        end
    end
    local function threatDump(unit, mob)
        if type(UnitThreatSituation) == "function" then
            local ok, v = pcall(UnitThreatSituation, unit, mob)
            ProbeLine("UnitThreatSituation " .. unit .. (mob and (" " .. mob) or ""), ok and v or "error")
        else
            print("  UnitThreatSituation missing")
        end
        if type(UnitDetailedThreatSituation) == "function" and mob then
            local ok, a, b, c, d, e = pcall(UnitDetailedThreatSituation, unit, mob)
            if ok then
                ProbeLine("UnitDetailedThreatSituation " .. unit .. " " .. mob, a, b, c, d, e)
            else
                print("  UnitDetailedThreatSituation error")
            end
        end
    end
    threatDump("player", "target")
    local units = F.ProtGroupUnits()
    print("  group units: " .. table.concat(units, ","))
    for i = 1, math.min(#units, 8) do
        if UnitExistsPlain(units[i]) then
            threatDump(units[i])
        end
    end
    local skill, cap = ReadWeaponSkill()
    print("  weapon skill=" .. tostring(skill) .. " cap=" .. tostring(cap))
    print("  defense=" .. tostring(ReadDefense()))
    if type(UnitName) == "function" then
        local ok, name = pcall(UnitName, "targettarget")
        ProbeLine("targettarget name", ok and name or "error")
    end
    if type(UnitIsUnit) == "function" then
        local ok, same = pcall(UnitIsUnit, "targettarget", "player")
        ProbeLine("targettarget is player", ok and same or "error")
    end
    print("  nameplates:")
    local any = false
    for unit in pairs(plateUnits) do
        any = true
        local det = DetailedThreat("player", unit)
        local st = ThreatOn("player", unit)
        print("    " .. unit .. " status=" .. tostring(st)
            .. " scaled=" .. tostring(det and det.scaled) .. " raw=" .. tostring(det and det.raw)
            .. " secret=" .. tostring(det and det.secret))
    end
    if not any then
        print("    (none tracked; enable enemy nameplates)")
    end
end

function F.ProtCommand(rest)
    rest = rest or ""
    if rest == "" then
        if F.OpenOptionsTab then
            F.OpenOptionsTab("prot")
        end
        return
    end
    if rest == "on" or rest == "off" or rest == "toggle" then
        local db = F.ProtDB()
        local on = rest == "on" or (rest == "toggle" and db and db.enabled == false)
        if rest == "off" then
            on = false
        end
        F.SetProt("enabled", on)
        Say("Prot HUD " .. (on and "on." or "off."))
        return
    end
    if rest == "force" or rest == "force on" or rest == "force off" then
        local db = F.ProtDB()
        local on = rest ~= "force off" and not (rest == "force" and db and db.force)
        if rest == "force on" then
            on = true
        end
        F.SetProt("force", on)
        Say("Prot HUD manual show " .. (on and "on." or "off (auto: Protection or Righteous Fury)."))
        return
    end
    if rest == "lock" or rest == "unlock" then
        F.SetProtLocked(rest == "lock")
        Say("Prot HUD " .. (rest == "lock" and "locked." or "unlocked: drag a box to move it."))
        return
    end
    if rest == "reset" then
        F.ProtResetPositions()
        Say("Prot HUD positions reset.")
        return
    end
    if rest == "probe" then
        F.ProtProbe()
        return
    end
    local mode = rest:match("^mode%s+(%S+)$")
    if mode then
        if mode == "st" or mode == "aoe" or mode == "ot" or mode == "offtank" then
            if mode == "offtank" then
                mode = "ot"
            end
            F.SetProt("mode", mode)
            Say("Prot mode " .. (PP.MODE_LABEL[mode] or mode) .. ".")
        else
            Say("Prot mode is st, aoe, or ot.")
        end
        return
    end
    Say("unknown Prot command. Try /frf prot, on, off, lock, unlock, reset, mode st|aoe|ot, probe.")
end

-- ---------------------------------------------------------------- Prot tab
local tabUI = {}

local function MakeCheck(parent, name, x, y, w, label, onClick)
    local btn = CreateFrame("Button", name, parent)
    btn:EnableMouse(true)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    btn:SetSize(w, 18)
    local box = btn:CreateTexture(nil, "ARTWORK")
    box:SetSize(14, 14)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    box:SetColorTexture(0.18, 0.20, 0.24, 1)
    local check = btn:CreateFontString(nil, "OVERLAY")
    check:SetFontObject(GameFontHighlight)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    btn.check = check
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontNormal)
    fs:SetPoint("LEFT", box, "RIGHT", 6, 0)
    fs:SetWidth(w - 22)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetText(label)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function SetCheck(btn, on)
    if btn and btn.check then
        btn.check:SetText(on and "X" or "")
    end
end

local function MakeChip(parent, name, x, y, w, label, onClick)
    local btn = CreateFrame("Button", name, parent)
    btn:EnableMouse(true)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    btn:SetSize(w, 20)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.10, 0.12, 0.15, 1)
    btn.bg = bg
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlightSmall)
    fs:SetPoint("CENTER")
    fs:SetText(label)
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function RefreshTab()
    local db = F.ProtDB()
    if not db or not tabUI.on then
        return
    end
    SetCheck(tabUI.on, db.enabled ~= false)
    SetCheck(tabUI.force, db.force)
    SetCheck(tabUI.priority, db.priority)
    SetCheck(tabUI.taunt, db.tauntGuard)
    SetCheck(tabUI.tot, db.tot)
    SetCheck(tabUI.hs, db.holyShield)
    SetCheck(tabUI.threat, db.threat)
    SetCheck(tabUI.healer, db.healerAlert)
    SetCheck(tabUI.sound, db.sound)
    SetCheck(tabUI.rf, db.rfWarn)
    SetCheck(tabUI.aura, db.auraWarn)
    SetCheck(tabUI.def, db.defensives)
    SetCheck(tabUI.forb, db.forbearance)
    SetCheck(tabUI.pre, db.prepull)
    SetCheck(tabUI.weap, db.weaponWarn)
    SetCheck(tabUI.defn, db.defenseWarn)
    SetCheck(tabUI.sum, db.summary)
    SetCheck(tabUI.ooc, db.showOoc)
    SetCheck(tabUI.plate, db.plateDot)
    SetCheck(tabUI.platePct, db.platePct)
    SetCheck(tabUI.plateWho, db.plateWho)
    if tabUI.mode then
        tabUI.mode:SetText("Mode: " .. (PP.MODE_LABEL[db.mode] or db.mode))
    end
    if tabUI.lock then
        tabUI.lock:SetText(db.locked and "Unlock HUD" or "Lock HUD")
    end
    if tabUI.gate then
        tabUI.gate:SetText("Consecration gate " .. tostring(db.manaGate) .. "%")
    end
    if tabUI.low then
        tabUI.low:SetText("Low mana " .. tostring(db.manaLow) .. "%")
    end
    if tabUI.icon then
        tabUI.icon:SetText("Icon size " .. tostring(db.iconSize))
    end
    if tabUI.dot then
        tabUI.dot:SetText("Dot size " .. tostring(db.plateSize))
    end
    if tabUI.side then
        tabUI.side:SetText(db.plateSide == "left" and "Side: left" or "Side: right")
    end
    if tabUI.warn then
        tabUI.warn:SetText("Warn at " .. tostring(db.plateWarn) .. "%")
    end
    if tabUI.scales then
        for i = 1, #PP.PIECES do
            local key = PP.PIECES[i]
            if tabUI.scales[key] then
                tabUI.scales[key]:SetText(PP.PIECE_LABEL[key] .. " " .. tostring(math.floor((db.scale[key] or 1) * 100)) .. "%")
            end
        end
    end
end
F.RefreshProtTab = RefreshTab

function F.BuildProtTab(parent)
    if tabUI.built then
        RefreshTab()
        return
    end
    tabUI.on = MakeCheck(parent, "ForeverRaidFramesProtOn", 8, 6, 420,
        "Enable Prot Paladin Helper HUD (Off = 0 events)", function()
            local db = F.ProtDB()
            F.SetProt("enabled", not (db and db.enabled ~= false))
        end)
    tabUI.force = MakeCheck(parent, "ForeverRaidFramesProtForce", 430, 6, 290,
        "Always show on this Paladin", function()
            local db = F.ProtDB()
            F.SetProt("force", not (db and db.force))
        end)
    tabUI.lock = MakeChip(parent, "ForeverRaidFramesProtLock", 8, 28, 110, "Unlock HUD", function()
        local db = F.ProtDB()
        F.SetProtLocked(not (db and db.locked))
        RefreshTab()
    end)
    tabUI.ooc = MakeCheck(parent, "ForeverRaidFramesProtOoc", 128, 28, 200, "Show out of combat", function()
        local db = F.ProtDB()
        F.SetProt("showOoc", not (db and db.showOoc))
    end)
    tabUI.mode = MakeChip(parent, "ForeverRaidFramesProtMode", 340, 28, 120, "Mode: MT (ST)", function()
        local db = F.ProtDB()
        local nextMode = (db.mode == "st" and "aoe") or (db.mode == "aoe" and "ot") or "st"
        F.SetProt("mode", nextMode)
    end)
    MakeChip(parent, "ForeverRaidFramesProtReset", 470, 28, 130, "Reset Positions", function()
        F.ProtResetPositions()
    end)

    tabUI.priority = MakeCheck(parent, "ForeverRaidFramesProtPrio", 8, 54, 350, "Show priority strip", function()
        local db = F.ProtDB(); F.SetProt("priority", not db.priority)
    end)
    tabUI.taunt = MakeCheck(parent, "ForeverRaidFramesProtTaunt", 8, 72, 350, "Off-Tank taunt guard", function()
        local db = F.ProtDB(); F.SetProt("tauntGuard", not db.tauntGuard)
    end)
    tabUI.tot = MakeCheck(parent, "ForeverRaidFramesProtTot", 8, 90, 350, "Target-of-target and bubble-taunt", function()
        local db = F.ProtDB(); F.SetProt("tot", not db.tot)
    end)
    tabUI.hs = MakeCheck(parent, "ForeverRaidFramesProtHs", 8, 108, 350, "Holy Shield charges and 2x Holy Strike", function()
        local db = F.ProtDB(); F.SetProt("holyShield", not db.holyShield)
    end)
    tabUI.threat = MakeCheck(parent, "ForeverRaidFramesProtThreat", 8, 126, 350, "Threat lead bar", function()
        local db = F.ProtDB(); F.SetProt("threat", not db.threat)
    end)
    tabUI.healer = MakeCheck(parent, "ForeverRaidFramesProtHealer", 8, 144, 350, "Mob on healer alert", function()
        local db = F.ProtDB(); F.SetProt("healerAlert", not db.healerAlert)
    end)
    tabUI.sound = MakeCheck(parent, "ForeverRaidFramesProtSound", 8, 162, 350, "Alert sound", function()
        local db = F.ProtDB(); F.SetProt("sound", not db.sound)
    end)
    tabUI.rf = MakeCheck(parent, "ForeverRaidFramesProtRf", 8, 180, 350, "Warn on missing Righteous Fury", function()
        local db = F.ProtDB(); F.SetProt("rfWarn", not db.rfWarn)
    end)
    tabUI.aura = MakeCheck(parent, "ForeverRaidFramesProtAura", 8, 198, 350, "Warn on missing Aura and Seal", function()
        local db = F.ProtDB(); F.SetProt("auraWarn", not db.auraWarn)
    end)
    tabUI.def = MakeCheck(parent, "ForeverRaidFramesProtDef", 8, 216, 350, "Defensive cooldown row", function()
        local db = F.ProtDB(); F.SetProt("defensives", not db.defensives)
    end)
    tabUI.forb = MakeCheck(parent, "ForeverRaidFramesProtForb", 8, 234, 350, "Forbearance lock overlay", function()
        local db = F.ProtDB(); F.SetProt("forbearance", not db.forbearance)
    end)

    tabUI.pre = MakeCheck(parent, "ForeverRaidFramesProtPre", 370, 54, 350, "Pre-pull checklist", function()
        local db = F.ProtDB(); F.SetProt("prepull", not db.prepull)
    end)
    tabUI.weap = MakeCheck(parent, "ForeverRaidFramesProtWeap", 370, 72, 350, "Weapon skill warning", function()
        local db = F.ProtDB(); F.SetProt("weaponWarn", not db.weaponWarn)
    end)
    tabUI.defn = MakeCheck(parent, "ForeverRaidFramesProtDefn", 370, 90, 350, "Defense cap progress", function()
        local db = F.ProtDB(); F.SetProt("defenseWarn", not db.defenseWarn)
    end)
    tabUI.sum = MakeCheck(parent, "ForeverRaidFramesProtSum", 370, 108, 350, "Post-fight summary (fights over 20s)", function()
        local db = F.ProtDB(); F.SetProt("summary", not db.summary)
    end)
    tabUI.plate = MakeCheck(parent, "ForeverRaidFramesProtPlate", 370, 126, 350, "Show threat on enemy nameplates", function()
        local db = F.ProtDB(); F.SetProt("plateDot", not db.plateDot)
    end)
    tabUI.platePct = MakeCheck(parent, "ForeverRaidFramesProtPlatePct", 370, 144, 350, "Show threat % text", function()
        local db = F.ProtDB(); F.SetProt("platePct", not db.platePct)
    end)
    tabUI.plateWho = MakeCheck(parent, "ForeverRaidFramesProtPlateWho", 370, 162, 350, "Show who has it when lost", function()
        local db = F.ProtDB(); F.SetProt("plateWho", not db.plateWho)
    end)

    tabUI.gate = MakeChip(parent, "ForeverRaidFramesProtGate", 370, 184, 160, "Consecration gate 40%", function()
        local db = F.ProtDB()
        local n = (db.manaGate or 40) + 5
        if n > 70 then n = 20 end
        F.SetProt("manaGate", n)
    end)
    tabUI.low = MakeChip(parent, "ForeverRaidFramesProtLow", 540, 184, 140, "Low mana 20%", function()
        local db = F.ProtDB()
        local n = (db.manaLow or 20) + 5
        if n > 40 then n = 10 end
        F.SetProt("manaLow", n)
    end)
    tabUI.icon = MakeChip(parent, "ForeverRaidFramesProtIcon", 370, 208, 120, "Icon size 40", function()
        local db = F.ProtDB()
        local n = (db.iconSize or 40) + 4
        if n > PP.ICON_MAX then n = PP.ICON_MIN end
        F.SetProt("iconSize", n)
        if F.InLockdown() then
            S.pending[#S.pending + 1] = { kind = "icon" }
        elseif frames.strip then
            frames.strip:SetSize(n * 6, 78)
        end
    end)
    tabUI.dot = MakeChip(parent, "ForeverRaidFramesProtDot", 500, 208, 110, "Dot size 16", function()
        local db = F.ProtDB()
        local n = (db.plateSize or 16) + 2
        if n > PP.DOT_MAX then n = PP.DOT_MIN end
        F.SetProt("plateSize", n)
    end)
    tabUI.side = MakeChip(parent, "ForeverRaidFramesProtSide", 370, 232, 110, "Side: right", function()
        local db = F.ProtDB()
        F.SetProt("plateSide", db.plateSide == "left" and "right" or "left")
    end)
    tabUI.warn = MakeChip(parent, "ForeverRaidFramesProtWarn", 490, 232, 120, "Warn at 85%", function()
        local db = F.ProtDB()
        local n = (db.plateWarn or 85) + 5
        if n > PP.WARN_MAX then n = PP.WARN_MIN end
        F.SetProt("plateWarn", n)
    end)

    tabUI.scales = {}
    for i = 1, #PP.PIECES do
        local key = PP.PIECES[i]
        local col = (i <= 5) and 0 or 1
        local row = (i <= 5) and (i - 1) or (i - 6)
        local x = 8 + col * 360
        local y = 258 + row * 22
        tabUI.scales[key] = MakeChip(parent, "ForeverRaidFramesProtScale" .. key, x, y, 200,
            PP.PIECE_LABEL[key] .. " 100%", function()
                local db = F.ProtDB()
                local cur = db.scale[key] or 1
                local nxt = cur + 0.1
                if nxt > PP.SCALE_MAX + 0.01 then
                    nxt = PP.SCALE_MIN
                end
                F.SetProtScale(key, nxt)
            end)
        MakeChip(parent, "ForeverRaidFramesProtScaleDn" .. key, x + 204, y, 28, "-", function()
            local db = F.ProtDB()
            F.SetProtScale(key, (db.scale[key] or 1) - 0.1)
        end)
    end

    local help = parent:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(GameFontDisableSmall)
    help:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -500)
    help:SetSize(720, 48)
    help:SetJustifyH("LEFT")
    help:SetWordWrap(true)
    help:SetText("Slash: /frf prot · /frf prot mode st|aoe|ot · /frf prot lock|unlock · /frf prot probe. Visual only, never auto-casts. Drag while unlocked, out of combat. Works solo, in a party, and in a raid. Paladin only.")
    tabUI.built = true
    RefreshTab()
end
