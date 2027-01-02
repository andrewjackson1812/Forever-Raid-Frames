-- ForeverRaidFrames 0.8.0 — Protection Paladin HUD (plain UIParent frames).
-- Visual reminders only. The addon never casts, never clicks, and never presses keys.
--
-- Rules:
--  * Paladin only. Other classes build nothing, register nothing, and pay no cost.
--  * Off, or not shown, means zero events and no OnUpdate.
--  * Every HUD piece is a standalone frame on UIParent. Nameplate markers are our
--    own frames parented to the nameplate; we never write nameplate CVars.
--  * Drag and scale only while unlocked and out of combat. A change asked for in
--    combat waits for PLAYER_REGEN_ENABLED.
--  * Every unit, aura, threat and skill read is in pcall and goes through F.Plain.
--  * WoW APIs are read through _G at call time.
--  * No COMBAT_LOG_EVENT_UNFILTERED.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local PP = _G.ForeverRaidFrames_ProtPlan
local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent

local TICK = 0.2
local PLATE_TICK = 0.15
local SAMPLE = 0.25
local BUFF_SCAN_MAX = 40
local SOUND_GAP = 2.0
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local protEv = CreateFrame("Frame", "ForeverRaidFramesProtEvents")
F.protEventFrame = protEv

local frames = {}
local markers = setmetatable({}, { __mode = "k" }) -- nameplate frame -> marker
local plateUnits = {} -- unit token -> nameplate frame
local resolved = {}
local runnerCache = {}
local S = {
    built = false, eventsOn = false, inCombat = false, unlocked = false,
    pending = {}, acc = 0, plateAcc = 0, sampleAcc = 0, dirty = false,
    summary = nil, fightStart = nil, bubbleAt = nil, hsStrikes = 0, hsUp = false,
    lastAggro = false, soundAt = {}, evals = 0, paladin = false, ticker = false,
    sizeCalls = 0,
}
F.protState = S

local function Plain(v)
    return F.Plain(v)
end

local function Api(name)
    local fn = _G[name]
    if type(fn) == "function" then
        return fn
    end
    return nil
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
    local getTime = Api("GetTime")
    if not getTime then
        return 0
    end
    local t = getTime()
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
    local unitClass = Api("UnitClass")
    if not unitClass then
        return nil
    end
    local ok, _, file = pcall(unitClass, "player")
    if not ok then
        return nil
    end
    local p, tag = Plain(file)
    if tag == "ok" and type(p) == "string" then
        return p
    end
    return nil
end

local function IsPaladin()
    return ClassFile() == "PALADIN"
end

local function PaladinOnly()
    if IsPaladin() then
        return true
    end
    Say("Prot HUD is Paladin only.")
    return false
end

local normRef

function F.ProtDB()
    local db = F.db
    if type(db) ~= "table" or not PP then
        return nil
    end
    -- Normalize once. The saved table stays free of bookkeeping keys.
    if db.prot ~= normRef then
        db.prot = PP.NormalizeDB(db.prot)
        normRef = db.prot
    end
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

local function SpellTexture(id, name)
    local Sapi = _G.C_Spell
    if type(Sapi) == "table" and type(Sapi.GetSpellTexture) == "function" then
        local ok, tex = pcall(Sapi.GetSpellTexture, id or name)
        if ok then
            local p, tag = Plain(tex)
            if tag == "ok" and p ~= nil then
                return p
            end
        end
    end
    local getTex = Api("GetSpellTexture")
    if getTex then
        local ok, tex = pcall(getTex, id or name)
        if ok then
            local p, tag = Plain(tex)
            if tag == "ok" then
                return p
            end
        end
    end
    return nil
end

local function ResolveKey(key)
    local def = PP.SPELLS[key]
    if not def then
        return { known = false, name = key }
    end
    for i = 1, #def.ids do
        if IsKnown(def.ids[i]) == true then
            return { known = true, id = def.ids[i], name = def.name, icon = SpellTexture(def.ids[i], def.name) }
        end
    end
    return { known = false, id = def.ids[1], name = def.name, icon = SpellTexture(def.ids[1], def.name) }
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
        return nil, nil
    end
    local ok, info = pcall(Sapi.GetSpellCooldown, id)
    if not ok or info == nil then
        return nil, nil
    end
    local duration = Field(info, "duration")
    local start = Field(info, "startTime")
    if type(duration) == "number" then
        local left
        if type(start) == "number" and duration > PP.GCD_MAX then
            left = start + duration - Now()
        end
        return duration <= PP.GCD_MAX, left
    end
    local active = Field(info, "isActive")
    local onGCD = Field(info, "isOnGCD")
    if active == false or onGCD == true then
        return true, nil
    end
    if active == true then
        return false, nil
    end
    return nil, nil
end

local function ScanPlayerAuras()
    local found = {
        rf = false, rfLeft = nil, rfTimed = false,
        aura = false, auraName = nil,
        seal = nil, sealLeft = nil, sealTimed = false,
        holyShield = false, hsCharges = nil, hsLeft = nil,
        iron = false, forbearance = false, forbLeft = nil, divineShield = false,
        flask = false, mongoose = false, wellfed = false, chili = false, rum = false,
        readable = true, durationOk = true,
    }
    if not F.ReadPlayerBuff then
        found.readable = false
        found.durationOk = false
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
            local rawExp
            local okExp, gotExp = pcall(function()
                return aura.expirationTime
            end)
            if okExp then
                rawExp = gotExp
            end
            local _, expTag = Plain(rawExp)
            -- Permanent auras use expirationTime 0. Only nil or secret is unreadable.
            local left, timed
            if expTag == "secret" or exp == nil then
                timed = false
            elseif type(exp) == "number" and exp == 0 then
                timed = true
                left = nil
            elseif type(exp) == "number" and now > 0 then
                timed = true
                left = exp - now
            else
                timed = false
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
                found.rf, found.rfLeft, found.rfTimed = true, left, timed
                if not timed then
                    found.durationOk = false
                end
            elseif isId("fury") then
                found.seal, found.sealLeft, found.sealTimed = "fury", left, timed
                if not timed then
                    found.durationOk = false
                end
            elseif isId("righteousness") then
                found.seal, found.sealLeft, found.sealTimed = "righteousness", left, timed
                if not timed then
                    found.durationOk = false
                end
            elseif type(name) == "string" then
                for a = 1, #PP.AURA_NAMES do
                    if name == PP.AURA_NAMES[a] then
                        found.aura, found.auraName = true, name
                    end
                end
                for c = 1, #PP.SEAL_NAMES do
                    if name == PP.SEAL_NAMES[c] and not found.seal then
                        found.seal, found.sealLeft, found.sealTimed = "other", left, timed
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
                    if type(exp) == "number" and exp > 0 and now > 0 then
                        found.forbLeft = exp - now
                    end
                end
            end
        end
    end
    -- Per-buff timers: RF and Seal stay usable when their own expiration is plain,
    -- even if some other aura in the scan was permanent.
    found.durationOk = (not found.rf or found.rfTimed) and (found.seal == nil or found.sealTimed)
    return found
end

function F.ReadPlayerDebuff(index)
    local UA = _G.C_UnitAuras
    if not UA or not UA.GetDebuffDataByIndex then
        return "end"
    end
    local ok, aura = pcall(UA.GetDebuffDataByIndex, "player", index)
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
    local unitPower = Api("UnitPower")
    local unitPowerMax = Api("UnitPowerMax")
    if not unitPower or not unitPowerMax then
        return nil, nil, nil
    end
    local ok, cur = pcall(unitPower, "player", 0)
    local ok2, maxv = pcall(unitPowerMax, "player", 0)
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
    local fn = Api("IsInRaid")
    if not fn then
        return false
    end
    local ok, v = pcall(fn)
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
    local fn = Api("IsInGroup")
    if not fn then
        return false
    end
    local ok, v = pcall(fn)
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
    local fn = Api("UnitGroupRolesAssigned")
    if fn then
        local ok, role = pcall(fn, unit)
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
    local fn = Api("UnitClass")
    if not fn then
        return nil
    end
    local ok, _, file = pcall(fn, unit)
    if not ok then
        return nil
    end
    local p, tag = Plain(file)
    if tag == "ok" then
        return p
    end
    return nil
end

-- The shared UnitName read is only valid inside PlateHolderInfo.
-- nameReadName and nameReadRealm may hold secret values for one PlateHolderInfo
-- call only. They must never be compared, joined, saved, or read outside Plain.
-- ClearNameRead wipes them.
local nameReadBatch = false
local nameReadUnit, nameReadName, nameReadRealm, nameReadOk

local function ClearNameRead()
    nameReadBatch = false
    nameReadUnit, nameReadName, nameReadRealm, nameReadOk = nil, nil, nil, false
end

-- May copy secret name and realm into the file locals for this PlateHolderInfo
-- call only. Those values must never be compared, joined, saved, or read
-- outside Plain. ClearNameRead wipes them.
local function ReadUnitName(unit)
    if nameReadBatch and nameReadOk and nameReadUnit == unit then
        return nameReadName, nameReadRealm, true
    end
    local fn = Api("UnitName")
    if not fn then
        return nil, nil, false
    end
    local ok, name, realm = pcall(fn, unit)
    if not ok then
        return nil, nil, false
    end
    if nameReadBatch then
        nameReadUnit, nameReadName, nameReadRealm, nameReadOk = unit, name, realm, true
    end
    return name, realm, true
end

local function UnitNamePlain(unit)
    local name, _, ok = ReadUnitName(unit)
    if not ok then
        return nil
    end
    local p, tag = Plain(name)
    if tag == "ok" and type(p) == "string" then
        return p
    end
    return nil
end

local function UnitKey(unit)
    local name, realm, ok = ReadUnitName(unit)
    if not ok then
        return nil
    end
    local n, nTag = Plain(name)
    local r, rTag = Plain(realm)
    if nTag ~= "ok" then
        return nil
    end
    if rTag ~= "ok" then
        r = nil
    end
    return PP.NameKey(n, r)
end

F.ProtUnitNamePlain = UnitNamePlain
F.ProtUnitKey = UnitKey

local function UnitExistsPlain(unit)
    local fn = Api("UnitExists")
    if not fn then
        return unit == "player"
    end
    local ok, v = pcall(fn, unit)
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
    local fn = Api("UnitIsUnit")
    if not fn then
        return false
    end
    local ok, v = pcall(fn, unit, "player")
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
    local fn = Api("UnitThreatSituation")
    local status
    if fn then
        local ok, v
        if mob then
            ok, v = pcall(fn, unit, mob)
        else
            ok, v = pcall(fn, unit)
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
    local fn = Api("UnitDetailedThreatSituation")
    if not fn or not mob then
        return nil
    end
    local ok, tanking, status, scaled, raw = pcall(fn, unit, mob)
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
    }
end

local groupOthers = nil

local function MainTankFlag(unit)
    local fn = Api("GetPartyAssignment")
    if not fn then
        return nil
    end
    local ok, v = pcall(fn, "MAINTANK", unit)
    if ok then
        local p, tag = Plain(v)
        if tag == "ok" and (p == true or p == 1) then
            return "MAINTANK"
        end
    end
    local ok2, a = pcall(fn, "MAINASSIST", unit)
    if ok2 then
        local p, tag = Plain(a)
        if tag == "ok" and (p == true or p == 1) then
            return "MAINASSIST"
        end
    end
    return nil
end

local groupKeys = {}
local pickedHit = {}
local listActive = false
local pickedDirty = true
local RebuildGroupKeys

local function NameOpen(name)
    return type(name) ~= "string" or name == "" or name == "Unknown"
end

local function ResolveMemberName(m)
    if not m or not NameOpen(m.name) then
        return
    end
    local n = UnitNamePlain(m.unit)
    if type(n) == "string" and n ~= "" and n ~= "Unknown" then
        m.name = n
        m.nameKey = UnitKey(m.unit)
        RebuildGroupKeys()
        pickedDirty = true
    end
end

RebuildGroupKeys = function()
    groupKeys = {}
    if type(groupOthers) ~= "table" then
        return
    end
    for i = 1, #groupOthers do
        local key = groupOthers[i].nameKey
        if type(key) == "string" then
            groupKeys[#groupKeys + 1] = key
        end
    end
    table.sort(groupKeys)
end

local function RefreshGroup()
    groupOthers = {}
    local units = PP.GroupUnits(InRaid(), InParty())
    for i = 1, #units do
        local u = units[i]
        if UnitExistsPlain(u) and not IsPlayerUnit(u) then
            groupOthers[#groupOthers + 1] = {
                unit = u,
                name = UnitNamePlain(u),
                nameKey = UnitKey(u),
                classFile = UnitClassFile(u),
                role = UnitRole(u),
                assignment = MainTankFlag(u),
            }
        end
    end
    S.groupBuilds = (S.groupBuilds or 0) + 1
    groupKeys = {}
    for i = 1, #groupOthers do
        local key = groupOthers[i].nameKey
        if type(key) == "string" then
            groupKeys[#groupKeys + 1] = key
        end
    end
    table.sort(groupKeys)
    pickedDirty = true
end

local function Others()
    if type(groupOthers) ~= "table" then
        RefreshGroup()
    end
    for i = 1, #groupOthers do
        ResolveMemberName(groupOthers[i])
    end
    return groupOthers
end

local MobInCombat
local holdCache = {}
local holdPending = {}
local holdPendingAt = {}
local holdFallback = {}
local holdCursor = 0
local holdSample = {}
local holdSampleFallback = {}
local holdSampleMobs = {}
local plateHoldCache = {}
local plateHoldPending = {}
local plateHoldAt = {}
local plateHoldFallback = {}
local plateHoldCursor = 0
local SHIELD = "Interface\\GroupFrame\\UI-Group-MainTankIcon"
local HOLD_CAP = 4

local function GroupKeys()
    if type(groupOthers) ~= "table" then
        RefreshGroup()
    end
    return groupKeys
end

local function GroupKind()
    if InRaid() then
        return "raid"
    end
    if InParty() then
        return "party"
    end
    return nil
end

-- Picked tanks last for this group only. A /reload in the same group keeps
-- them. Leaving the group, or joining a different one, clears them.
function F.ProtSyncTanks()
    local db = F.ProtDB()
    if not db then
        return
    end
    local kind = GroupKind()
    if not kind then
        if (db.tanks and #db.tanks > 0) or db.tankGroup then
            db.tanks = {}
            db.tankGroup = nil
            pickedDirty = true
            F.Save()
        end
        return
    end
    local others = Others()
    local unresolved = false
    for i = 1, #others do
        if NameOpen(others[i].name) or type(others[i].nameKey) ~= "string" then
            unresolved = true
            break
        end
    end
    -- Login and zoning can report every name as Unknown. Keep the picks until
    -- the roster names are readable again.
    if #others > 0 and unresolved then
        return
    end
    local keys = GroupKeys()
    local changed = false
    if db.tankGroup and not PP.SameTankGroup(db.tankGroup, kind, keys) then
        db.tanks = {}
        changed = true
    end
    local prev = db.tankGroup
    local sameMarker = prev and prev.kind == kind and type(prev.members) == "table" and #prev.members == #keys
    if sameMarker then
        for i = 1, #keys do
            if prev.members[i] ~= keys[i] then
                sameMarker = false
                break
            end
        end
    end
    if not sameMarker then
        db.tankGroup = { kind = kind, members = keys }
        changed = true
    end
    if changed then
        pickedDirty = true
        F.Save()
    end
end

local function TankChangeAllowed()
    if F.InLockdown() then
        Say("Picked tanks change out of combat.")
        return false
    end
    return true
end

function F.ProtSetTank(key, on)
    if not PaladinOnly() or not TankChangeAllowed() then
        return false
    end
    if type(key) ~= "string" or key == "" then
        return false
    end
    local db = F.ProtDB()
    F.ProtSyncTanks()
    local list = PP.CleanTankList(db.tanks)
    local found = false
    local nextList = {}
    for i = 1, #list do
        if list[i] == key then
            found = true
            if on then
                nextList[#nextList + 1] = key
            end
        else
            nextList[#nextList + 1] = list[i]
        end
    end
    if on and not found then
        nextList[#nextList + 1] = key
    end
    db.tanks = PP.CleanTankList(nextList)
    pickedDirty = true
    F.Save()
    if F.RefreshProtTab then
        F.RefreshProtTab()
    end
    S.dirty = true
    return true
end

function F.ProtClearTanks()
    if not PaladinOnly() or not TankChangeAllowed() then
        return false
    end
    local db = F.ProtDB()
    db.tanks = {}
    pickedDirty = true
    F.Save()
    if F.RefreshProtTab then
        F.RefreshProtTab()
    end
    S.dirty = true
    return true
end

function F.ProtTankRows()
    F.ProtSyncTanks()
    local db = F.ProtDB()
    local _, picked = PP.PickedInGroup(db and db.tanks, GroupKeys())
    local rows = {}
    local others = Others()
    for i = 1, #others do
        local m = others[i]
        local key = m.nameKey or UnitKey(m.unit)
        if type(key) == "string" then
            rows[#rows + 1] = {
                unit = m.unit,
                name = m.name or key,
                key = key,
                classFile = m.classFile,
                picked = picked[key] == true,
            }
        end
    end
    table.sort(rows, function(a, b)
        return a.name < b.name
    end)
    return rows
end

local function PickedState()
    local db = F.ProtDB()
    if not db or not F.ProtActive() then
        return false, {}, 0
    end
    if pickedDirty then
        local n, hit = PP.PickedInGroup(db.tanks, GroupKeys())
        listActive = n > 0
        pickedHit = hit
        pickedDirty = false
        S.pickedCount = n
    end
    return listActive, pickedHit, S.pickedCount or 0
end

local function MobHostile(unit)
    local canAttack = Api("UnitCanAttack")
    if not canAttack then
        return false
    end
    local ok, v = pcall(canAttack, "player", unit)
    local p, tag = Plain(ok and v)
    return tag == "ok" and p == true
end

local function KnownMobs()
    local list, seen = {}, {}
    local function add(unit)
        if seen[unit] or not UnitExistsPlain(unit) then
            return
        end
        if not MobHostile(unit) or not MobInCombat(unit) then
            return
        end
        seen[unit] = true
        list[#list + 1] = unit
    end
    add("target")
    for unit in pairs(plateUnits) do
        add(unit)
    end
    return list
end

local function ThreatTag(unit, mob)
    local fn = Api("UnitThreatSituation")
    if not fn then
        return nil, "nil"
    end
    local ok, v = pcall(fn, unit, mob)
    if not ok then
        return nil, "nil"
    end
    local p, tag = Plain(v)
    if tag == "secret" then
        return nil, "secret"
    end
    if tag == "ok" and type(p) == "number" then
        return p, "ok"
    end
    return nil, "nil"
end

local function HolderFromTarget(mob)
    local tok = mob .. "target"
    if not UnitExistsPlain(tok) then
        return nil
    end
    local others = groupOthers
    if type(others) ~= "table" then
        return nil
    end
    local same = Api("UnitIsUnit")
    if not same then
        return nil
    end
    for i = 1, #others do
        local ok, v = pcall(same, tok, others[i].unit)
        local p, tag = Plain(ok and v)
        if tag == "ok" and p == true then
            return others[i].unit
        end
    end
    local ok, v = pcall(same, tok, "player")
    local p, tag = Plain(ok and v)
    if tag == "ok" and p == true then
        return "player"
    end
    return nil
end

local function HolderUnit(mob)
    local others = groupOthers
    if type(others) ~= "table" then
        return nil
    end
    local readable = false
    local st, tag = ThreatTag("player", mob)
    if tag == "ok" then
        readable = true
        if st == 3 then
            return "player", false
        end
    end
    for i = 1, #others do
        st, tag = ThreatTag(others[i].unit, mob)
        if tag == "ok" then
            readable = true
            if st == 3 then
                return others[i].unit, false
            end
        end
    end
    if readable then
        return nil, false
    end
    return HolderFromTarget(mob), true
end

local function WipeHolds()
    holdCache = {}
    holdPending = {}
    holdPendingAt = {}
    holdFallback = {}
    holdCursor = 0
    plateHoldCache = {}
    plateHoldPending = {}
    plateHoldAt = {}
    plateHoldFallback = {}
    plateHoldCursor = 0
end

-- Combat ticks only look at hostile mobs already known, a few per tick, and
-- count a holder only after the same unit shows up on two scans in a row.
local function ScanHolds()
    if not listActive then
        holdSample = {}
        holdSampleFallback = {}
        holdSampleMobs = {}
        return
    end
    local mobs = KnownMobs()
    local n = #mobs
    if n == 0 then
        return
    end
    local cap = math.min(HOLD_CAP, n)
    holdSample = {}
    holdSampleMobs = {}
    for _ = 1, cap do
        holdCursor = (holdCursor % n) + 1
        local mob = mobs[holdCursor]
        holdSampleMobs[#holdSampleMobs + 1] = mob
        local holder, fallback = HolderUnit(mob)
        holdSample[mob] = holder or false
        holdSampleFallback[mob] = fallback == true
        local seen = holder or false
        local now = Now()
        if fallback then
            -- A cast can point the mob at someone for under a second. Confirm
            -- the target fallback only after the same holder stays for 1.0 s.
            if holdPending[mob] ~= seen or holdFallback[mob] ~= true then
                holdPendingAt[mob] = now
            elseif holdPendingAt[mob] and (now - holdPendingAt[mob]) >= 1.0 then
                holdCache[mob] = seen
            end
            holdFallback[mob] = true
        else
            if holdPending[mob] == seen and holdFallback[mob] ~= true then
                holdCache[mob] = seen
            end
            holdFallback[mob] = false
            holdPendingAt[mob] = now
        end
        holdPending[mob] = seen
        S.holdScans = (S.holdScans or 0) + 1
    end
end

local function MemberHolds(unit, active)
    local threat = ThreatOn(unit)
    if threat == 3 or active ~= true then
        return threat
    end
    for _, holder in pairs(holdCache) do
        if holder == unit then
            return 3
        end
    end
    return threat
end

local function ScanMembers()
    local members = {}
    local others = groupOthers
    if type(others) ~= "table" then
        others = Others()
    end
    local active, picked = PickedState()
    for i = 1, #others do
        local m = others[i]
        local key = m.nameKey
        members[#members + 1] = {
            unit = m.unit,
            name = m.name,
            nameKey = key,
            classFile = m.classFile,
            role = m.role,
            assignment = m.assignment,
            threat = MemberHolds(m.unit, active),
            picked = active and key and picked[key] == true,
            isPlayer = false,
        }
    end
    return members, active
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
    local others = Others()
    local checked, read = 0, 0
    for i = 1, #others do
        local m = others[i]
        checked = checked + 1
        local d = DetailedThreat(m.unit, "target")
        local pct = d and not d.secret and (d.scaled or d.raw)
        if type(pct) == "number" then
            read = read + 1
            if pct > nextPct then
                nextPct = pct
                nextName = m.name
            end
        end
    end
    return {
        usable = true, status = det.status, tanking = det.tanking,
        youPct = det.scaled or det.raw or 0, nextPct = nextPct, nextName = nextName,
        unknown = checked > 0 and read == 0,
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
    local fn = Api("UnitDefense")
    if not fn then
        return nil
    end
    local ok, base, mod = pcall(fn, "player")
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

-- Skill line names for an equipped weapon subtype. One-Handed and Two-Handed
-- are separate lines; a bare "Swords" subtype matches either Swords line.
local function SkillNamesFor(subType)
    if type(subType) ~= "string" or subType == "" then
        return nil
    end
    if subType == "One-Handed Swords" then
        return { "One-Handed Swords", "Swords" }
    end
    if subType == "Two-Handed Swords" then
        return { "Two-Handed Swords", "Swords" }
    end
    if subType == "One-Handed Maces" then
        return { "One-Handed Maces", "Maces" }
    end
    if subType == "Two-Handed Maces" then
        return { "Two-Handed Maces", "Maces" }
    end
    if subType == "One-Handed Axes" then
        return { "One-Handed Axes", "Axes" }
    end
    if subType == "Two-Handed Axes" then
        return { "Two-Handed Axes", "Axes" }
    end
    return { subType }
end

local function EquippedWeaponSubType()
    local linkFn = Api("GetInventoryItemLink")
    if not linkFn then
        return nil
    end
    local ok, link = pcall(linkFn, "player", 16)
    if not ok then
        return nil
    end
    local p, tag = Plain(link)
    if tag ~= "ok" or type(p) ~= "string" or p == "" then
        return nil
    end
    local CI = _G.C_Item
    if type(CI) == "table" and type(CI.GetItemInfo) == "function" then
        local ok2, _, _, _, _, _, _, sub = pcall(CI.GetItemInfo, p)
        if ok2 then
            local s, sTag = Plain(sub)
            if sTag == "ok" and type(s) == "string" and s ~= "" then
                return s
            end
        end
    end
    local info = Api("GetItemInfo")
    if info then
        local ok3, _, _, _, _, _, _, sub = pcall(info, p)
        if ok3 then
            local s, sTag = Plain(sub)
            if sTag == "ok" and type(s) == "string" and s ~= "" then
                return s
            end
        end
    end
    return nil
end

local function ReadWeaponSkill()
    local want = SkillNamesFor(EquippedWeaponSubType())
    if not want then
        return nil, nil
    end
    local n = 0
    local num = Api("GetNumSkillLines")
    if num then
        local ok, v = pcall(num)
        if ok then
            local p, tag = Plain(v)
            if tag == "ok" and type(p) == "number" then
                n = p
            end
        end
    end
    local getLine = Api("GetSkillLineInfo")
    if not getLine then
        return nil, nil
    end
    local found = {}
    for i = 1, n do
        local ok, name, isHeader, _, rank, _, _, maxRank = pcall(getLine, i)
        if ok then
            local nm, nTag = Plain(name)
            local hd, hTag = Plain(isHeader)
            local rk, rTag = Plain(rank)
            local mx, mTag = Plain(maxRank)
            if nTag == "ok" and hTag == "ok" and hd ~= true and rTag == "ok" and type(rk) == "number"
                and type(nm) == "string" then
                found[nm] = { rk, (mTag == "ok" and type(mx) == "number") and mx or 300 }
            end
        end
    end
    -- Prefer the exact One-Handed / Two-Handed line, then the shared fallback.
    for w = 1, #want do
        local hit = found[want[w]]
        if hit then
            return hit[1], hit[2]
        end
    end
    return nil, nil
end

local function ShieldEquipped()
    local fn = Api("GetInventoryItemLink")
    if not fn then
        return nil
    end
    local ok, link = pcall(fn, "player", 17)
    if not ok then
        return nil
    end
    local p, tag = Plain(link)
    if tag ~= "ok" then
        return nil
    end
    if type(p) ~= "string" or p == "" then
        return false
    end
    local CI = _G.C_Item
    if type(CI) == "table" and type(CI.GetItemInfoInstant) == "function" then
        local ok2, _, _, _, equipLoc, _, classID, subID = pcall(CI.GetItemInfoInstant, p)
        if ok2 then
            local loc = Plain(equipLoc)
            local classId = Plain(classID)
            local sub = Plain(subID)
            -- Armor class 4, Shields subclass 6. INVTYPE_SHIELD is the equip slot.
            if loc == "INVTYPE_SHIELD" or (classId == 4 and sub == 6) then
                return true
            end
            if loc ~= nil or classId ~= nil then
                return false
            end
        end
    end
    local info = Api("GetItemInfo")
    if info then
        local ok3, _, _, _, _, _, className, subName = pcall(info, p)
        if ok3 then
            local c, cTag = Plain(className)
            local s, sTag = Plain(subName)
            if cTag == "ok" and sTag == "ok" then
                return c == "Armor" and (s == "Shields" or s == "Shield")
            end
        end
    end
    return nil
end

local function ItemCount(id)
    if type(id) ~= "number" or id <= 0 then
        return nil
    end
    local CI = _G.C_Item
    local fn = (type(CI) == "table" and CI.GetItemCount) or Api("GetItemCount")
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
local function Font(name)
    return _G[name]
end

local function PaintBg(frame, r, g, b, a)
    if not frame.bg then
        frame.bg = frame:CreateTexture(nil, "BACKGROUND")
        frame.bg:SetAllPoints()
    end
    frame.bg:SetColorTexture(r, g, b, a or 0.92)
end

local function MakeBar(parent, w, h)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetSize(w, h)
    if bar.SetStatusBarTexture then
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    end
    if bar.SetMinMaxValues then
        bar:SetMinMaxValues(0, 100)
    end
    if bar.SetStatusBarColor then
        bar:SetStatusBarColor(0.18, 0.45, 0.85, 1)
    end
    return bar
end

local function SetBar(bar, pct, r, g, b)
    if not bar then
        return
    end
    pct = pct or 0
    if pct < 0 then pct = 0 end
    if pct > 100 then pct = 100 end
    if bar.SetValue then
        bar:SetValue(pct)
    end
    if bar.SetStatusBarColor then
        bar:SetStatusBarColor(r or 0.18, g or 0.45, b or 0.85, 1)
    end
end

local function MakePiece(key, w, h)
    local name = "ForeverRaidFramesProt_" .. key
    local f = CreateFrame("Frame", name, UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetSize(w, h)
    f:EnableMouse(false)
    f:RegisterForDrag("LeftButton")
    if f.SetDontSavePosition then
        f:SetDontSavePosition(true)
    end
    f:Hide()
    PaintBg(f, 0.06, 0.07, 0.10, 0.92)
    local title = f:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(Font("GameFontHighlightSmall"))
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -4)
    title:SetText(PP.PIECE_LABEL[key] or key)
    f.title = title
    local body = f:CreateFontString(nil, "OVERLAY")
    body:SetFontObject(Font("GameFontHighlightSmall"))
    body:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -18)
    body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 4)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    f.body = body
    f._key = key
    f:SetScript("OnDragStart", function(self)
        local db = F.ProtDB()
        if db and db.locked then
            return
        end
        if F.InLockdown() then
            if not S.dragNotice then
                S.dragNotice = true
                Say("Prot HUD moves out of combat.")
            end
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

local function BuildStrip(f)
    f.icons = {}
    for i = 1, 5 do
        local icon = f:CreateTexture(nil, "ARTWORK")
        icon:SetSize(36, 36)
        f.icons[i] = icon
        -- Border behind the icon so the spell art stays fully visible.
        local glow = f:CreateTexture(nil, "BORDER")
        glow:SetColorTexture(1, 0.82, 0.2, 1)
        glow:Hide()
        f.icons[i].glow = glow
        local tag = f:CreateFontString(nil, "OVERLAY")
        tag:SetFontObject(Font("GameFontHighlightSmall"))
        f.icons[i].tag = tag
    end
    f.body:Hide()
end

local function BuildHoly(f)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(28, 28)
    f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -18)
    f.pips = {}
    for i = 1, 4 do
        local pip = f:CreateTexture(nil, "ARTWORK")
        pip:SetSize(18, 7)
        f.pips[i] = pip
    end
    f.bar = MakeBar(f, 120, 8)
    f.bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 8)
end

local function BuildDefs(f)
    f.slots = {}
    for i = 1, 6 do
        local slot = CreateFrame("Frame", nil, f)
        slot:SetSize(62, 36)
        local icon = slot:CreateTexture(nil, "ARTWORK")
        icon:SetSize(22, 22)
        icon:SetPoint("LEFT", slot, "LEFT", 2, 0)
        slot.icon = icon
        local text = slot:CreateFontString(nil, "OVERLAY")
        text:SetFontObject(Font("GameFontHighlightSmall"))
        text:SetPoint("LEFT", icon, "RIGHT", 3, 0)
        slot.text = text
        local lock = slot:CreateTexture(nil, "OVERLAY")
        lock:SetAllPoints(icon)
        lock:SetColorTexture(0.55, 0.25, 0.75, 0.55)
        lock:Hide()
        slot.lock = lock
        f.slots[i] = slot
    end
    f.body:Hide()
end

local function ScreenSize()
    local ui = _G.UIParent
    local W = ui and Plain(ui:GetWidth())
    local H = ui and Plain(ui:GetHeight())
    W = (type(W) == "number" and W > 0) and W or 1024
    H = (type(H) == "number" and H > 0) and H or 768
    return W, H
end

local function FrameScale(f)
    if f and f.GetScale then
        local s, tag = Plain(f:GetScale())
        if tag == "ok" and type(s) == "number" and s > 0 then
            return s
        end
    end
    return 1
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
    -- GetLeft is in the frame's own scale. Convert to screen pixels before saving.
    local sc = FrameScale(f)
    db.pos[key] = {
        fx = math.max(0, math.min(1, (left * sc) / W)),
        fy = math.max(0, math.min(1, (top * sc) / H)),
    }
    F.Save()
end

local function ApplyStripSize()
    local db = F.ProtDB()
    local f = frames.strip
    if not db or not f then
        return
    end
    if F.InLockdown() then
        S.pending[#S.pending + 1] = { kind = "icon" }
        return
    end
    local icon = db.iconSize or PP.ICON_DEFAULT
    local lay = PP.StripLayout(icon)
    f:SetSize(lay.width, lay.height)
    S.sizeCalls = (S.sizeCalls or 0) + 1
    if f.icons then
        for i = 1, 5 do
            local ic = f.icons[i]
            ic:SetSize(icon, icon)
            ic:ClearAllPoints()
            ic:SetPoint("TOPLEFT", f, "TOPLEFT", PP.STRIP_PAD + (i - 1) * lay.step, lay.iconY)
            if ic.tag then
                ic.tag:ClearAllPoints()
                ic.tag:SetPoint("BOTTOM", ic, "TOP", 0, PP.STRIP_LABEL_GAP)
            end
            if ic.glow then
                ic.glow:ClearAllPoints()
                ic.glow:SetPoint("TOPLEFT", ic, "TOPLEFT", -3, 3)
                ic.glow:SetPoint("BOTTOMRIGHT", ic, "BOTTOMRIGHT", 3, -3)
            end
        end
    end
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
    local sc = FrameScale(f)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (fx * W) / sc, (fy * H) / sc)
end

local SIZES = {
    strip = { 280, 88 }, buffs = { 320, 36 }, holyshield = { 150, 78 },
    defensives = { 420, 56 }, threat = { 360, 52 }, alert = { 420, 56 },
    mana = { 320, 36 }, tot = { 220, 36 }, prepull = { 240, 200 },
    summary = { 520, 32 },
}

local function Build()
    if not IsPaladin() then
        return false
    end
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
        local f = MakePiece(key, sz[1], sz[2])
        if key == "strip" then
            BuildStrip(f)
        elseif key == "holyshield" then
            BuildHoly(f)
        elseif key == "defensives" then
            BuildDefs(f)
        elseif key == "mana" then
            f.bar = MakeBar(f, 300, 12)
            f.bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 6)
            f.gate = f:CreateTexture(nil, "OVERLAY")
            f.gate:SetSize(2, 12)
            f.gate:SetColorTexture(1, 0.62, 0.26, 1)
        elseif key == "threat" then
            f.bar = MakeBar(f, 340, 12)
            f.bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 6)
            f.shield = f:CreateTexture(nil, "OVERLAY")
            f.shield:SetSize(12, 12)
            f.shield:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -4)
            f.shield:SetTexture(SHIELD)
            f.shield:Hide()
        end
        PlacePiece(key)
    end
    ApplyStripSize()
    S.built = true
    F.protFrames = frames
    F.ProtSyncMouse()
    return true
end

function F.ProtSyncMouse()
    local db = F.ProtDB()
    local mouse = db and db.locked == false and not F.InLockdown() and not S.inCombat
    for i = 1, #PP.PIECES do
        local f = frames[PP.PIECES[i]]
        if f and f.EnableMouse then
            f:EnableMouse(mouse and true or false)
        end
    end
end

local function HideMarkers()
    for _, mk in pairs(markers) do
        if mk.Hide then
            mk:Hide()
        end
        if mk.who and mk.who.Hide then
            mk.who:Hide()
        end
    end
end

local function HideAll()
    for _, f in pairs(frames) do
        if f.Hide then
            f:Hide()
        end
    end
    for _, mk in pairs(markers) do
        if mk.Hide then
            mk:Hide()
        end
        if mk.who and mk.who.Hide then
            mk.who:Hide()
        end
        if mk.pct and mk.pct.Hide then
            mk.pct:Hide()
        end
    end
end

function F.ProtMarkerFor(plate)
    return markers[plate]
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
    local play = Api("PlaySound")
    if play then
        pcall(play, kit)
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

local function MakeMarker(plate)
    local mk = markers[plate]
    if mk then
        return mk
    end
    mk = CreateFrame("Frame", nil, plate or UIParent)
    mk:SetSize(16, 16)
    mk:EnableMouse(false)
    local dot = mk:CreateTexture(nil, "OVERLAY")
    dot:SetAllPoints()
    dot:SetColorTexture(0.24, 0.86, 0.42, 1)
    if dot.SetMask then
        pcall(dot.SetMask, dot, MASK)
    end
    mk.dot = dot
    local pct = mk:CreateFontString(nil, "OVERLAY")
    pct:SetFontObject(Font("GameFontHighlightSmall"))
    mk.pct = pct
    local who = mk:CreateFontString(nil, "OVERLAY")
    who:SetFontObject(Font("GameFontHighlightSmall"))
    mk.who = who
    mk:Hide()
    markers[plate] = mk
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

MobInCombat = function(unit)
    local fn = Api("UnitAffectingCombat")
    if not fn then
        return false
    end
    local ok, v = pcall(fn, unit)
    if not ok then
        return false
    end
    local p, tag = Plain(v)
    return tag == "ok" and p == true
end

local runnerAt = {}
local plateCursor = 0

local function RunnerUpOn(mob)
    local now = Now()
    if runnerCache[mob] ~= nil and runnerAt[mob] and now - runnerAt[mob] < 1 then
        local v = runnerCache[mob]
        if v == false then
            return nil
        end
        return v
    end
    local best = nil
    local others = Others()
    for i = 1, #others do
        local d = DetailedThreat(others[i].unit, mob)
        local pct = d and not d.secret and (d.scaled or d.raw)
        if type(pct) == "number" and (not best or pct > best) then
            best = pct
        end
    end
    runnerCache[mob] = best or false
    runnerAt[mob] = now
    S.runnerScans = (S.runnerScans or 0) + 1
    return best
end

local function ThreatReadable(mob)
    local _, tag = ThreatTag("player", mob)
    if tag == "ok" then
        return true
    end
    local others = groupOthers
    if type(others) == "table" then
        for i = 1, #others do
            local _, memberTag = ThreatTag(others[i].unit, mob)
            if memberTag == "ok" then
                return true
            end
        end
    end
    return false
end

-- Nameplate dots keep their own target fallback. This cache is not read by
-- the loose-aggro alert. Sample up to 4 mobs even when no tanks are picked.
local function ScanPlateHolds()
    local mobs = holdSampleMobs
    local sampled = listActive and #mobs > 0
    if not sampled then
        -- Check only the mobs sampled this tick, not every known plate.
        local keys = { "target" }
        for unit in pairs(plateUnits) do
            if unit ~= "target" then
                keys[#keys + 1] = unit
            end
        end
        table.sort(keys)
        local n = #keys
        if n == 0 then
            return
        end
        holdSample = {}
        holdSampleMobs = {}
        local checked = 0
        while #holdSampleMobs < HOLD_CAP and checked < n do
            plateHoldCursor = (plateHoldCursor % n) + 1
            checked = checked + 1
            local mob = keys[plateHoldCursor]
            if UnitExistsPlain(mob) and MobHostile(mob) and MobInCombat(mob) then
                holdSampleMobs[#holdSampleMobs + 1] = mob
                local holder, fallback = HolderUnit(mob)
                holdSample[mob] = holder or false
                holdSampleFallback[mob] = fallback == true
            end
        end
        mobs = holdSampleMobs
        if #mobs == 0 then
            return
        end
    end
    local now = Now()
    for i = 1, #mobs do
        local mob = mobs[i]
        local seen = holdSample[mob]
        local fromThreat = type(seen) == "string" and holdSampleFallback[mob] ~= true
        if not fromThreat then
            -- Nil or secret threat: the holder comes from the mob target.
            seen = seen or HolderFromTarget(mob) or false
        end
        seen = seen or false
        if fromThreat then
            -- A status 3 read from readable threat writes on the first sample.
            plateHoldCache[mob] = seen
            plateHoldFallback[mob] = false
        else
            -- A target-derived holder must stay the same across samples at least 1.0 s apart.
            if plateHoldPending[mob] ~= seen or plateHoldFallback[mob] ~= true then
                plateHoldAt[mob] = now
            elseif plateHoldAt[mob] and (now - plateHoldAt[mob]) >= 1.0 then
                plateHoldCache[mob] = seen
            end
            plateHoldFallback[mob] = true
        end
        plateHoldPending[mob] = seen
    end
end

local function IsTargetPlate(mob)
    if mob == "target" or (S.targetPlate and mob == S.targetPlate) then
        return true
    end
    if S.platePass then
        return false
    end
    local same = Api("UnitIsUnit")
    if not same or not UnitExistsPlain("target") then
        return false
    end
    local ok, v = pcall(same, mob, "target")
    local p, tag = Plain(ok and v)
    return tag == "ok" and p == true
end

local function PlateHolderUnit(mob)
    -- Other plates reuse the cache filled by the capped scan. Only the current
    -- target plate may call HolderUnit live.
    if IsTargetPlate(mob) then
        local holder = HolderUnit(mob)
        if holder and ThreatReadable(mob) then
            return holder
        end
    end
    local cached = plateHoldCache[mob]
    if type(cached) == "string" then
        return cached
    end
    return nil
end

local HOLDER_ERR_GAP = 10
local HOLDER_ERR_CAP = 16
local HOLDER_ERR_WRITES = 8
local HOLDER_ERR_LEN = 200
local HOLDER_ERR_MINUTE = 60
local HOLDER_ERR_PER_MIN = 16
local HOLDER_ERR_SECRET = "holder read failed (secret error)"
local holderErrAt = {}
local holderErrWrites = 0
local holderErrWindowAt = 0
local holderErrMinuteAt = 0
local holderErrMinuteWrites = 0

local function ReadHolder(unit)
    local plain = UnitNamePlain(unit)
    local isHealer = PP.IsHealer(UnitRole(unit), UnitClassFile(unit))
    local isTank = false
    local active, picked = PickedState()
    if active and unit ~= "player" then
        local key = UnitKey(unit)
        isTank = key ~= nil and picked[key] == true
    end
    return plain, isHealer, isTank
end

-- issecretvalue runs before Plain, type, tostring, table lookup, or concat.
-- F.Plain compares with nil first, and a secret compare can raise.
local function ValueIsSecret(v)
    local fn = Api("issecretvalue")
    if fn then
        local ok, flag = pcall(fn, v)
        if not ok then
            return true
        end
        local plainFlag, flagTag = Plain(flag)
        if flagTag == "secret" then
            return true
        end
        if flagTag == "ok" and plainFlag == true then
            return true
        end
    end
    local okPlain, _, tag = pcall(Plain, v)
    if not okPlain then
        return true
    end
    return tag == "secret"
end

-- Cap at 200 bytes, then drop a trailing partial UTF-8 sequence.
local function CapHolderError(msg)
    if type(msg) ~= "string" then
        return "holder read failed"
    end
    if #msg <= HOLDER_ERR_LEN then
        return msg
    end
    local cut = msg:sub(1, HOLDER_ERR_LEN)
    local n = #cut
    while n > 0 do
        local b = cut:byte(n)
        if b < 128 or b > 191 then
            break
        end
        n = n - 1
    end
    if n < 1 then
        return ""
    end
    local lead = cut:byte(n)
    local need = 1
    if lead >= 194 and lead <= 223 then
        need = 2
    elseif lead >= 224 and lead <= 239 then
        need = 3
    elseif lead >= 240 and lead <= 244 then
        need = 4
    elseif lead >= 128 then
        n = n - 1
        return cut:sub(1, n)
    end
    local have = #cut - n + 1
    if need > have then
        return cut:sub(1, n - 1)
    end
    return cut
end

local function HolderErrorText(err)
    if ValueIsSecret(err) then
        return HOLDER_ERR_SECRET
    end
    local okPlain, plain, tag = pcall(Plain, err)
    if not okPlain or tag == "secret" then
        return HOLDER_ERR_SECRET
    end
    if tag ~= "ok" then
        return "holder read failed"
    end
    local kind = type(plain)
    if kind == "string" then
        return CapHolderError(plain)
    end
    -- table, userdata, function, and thread tostring values include addresses.
    if kind == "table" or kind == "userdata" or kind == "function" or kind == "thread" then
        return "holder read failed (" .. kind .. ")"
    end
    local okText, text = pcall(tostring, plain)
    if not okText or ValueIsSecret(text) then
        return HOLDER_ERR_SECRET
    end
    local okTextPlain, plainText, textTag = pcall(Plain, text)
    if not okTextPlain or textTag == "secret" then
        return HOLDER_ERR_SECRET
    end
    if textTag == "ok" and type(plainText) == "string" then
        return CapHolderError(plainText)
    end
    return "holder read failed"
end

local function PruneHolderErrors(now)
    for msg, at in pairs(holderErrAt) do
        if type(msg) ~= "string" or type(at) ~= "number" or (now - at) >= HOLDER_ERR_GAP then
            holderErrAt[msg] = nil
        end
    end
    local n = 0
    for _ in pairs(holderErrAt) do
        n = n + 1
    end
    while n > HOLDER_ERR_CAP do
        local oldestMsg, oldestAt = nil, nil
        for msg, at in pairs(holderErrAt) do
            if oldestAt == nil or at < oldestAt then
                oldestMsg, oldestAt = msg, at
            end
        end
        if oldestMsg == nil then
            break
        end
        holderErrAt[oldestMsg] = nil
        n = n - 1
    end
end

local function LogHolderError(err)
    if F.logOn ~= true then
        return
    end
    local msg = HolderErrorText(err)
    if ValueIsSecret(msg) or type(msg) ~= "string" then
        msg = HOLDER_ERR_SECRET
    end
    msg = CapHolderError(msg)
    local now = Now()
    if (now - holderErrWindowAt) >= HOLDER_ERR_GAP then
        holderErrWindowAt = now
        holderErrWrites = 0
    end
    if (now - holderErrMinuteAt) >= HOLDER_ERR_MINUTE then
        holderErrMinuteAt = now
        holderErrMinuteWrites = 0
    end
    PruneHolderErrors(now)
    local last = holderErrAt[msg]
    if type(last) == "number" and (now - last) < HOLDER_ERR_GAP then
        return
    end
    if holderErrWrites >= HOLDER_ERR_WRITES then
        return
    end
    if holderErrMinuteWrites >= HOLDER_ERR_PER_MIN then
        return
    end
    holderErrAt[msg] = now
    PruneHolderErrors(now)
    holderErrWrites = holderErrWrites + 1
    holderErrMinuteWrites = holderErrMinuteWrites + 1
    if type(F.Log) == "function" then
        F.Log("prot", "holder read: " .. msg)
    end
end

local function PlateHolderInfo(mob)
    local unit = PlateHolderUnit(mob)
    if not unit then
        ClearNameRead()
        return nil, false, false
    end
    ClearNameRead()
    nameReadBatch = true
    local ok, name, healer, tank = pcall(ReadHolder, unit)
    ClearNameRead()
    if not ok then
        pcall(LogHolderError, name)
        return nil, false, false
    end
    return name, healer, tank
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
    local canAttack = Api("UnitCanAttack")
    if canAttack then
        local ok, v = pcall(canAttack, "player", unit)
        if ok then
            local p, tag = Plain(v)
            hostile = tag == "ok" and p == true
        end
    end
    if not hostile then
        return { show = false }
    end
    if not MobInCombat(unit) then
        return { show = false }
    end
    local det = DetailedThreat("player", unit)
    local status = det and not det.secret and det.status
    if status == nil then
        status = ThreatOn("player", unit)
    end
    if status == nil then
        return { show = false }
    end
    local pct = det and not det.secret and (det.scaled or det.raw) or nil
    local holder, healer, holderTank = nil, false, false
    -- The holder only matters when you do not have the mob.
    if status ~= 3 then
        holder, healer, holderTank = PlateHolderInfo(unit)
    end
    local runner = nil
    -- Runner-up is only used for status 3, and only for the current target or
    -- the few plates chosen for this tick. Other plates reuse the last reading.
    if status == 3 then
        if S.scanPlates and S.scanPlates[unit] then
            runner = RunnerUpOn(unit)
        elseif runnerCache[unit] ~= nil and runnerCache[unit] ~= false then
            runner = runnerCache[unit]
        end
    end
    return PP.PlateThreat({
        usable = true,
        inCombat = true,
        status = status,
        pct = pct,
        runnerUp = runner,
        warn = db.plateWarn,
        holder = holder,
        holderHealer = healer,
        holderTank = holderTank,
        showWho = db.plateWho,
    })
end

local function PaintPlate(unit)
    local db = F.ProtDB()
    local plate = PlateFrame(unit)
    if not plate then
        local old = plateUnits[unit]
        if old and markers[old] then
            markers[old]:Hide()
        end
        plateUnits[unit] = nil
        return
    end
    -- Recycled nameplateN: drop the marker that belonged to the previous plate.
    local prev = plateUnits[unit]
    if prev and prev ~= plate and markers[prev] then
        markers[prev]:Hide()
    end
    plateUnits[unit] = plate
    local mk = MakeMarker(plate)
    local info = F.ProtReadPlate(unit)
    if not info.show then
        mk:Hide()
        if mk.who then
            mk.who:Hide()
        end
        return
    end
    local size = db.plateSize or PP.DOT_DEFAULT
    mk:SetSize(size, size)
    ColorDot(mk.dot, info.color)
    mk:ClearAllPoints()
    local side = PP.PlateSide(db.plateSide)
    if side == "left" then
        mk:SetPoint("RIGHT", plate, "LEFT", -4, 0)
        mk.pct:ClearAllPoints()
        mk.pct:SetPoint("LEFT", plate, "RIGHT", 4, 0)
    else
        mk:SetPoint("LEFT", plate, "RIGHT", 4, 0)
        mk.pct:ClearAllPoints()
        mk.pct:SetPoint("RIGHT", plate, "LEFT", -4, 0)
    end
    if db.platePct and info.pctText then
        mk.pct:SetText(info.pctText)
        mk.pct:Show()
    else
        mk.pct:SetText("")
        mk.pct:Hide()
    end
    if info.line and (info.color ~= "red" or db.plateWho or info.mark == "OK") then
        mk.who:SetText(info.line)
        mk.who:ClearAllPoints()
        mk.who:SetPoint("TOP", plate, "BOTTOM", 0, -2)
        mk.who:Show()
    else
        mk.who:SetText("")
        mk.who:Hide()
    end
    mk:Show()
end

local RefreshPlates

function F.ProtRefreshPlates()
    RefreshPlates()
end

RefreshPlates = function()
    if not F.ProtActive() then
        return
    end
    local list = {}
    for unit in pairs(plateUnits) do
        list[#list + 1] = unit
    end
    S.scanPlates = {}
    local targetPlate = nil
    local hasTarget = UnitExistsPlain("target")
    local same = hasTarget and Api("UnitIsUnit")
    if same then
        for i = 1, #list do
            local ok, v = pcall(same, list[i], "target")
            local p, tag = Plain(ok and v)
            if tag == "ok" and p == true then
                targetPlate = list[i]
            end
        end
    end
    S.targetPlate = targetPlate
    S.platePass = true
    if targetPlate then
        S.scanPlates[targetPlate] = true
    end
    local n = #list
    if n > 0 then
        for _ = 1, math.min(4, n) do
            plateCursor = (plateCursor % n) + 1
            S.scanPlates[list[plateCursor]] = true
        end
    end
    for i = 1, n do
        PaintPlate(list[i])
    end
    S.scanPlates = nil
    S.platePass = nil
    S.targetPlate = nil
end

function F.ProtPlateAdded(unit)
    local u, tag = Plain(unit)
    if tag ~= "ok" or type(u) ~= "string" then
        return
    end
    plateUnits[u] = PlateFrame(u) or true
    if F.ProtActive() then
        PaintPlate(u)
    end
end

function F.ProtPlateRemoved(unit)
    local u, tag = Plain(unit)
    if tag ~= "ok" or type(u) ~= "string" then
        return
    end
    local plate = plateUnits[u]
    plateUnits[u] = nil
    runnerCache[u] = nil
    runnerAt[u] = nil
    holdCache[u] = nil
    holdPending[u] = nil
    holdPendingAt[u] = nil
    holdFallback[u] = nil
    plateHoldCache[u] = nil
    plateHoldPending[u] = nil
    plateHoldAt[u] = nil
    plateHoldFallback[u] = nil
    if plate and plate ~= true and markers[plate] then
        markers[plate]:Hide()
        if markers[plate].who then
            markers[plate].who:Hide()
        end
    end
end

-- ---------------------------------------------------------------- evaluate
local rfKnown = nil
local rfLast = nil

local function HasRighteousFury()
    if rfKnown ~= nil then
        return rfKnown
    end
    if not F.ReadPlayerBuff then
        rfKnown = rfLast == true
        return rfKnown
    end
    local found = false
    local unreadable = false
    for i = 1, BUFF_SCAN_MAX do
        local st, aura = F.ReadPlayerBuff(i)
        if st == "end" then
            break
        end
        if st == "secret" or st == "error" or st == "blocked" then
            unreadable = true
            break
        end
        if st == "ok" then
            local name = Field(aura, "name")
            local sid = Field(aura, "spellId")
            if sid == 25780 or name == PP.RIGHTEOUS_FURY_NAME then
                found = true
                break
            end
        end
    end
    if found then
        rfKnown = true
        rfLast = true
        return true
    end
    if unreadable then
        -- Secret or blocked aura reads must not drop a known Righteous Fury mid-fight.
        rfKnown = rfLast == true
        return rfKnown
    end
    rfKnown = false
    rfLast = false
    return false
end

local function WantShow()
    local db = F.ProtDB()
    if not db or not PP then
        return false
    end
    return PP.ShowHud({
        classFile = S.paladin and "PALADIN" or ClassFile(),
        enabled = db.enabled,
        force = db.force,
        protSpec = ProtSpec(),
        righteousFury = HasRighteousFury(),
    })
end

function F.ProtActive()
    return S.paladin == true and WantShow()
end

local function QueueOocEval()
    if S.inCombat or S.ticker or S.evalQueued then
        return
    end
    local timer = _G.C_Timer
    if not timer or type(timer.After) ~= "function" then
        F.ProtEvaluate()
        return
    end
    S.evalQueued = true
    pcall(timer.After, 0.25, function()
        S.evalQueued = false
        if not S.inCombat then
            F.ProtEvaluate()
        end
    end)
end

local function WantTicker()
    if not F.ProtActive() then
        return false
    end
    local db = F.ProtDB()
    if not db then
        return false
    end
    return S.inCombat or db.showOoc == true or db.locked == false or S.unlocked == true
end

local function ReadyMap()
    local known, ready, left = {}, {}, {}
    for key, res in pairs(resolved) do
        if res and res.known then
            known[key] = true
            local st, remain = CooldownReady(res.id)
            if st == false then
                ready[key] = false
            elseif st == true then
                ready[key] = true
            end
            left[key] = remain
        end
    end
    return known, ready, left
end

local function TargetInfo()
    if not UnitExistsPlain("target") then
        return false, nil, nil
    end
    local hp
    local uh, uhm = Api("UnitHealth"), Api("UnitHealthMax")
    if uh and uhm then
        local ok, v = pcall(uh, "target")
        local ok2, m = pcall(uhm, "target")
        if ok and ok2 then
            local p, tag = Plain(v)
            local q, tag2 = Plain(m)
            if tag == "ok" and tag2 == "ok" and type(p) == "number" and type(q) == "number" and q > 0 then
                hp = (p / q) * 100
            end
        end
    end
    local creature
    local ct = Api("UnitCreatureType")
    if ct then
        local ok, name, id = pcall(ct, "target")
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
    if not Api("UnitIsUnit") then
        return { plain = false }
    end
    if not UnitExistsPlain("target") or not UnitExistsPlain("targettarget") then
        return { plain = true }
    end
    local ok, same = pcall(Api("UnitIsUnit"), "targettarget", "player")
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
    local active, picked = PickedState()
    local key = UnitKey("targettarget")
    return {
        plain = name ~= nil, isYou = false,
        isTank = PP.IsTank(role, MainTankFlag("targettarget"), {
            active = active,
            picked = key and picked[key] == true,
            isPlayer = false,
        }),
        name = name, seal = auras.seal,
        picked = active and key and picked[key] == true,
    }
end

local function NoteHolyShield(up)
    if up and not S.hsUp then
        S.hsStrikes = 0
    elseif (not up) and S.hsUp then
        S.hsStrikes = 0
    end
    S.hsUp = up and true or false
end

function F.ProtEvaluate()
    if not F.ProtActive() or not S.built then
        HideAll()
        return
    end
    S.evals = S.evals + 1
    S.dirty = false
    PickedState()
    ScanHolds()
    ScanPlateHolds()
    local db = F.ProtDB()
    local auras = ScanPlayerAuras()
    S.auras = auras
    NoteHolyShield(auras.holyShield)
    local known, ready, left = ReadyMap()
    local manaPct = ManaPct()
    local hasTarget, hp, creature = TargetInfo()
    local preview = db.showOoc or S.unlocked
    local inFight = S.inCombat

    if db.priority and (inFight or preview) then
        local plan = PP.Priority({
            mode = db.mode, manaPct = manaPct or 100, manaGate = db.manaGate,
            hasTarget = hasTarget, targetHpPct = hp, creature = creature,
            seal = auras.seal, sealLeft = auras.sealLeft, known = known, ready = ready,
            holyShieldUp = auras.holyShield,
        })
        local strip = frames.strip
        if strip and strip.icons then
            strip.title:SetText(PP.MODE_LABEL[db.mode] or db.mode)
            for i = 1, 5 do
                local ic = plan.icons[i]
                local tex = strip.icons[i]
                if ic then
                    local res = resolved[ic.key]
                    if res and res.icon then
                        tex:SetTexture(res.icon)
                    end
                    tex:Show()
                    if tex.glow then
                        if ic.tag == "OFF-GCD" then
                            tex.glow:SetColorTexture(0.22, 0.89, 1, 1)
                            tex.glow:Show()
                        elseif plan.next == ic.key or ic.tag == "NEXT #1" then
                            tex.glow:SetColorTexture(1, 0.82, 0.2, 1)
                            tex.glow:Show()
                        else
                            tex.glow:Hide()
                        end
                    end
                    if tex.SetDesaturated then
                        tex:SetDesaturated(ic.dim and true or false)
                    end
                    if tex.SetAlpha then
                        tex:SetAlpha(ic.dim and 0.4 or 1)
                    end
                    if tex.tag then
                        local label = ic.taunt or ic.tag or ""
                        tex.tag:SetText(label)
                        tex.tag:ClearAllPoints()
                        tex.tag:SetPoint("BOTTOM", tex, "TOP", 0, PP.STRIP_LABEL_GAP)
                        if label ~= "" then tex.tag:Show() else tex.tag:Hide() end
                    end
                else
                    tex:Hide()
                    if tex.glow then tex.glow:Hide() end
                    if tex.tag then tex.tag:Hide() end
                end
            end
            if plan.tauntWarn and db.tauntGuard then
                strip.title:SetText("SWAP TO SEAL OF RIGHTEOUSNESS")
            end
        end
        ShowPiece("strip", true)
    else
        ShowPiece("strip", preview, "Priority strip")
    end

    if db.buffs and (inFight or preview or db.showOoc) then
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
        local box = frames.holyshield
        if box and (hs.show or preview) then
            local res = resolved.holyshield
            if box.icon and res and res.icon then
                box.icon:SetTexture(res.icon)
            end
            local charges = hs.charges or 0
            if box.pips then
                for i = 1, 4 do
                    box.pips[i]:ClearAllPoints()
                    box.pips[i]:SetPoint("TOPLEFT", box, "TOPLEFT", 40 + (i - 1) * 22, -22)
                    if i <= charges then
                        box.pips[i]:SetColorTexture(0.30, 0.79, 0.94, 1)
                    else
                        box.pips[i]:SetColorTexture(0.15, 0.19, 0.26, 1)
                    end
                    box.pips[i]:Show()
                end
            end
            if box.bar then
                local pct = 0
                if type(hs.left) == "number" then
                    pct = math.max(0, math.min(100, hs.left / PP.HOLY_SHIELD_DURATION * 100))
                end
                SetBar(box.bar, pct, 0.28, 0.58, 0.94)
            end
            box.title:SetText("Holy Shield  " .. tostring(hs.strikes) .. "/" .. tostring(hs.goal))
            ShowPiece("holyshield", true)
        else
            ShowPiece("holyshield", false)
        end
    else
        ShowPiece("holyshield", false)
    end

    if db.defensives and (inFight or preview) then
        local rows = PP.DefensiveState({
            forbearance = auras.forbearance, forbearanceLeft = auras.forbLeft,
            forbearanceOn = db.forbearance, ready = ready,
        })
        local box = frames.defensives
        if box and box.slots then
            for i = 1, 6 do
                local row = rows[i]
                local slot = box.slots[i]
                slot:ClearAllPoints()
                slot:SetPoint("TOPLEFT", box, "TOPLEFT", 6 + (i - 1) * 68, -16)
                local res = row and resolved[row.key]
                if slot.icon and res and res.icon then
                    slot.icon:SetTexture(res.icon)
                end
                local label = ""
                if row then
                    if row.locked then
                        label = "Forb"
                    elseif type(left[row.key]) == "number" and left[row.key] > 0 then
                        label = tostring(math.floor(left[row.key] + 0.5))
                    elseif row.ready then
                        label = "OK"
                    else
                        label = row.stat or ""
                    end
                end
                slot.text:SetText(label)
                if row and row.locked then
                    slot.lock:Show()
                else
                    slot.lock:Hide()
                end
                slot:Show()
            end
        end
        ShowPiece("defensives", true)
    else
        ShowPiece("defensives", false)
    end

    if db.threat and (inFight or preview) then
        local th = TargetThreat()
        local active, picked = PickedState()
        local holderName = UnitNamePlain("targettarget")
        local holderKey = UnitKey("targettarget")
        local holderPicked = active and holderKey and picked[holderKey] == true
        local lead = PP.ThreatLead({
            usable = th.usable, youPct = th.youPct, nextPct = th.nextPct,
            nextName = th.nextName, status = th.status, tanking = th.tanking,
            warn = db.plateWarn, unknown = th.unknown,
            coTank = holderPicked and th.tanking ~= true,
        })
        local box = frames.threat
        if lead.show and box then
            local line = lead.text
            if holderPicked and holderName then
                line = "|T" .. SHIELD .. ":12|t " .. holderName .. " holds aggro"
            elseif lead.color ~= "gray" and lead.nextName then
                line = line .. "  " .. lead.nextName .. " " .. tostring(math.floor((lead.nextPct or 0) + 0.5)) .. "%"
            end
            if not holderPicked and lead.color ~= "gray" and type(lead.lead) == "number" then
                line = line .. "  Lead +" .. tostring(math.floor(lead.lead + 0.5)) .. "%"
            end
            box.title:SetText(line)
            if box.body then
                if holderPicked then
                    box.body:SetText("CO-TANK — SAFE")
                    box.body:Show()
                else
                    box.body:SetText("")
                end
            end
            if box.shield then
                if holderPicked then
                    box.shield:Show()
                else
                    box.shield:Hide()
                end
            end
            local r, g, b = 0.18, 0.55, 0.28
            if lead.color == "amber" then
                r, g, b = 0.79, 0.54, 0.10
            elseif lead.color == "red" then
                r, g, b = 0.80, 0.18, 0.18
            elseif lead.color == "gray" then
                r, g, b = 0.55, 0.55, 0.58
            end
            if box.bar then
                SetBar(box.bar, holderPicked and 100 or (lead.nextPct or 0), r, g, b)
            end
            ShowPiece("threat", true)
            if lead.color == "red" and not holderPicked and not S.lastAggro then
                PP.SummaryNoteAggro(S.summary)
                PlayAlert("aggro")
            end
            S.lastAggro = lead.color == "red" and not holderPicked
        else
            ShowPiece("threat", preview, "Threat lead")
        end
    else
        ShowPiece("threat", false)
    end

    if db.healerAlert and (inFight or preview) then
        local members, pickedActive = ScanMembers()
        local hit = PP.MobOnHealer(members, pickedActive)
        if hit.show then
            local extra = ""
            if ready.judgement then
                extra = extra .. "  TAUNT READY"
            end
            if ready.bop then
                extra = extra .. "  BoP ready"
            end
            local alertText = hit.title .. extra
            if hit.detail then
                alertText = alertText .. "\n" .. hit.detail
            end
            ShowPiece("alert", true, alertText)
            if S.healerHolder ~= hit.unit then
                S.healerHolder = hit.unit
                PlayAlert("healer")
            end
        else
            S.healerHolder = nil
            ShowPiece("alert", preview, "Mob on healer")
        end
    else
        ShowPiece("alert", false)
    end

    if db.mana and (inFight or preview) then
        local ms = PP.ManaState({ pct = manaPct or 100, gate = db.manaGate, low = db.manaLow })
        local box = frames.mana
        if box then
            box.title:SetText(ms.text .. (ms.note ~= "" and ("  " .. ms.note) or ""))
            if box.bar then
                SetBar(box.bar, ms.pct, 0.18, 0.42, 0.85)
            end
            if box.gate and box.bar then
                box.gate:ClearAllPoints()
                local barW = (box.bar.GetWidth and box.bar:GetWidth()) or 300
                box.gate:SetPoint("BOTTOMLEFT", box.bar, "BOTTOMLEFT", barW * (ms.gate or 40) / 100, 0)
                box.gate:Show()
            end
        end
        ShowPiece("mana", true)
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

    local inGroup = InRaid() or InParty()
    local inInstance = false
    local inst = Api("IsInInstance")
    if inst then
        local ok, inside = pcall(inst)
        local p, tag = Plain(ok and inside)
        inInstance = tag == "ok" and p == true
    end
    if db.prepull and not inFight and (inGroup or inInstance or db.showOoc) then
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
    S.timersActive = (S.bubbleAt ~= nil) or (auras.holyShield and type(auras.hsLeft) == "number")
        or (auras.forbearance and type(auras.forbLeft) == "number")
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
        local timer = _G.C_Timer
        if timer and timer.After then
            pcall(timer.After, 8, function()
                if frames.summary then
                    frames.summary:Hide()
                end
            end)
        end
    end
end

local function StartTicker()
    S.acc, S.plateAcc, S.sampleAcc = 0, 0, 0
    S.ticker = true
    protEv:SetScript("OnUpdate", function(_, elapsed)
        S.acc = S.acc + (elapsed or 0)
        S.plateAcc = S.plateAcc + (elapsed or 0)
        S.sampleAcc = S.sampleAcc + (elapsed or 0)
        if S.acc >= TICK then
            S.acc = 0
            if S.dirty or S.inCombat or S.timersActive then
                F.ProtEvaluate()
            end
        end
        if S.plateAcc >= PLATE_TICK then
            S.plateAcc = 0
            RefreshPlates()
        end
        if S.sampleAcc >= SAMPLE then
            S.sampleAcc = 0
            SampleFight()
        end
    end)
end

local function StopTicker()
    S.ticker = false
    protEv:SetScript("OnUpdate", nil)
end

local function SyncTicker()
    if WantTicker() then
        if not S.ticker then
            StartTicker()
        end
    else
        StopTicker()
    end
end

local function ApplyLock(locked)
    local db = F.ProtDB()
    if not db then
        return
    end
    db.locked = locked and true or false
    S.unlocked = not db.locked
    F.Save()
    F.ProtSyncMouse()
    if S.unlocked and IsPaladin() then
        Build()
        for i = 1, #PP.PIECES do
            ShowPiece(PP.PIECES[i], true, PP.PIECE_LABEL[PP.PIECES[i]] .. " — drag to move")
        end
    else
        F.ProtEvaluate()
    end
    SyncTicker()
end

local function ApplyPending()
    if F.InLockdown() then
        return
    end
    local q = S.pending
    S.pending = {}
    local lockWant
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
        elseif c.kind == "icon" then
            ApplyStripSize()
        elseif c.kind == "lock" then
            lockWant = c.locked
        end
    end
    if lockWant ~= nil then
        ApplyLock(lockWant)
    end
    if S.built then
        for i = 1, #PP.PIECES do
            PlacePiece(PP.PIECES[i])
        end
        ApplyStripSize()
    end
end

-- ---------------------------------------------------------------- events
local PLAIN_EVENTS = {
    "PLAYER_TARGET_CHANGED", "SPELL_UPDATE_COOLDOWN", "PLAYER_ENTERING_WORLD",
    "GROUP_ROSTER_UPDATE", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
    "PLAYER_EQUIPMENT_CHANGED", "SKILL_LINES_CHANGED", "SPELLS_CHANGED",
    "PLAYER_TALENT_UPDATE", "BAG_UPDATE_DELAYED", "UNIT_NAME_UPDATE",
}

local function RegisterAll()
    protEv:RegisterEvent("PLAYER_REGEN_DISABLED")
    protEv:RegisterEvent("PLAYER_REGEN_ENABLED")
    for i = 1, #PLAIN_EVENTS do
        pcall(protEv.RegisterEvent, protEv, PLAIN_EVENTS[i])
    end
    if type(protEv.RegisterUnitEvent) == "function" then
        pcall(protEv.RegisterUnitEvent, protEv, "UNIT_AURA", "player")
        pcall(protEv.RegisterUnitEvent, protEv, "UNIT_SPELLCAST_SUCCEEDED", "player")
        pcall(protEv.RegisterUnitEvent, protEv, "UNIT_POWER_UPDATE", "player")
    else
        protEv:RegisterEvent("UNIT_AURA")
        protEv:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
        protEv:RegisterEvent("UNIT_POWER_UPDATE")
    end
    S.eventsOn = true
end

local function Enable()
    if not F.started then
        return
    end
    S.paladin = IsPaladin()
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
    local db = F.ProtDB()
    S.unlocked = db and db.locked == false
    S.inCombat = F.InLockdown()
    if S.inCombat then
        S.pending[#S.pending + 1] = { kind = "build" }
    else
        Build()
        ApplyPending()
        F.ProtEvaluate()
    end
    SyncTicker()
end

local function Disable()
    StopTicker()
    protEv:UnregisterAllEvents()
    S.eventsOn = false
    S.pending = {}
    HideAll()
end

function F.ProtStart()
    S.paladin = IsPaladin()
    if not S.paladin then
        return
    end
    local db = F.ProtDB()
    F.ProtSyncTanks()
    if db and db.enabled ~= false then
        Enable()
    end
end

protEv:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
    if S.paladin ~= true then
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
    if event == "PLAYER_TARGET_CHANGED" then
        WipeHolds()
    end
    if event == "PLAYER_REGEN_DISABLED" then
        WipeHolds()
        S.inCombat = true
        S.fightStart = Now()
        S.summary = PP.SummaryNew()
        S.hsStrikes = 0
        S.hsUp = false
        F.ProtSyncMouse()
        SyncTicker()
        F.ProtEvaluate()
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        WipeHolds()
        S.inCombat = false
        S.scaleNotice = false
        S.dragNotice = false
        ApplyPending()
        FinishFight()
        HideMarkers()
        F.ProtSyncMouse()
        F.ProtEvaluate()
        SyncTicker()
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
    if event == "UNIT_POWER_UPDATE" then
        local u, tag = Plain(arg1)
        if tag == "ok" and u ~= "player" then
            return
        end
        S.dirty = true
        return
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        local sid, tag = Plain(arg3)
        if tag == "ok" and type(sid) == "number" then
            local hs = PP.SPELLS.holystrike
            for i = 1, #hs.ids do
                if hs.ids[i] == sid and S.hsUp then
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
        end
        S.dirty = true
        return
    end
    if event == "UNIT_AURA" then
        local u, tag = Plain(arg1)
        if tag == "ok" and u ~= "player" then
            return
        end
        rfKnown = nil
        SyncTicker()
        if not F.ProtActive() then
            HideAll()
            return
        end
    end
    if event == "GROUP_ROSTER_UPDATE" then
        groupOthers = nil
        F.ProtSyncTanks()
        if F.RefreshProtTab then
            F.RefreshProtTab()
        end
    end
    if event == "UNIT_NAME_UPDATE" and type(groupOthers) == "table" then
        for i = 1, #groupOthers do
            ResolveMemberName(groupOthers[i])
        end
    end
    if event == "SPELLS_CHANGED" or event == "PLAYER_TALENT_UPDATE" then
        ResolveAll()
    end
    S.dirty = true
    if not S.inCombat and not S.ticker then
        QueueOocEval()
    end
end)

-- ---------------------------------------------------------------- settings / slash
function F.SetProt(key, value)
    if not PaladinOnly() then
        return
    end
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
        if key == "iconSize" then
            ApplyStripSize()
        end
        if not F.InLockdown() then
            ApplyPending()
        end
        S.dirty = true
        SyncTicker()
    end
    if F.RefreshSettings then
        F.RefreshSettings()
    end
    if F.RefreshProtTab then
        F.RefreshProtTab()
    end
end

function F.SetProtScale(key, value)
    if not PaladinOnly() then
        return
    end
    local db = F.ProtDB()
    if not db or not db.scale then
        return
    end
    db.scale[key] = PP.ClampScale(value)
    F.Save()
    if F.InLockdown() then
        local found = false
        for i = 1, #S.pending do
            if S.pending[i].kind == "scale" and S.pending[i].key == key then
                found = true
                break
            end
        end
        if not found then
            S.pending[#S.pending + 1] = { kind = "scale", key = key }
        end
        if not S.scaleNotice then
            S.scaleNotice = true
            Say("Prot HUD size changes when you leave combat.")
        end
        if F.RefreshProtTab then
            F.RefreshProtTab()
        end
        return
    end
    PlacePiece(key)
    if F.RefreshProtTab then
        F.RefreshProtTab()
    end
end

function F.ProtResetPositions(fromQueue)
    if not fromQueue and not PaladinOnly() then
        return
    end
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
    if not PaladinOnly() then
        return
    end
    local db = F.ProtDB()
    if not db then
        return
    end
    if F.InLockdown() then
        S.pending[#S.pending + 1] = { kind = "lock", locked = locked and true or false }
        Say(locked and "Prot HUD locks when you leave combat." or "Prot HUD unlocks when you leave combat.")
        return
    end
    ApplyLock(locked)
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
    if not PaladinOnly() then
        return
    end
    print("Forever Raid Frames Prot probe:")
    local auras = ScanPlayerAuras()
    print("  Holy Shield up=" .. tostring(auras.holyShield) .. " charges=" .. tostring(auras.hsCharges)
        .. " left=" .. tostring(auras.hsLeft) .. " readable=" .. tostring(auras.readable)
        .. " durationOk=" .. tostring(auras.durationOk))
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
        local ts = Api("UnitThreatSituation")
        if ts then
            local ok, v = pcall(ts, unit, mob)
            ProbeLine("UnitThreatSituation " .. unit .. (mob and (" " .. mob) or ""), ok and v or "error")
        else
            print("  UnitThreatSituation missing")
        end
        local td = Api("UnitDetailedThreatSituation")
        if td and mob then
            local ok, a, b, c, d = pcall(td, unit, mob)
            if ok then
                ProbeLine("UnitDetailedThreatSituation " .. unit .. " " .. mob, a, b, c, d)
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
    print("  weapon subtype=" .. tostring(EquippedWeaponSubType()) .. " skill=" .. tostring(skill) .. " cap=" .. tostring(cap))
    print("  defense=" .. tostring(ReadDefense()))
    print("  unconfirmed spell ids:")
    for i = 1, #PP.UNCONFIRMED_IDS do
        local row = PP.UNCONFIRMED_IDS[i]
        local known = IsKnown(row.id)
        print("    " .. row.name .. " " .. tostring(row.id) .. " known=" .. tostring(known))
    end
    local un = Api("UnitName")
    if un then
        local ok, name = pcall(un, "targettarget")
        ProbeLine("targettarget name", ok and name or "error")
    end
    local uu = Api("UnitIsUnit")
    if uu then
        local ok, same = pcall(uu, "targettarget", "player")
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
    if not PaladinOnly() then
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
    if rest == "tanks" then
        F.ProtSyncTanks()
        local rows = F.ProtTankRows()
        local names = {}
        for i = 1, #rows do
            if rows[i].picked then
                names[#names + 1] = rows[i].key
            end
        end
        if #names == 0 then
            Say("Picked tanks: none in this group.")
        else
            Say("Picked tanks: " .. table.concat(names, ", "))
        end
        return
    end
    if rest == "tanks clear" then
        if F.ProtClearTanks() then
            Say("Picked tanks cleared.")
        end
        return
    end
    if rest == "tank" then
        if not TankChangeAllowed() then
            return
        end
        if not UnitExistsPlain("target") then
            Say("Target a friendly player to pick a tank.")
            return
        end
        local friendly = false
        local canAttack = Api("UnitCanAttack")
        if canAttack then
            local ok, v = pcall(canAttack, "player", "target")
            local p, tag = Plain(ok and v)
            friendly = tag == "ok" and p ~= true
        end
        local isPlayer = false
        local isPlayerFn = Api("UnitIsPlayer")
        if isPlayerFn then
            local ok, v = pcall(isPlayerFn, "target")
            local p, tag = Plain(ok and v)
            isPlayer = tag == "ok" and p == true
        end
        if IsPlayerUnit("target") or not friendly or not isPlayer then
            Say("Target a friendly player to pick a tank.")
            return
        end
        local key = UnitKey("target")
        if not key then
            Say("Target name is not readable.")
            return
        end
        local inGroup = false
        local keys = GroupKeys()
        for i = 1, #keys do
            if keys[i] == key then
                inGroup = true
                break
            end
        end
        if not inGroup then
            Say(key .. " is not in your group.")
            return
        end
        local db = F.ProtDB()
        local _, picked = PP.PickedInGroup(db.tanks, keys)
        local on = not picked[key]
        if F.ProtSetTank(key, on) then
            Say(key .. (on and " is a picked tank." or " is no longer a picked tank."))
        end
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
    Say("unknown Prot command. Try /frf prot, on, off, lock, unlock, reset, mode st|aoe|ot, tank, tanks, probe.")
end

-- ---------------------------------------------------------------- Prot tab
local tabUI = {}
local refreshing = false

local function MakeCheck(parent, name, x, y, w, label, onClick)
    local btn = CreateFrame("Button", name, parent)
    btn:EnableMouse(true)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    btn:SetSize(w, 16)
    local box = btn:CreateTexture(nil, "ARTWORK")
    box:SetSize(14, 14)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    box:SetColorTexture(0.18, 0.20, 0.24, 1)
    local check = btn:CreateFontString(nil, "OVERLAY")
    check:SetFontObject(Font("GameFontHighlight"))
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    btn.check = check
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(Font("GameFontNormal"))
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
    fs:SetFontObject(Font("GameFontHighlightSmall"))
    fs:SetPoint("CENTER")
    fs:SetText(label)
    btn.label = fs
    if btn.SetFontString then
        btn:SetFontString(fs)
    end
    btn:SetScript("OnClick", onClick)
    return btn
end

local function MakeSlider(parent, name, x, y, w, lo, hi, step, onChange)
    local s = CreateFrame("Slider", name, parent)
    s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    s:SetSize(w, 16)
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
    thumb:SetSize(10, 16)
    thumb:SetColorTexture(0.94, 0.86, 0.58, 1)
    if s.SetThumbTexture then
        s:SetThumbTexture(thumb)
    end
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(Font("GameFontHighlightSmall"))
    label:SetPoint("BOTTOMLEFT", s, "TOPLEFT", 0, 1)
    label:SetSize(w, 12)
    label._tabX = x
    label._tabY = y - 13
    s.label = label
    s:SetScript("OnValueChanged", function(_, value)
        if refreshing then
            return
        end
        local v = Plain(value)
        if type(v) == "number" then
            onChange(v)
        end
    end)
    return s
end

local function SetSlider(s, value, text)
    if not s then
        return
    end
    if s.label then
        s.label:SetText(text or "")
    end
    if s.SetValue and type(value) == "number" then
        s:SetValue(value)
    end
end

local function RefreshTab()
    local db = F.ProtDB()
    if not db or not tabUI.on then
        return
    end
    refreshing = true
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
    if tabUI.mode and tabUI.mode.label then
        tabUI.mode.label:SetText("Mode: " .. (PP.MODE_LABEL[db.mode] or db.mode))
    end
    if tabUI.lock and tabUI.lock.label then
        tabUI.lock.label:SetText(db.locked and "Unlock HUD" or "Lock HUD")
    end
    if tabUI.side and tabUI.side.label then
        tabUI.side.label:SetText(db.plateSide == "left" and "Side: left" or "Side: right")
    end
    SetSlider(tabUI.gate, db.manaGate, "Consecration gate " .. tostring(db.manaGate) .. "%")
    SetSlider(tabUI.low, db.manaLow, "Low mana " .. tostring(db.manaLow) .. "%")
    SetSlider(tabUI.icon, db.iconSize, "Icon size " .. tostring(db.iconSize))
    SetSlider(tabUI.dot, db.plateSize, "Dot size " .. tostring(db.plateSize))
    SetSlider(tabUI.warn, db.plateWarn, "Warn at " .. tostring(db.plateWarn) .. "%")
    if tabUI.scales then
        for i = 1, #PP.PIECES do
            local key = PP.PIECES[i]
            local pct = math.floor((db.scale[key] or 1) * 100 + 0.5)
            SetSlider(tabUI.scales[key], db.scale[key] or 1, PP.PIECE_LABEL[key] .. " " .. tostring(pct) .. "%")
        end
    end
    if tabUI.tankHead then
        F.ProtSyncTanks()
        local rows = F.ProtTankRows()
        local n = 0
        for i = 1, #rows do
            if rows[i].picked then
                n = n + 1
            end
        end
        tabUI.tankHead:SetText("Tanks: " .. tostring(n) .. " picked")
        if tabUI.tankYouName then
            local you = UnitNamePlain("player") or "You"
            tabUI.tankYouName:SetText(you)
            local L = _G.ForeverRaidFrames_Layout
            if L and L.ClassColor and tabUI.tankYouName.SetTextColor then
                local c = L.ClassColor("PALADIN")
                if c then
                    tabUI.tankYouName:SetTextColor(c[1], c[2], c[3])
                end
            end
        end
        local page = tabUI.tankPage or 0
        local per = #tabUI.tankRows
        local maxPage = math.max(0, math.ceil(#rows / per) - 1)
        if page > maxPage then
            page = maxPage
            tabUI.tankPage = page
        end
        if tabUI.tankPageLabel then
            tabUI.tankPageLabel:SetText("Page " .. tostring(page + 1) .. "/" .. tostring(maxPage + 1))
        end
        for i = 1, per do
            local btn = tabUI.tankRows[i]
            local row = rows[page * per + i]
            if row then
                btn.tankKey = row.key
                btn:Show()
                SetCheck(btn, row.picked)
                if btn.name then
                    btn.name:SetText(row.name)
                    local L = _G.ForeverRaidFrames_Layout
                    if L and L.ClassColor and btn.name.SetTextColor then
                        local c = L.ClassColor(row.classFile)
                        if c then
                            btn.name:SetTextColor(c[1] or c.r or 1, c[2] or c.g or 1, c[3] or c.b or 1)
                        end
                    end
                end
                if btn.className then
                    local label = PP.CLASS_LABEL[row.classFile or ""] or row.classFile or ""
                    btn.className:SetText(label)
                end
            else
                btn.tankKey = nil
                btn:Hide()
            end
        end
    end
    refreshing = false
end
F.RefreshProtTab = RefreshTab

function F.BuildProtTab(parent)
    if not IsPaladin() then
        if not tabUI.only then
            local line = parent:CreateFontString(nil, "OVERLAY")
            line:SetFontObject(Font("GameFontHighlight"))
            line:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -16)
            line:SetText("Paladin only.")
            tabUI.only = line
        end
        return
    end
    if tabUI.built then
        RefreshTab()
        return
    end
    tabUI.on = MakeCheck(parent, "ForeverRaidFramesProtOn", 8, 4, 420,
        "Enable Prot Paladin Helper HUD (Off = 0 events)", function()
            local db = F.ProtDB()
            F.SetProt("enabled", not (db and db.enabled ~= false))
        end)
    tabUI.force = MakeCheck(parent, "ForeverRaidFramesProtForce", 430, 4, 290,
        "Always show on this Paladin", function()
            local db = F.ProtDB()
            F.SetProt("force", not (db and db.force))
        end)
    tabUI.lock = MakeChip(parent, "ForeverRaidFramesProtLock", 8, 24, 110, "Unlock HUD", function()
        local db = F.ProtDB()
        F.SetProtLocked(not (db and db.locked))
        RefreshTab()
    end)
    tabUI.ooc = MakeCheck(parent, "ForeverRaidFramesProtOoc", 128, 24, 200, "Show out of combat", function()
        local db = F.ProtDB()
        F.SetProt("showOoc", not (db and db.showOoc))
    end)
    tabUI.mode = MakeChip(parent, "ForeverRaidFramesProtMode", 340, 24, 120, "Mode: MT (ST)", function()
        local db = F.ProtDB()
        local nextMode = (db.mode == "st" and "aoe") or (db.mode == "aoe" and "ot") or "st"
        F.SetProt("mode", nextMode)
    end)
    MakeChip(parent, "ForeverRaidFramesProtReset", 470, 24, 130, "Reset Positions", function()
        F.ProtResetPositions()
    end)

    local checks = {
        { "priority", "Show priority strip", function() local db = F.ProtDB(); F.SetProt("priority", not db.priority) end },
        { "taunt", "Off-Tank taunt guard", function() local db = F.ProtDB(); F.SetProt("tauntGuard", not db.tauntGuard) end },
        { "tot", "Target-of-target and bubble-taunt", function() local db = F.ProtDB(); F.SetProt("tot", not db.tot) end },
        { "hs", "Holy Shield charges and 2x Holy Strike", function() local db = F.ProtDB(); F.SetProt("holyShield", not db.holyShield) end },
        { "threat", "Threat lead bar", function() local db = F.ProtDB(); F.SetProt("threat", not db.threat) end },
        { "healer", "Mob on healer alert", function() local db = F.ProtDB(); F.SetProt("healerAlert", not db.healerAlert) end },
        { "sound", "Alert sound", function() local db = F.ProtDB(); F.SetProt("sound", not db.sound) end },
        { "rf", "Warn on missing Righteous Fury", function() local db = F.ProtDB(); F.SetProt("rfWarn", not db.rfWarn) end },
        { "aura", "Warn on missing Aura and Seal", function() local db = F.ProtDB(); F.SetProt("auraWarn", not db.auraWarn) end },
        { "def", "Defensive cooldown row", function() local db = F.ProtDB(); F.SetProt("defensives", not db.defensives) end },
        { "forb", "Forbearance lock overlay", function() local db = F.ProtDB(); F.SetProt("forbearance", not db.forbearance) end },
    }
    for i = 1, #checks do
        tabUI[checks[i][1]] = MakeCheck(parent, "ForeverRaidFramesProtC" .. checks[i][1], 8, 48 + (i - 1) * 16, 350, checks[i][2], checks[i][3])
    end
    local right = {
        { "pre", "Pre-pull checklist", function() local db = F.ProtDB(); F.SetProt("prepull", not db.prepull) end },
        { "weap", "Weapon skill warning", function() local db = F.ProtDB(); F.SetProt("weaponWarn", not db.weaponWarn) end },
        { "defn", "Defense cap progress", function() local db = F.ProtDB(); F.SetProt("defenseWarn", not db.defenseWarn) end },
        { "sum", "Post-fight summary (fights over 20s)", function() local db = F.ProtDB(); F.SetProt("summary", not db.summary) end },
        { "plate", "Show threat on enemy nameplates", function() local db = F.ProtDB(); F.SetProt("plateDot", not db.plateDot) end },
        { "platePct", "Show threat % text", function() local db = F.ProtDB(); F.SetProt("platePct", not db.platePct) end },
        { "plateWho", "Show who has it when lost", function() local db = F.ProtDB(); F.SetProt("plateWho", not db.plateWho) end },
    }
    for i = 1, #right do
        tabUI[right[i][1]] = MakeCheck(parent, "ForeverRaidFramesProtR" .. right[i][1], 370, 48 + (i - 1) * 16, 350, right[i][2], right[i][3])
    end
    tabUI.side = MakeChip(parent, "ForeverRaidFramesProtSide", 370, 164, 110, "Side: right", function()
        local db = F.ProtDB()
        F.SetProt("plateSide", db.plateSide == "left" and "right" or "left")
    end)

    tabUI.gate = MakeSlider(parent, "ForeverRaidFramesProtGate", 8, 239, 220, 20, 70, 1, function(v)
        F.SetProt("manaGate", v)
    end)
    tabUI.low = MakeSlider(parent, "ForeverRaidFramesProtLow", 250, 239, 200, 10, 40, 1, function(v)
        F.SetProt("manaLow", v)
    end)
    tabUI.icon = MakeSlider(parent, "ForeverRaidFramesProtIcon", 470, 239, 120, PP.ICON_MIN, PP.ICON_MAX, 1, function(v)
        F.SetProt("iconSize", v)
    end)
    tabUI.dot = MakeSlider(parent, "ForeverRaidFramesProtDot", 8, 270, 160, PP.DOT_MIN, PP.DOT_MAX, 1, function(v)
        F.SetProt("plateSize", v)
    end)
    tabUI.warn = MakeSlider(parent, "ForeverRaidFramesProtWarn", 190, 270, 180, PP.WARN_MIN, PP.WARN_MAX, 1, function(v)
        F.SetProt("plateWarn", v)
    end)

    tabUI.scales = {}
    for i = 1, #PP.PIECES do
        local key = PP.PIECES[i]
        local col = ((i - 1) % 2)
        local row = math.floor((i - 1) / 2)
        tabUI.scales[key] = MakeSlider(parent, "ForeverRaidFramesProtScale" .. key, 8 + col * 360, 302 + row * 30, 320,
            PP.SCALE_MIN, PP.SCALE_MAX, 0.05, function(v)
                F.SetProtScale(key, v)
            end)
    end

    local tankHead = parent:CreateFontString(nil, "OVERLAY")
    tankHead:SetFontObject(Font("GameFontHighlight"))
    tankHead:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -442)
    tankHead:SetSize(180, 14)
    tankHead:SetText("Tanks: 0 picked")
    tabUI.tankHead = tankHead
    _G.ForeverRaidFramesProtTankHead = tankHead
    MakeChip(parent, "ForeverRaidFramesProtTankClear", 200, 440, 100, "Clear tanks", function()
        F.ProtClearTanks()
    end)
    MakeChip(parent, "ForeverRaidFramesProtTankPrev", 310, 440, 50, "Prev", function()
        tabUI.tankPage = math.max(0, (tabUI.tankPage or 0) - 1)
        RefreshTab()
    end)
    MakeChip(parent, "ForeverRaidFramesProtTankNext", 364, 440, 50, "Next", function()
        tabUI.tankPage = (tabUI.tankPage or 0) + 1
        RefreshTab()
    end)
    local tankPage = parent:CreateFontString(nil, "OVERLAY")
    tankPage:SetFontObject(Font("GameFontHighlightSmall"))
    tankPage:SetPoint("TOPLEFT", parent, "TOPLEFT", 420, -444)
    tankPage:SetSize(70, 14)
    tankPage:SetJustifyH("LEFT")
    tankPage:SetText("Page 1/1")
    tabUI.tankPageLabel = tankPage
    _G.ForeverRaidFramesProtTankPage = tankPage

    local hudOnly = parent:CreateFontString(nil, "OVERLAY")
    hudOnly:SetFontObject(Font("GameFontDisableSmall"))
    hudOnly:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -462)
    hudOnly:SetSize(720, 14)
    hudOnly:SetJustifyH("LEFT")
    hudOnly:SetText("Prot HUD only (does nothing while healing).")
    tabUI.tankHudOnly = hudOnly
    _G.ForeverRaidFramesProtTankHudOnly = hudOnly

    local youShield = parent:CreateTexture(nil, "OVERLAY")
    youShield:SetSize(12, 12)
    youShield:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -480)
    youShield:SetTexture(SHIELD)
    tabUI.tankYouShield = youShield
    local youName = parent:CreateFontString(nil, "OVERLAY")
    youName:SetFontObject(Font("GameFontNormal"))
    youName:SetPoint("TOPLEFT", parent, "TOPLEFT", 24, -478)
    youName:SetSize(160, 14)
    youName:SetJustifyH("LEFT")
    youName:SetText("You")
    tabUI.tankYouName = youName
    _G.ForeverRaidFramesProtTankYou = youName
    local youTag = parent:CreateFontString(nil, "OVERLAY")
    youTag:SetFontObject(Font("GameFontHighlightSmall"))
    youTag:SetPoint("TOPLEFT", parent, "TOPLEFT", 188, -478)
    youTag:SetSize(160, 14)
    youTag:SetJustifyH("LEFT")
    youTag:SetText("You · Always a tank")
    tabUI.tankYouTag = youTag
    _G.ForeverRaidFramesProtTankYouTag = youTag
    local youClass = parent:CreateFontString(nil, "OVERLAY")
    youClass:SetFontObject(Font("GameFontHighlightSmall"))
    youClass:SetPoint("TOPLEFT", parent, "TOPLEFT", 360, -478)
    youClass:SetSize(80, 14)
    youClass:SetJustifyH("LEFT")
    youClass:SetText("Paladin")
    tabUI.tankYouClass = youClass

    tabUI.tankRows = {}
    tabUI.tankPage = 0
    for i = 1, 4 do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local btn = MakeCheck(parent, "ForeverRaidFramesProtTank" .. i, 8 + col * 360, 494 + row * 18, 250, "", function(self)
            if self.tankKey then
                local db = F.ProtDB()
                local _, picked = PP.PickedInGroup(db and db.tanks, GroupKeys())
                F.ProtSetTank(self.tankKey, not picked[self.tankKey])
            end
        end)
        btn.name = btn:CreateFontString(nil, "OVERLAY")
        btn.name:SetFontObject(Font("GameFontNormal"))
        btn.name:SetPoint("LEFT", btn, "LEFT", 20, 0)
        btn.name:SetWidth(150)
        btn.name:SetJustifyH("LEFT")
        btn.className = btn:CreateFontString(nil, "OVERLAY")
        btn.className:SetFontObject(Font("GameFontHighlightSmall"))
        btn.className:SetPoint("LEFT", btn, "LEFT", 176, 0)
        btn.className:SetWidth(80)
        btn.className:SetJustifyH("LEFT")
        tabUI.tankRows[i] = btn
    end

    local tankNote = parent:CreateFontString(nil, "OVERLAY")
    tankNote:SetFontObject(Font("GameFontDisableSmall"))
    tankNote:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -530)
    tankNote:SetSize(720, 12)
    tankNote:SetJustifyH("LEFT")
    tankNote:SetText("Picked tanks are cleared when you leave the group.")
    tabUI.tankNote = tankNote
    _G.ForeverRaidFramesProtTankNote = tankNote

    local help = parent:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(Font("GameFontDisableSmall"))
    help:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -544)
    help:SetSize(720, 12)
    help:SetJustifyH("LEFT")
    if help.SetWordWrap then
        help:SetWordWrap(false)
    end
    help:SetText("/frf prot: mode st|aoe|ot, tank, tanks clear, lock, unlock, probe. Drag while unlocked, out of combat. Paladin only.")
    tabUI.help = help
    _G.ForeverRaidFramesProtHelp = help
    tabUI.built = true
    RefreshTab()
end
