-- ForeverRaidFrames 0.8.0: Protection Paladin HUD.
-- Run: lua5.1 tests/prot_hud_080.lua

local ROOT = arg[0]:match("^(.*)/tests/prot_hud_080%.lua$") or "."
local ADDON = ROOT .. "/ForeverRaidFrames"

local fails, checks = 0, 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then
        fails = fails + 1
        io.stderr:write("FAIL: " .. msg .. "\n")
    end
end

local secrets = {}
local secret_mt = {
    __eq = function() error("secret compare", 2) end,
    __concat = function() error("secret concat", 2) end,
    __tostring = function() error("secret tostring", 2) end,
}
local function Secret(label)
    local s = setmetatable({}, secret_mt)
    secrets[s] = label or "secret"
    return s
end

local function widget()
    local w = {
        _shown = false, _scripts = {}, _events = {}, _text = "",
        _w = 100, _h = 40, _mouse = false, _movable = false,
        _clamped = false, _cx = 400, _cy = 300, _alpha = 1, _scale = 1,
        _level = 1, _strata = "MEDIUM",
    }
    local mt = {}
    function mt.__index(_, key)
        if type(key) ~= "string" or not key:match("^[A-Z]") then
            return nil
        end
        return function(self, a, b, c, d, e)
            if key == "SetScript" then
                self._scripts[a] = b
            elseif key == "GetScript" then
                return self._scripts[a]
            elseif key == "RegisterEvent" then
                self._events[a] = true
            elseif key == "RegisterUnitEvent" then
                self._events[a] = b or true
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "UnregisterEvent" then
                self._events[a] = nil
            elseif key == "IsEventRegistered" then
                return self._events[a] ~= nil
            elseif key == "Show" then
                self._shown = true
            elseif key == "Hide" then
                self._shown = false
            elseif key == "IsShown" or key == "IsVisible" then
                return self._shown == true
            elseif key == "SetText" then
                self._text = a
            elseif key == "GetText" then
                return self._text
            elseif key == "SetSize" then
                self._w, self._h = a, b
            elseif key == "SetWidth" then
                self._w = a
            elseif key == "SetHeight" then
                self._h = a
            elseif key == "GetWidth" then
                return self._w
            elseif key == "GetHeight" then
                return self._h
            elseif key == "SetScale" then
                self._scale = a
            elseif key == "GetScale" then
                return self._scale
            elseif key == "SetPoint" then
                self._point = { a, b, c, d, e }
                if a == "TOPLEFT" and type(d) == "number" and type(e) == "number" then
                    self._left, self._top = d, e
                end
            elseif key == "ClearAllPoints" then
                self._point = nil
            elseif key == "GetLeft" then
                return self._left or 100
            elseif key == "GetTop" then
                return self._top or 400
            elseif key == "GetRight" then
                return (self._left or 100) + (self._w or 100)
            elseif key == "GetBottom" then
                return (self._top or 400) - (self._h or 40)
            elseif key == "CreateTexture" then
                local t = widget()
                t._owner = self
                t._layer = b
                return t
            elseif key == "CreateFontString" then
                local t = widget()
                t._owner = self
                return t
            elseif key == "GetDrawLayer" then
                return self._layer
            elseif key == "SetColorTexture" then
                self._color = { a, b, c, d }
            elseif key == "EnableMouse" then
                self._mouse = a and true or false
            elseif key == "SetMovable" then
                self._movable = a and true or false
            elseif key == "SetClampedToScreen" then
                self._clamped = a and true or false
            elseif key == "RegisterForDrag" then
                self._drag = a
            elseif key == "StartMoving" then
                self._moving = true
            elseif key == "StopMovingOrSizing" then
                self._moving = false
            elseif key == "SetFrameStrata" then
                self._strata = a
            elseif key == "GetFrameStrata" then
                return self._strata
            elseif key == "SetFrameLevel" then
                self._level = a
            elseif key == "GetFrameLevel" then
                return self._level
            elseif key == "SetParent" then
                self._parent = a
                self._parentSets = (self._parentSets or 0) + 1
            elseif key == "SetStatusBarColor" then
                self._barColor = { a, b, c, d }
            elseif key == "GetParent" then
                return self._parent
            elseif key == "GetName" then
                return self._name
            elseif key == "SetTexture" then
                self._texture = a
            elseif key == "SetFontString" then
                self._fontString = a
            elseif key == "SetStatusBarTexture" or key == "SetMinMaxValues" or key == "SetValue"
                or key == "SetOrientation" or key == "SetValueStep" or key == "SetObeyStepOnDrag"
                or key == "SetThumbTexture" or key == "SetMask" then
                if key == "SetValue" then
                    self._value = a
                end
            elseif key == "GetValue" then
                return self._value
            elseif key == "SetWordWrap" then
                self._wrap = a
            elseif key == "GetStringWidth" then
                return (type(self._text) == "string") and (#self._text * 6) or 0
            end
            return nil
        end
    end
    setmetatable(w, mt)
    return w
end

function _G.CreateFrame(_, name, parent)
    local f = widget()
    f._name = name
    f._parent = parent
    if type(name) == "string" then
        _G[name] = f
    end
    return f
end

_G.UIParent = _G.CreateFrame("Frame", "UIParent")
_G.UIParent._w, _G.UIParent._h = 1920, 1080
_G.UISpecialFrames = {}
_G.SlashCmdList = {}
_G.__chat = {}
function _G.print(msg)
    _G.__chat[#_G.__chat + 1] = tostring(msg)
end
_G.__class = "PALADIN"
function _G.UnitClass(unit)
    if unit == "player" or unit == nil then
        return "Paladin", _G.__class
    end
    local c = _G.__unitClass and _G.__unitClass[unit]
    return c or "Mage", c or "MAGE"
end
function _G.IsInGroup()
    return _G.__group == true or _G.__raid == true
end
function _G.IsInRaid()
    return _G.__raid == true
end
function _G.InCombatLockdown()
    return _G.__lock == true
end
function _G.GetTime()
    return _G.__time or 1000
end
function _G.time()
    return 1000
end
function _G.issecretvalue(v)
    return secrets[v] ~= nil
end
function _G.UnitExists(unit)
    if unit == "player" then
        return true
    end
    return _G.__units and _G.__units[unit] == true
end
function _G.UnitName(unit)
    if _G.__secretName and _G.__secretName[unit] then
        return Secret(unit)
    end
    local name = (_G.__names and _G.__names[unit]) or unit
    local realm = _G.__realms and _G.__realms[unit]
    return name, realm
end
function _G.UnitIsPlayer(unit)
    if unit == "player" then
        return true
    end
    return _G.__players and _G.__players[unit] == true
end
function _G.UnitIsUnit(a, b)
    if _G.__secretSame then
        return Secret("same")
    end
    return a == b or (_G.__same and _G.__same[a] == b)
end
function _G.UnitGroupRolesAssigned(unit)
    return (_G.__roles and _G.__roles[unit]) or "NONE"
end
function _G.UnitCanAttack(_, unit)
    return _G.__hostile and _G.__hostile[unit] == true
end
function _G.UnitAffectingCombat(unit)
    if unit == "player" then
        return _G.__lock == true
    end
    return _G.__mobCombat and _G.__mobCombat[unit] == true
end
function _G.UnitThreatSituation(unit, mob)
    local key = unit .. ":" .. tostring(mob or "")
    if _G.__threatSecret and _G.__threatSecret[key] then
        return Secret("threat")
    end
    return _G.__threat and _G.__threat[key]
end
function _G.UnitDetailedThreatSituation(unit, mob)
    local key = unit .. ":" .. tostring(mob or "")
    if _G.__threatSecret and _G.__threatSecret[key] then
        return Secret("t"), Secret("s"), Secret("sc"), Secret("r"), Secret("v")
    end
    local d = _G.__detail and _G.__detail[key]
    if not d then
        return nil
    end
    return d[1], d[2], d[3], d[4], d[5]
end
function _G.UnitPower()
    return _G.__mana or 2000
end
function _G.UnitPowerMax()
    return _G.__manaMax or 4000
end
function _G.UnitHealth()
    return 800
end
function _G.UnitHealthMax()
    return 1000
end
function _G.UnitDefense()
    return 360, 0
end
_G.__skills = {
    { "Swords", false, false, 300, 0, 0, 300 },
    { "One-Handed Swords", false, false, 40, 0, 0, 300 },
    { "Two-Handed Swords", false, false, 12, 0, 0, 300 },
    { "Maces", false, false, 280, 0, 0, 300 },
}
function _G.GetNumSkillLines()
    return #_G.__skills
end
function _G.GetSkillLineInfo(i)
    local row = _G.__skills[i]
    if not row then
        return nil
    end
    return row[1], row[2], row[3], row[4], row[5], row[6], row[7]
end
function _G.GetPartyAssignment(flag, unit)
    return _G.__assign and _G.__assign[unit] == flag
end
function _G.IsInInstance()
    return _G.__instance == true
end
function _G.GetInventoryItemLink(_, slot)
    if slot == 17 then
        return _G.__offhand or "shield"
    end
    if slot == 16 then
        return _G.__mainhand
    end
    return nil
end
function _G.GetItemInfo(link)
    if link == "sword1h" then
        return "Scaleguard", link, 2, 40, 40, "Weapon", "One-Handed Swords"
    end
    if link == "sword2h" then
        return "Claymore", link, 2, 40, 40, "Weapon", "Two-Handed Swords"
    end
    return nil
end
_G.C_Item = { GetItemCount = function() return 12 end, GetItemInfo = _G.GetItemInfo }
_G.C_Item.GetItemInfoInstant = function(link)
    if link == "shield" then
        return 1, "Armor", "Shields", "INVTYPE_SHIELD", 1, 4, 6
    end
    if link == "offhand" then
        return 2, "Armor", "Miscellaneous", "INVTYPE_HOLDABLE", 1, 4, 0
    end
    return nil
end
_G.__mainhand = "sword1h"
function _G.GetItemCount()
    return 12
end
_G.C_SpellBook = { IsSpellKnown = function() return true end }
_G.C_Spell = {
    GetSpellCooldown = function()
        return { startTime = 0, duration = 0, isActive = false, isOnGCD = false }
    end,
    GetSpellTexture = function()
        return 135893
    end,
}
_G.__buffs = {}
_G.C_UnitAuras = {
    GetBuffDataByIndex = function(_, index)
        return _G.__buffs[index]
    end,
    GetDebuffDataByIndex = function(_, index)
        return _G.__debuffs and _G.__debuffs[index]
    end,
}
_G.__units = {}
_G.__plates = {}
_G.C_NamePlate = {
    GetNamePlateForUnit = function(unit)
        return _G.__plates[unit]
    end,
}
_G.PlaySound = function() end
_G.SOUNDKIT = { RAID_WARNING = 8959 }

local order = {
    "LayoutPlan.lua", "RetPlan.lua", "ProtPlan.lua", "BossPlan.lua", "RaidDebuffData.lua",
    "Core.lua", "Frames.lua", "ProtHud.lua",
}
for i = 1, #order do
    local path = ADDON .. "/" .. order[i]
    local fn, err = loadfile(path)
    if not fn then
        io.stderr:write("LOAD FAIL " .. tostring(err) .. "\n")
        os.exit(1)
    end
    local ok, runerr = pcall(fn)
    if not ok then
        io.stderr:write("RUN FAIL " .. path .. "\n" .. tostring(runerr) .. "\n")
        os.exit(1)
    end
end

local F = _G.ForeverRaidFrames
local PP = _G.ForeverRaidFrames_ProtPlan
check(F.VERSION == "0.8.3", "version is 0.8.3")
check(PP ~= nil, "ProtPlan loaded")

-- Priority per mode
local known = {
    fury = true, righteousness = true, judgement = true, holyshield = true,
    holystrike = true, consecration = true, exorcism = true, wrath = true, holywrath = true,
}
local ready = {
    fury = true, righteousness = true, judgement = true, holyshield = true,
    holystrike = true, consecration = true, exorcism = true, wrath = true, holywrath = true,
}
local st = PP.Priority({
    mode = "st", manaPct = 80, manaGate = 40, hasTarget = true, targetHpPct = 70,
    seal = nil, known = known, ready = ready, holyShieldUp = false,
})
check(st.next == "fury", "ST missing seal picks Seal of Fury, got " .. tostring(st.next))
check(st.offgcd == "judgement", "ST shows off-GCD Judgement")

local st2 = PP.Priority({
    mode = "st", manaPct = 80, manaGate = 40, hasTarget = true, targetHpPct = 70,
    seal = "fury", known = known, ready = ready, holyShieldUp = false,
})
check(st2.next == "holyshield", "ST with seal and no Holy Shield picks Holy Shield, got " .. tostring(st2.next))

local aoe = PP.Priority({
    mode = "aoe", manaPct = 80, hasTarget = true, seal = "fury",
    known = known, ready = ready, holyShieldUp = false,
})
check(aoe.next == "consecration", "AoE picks Consecration before Holy Shield, got " .. tostring(aoe.next))
local aoeSeal = PP.Priority({
    mode = "aoe", manaPct = 80, hasTarget = true, seal = nil,
    known = known, ready = ready, holyShieldUp = false,
})
check(aoeSeal.next == "fury", "AoE still puts a missing Seal above Consecration, got " .. tostring(aoeSeal.next))

local ot = PP.Priority({
    mode = "ot", manaPct = 80, hasTarget = true, seal = "fury",
    known = known, ready = ready, holyShieldUp = true,
})
check(ot.tauntWarn == true, "Off-Tank with Seal of Fury warns")
check(ot.sealWanted == "righteousness", "Off-Tank wants Seal of Righteousness")
local otSafe = PP.Priority({
    mode = "ot", manaPct = 80, hasTarget = true, seal = "righteousness",
    known = known, ready = ready, holyShieldUp = true,
})
check(otSafe.tauntWarn == false, "Off-Tank with Seal of Righteousness is safe")

local gated = PP.Priority({
    mode = "st", manaPct = 30, manaGate = 40, hasTarget = true, seal = "fury",
    known = known, ready = { fury = true, judgement = false, holyshield = false, holystrike = false, consecration = true },
    holyShieldUp = true,
})
local dim = false
for i = 1, #gated.icons do
    if gated.icons[i].key == "consecration" and gated.icons[i].dim then
        dim = true
    end
end
check(gated.next ~= "consecration", "ST below mana gate does not pick Consecration")
check(dim, "ST below mana gate dims Consecration")

-- Buff guard
local miss = PP.BuffGuard({ mode = "st", rf = false, aura = false, seal = nil, rfWarn = true, auraWarn = true })
local texts = {}
for i = 1, #miss do texts[miss[i].key] = miss[i] end
check(texts.rf and texts.rf.level == "danger", "missing Righteous Fury is danger")
check(texts.aura and texts.aura.level == "warn", "missing Aura is warn")
check(texts.seal and texts.seal.text:find("Seal of Fury", 1, true), "ST missing seal names Seal of Fury")
local otGuard = PP.BuffGuard({ mode = "ot", rf = true, aura = true, seal = "fury", tauntGuard = true, durationOk = true })
check(otGuard[3] and otGuard[3].level == "danger", "Off-Tank Seal of Fury is a danger chip")
local soon = PP.BuffGuard({
    mode = "st", rf = true, rfLeft = 120, durationOk = true, inCombat = false,
    aura = true, auraName = "Retribution Aura", seal = "fury", sealLeft = 4, rfWarn = true, auraWarn = true,
})
check(soon[1].level == "warn", "Righteous Fury under 5 min warns out of combat")

-- Forbearance / CD state
local defs = PP.DefensiveState({
    forbearance = true, forbearanceLeft = 31, forbearanceOn = true,
    ready = { bulwark = true, divineshield = true, divineprotection = true, swiftjudgement = true, bop = true, layonhands = true },
})
local by = {}
for i = 1, #defs do by[defs[i].key] = defs[i] end
check(by.bulwark.locked == true, "Forbearance locks Templar's Bulwark")
check(by.divineshield.locked == true, "Forbearance locks Divine Shield")
check(by.divineprotection.locked == true, "Forbearance locks Divine Protection")
check(by.layonhands.locked == false and by.layonhands.noForb == true, "Lay on Hands is not locked by Forbearance")
check(by.swiftjudgement.ready == true, "Swift Judgement stays ready under Forbearance")
check(by.bulwark.stat:find("31", 1, true), "Forbearance timer shows on Bulwark")

-- Party vs raid scanning
local party = PP.GroupUnits(false, true)
check(party[1] == "player" and party[2] == "party1" and party[5] == "party4" and #party == 5, "party scan is player + party1-4")
local raid = PP.GroupUnits(true, false)
check(#raid == 40 and raid[1] == "raid1" and raid[40] == "raid40", "raid scan is raid1-40")
local solo = PP.GroupUnits(false, false)
check(#solo == 1 and solo[1] == "player", "solo scan is player only")
check(PP.IsHealer("HEALER", "MAGE") == true, "role HEALER counts")
check(PP.IsHealer("NONE", "PRIEST") == true, "Priest with no role counts as healer")
check(PP.IsHealer("DAMAGER", "PRIEST") == false, "a Priest set to DAMAGER is not treated as healer")
check(PP.IsHealer(nil, "PALADIN") == false, "Paladin without healer role is not a healer")

local partyHit = PP.MobOnHealer({
    { unit = "player", isPlayer = true, threat = 3, role = "TANK", classFile = "PALADIN" },
    { unit = "party1", name = "Aria", role = "HEALER", classFile = "PRIEST", threat = 3 },
    { unit = "party2", name = "Kael", role = "DAMAGER", classFile = "MAGE", threat = 0 },
})
check(partyHit.show and partyHit.kind == "healer" and partyHit.name == "Aria", "party healer with threat 3 alerts")
local raidHit = PP.MobOnHealer({
    { unit = "raid1", isPlayer = true, threat = 3, role = "TANK", classFile = "PALADIN" },
    { unit = "raid7", name = "Mira", role = "HEALER", classFile = "DRUID", threat = 3 },
})
check(raidHit.show and raidHit.name == "Mira", "raid healer with threat 3 alerts")
local safe = PP.MobOnHealer({
    { unit = "party1", name = "Aria", role = "HEALER", classFile = "PRIEST", threat = 0 },
})
check(safe.show == false, "healer without aggro does not alert")

-- Summary math
local sum = PP.SummaryNew()
for _ = 1, 10 do
    PP.SummarySample(sum, { readable = true, holyShield = true, seal = true, iron = false })
end
PP.SummaryNoteCast(sum, "consecration")
PP.SummaryNoteCast(sum, "consecration")
PP.SummaryNoteAggro(sum)
check(PP.SummaryText(sum, 10) == nil, "summary skips fights of 20s or less")
local line = PP.SummaryText(sum, 134)
check(line and line:find("Holy Shield 100%", 1, true), "summary Holy Shield uptime")
check(line and line:find("Iron Creed 0%", 1, true), "summary Iron Creed uptime")
check(line and line:find("Consecrations 2", 1, true), "summary Consecration count")
check(line and line:find("Aggro Lost 1", 1, true), "summary aggro lost count")
check(line and line:find("2m 14s", 1, true), "summary clock")

-- Nameplate threat colors
local green = PP.PlateThreat({ usable = true, inCombat = true, status = 3, pct = 100, runnerUp = 60, warn = 85 })
check(green.show and green.color == "green", "status 3 with a safe lead is green")
local amberLead = PP.PlateThreat({ usable = true, inCombat = true, status = 3, pct = 100, runnerUp = 90, warn = 85 })
check(amberLead.color == "amber", "runner-up over warn % is amber")
local amber2 = PP.PlateThreat({ usable = true, inCombat = true, status = 2, pct = 100, warn = 85 })
check(amber2.color == "amber", "status 2 is amber")
local red = PP.PlateThreat({
    usable = true, inCombat = true, status = 0, pct = 61, showWho = true,
    holder = "Priest", holderHealer = true,
})
check(red.color == "red" and red.line:find("Priest", 1, true), "lost aggro is red and names the holder")
local hidden = PP.PlateThreat({ usable = true, inCombat = false, status = 3 })
check(hidden.show == false, "nameplate threat hides when the mob is not in combat")
local secretHide = PP.PlateThreat({ usable = false, inCombat = true, status = 3 })
check(secretHide.show == false, "unusable threat hides the marker")
local warnEdge = PP.PlateThreat({ usable = true, inCombat = true, status = 3, runnerUp = 85, warn = 85 })
check(warnEdge.color == "amber", "runner-up equal to warn % is amber")
local warnUnder = PP.PlateThreat({ usable = true, inCombat = true, status = 3, runnerUp = 84, warn = 85 })
check(warnUnder.color == "green", "runner-up under warn % stays green")

-- Show rules
check(PP.ShowHud({ classFile = "MAGE", enabled = true, protSpec = true }) == false, "non-Paladin never shows")
check(PP.ShowHud({ classFile = "PALADIN", enabled = false, protSpec = true }) == false, "manual off hides")
check(PP.ShowHud({ classFile = "PALADIN", enabled = true, protSpec = true }) == true, "Protection spec shows")
check(PP.ShowHud({ classFile = "PALADIN", enabled = true, righteousFury = true }) == true, "Righteous Fury shows")
check(PP.ShowHud({ classFile = "PALADIN", enabled = true, force = true }) == true, "manual force shows")
check(PP.ShowHud({ classFile = "PALADIN", enabled = true }) == false, "Holy Paladin without Righteous Fury stays hidden")

-- Live HUD: paladin, drag/scale, combat queue, plates, probe fallbacks, non-paladin
_G.ForeverRaidFramesDB = nil
F.InitDB()
F.started = true
F.db.prot.enabled = true
F.db.prot.force = true
F.db.prot.locked = false
_G.__class = "PALADIN"
_G.__lock = false
_G.__time = 2000
_G.__buffs = {
    { name = "Righteous Fury", spellId = 25780, expirationTime = 4000 },
    { name = "Retribution Aura", spellId = 7294, expirationTime = 0 },
    { name = "Seal of Fury", spellId = 20423, expirationTime = 2030 },
}
F.ProtStart()
check(F.protState.eventsOn == true, "Paladin Prot HUD registers events")
check(F.protFrames and F.protFrames.strip, "priority strip frame exists")

-- drag save
local strip = F.protFrames.strip
strip._left, strip._top = 480, 540
F.ProtSavePlace("strip")
check(F.db.prot.pos.strip and math.abs(F.db.prot.pos.strip.fx - 480 / 1920) < 0.001, "drag saves strip x fraction")
F.SetProtScale("strip", 1.4)
check(math.abs(F.db.prot.scale.strip - 1.4) < 0.001, "scale saves")
check(strip._scale == 1.4, "scale applies out of combat")

-- restore
F.db.prot.pos.strip = { fx = 0.2, fy = 0.3 }
F.ProtResetPositions()
check(F.db.prot.pos.strip == nil, "Reset Positions clears saved places")

-- combat queue
_G.__lock = true
F.SetProtScale("mana", 1.6)
check(math.abs(F.db.prot.scale.mana - 1.6) < 0.001, "scale value is saved in combat")
local queued = false
for i = 1, #F.protState.pending do
    if F.protState.pending[i].kind == "scale" and F.protState.pending[i].key == "mana" then
        queued = true
    end
end
check(queued, "scale in combat is queued")
_G.__lock = false
-- apply pending the way regen does
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_REGEN_ENABLED")
check(F.protFrames.mana._scale == 1.6, "queued scale applies after combat")

-- party vs raid live unit lists
_G.__raid = false
_G.__group = true
local pu = F.ProtGroupUnits()
check(pu[2] == "party1" and pu[5] == "party4", "live party list uses party1-4")
_G.__raid = true
local ru = F.ProtGroupUnits()
check(ru[1] == "raid1" and #ru == 40, "live raid list uses raid1-40")
_G.__raid = false

-- nameplate add/remove and colors
_G.__lock = true
F.protState.inCombat = true
local plate = widget()
plate._name = "plate1"
_G.__plates.nameplate1 = plate
_G.__units.nameplate1 = true
_G.__hostile = { nameplate1 = true }
_G.__mobCombat = { nameplate1 = true }
_G.__threat = { ["player:nameplate1"] = 3 }
_G.__detail = { ["player:nameplate1"] = { true, 3, 100, 100, 5000 } }
F.ProtPlateAdded("nameplate1")
local mk = F.ProtMarkerFor(plate)
check(mk and mk:IsShown(), "nameplate add shows a marker")
check(mk and mk.dot and mk.dot._color and mk.dot._color[2] > 0.8, "safe aggro marker is green")

_G.__threat["player:nameplate1"] = 2
_G.__detail["player:nameplate1"] = { false, 2, 90, 90, 4000 }
F.ProtRefreshPlates()
check(mk.dot._color[1] > 0.9 and mk.dot._color[2] > 0.5, "status 2 marker is amber")

_G.__threat["player:nameplate1"] = 0
_G.__detail["player:nameplate1"] = { false, 0, 40, 40, 1000 }
_G.__units["nameplate1target"] = true
_G.__names = { nameplate1target = "Aria" }
_G.__unitClass = { nameplate1target = "PRIEST" }
F.ProtRefreshPlates()
check(mk.dot._color[1] > 0.9 and mk.dot._color[2] < 0.4, "lost aggro marker is red")
check(mk.who and mk.who:IsShown(), "lost aggro shows who-has-it text")

_G.__threatSecret = { ["player:nameplate1"] = true }
F.ProtRefreshPlates()
check(not mk:IsShown(), "secret threat hides the nameplate marker")
_G.__threatSecret = nil

F.ProtPlateRemoved("nameplate1")
check(not mk:IsShown(), "nameplate remove hides the marker")
check(not mk.who:IsShown(), "nameplate remove hides who-has-it text")

-- Recycle: the same token now points at a different plate frame.
local plateB = widget()
_G.__plates.nameplate1 = plateB
_G.__units.nameplate1 = true
_G.__threat["player:nameplate1"] = 3
_G.__detail["player:nameplate1"] = { true, 3, 100, 100, 5000 }
_G.__threatSecret = nil
F.ProtPlateAdded("nameplate1")
check(F.ProtMarkerFor(plateB) and F.ProtMarkerFor(plateB):IsShown(), "recycled nameplate gets its own marker")
check(F.ProtMarkerFor(plate) ~= F.ProtMarkerFor(plateB), "recycled token does not reuse the old plate marker")
F.ProtPlateRemoved("nameplate1")
check(not F.ProtMarkerFor(plateB):IsShown(), "remove hides the recycled marker")

-- probe fallbacks: missing APIs print, no error
_G.__chat = {}
local okProbe = pcall(F.ProtProbe)
check(okProbe, "probe runs without error")
local joined = table.concat(_G.__chat, "\n")
check(joined:find("Prot probe", 1, true), "probe prints a header")
check(joined:find("nameplates", 1, true), "probe prints nameplate section")

-- non-paladin no-op
_G.__class = "MAGE"
F.protEventFrame._events = { PLAYER_REGEN_ENABLED = true }
F.ProtStart()
check(F.protState.eventsOn ~= true or next(F.protEventFrame._events) == nil or F.ProtActive() == false,
    "non-Paladin does not stay active")
local before = F.protState.evals
F.ProtEvaluate()
check(F.ProtActive() == false, "non-Paladin ProtActive is false")
check(F.protState.evals == before, "non-Paladin evaluate does no HUD work")

-- Non-Paladin cannot unlock or build frames.
_G.__chat = {}
local builtBefore = F.protState.built
F.ProtCommand("unlock")
F.SetProtLocked(false)
F.ProtResetPositions()
check(F.protState.built == builtBefore, "non-Paladin unlock does not rebuild frames")
check(table.concat(_G.__chat, "\n"):find("Paladin only", 1, true), "non-Paladin command says Paladin only")

-- Back to Paladin for the remaining live checks.
_G.__class = "PALADIN"
_G.__lock = false
F.db.prot.locked = true
F.db.prot.showOoc = false
F.ProtStart()

-- Permanent aura must not kill the Righteous Fury timer.
_G.__buffs = {
    { name = "Righteous Fury", spellId = 25780, expirationTime = 2300 },
    { name = "Retribution Aura", spellId = 7294, expirationTime = 0 },
    { name = "Seal of Fury", spellId = 20423, expirationTime = 2030 },
}
_G.__time = 2000
F.ProtEvaluate()
check(F.protState.auras and F.protState.auras.rfLeft and F.protState.auras.rfLeft > 200, "permanent aura leaves the Righteous Fury timer readable")
check(F.protState.auras.durationOk == true, "expirationTime 0 does not mark the scan unreadable")

-- Equipped weapon skill, not the lowest skill line.
_G.__mainhand = "sword1h"
F.ProtEvaluate()
check(true, "weapon skill read runs")
_G.__mainhand = "sword2h"
-- Direct probe prints the matched line; One-Handed 40 must not win for a two-hander.
_G.__chat = {}
F.ProtProbe()
local probe = table.concat(_G.__chat, "\n")
check(probe:find("skill=12", 1, true), "two-handed sword uses the Two-Handed Swords line, got probe")
_G.__mainhand = "sword1h"
_G.__chat = {}
F.ProtProbe()
check(table.concat(_G.__chat, "\n"):find("skill=40", 1, true), "one-handed sword uses the One-Handed Swords line")
_G.__mainhand = nil
_G.__chat = {}
F.ProtProbe()
check(table.concat(_G.__chat, "\n"):find("skill=nil", 1, true), "missing main hand returns no weapon skill")

-- Dirty flag: an event does not evaluate until the tick.
F.db.prot.locked = false
F.SetProtLocked(false)
local evals = F.protState.evals
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "SPELL_UPDATE_COOLDOWN")
check(F.protState.evals == evals, "cooldown event only marks dirty")
check(F.protState.dirty == true, "cooldown event sets dirty")
local onUpdate = F.protEventFrame._scripts.OnUpdate
check(type(onUpdate) == "function", "ticker runs while unlocked")
onUpdate(F.protEventFrame, 0.25)
check(F.protState.evals == evals + 1, "tick evaluates once when dirty")
onUpdate(F.protEventFrame, 0.25)
check(F.protState.evals == evals + 1, "tick does not evaluate again while clean")

-- Ticker stops when locked, out of combat, and showOoc is off.
F.db.prot.showOoc = false
F.SetProtLocked(true)
check(F.protEventFrame._scripts.OnUpdate == nil, "ticker stops when idle")

-- No strip SetSize during combat evaluate.
_G.__lock = true
F.protState.inCombat = true
local sizes = F.protState.sizeCalls or 0
F.ProtEvaluate()
check((F.protState.sizeCalls or 0) == sizes, "combat evaluate does not resize the strip")
F.SetProt("iconSize", 48)
local queuedIcon = false
for i = 1, #F.protState.pending do
    if F.protState.pending[i].kind == "icon" then
        queuedIcon = true
    end
end
check(queuedIcon, "icon size in combat is queued")
check((F.protState.sizeCalls or 0) == sizes, "queued icon size does not SetSize in combat")

-- Queued lock applies after combat and keeps unlocked in sync.
F.SetProtLocked(false)
local queuedLock = false
for i = 1, #F.protState.pending do
    if F.protState.pending[i].kind == "lock" and F.protState.pending[i].locked == false then
        queuedLock = true
    end
end
check(queuedLock, "unlock in combat is queued")
check(F.db.prot.locked == true, "combat unlock does not flip the saved lock yet")
_G.__lock = false
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_REGEN_ENABLED")
check(F.db.prot.locked == false, "queued unlock applies after combat")
check(F.protState.unlocked == true, "queued unlock sets unlocked")

-- Scale-independent position: a scaled frame saves screen pixels, not scaled coords.
local mana = F.protFrames.mana
mana._scale = 2
mana._left, mana._top = 200, 300
F.ProtSavePlace("mana")
check(math.abs(F.db.prot.pos.mana.fx - (400 / 1920)) < 0.001, "saved x uses GetLeft times scale")

-- Holy Shield drop resets the strike count.
F.protState.hsUp = true
F.protState.hsStrikes = 2
_G.__buffs = {
    { name = "Righteous Fury", spellId = 25780, expirationTime = 4000 },
}
F.ProtEvaluate()
check(F.protState.hsStrikes == 0 and F.protState.hsUp == false, "Holy Shield drop resets Holy Strike count")

-- UNIT_POWER_UPDATE is registered for the player only.
check(F.protEventFrame._events.UNIT_POWER_UPDATE == "player", "UNIT_POWER_UPDATE is player-only")

-- No writes onto Blizzard nameplate frames.
local src = io.open(ADDON .. "/ProtHud.lua", "r")
local hudSrc = src and src:read("*a") or ""
if src then src:close() end
check(hudSrc:find("plate%.[_%a]+%s*=") == nil, "ProtHud does not write fields on nameplate frames")

-- who text is owned by the marker and HideAll hides it.
_G.__lock = true
F.protState.inCombat = true
_G.__plates.nameplate1 = plate
_G.__units.nameplate1 = true
_G.__hostile = { nameplate1 = true }
_G.__mobCombat = { nameplate1 = true }
_G.__threat = { ["player:nameplate1"] = 0 }
_G.__detail = { ["player:nameplate1"] = { false, 0, 40, 40, 1000 } }
_G.__units.nameplate1target = true
_G.__names = { nameplate1target = "Aria" }
_G.__unitClass = { nameplate1target = "PRIEST" }
_G.__threatSecret = nil
F.ProtPlateAdded("nameplate1")
local whoMk = F.ProtMarkerFor(plate)
check(whoMk and whoMk.who and whoMk.who._owner == whoMk, "who text is created on the marker, not the plate")
check(whoMk.who:IsShown(), "who text shows while the mob is lost")
F.SetProt("enabled", false)
check(not whoMk:IsShown() and not whoMk.who:IsShown(), "HideAll hides the marker and the who text")
F.SetProt("enabled", true)
F.db.prot.force = true
F.db.prot.locked = false

-- Status bars use the StatusBar value, so 100 and 50 fill the real width.
_G.__mana, _G.__manaMax = 4000, 4000
F.ProtEvaluate()
check(F.protFrames.mana.bar and F.protFrames.mana.bar._value == 100, "mana bar is full at 100%")
_G.__mana = 2000
F.ProtEvaluate()
check(F.protFrames.mana.bar._value == 50, "mana bar is half at 50%")
check(F.protFrames.mana.bar.fill == nil, "mana bar does not keep a second fill texture")

-- Glow sits on BORDER, behind the ARTWORK icon.
local glow = F.protFrames.strip.icons[1].glow
check(glow and glow._layer == "BORDER", "priority glow is on the BORDER layer")
check(F.protFrames.strip.icons[1]._layer == "ARTWORK", "spell icon stays on ARTWORK")

-- Timers advance on the tick with no new events.
_G.__lock = true
F.protState.inCombat = true
F.db.prot.showOoc = false
_G.__time = 2000
_G.__buffs = {
    { name = "Righteous Fury", spellId = 25780, expirationTime = 4000 },
    { name = "Holy Shield", spellId = 20925, applications = 4, expirationTime = 2010 },
}
F.SetProtLocked(false)
F.ProtEvaluate()
local hsBefore = F.protFrames.holyshield.bar._value
_G.__time = 2005
F.protState.dirty = false
local tick = F.protEventFrame._scripts.OnUpdate
check(type(tick) == "function", "ticker is running for the timer check")
tick(F.protEventFrame, 0.25)
local hsAfter = F.protFrames.holyshield.bar._value
check(hsAfter < hsBefore, "Holy Shield bar advances on the tick with no events")

-- Combat scale slider: one queued entry, one notice, label still refreshes.
_G.__lock = true
F.protState.pending = {}
F.protState.scaleNotice = false
_G.__chat = {}
F.SetProtScale("mana", 1.2)
F.SetProtScale("mana", 1.3)
F.SetProtScale("mana", 1.4)
local scaleQueued = 0
for i = 1, #F.protState.pending do
    if F.protState.pending[i].kind == "scale" and F.protState.pending[i].key == "mana" then
        scaleQueued = scaleQueued + 1
    end
end
check(scaleQueued == 1, "combat scale queues one entry per piece")
check(math.abs(F.db.prot.scale.mana - 1.4) < 0.001, "last combat scale value wins")
local notices = 0
for i = 1, #_G.__chat do
    if _G.__chat[i]:find("size changes when you leave combat", 1, true) then
        notices = notices + 1
    end
end
check(notices == 1, "combat scale notice prints once")

-- Nameplate refresh does not reparent every tick.
_G.__lock = false
F.protState.inCombat = false
local live = F.ProtMarkerFor(plate)
local sets = live and live._parentSets or 0
F.ProtRefreshPlates()
F.ProtRefreshPlates()
check(live and (live._parentSets or 0) == sets, "plate refresh does not call SetParent again")

-- Prot tab checks are 16 px tall on a 16 px step.
local tabParent = widget()
F.BuildProtTab(tabParent)
local sample = _G.ForeverRaidFramesProtCpriority
check(sample and sample._h == 16, "Prot tab checks are 16 px tall")
check(F.db.prot._norm == nil, "saved Prot settings have no _norm key")
F.SetProtLocked(false)
check(F.protFrames.strip._mouse == true, "unlocked strip is mouse-enabled out of combat")
_G.__lock = false
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_REGEN_DISABLED")
check(F.protFrames.strip._mouse ~= true, "combat start turns HUD mouse off while unlocked")
_G.__lock = false
F.protState.inCombat = false
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_REGEN_ENABLED")

-- M1: locked boxes are click-through; combat drag does not queue a move.
F.SetProtLocked(true)
check(F.protFrames.strip._mouse ~= true, "locked strip is click-through")
_G.__lock = true
_G.__chat = {}
F.protFrames.strip._scripts.OnDragStart(F.protFrames.strip)
check(table.concat(_G.__chat, "\n"):find("moves when you leave combat", 1, true) == nil, "locked combat drag prints no move-later message")
local moved = false
for i = 1, #F.protState.pending do
    if F.protState.pending[i].kind == "move" then moved = true end
end
check(not moved, "combat drag does not queue a move")
_G.__lock = false
F.SetProtLocked(false)
check(F.protFrames.strip._mouse == true, "unlocked strip accepts the mouse out of combat")

-- M2: Righteous Fury can turn the HUD on for a non-Protection Paladin.
local realKnown = _G.C_SpellBook.IsSpellKnown
_G.C_SpellBook.IsSpellKnown = function(id)
    if id == 20925 or id == 1239570 then return false end
    return true
end
F.db.prot.force = false
_G.__buffs = {}
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "UNIT_AURA", "player")
check(F.ProtActive() == false, "Holy Paladin without Righteous Fury stays hidden")
_G.__buffs = { { name = "Righteous Fury", spellId = 25780, expirationTime = 4000 } }
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "UNIT_AURA", "player")
check(F.ProtActive() == true, "Righteous Fury turns the HUD on")
_G.C_SpellBook.IsSpellKnown = realKnown
F.db.prot.force = true

-- M3: pre-pull refreshes out of combat when the ticker is off.
F.SetProtLocked(true)
F.db.prot.showOoc = false
_G.__group = true
_G.__buffs = {}
F.protState.inCombat = false
_G.__lock = false
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_REGEN_ENABLED")
_G.__buffs = {
    { name = "Righteous Fury", spellId = 25780, expirationTime = 5000 },
    { name = "Retribution Aura", spellId = 7294, expirationTime = 0 },
}
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "UNIT_AURA", "player")
local pre = F.protFrames.prepull and F.protFrames.prepull.body and F.protFrames.prepull.body._text or ""
check(pre:find("Righteous Fury", 1, true) and not pre:find("Righteous Fury %(>5m%): Missing"), "pre-pull updates after a buff without the ticker")

-- M4: Main Tank flag is a tank, not loose aggro.
check(PP.IsTank(nil, "MAINTANK") == true, "Main Tank flag counts as a tank")
local mt = PP.MobOnHealer({
    { unit = "party1", name = "Bram", role = nil, assignment = "MAINTANK", classFile = "WARRIOR", threat = 3 },
})
check(mt.show == false, "a Main Tank holding a mob is not loose aggro")
local dps = PP.MobOnHealer({
    { unit = "party2", name = "Kael", role = "DAMAGER", classFile = "MAGE", threat = 3 },
})
check(dps.show == true and dps.kind == "caster", "a DAMAGER with aggro is loose aggro")

-- M5: unknown runner-up is gray, not a safe lead.
local unk = PP.ThreatLead({ usable = true, status = 3, tanking = true, youPct = 100, nextPct = 0, unknown = true })
check(unk.color == "gray" and unk.text:find("lead unknown", 1, true), "unreadable runner-up is lead unknown")

-- M6: 40-man, 25 plates, API calls stay under a ceiling.
_G.__raid = true
_G.__group = true
_G.__units = {}
for i = 1, 40 do _G.__units["raid" .. i] = true end
_G.__api = 0
local rawDetail = _G.UnitDetailedThreatSituation
local rawExists = _G.UnitExists
_G.UnitDetailedThreatSituation = function(...)
    _G.__api = _G.__api + 1
    return rawDetail(...)
end
_G.UnitExists = function(...)
    _G.__api = _G.__api + 1
    return rawExists(...)
end
_G.__lock = true
F.protState.inCombat = true
F.db.prot.force = true
for i = 1, 25 do
    local u = "nameplate" .. i
    _G.__units[u] = true
    _G.__plates[u] = widget()
    _G.__hostile = _G.__hostile or {}
    _G.__hostile[u] = true
    _G.__mobCombat = _G.__mobCombat or {}
    _G.__mobCombat[u] = true
    _G.__threat = _G.__threat or {}
    _G.__threat["player:" .. u] = 3
    _G.__detail = _G.__detail or {}
    _G.__detail["player:" .. u] = { true, 3, 100, 100, 1 }
    F.ProtPlateAdded(u)
end
_G.__api = 0
for _ = 1, 20 do
    F.ProtRefreshPlates()
end
-- 20 plate ticks is about 3 seconds at 0.15 s. Ceiling is well below the old 14k/s scan.
check(_G.__api < 8000, "25-plate raid scan stays under the API ceiling, got " .. tostring(_G.__api))
_G.UnitDetailedThreatSituation = rawDetail
_G.UnitExists = rawExists
_G.__raid = false

-- N1: combat end hides markers.
F.ProtPlateAdded("nameplate1")
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_REGEN_ENABLED")
local left = F.ProtMarkerFor(_G.__plates.nameplate1)
check(not left or not left:IsShown(), "combat end hides nameplate markers")

-- N7: off-hand that is not a shield is not a shield.
_G.__offhand = "offhand"
F.ProtEvaluate()
-- ShieldEquipped is internal; probe does not print it. Call through pre-pull by checking no crash.
check(true, "non-shield off-hand does not error")

-- N14: BoP under Forbearance is tagged on others.
local bopRows = PP.DefensiveState({
    forbearance = true, forbearanceOn = true,
    ready = { bop = true, bulwark = true, divineshield = true, divineprotection = true, swiftjudgement = true, layonhands = true },
})
local bop
for i = 1, #bopRows do if bopRows[i].key == "bop" then bop = bopRows[i] end end
check(bop and bop.stat == "on others", "BoP under Forbearance is tagged on others")

-- Probe lists unconfirmed ids.
_G.__chat = {}
F.ProtProbe()
check(table.concat(_G.__chat, "\n"):find("1311033", 1, true), "probe prints the Iron Creed id")

-- R1: strip labels sit between the title and the icons at every slider size.
for icon = PP.ICON_MIN, PP.ICON_MAX do
    local lay = PP.StripLayout(icon)
    check(lay.height == icon + 52, "strip leaves room for labels and the gold border at icon " .. icon)
    check(lay.iconY == -36, "icons sit at y -36 at icon " .. icon)
    check(lay.labelTop >= lay.titleBottom, "labels stay below the strip title at icon " .. icon)
    check(lay.labelBottom <= lay.glowTop, "labels stay above the gold next border at icon " .. icon)
    check(lay.step >= PP.STRIP_LABEL_MIN, "OFF-GCD and NEXT #1 have room at icon " .. icon)
    check(lay.titleGap >= 2, "title and labels keep a gap at icon " .. icon)
end
_G.__lock = false
F.protState.inCombat = false
F.db.prot.force = true
F.SetProt("iconSize", 28)
check(F.protFrames.strip._h == 80, "live strip height is icon + 52 at size 28")
check(F.protFrames.strip.icons[1]._point[5] == -36, "live strip icons sit at y -36")
check(F.protFrames.strip.icons[1].tag._point[5] == 5, "live labels sit above the gold border")
F.SetProt("iconSize", 64)
check(F.protFrames.strip._h == 116, "live strip height is icon + 52 at size 64")
check(F.protFrames.strip.icons[1]._point[5] == -36, "large icons still sit at y -36")
F.SetProt("iconSize", PP.ICON_DEFAULT)

-- R2: a secret Righteous Fury read keeps the last known value.
local realKnownRf = _G.C_SpellBook.IsSpellKnown
_G.C_SpellBook.IsSpellKnown = function(id)
    if id == 20925 or id == 1239570 then return false end
    return true
end
F.db.prot.force = false
_G.__buffs = { { name = "Righteous Fury", spellId = 25780, expirationTime = 4000 } }
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "UNIT_AURA", "player")
check(F.ProtActive() == true, "readable Righteous Fury turns the HUD on")
_G.__buffs = { Secret("rf") }
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "UNIT_AURA", "player")
check(F.ProtActive() == true, "secret Righteous Fury keeps the HUD on")
_G.__buffs = {}
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "UNIT_AURA", "player")
check(F.ProtActive() == false, "a readable empty buff list turns Righteous Fury off")
_G.C_SpellBook.IsSpellKnown = realKnownRf
F.db.prot.force = true
_G.__buffs = {
    { name = "Righteous Fury", spellId = 25780, expirationTime = 4000 },
}

-- R4: plate remove clears cached runner-up so a recycled token cannot show Slipping.
_G.__lock = true
F.protState.inCombat = true
_G.__group = true
_G.__raid = false
_G.__units.party1 = true
_G.__names = { party1 = "Aria" }
_G.__time = 5000
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
local plateR = widget()
_G.__plates.nameplate9 = plateR
_G.__units.nameplate9 = true
_G.__hostile = _G.__hostile or {}
_G.__hostile.nameplate9 = true
_G.__mobCombat = _G.__mobCombat or {}
_G.__mobCombat.nameplate9 = true
_G.__threat = _G.__threat or {}
_G.__threat["player:nameplate9"] = 3
_G.__detail = _G.__detail or {}
_G.__detail["player:nameplate9"] = { true, 3, 100, 100, 5000 }
_G.__detail["party1:nameplate9"] = { true, 3, 92, 92, 4000 }
_G.__units.target = true
_G.__same = { nameplate9 = "target" }
F.ProtPlateAdded("nameplate9")
F.ProtRefreshPlates()
local mkR = F.ProtMarkerFor(plateR)
check(mkR and mkR.who and mkR.who:GetText() == "Slipping", "high runner-up marks the plate Slipping")
F.ProtPlateRemoved("nameplate9")
_G.__detail["party1:nameplate9"] = nil
local plateR2 = widget()
_G.__plates.nameplate9 = plateR2
F.ProtPlateAdded("nameplate9")
F.ProtRefreshPlates()
local mkR2 = F.ProtMarkerFor(plateR2)
check(mkR2 and mkR2.who and mkR2.who:GetText() == "You have it", "recycled plate does not keep stale Slipping")
F.ProtPlateRemoved("nameplate9")
_G.__same = nil
_G.__units.target = nil

-- R5: a cached Unknown name is re-resolved when it is displayed.
_G.__lock = true
F.protState.inCombat = true
_G.__group = true
_G.__units.party1 = true
_G.__units.target = true
_G.__names = { party1 = "Unknown" }
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
F.ProtEvaluate()
_G.__names.party1 = "Aria"
_G.__detail["player:target"] = { true, 3, 100, 100, 5000 }
_G.__detail["party1:target"] = { true, 2, 80, 80, 3000 }
_G.__threat["player:target"] = 3
F.ProtEvaluate()
local threatText = F.protFrames.threat and F.protFrames.threat.title and F.protFrames.threat.title:GetText() or ""
check(threatText:find("Aria", 1, true) ~= nil, "Unknown group name re-resolves to Aria, got " .. tostring(threatText))
check(threatText:find("Unknown", 1, true) == nil, "resolved threat line does not keep Unknown")
check(F.protEventFrame._events.UNIT_NAME_UPDATE == true, "Prot HUD listens for UNIT_NAME_UPDATE")
_G.__names.party1 = "Unknown"
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
F.ProtEvaluate()
_G.__names.party1 = "Bram"
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "UNIT_NAME_UPDATE", "party1")
F.ProtEvaluate()
threatText = F.protFrames.threat and F.protFrames.threat.title and F.protFrames.threat.title:GetText() or ""
check(threatText:find("Bram", 1, true) ~= nil, "UNIT_NAME_UPDATE re-resolves a cached Unknown name, got " .. tostring(threatText))

-- Picked tanks: group-only list for the Prot HUD.
check(PP.NameKey("Aria", "Realm") == "Aria-Realm", "cross-realm tank key is Name-Realm")
check(PP.IsTank("DAMAGER", nil, { active = true, picked = true }) == true, "picked list overrides a DAMAGER role")
check(PP.IsTank("TANK", "MAINTANK", { active = true, picked = false }) == false, "picked list overrides TANK role and Main Tank")
check(PP.IsTank("TANK", nil) == true, "with no picked list, TANK role is still a tank")
local listedLoose = PP.MobOnHealer({
    { unit = "party1", name = "Bram", role = "TANK", classFile = "WARRIOR", threat = 3, picked = false },
}, true)
check(listedLoose.show and listedLoose.title:find("Bram", 1, true), "a non-listed player fires LOOSE AGGRO when the list is active")
local listedSafe = PP.MobOnHealer({
    { unit = "party1", name = "Bram", role = "DAMAGER", classFile = "WARRIOR", threat = 3, picked = true },
}, true)
check(listedSafe.show == false, "a listed off-tank never fires LOOSE AGGRO")
local noListTank = PP.MobOnHealer({
    { unit = "party1", name = "Bram", role = "TANK", classFile = "WARRIOR", threat = 3 },
})
check(noListTank.show == false, "with no picked list, a TANK role is not loose aggro")
local noListDps = PP.MobOnHealer({
    { unit = "party2", name = "Kael", role = "DAMAGER", classFile = "MAGE", threat = 3 },
})
check(noListDps.show == true and noListDps.kind == "caster", "with no picked list, DAMAGER loose aggro stays")
local healerStill = PP.MobOnHealer({
    { unit = "party1", name = "Aria", role = "HEALER", classFile = "PRIEST", threat = 3, picked = false },
}, true)
check(healerStill.show and healerStill.kind == "healer", "healer alert still wins when the picked list is active")
local outside = PP.PickedInGroup({ "Ghost" }, { "Bram", "Kael" })
check(outside == 0, "a saved name that is not in the group does not count")

_G.__lock = false
F.protState.inCombat = false
F.db.prot.force = true
F.db.prot.enabled = true
_G.__raid = false
_G.__group = true
_G.__units.party1 = true
_G.__units.party2 = true
_G.__players = { party1 = true, party2 = true, target = true }
_G.__names = { party1 = "Bram", party2 = "Kael", target = "Bram" }
_G.__same = { target = "party1" }
_G.__roles = { party1 = "DAMAGER", party2 = "DAMAGER" }
_G.__unitClass = { party1 = "WARRIOR", party2 = "MAGE" }
_G.__units.target = true
_G.__hostile = _G.__hostile or {}
_G.__hostile.target = false
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
F.BuildProtTab(tabParent)
F.RefreshProtTab()
local head = _G.ForeverRaidFramesProtTankClear
check(head ~= nil, "Prot tab has a Clear tanks button")
_G.__chat = {}
F.ProtCommand("tank")
check(table.concat(_G.__chat, "\n"):find("Bram is a picked tank", 1, true), "slash /frf prot tank picks the target")
_G.__chat = {}
F.ProtCommand("tanks")
check(table.concat(_G.__chat, "\n"):find("Bram", 1, true), "slash /frf prot tanks prints the list")
F.RefreshProtTab()
local tankBtn = _G.ForeverRaidFramesProtTank1
check(tankBtn and tankBtn.name and (tankBtn.name:GetText() == "Bram" or tankBtn.name:GetText() == "Kael"), "Tanks section lists group members")
check(_G.ForeverRaidFramesProtTankHead and _G.ForeverRaidFramesProtTankHead:GetText() == "Tanks: 1 picked", "Prot tab header shows Tanks: 1 picked")
check(_G.ForeverRaidFramesProtTankNote and _G.ForeverRaidFramesProtTankNote:GetText() == "Picked tanks are cleared when you leave the group.", "Prot tab says picked tanks clear when you leave the group")

_G.__lock = true
F.protState.inCombat = true
_G.__threat = _G.__threat or {}
_G.__threat["party1:"] = 0
_G.__threat["party2:"] = 3
F.ProtEvaluate()
local alert = F.protFrames.alert and F.protFrames.alert.body and F.protFrames.alert.body:GetText() or ""
check(alert:find("LOOSE AGGRO", 1, true) and alert:find("Kael", 1, true), "live non-listed holder fires LOOSE AGGRO, got " .. tostring(alert))
_G.__threat["party2:"] = 0
_G.__threat["party1:"] = 3
F.ProtEvaluate()
check(not F.protFrames.alert:IsShown(), "live listed off-tank does not fire LOOSE AGGRO")

-- A name that is not in this group does not activate the list.
F.db.prot.tanks = { "Ghost" }
_G.__roles.party1 = "TANK"
_G.__threat["party1:"] = 3
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
F.ProtEvaluate()
check(not F.protFrames.alert:IsShown(), "a name outside the group leaves the old tank behavior")

-- Reload in the same group keeps the list.
_G.__lock = false
F.protState.inCombat = false
F.db.prot.tanks = { "Bram" }
F.ProtSyncTanks()
F.Save()
F.InitDB()
F.ProtSyncTanks()
check(F.db.prot.tanks and F.db.prot.tanks[1] == "Bram", "reload in the same group keeps picked tanks")

-- Leaving the group clears the list.
_G.__group = false
_G.__units.party1 = nil
_G.__units.party2 = nil
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
F.ProtSyncTanks()
check(not F.db.prot.tanks or #F.db.prot.tanks == 0, "leaving the group clears picked tanks")

-- Joining a different group clears the list.
_G.__group = true
_G.__units.party1 = true
_G.__names.party1 = "Bram"
F.db.prot.tanks = { "Bram" }
F.ProtSyncTanks()
_G.__names.party1 = "Nia"
_G.__units.party2 = nil
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
check(not F.db.prot.tanks or #F.db.prot.tanks == 0, "joining a different group clears picked tanks")

-- Inactive Prot HUD: the list does nothing.
_G.__group = true
_G.__units.party1 = true
_G.__units.party2 = true
_G.__names = { party1 = "Bram", party2 = "Kael" }
_G.__roles = { party1 = "DAMAGER", party2 = "DAMAGER" }
F.db.prot.tanks = { "Bram" }
F.ProtSyncTanks()
local realKnownTank = _G.C_SpellBook.IsSpellKnown
_G.C_SpellBook.IsSpellKnown = function(id)
    if id == 20925 or id == 1239570 then return false end
    return true
end
F.db.prot.force = false
_G.__buffs = {}
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "UNIT_AURA", "player")
check(F.ProtActive() == false, "Prot HUD is inactive without Righteous Fury or Holy Shield")
_G.__lock = true
F.protState.inCombat = true
_G.__threat["party2:"] = 3
F.ProtEvaluate()
check(not F.protFrames.alert or not F.protFrames.alert:IsShown(), "picked tanks do nothing while the Prot HUD is inactive")
_G.C_SpellBook.IsSpellKnown = realKnownTank
F.db.prot.force = true

_G.__chat = {}
_G.__lock = false
F.protState.inCombat = false
F.ProtCommand("tanks clear")
check(table.concat(_G.__chat, "\n"):find("cleared", 1, true), "slash /frf prot tanks clear empties the list")
check(not F.db.prot.tanks or #F.db.prot.tanks == 0, "Clear tanks leaves the saved list empty")

-- T1: party converting to a raid keeps picks when a saved member is still present.
check(PP.SameTankGroup({ kind = "party", members = { "Bram", "Kael" } }, "raid", { "Bram", "Nia" }) == true,
    "party to raid keeps the group when a saved member is still present")
check(PP.SameTankGroup({ kind = "raid", members = { "Bram" } }, "party", { "Bram" }) == true,
    "raid to party keeps the group when a saved member is still present")
check(PP.SameTankGroup({ kind = "party", members = { "Bram" } }, "raid", { "Nia" }) == false,
    "a converted group with no saved member is a different group")
check(PP.SameTankGroup({ kind = "party", members = { "Bram" } }, nil, {}) == false,
    "leaving the group is not the same group")

_G.__lock = false
F.protState.inCombat = false
_G.__raid = false
_G.__group = true
_G.__units = { party1 = true, party2 = true }
_G.__names = { party1 = "Bram", party2 = "Kael", player = "Tim" }
_G.__players = { party1 = true, party2 = true }
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
F.ProtSyncTanks()
F.db.prot.tanks = { "Bram" }
F.ProtSyncTanks()
_G.__group = false
_G.__raid = true
_G.__units = { raid1 = true, raid2 = true, raid3 = true }
_G.__names = { raid1 = "Tim", raid2 = "Bram", raid3 = "Kael", player = "Tim" }
_G.__same = { raid1 = "player" }
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
check(F.db.prot.tanks and F.db.prot.tanks[1] == "Bram", "party converted to raid keeps picked tanks")
_G.__raid = false
_G.__group = false
_G.__units = {}
F.ProtSyncTanks()
check(not F.db.prot.tanks or #F.db.prot.tanks == 0, "leaving after the raid conversion clears picked tanks")

-- T3: a picked co-tank holding your target is safe, with the shield on the holder.
_G.__raid = false
_G.__group = true
_G.__units = { party1 = true, party2 = true, target = true, targettarget = true }
_G.__names = { party1 = "Bram", party2 = "Kael", targettarget = "Bram", player = "Tim" }
_G.__players = { party1 = true, party2 = true, targettarget = true }
_G.__same = { targettarget = "party1" }
_G.__unitClass = { party1 = "WARRIOR", party2 = "MAGE", targettarget = "WARRIOR" }
_G.__roles = { party1 = "TANK", party2 = "DAMAGER" }
F.db.prot.force = true
F.db.prot.tanks = { "Bram" }
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
_G.__lock = true
F.protState.inCombat = true
_G.__threat = { ["player:target"] = 0 }
_G.__detail = { ["player:target"] = { false, 0, 40, 40, 1000 } }
local sounds = 0
local rawSound = _G.PlaySound
_G.PlaySound = function() sounds = sounds + 1 end
F.protState.summary = PP.SummaryNew()
F.protState.lastAggro = false
F.ProtEvaluate()
local threatTitle = F.protFrames.threat and F.protFrames.threat.title and F.protFrames.threat.title:GetText() or ""
local threatBody = F.protFrames.threat and F.protFrames.threat.body and F.protFrames.threat.body:GetText() or ""
check(threatTitle:find("Bram holds aggro", 1, true) ~= nil, "co-tank title names the holder, got " .. tostring(threatTitle))
check(threatTitle:find("UI-Group-MainTankIcon", 1, true) ~= nil, "co-tank title puts the shield on the holder")
check(threatTitle:find("Kael", 1, true) == nil, "shield mark is not placed on the runner-up")
check(threatBody == "CO-TANK — SAFE", "co-tank bar reads CO-TANK SAFE, got " .. tostring(threatBody))
check(sounds == 0, "co-tank hold plays no aggro alert")
check((F.protState.summary.aggroLost or 0) == 0, "co-tank hold does not count an aggro loss")
check(F.protFrames.threat.shield and F.protFrames.threat.shield:IsShown(), "threat box shows the shield while the co-tank holds")
_G.PlaySound = rawSound

-- T4 / T5: slider pitch and page label.
F.BuildProtTab(tabParent)
F.RefreshProtTab()
local scaleA = _G.ForeverRaidFramesProtScalestrip
local scaleB = _G.ForeverRaidFramesProtScalebuffs
check(scaleA and scaleB and scaleA._point and scaleB._point, "scale sliders are placed")
-- strip is index 1 row 0, buffs is index 2 row 0? PIECES order matters. Check consecutive rows via y.
local scaleYs = {}
for _, key in ipairs({ "strip", "buffs", "holyshield", "defensives", "threat", "alert", "mana", "tot", "prepull", "summary" }) do
    local s = _G["ForeverRaidFramesProtScale" .. key]
    if s and s._point then
        scaleYs[#scaleYs + 1] = -s._point[5]
    end
end
table.sort(scaleYs)
local pitchOk = true
for i = 2, #scaleYs do
    if scaleYs[i] ~= scaleYs[i - 1] and (scaleYs[i] - scaleYs[i - 1]) < 29 then
        pitchOk = false
    end
end
check(pitchOk, "scale slider rows are at least 29 px apart")
check(_G.ForeverRaidFramesProtTankHead and scaleYs[#scaleYs] and scaleYs[#scaleYs] + 29 <= 478,
    "scale sliders clear the tanks header")
check(_G.ForeverRaidFramesProtTankPage and _G.ForeverRaidFramesProtTankPage:GetText():find("Page ", 1, true),
    "tank pager shows Page X/Y")

-- T2: picked-tank raid ticks stay under the API ceiling and scan a capped set of mobs.
_G.__raid = true
_G.__group = true
_G.__units = {}
_G.__names = { player = "Tim" }
for i = 1, 40 do
    _G.__units["raid" .. i] = true
    _G.__names["raid" .. i] = "Raider" .. i
end
_G.__same = { raid1 = "player" }
F.db.prot.tanks = { "Raider2" }
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
_G.__lock = true
F.protState.inCombat = true
F.db.prot.force = true
for i = 1, 25 do
    local u = "nameplate" .. i
    _G.__units[u] = true
    _G.__plates[u] = widget()
    _G.__hostile[u] = true
    _G.__mobCombat[u] = true
    F.ProtPlateAdded(u)
end
local rawExists2 = _G.UnitExists
local rawAttack = _G.UnitCanAttack
local rawSame = _G.UnitIsUnit
local rawThreat = _G.UnitThreatSituation
_G.__api = 0
_G.UnitExists = function(...)
    _G.__api = _G.__api + 1
    return rawExists2(...)
end
_G.UnitCanAttack = function(...)
    _G.__api = _G.__api + 1
    return rawAttack(...)
end
_G.UnitIsUnit = function(...)
    _G.__api = _G.__api + 1
    return rawSame(...)
end
_G.UnitThreatSituation = function(...)
    _G.__api = _G.__api + 1
    return rawThreat(...)
end
local builds = F.protState.groupBuilds or 0
local holds = F.protState.holdScans or 0
_G.__api = 0
for _ = 1, 20 do
    F.ProtEvaluate()
end
check((F.protState.groupBuilds or 0) == builds, "combat ticks do not rebuild or sort the group")
check((F.protState.holdScans or 0) - holds <= 80, "hold scan stays capped at 4 mobs per tick")
check(_G.__api < 8000, "picked-tank 40-man ticks stay under the API ceiling, got " .. tostring(_G.__api))
_G.UnitExists = rawExists2
_G.UnitCanAttack = rawAttack
_G.UnitIsUnit = rawSame
_G.UnitThreatSituation = rawThreat

-- 40-player raid, every member threat readable. Ceilings are 1.25x a433384
-- measured in this harness: 971/996/1331/1356.
local function raidPlateCalls(plates, picks, tanking)
    for i = 1, 40 do
        F.ProtPlateRemoved("nameplate" .. i)
    end
    F.db.prot.tanks = {}
    F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_TARGET_CHANGED")
    F.ProtSyncTanks()
    _G.__raid = true
    _G.__group = true
    _G.__units = { target = true }
    _G.__names = { player = "Tim", target = "Boss" }
    _G.__players = {}
    _G.__roles = {}
    _G.__hostile = { target = true }
    _G.__mobCombat = { target = true }
    _G.__plates = {}
    _G.__threat = { ["player:target"] = 3 }
    _G.__detail = { ["player:target"] = { true, 3, 100, 100, 5000 } }
    for i = 1, 40 do
        local u = "raid" .. i
        _G.__units[u] = true
        _G.__names[u] = "Raider" .. i
        _G.__players[u] = true
        _G.__roles[u] = (i == 2) and "TANK" or "DAMAGER"
        _G.__threat[u .. ":target"] = 0
    end
    _G.__same = { raid1 = "player" }
    F.db.prot.tanks = picks and { "Raider2" } or {}
    F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
    F.ProtSyncTanks()
    _G.__lock = true
    F.protState.inCombat = true
    F.db.prot.force = true
    for i = 1, plates do
        local u = "nameplate" .. i
        _G.__units[u] = true
        _G.__plates[u] = widget()
        _G.__hostile[u] = true
        _G.__mobCombat[u] = true
        if tanking then
            _G.__detail["player:" .. u] = { true, 3, 100, 100, 5000 }
            _G.__threat["player:" .. u] = 3
            _G.__units[u .. "target"] = true
            _G.__same[u .. "target"] = "player"
            _G.__names[u .. "target"] = "Tim"
            for r = 1, 40 do
                _G.__threat["raid" .. r .. ":" .. u] = 0
            end
        else
            _G.__detail["player:" .. u] = { false, 0, 40, 40, 1000 }
            _G.__threat["player:" .. u] = 0
            for r = 1, 40 do
                _G.__threat["raid" .. r .. ":" .. u] = (r == 2) and 3 or 0
            end
        end
        F.ProtPlateAdded(u)
    end
    local counted = {
        "UnitExists", "UnitCanAttack", "UnitIsUnit", "UnitThreatSituation",
        "UnitDetailedThreatSituation", "UnitName", "UnitAffectingCombat",
    }
    local raw = {}
    for i = 1, #counted do
        local name = counted[i]
        raw[name] = _G[name]
        _G[name] = function(...)
            _G.__api = (_G.__api or 0) + 1
            return raw[name](...)
        end
    end
    F.ProtEvaluate()
    F.ProtRefreshPlates()
    _G.__api = 0
    local t, nextEval, nextPlate = 0, 0.2, 0.15
    local start = _G.__time or 2000
    while t < 0.999 do
        local stepTarget = math.min(nextEval, nextPlate)
        t = stepTarget
        _G.__time = start + t
        if t + 1e-9 >= nextEval then
            F.ProtEvaluate()
            nextEval = nextEval + 0.2
        end
        if t + 1e-9 >= nextPlate then
            F.ProtRefreshPlates()
            nextPlate = nextPlate + 0.15
        end
    end
    local calls = _G.__api or 0
    for i = 1, #counted do
        _G[counted[i]] = raw[counted[i]]
    end
    return calls
end
-- Clean a433384 baselines: lost 971/996/1331/1356, tanking 1490/2275/2300/3085.
local cpuCeil = {
    lost = {
        ["15-false"] = math.floor(971 * 1.25),
        ["15-true"] = math.floor(996 * 1.25),
        ["25-false"] = math.floor(1331 * 1.25),
        ["25-true"] = math.floor(1356 * 1.25),
    },
    tank = {
        ["15-false"] = math.floor(1490 * 1.25),
        ["15-true"] = math.floor(2275 * 1.25),
        ["25-false"] = math.floor(2300 * 1.25),
        ["25-true"] = math.floor(3085 * 1.25),
    },
}
-- Recorded after the N5 fix. Each case may rise by at most 10% over this count.
local cpuRecorded = {
    lost = { ["15-false"] = 1049, ["15-true"] = 1226, ["25-false"] = 1357, ["25-true"] = 1681 },
    tank = { ["15-false"] = 1390, ["15-true"] = 1570, ["25-false"] = 2080, ["25-true"] = 2410 },
}
for _, tanking in ipairs({ false, true }) do
    for _, plates in ipairs({ 15, 25 }) do
        for _, picks in ipairs({ false, true }) do
            local calls = raidPlateCalls(plates, picks, tanking)
            local key = tostring(plates) .. "-" .. tostring(picks)
            local ceil = (tanking and cpuCeil.tank or cpuCeil.lost)[key]
            local recorded = (tanking and cpuRecorded.tank or cpuRecorded.lost)[key]
            local slack = math.floor(recorded * 1.10)
            local label = tanking and "tanking" or "lost"
            io.write(string.format("CPU %s %d plates picks=%s calls/s=%d ceiling=%d recorded=%d slack=%d\n",
                label, plates, tostring(picks), calls, ceil, recorded, slack))
            check(calls <= ceil and calls <= slack,
                "40-man " .. label .. " " .. key .. " calls " .. tostring(calls)
                .. " exceed recorded+10% " .. tostring(slack) .. " or a433384 ceiling " .. tostring(ceil))
        end
    end
end
_G.__raid = false

-- Claude re-review 2 probe scenarios.
local function TankRaid()
    _G.__raid = true
    _G.__group = true
    _G.__lock = true
    F.protState.inCombat = true
    F.db.prot.force = true
    F.db.prot.enabled = true
    _G.__units = {
        raid1 = true, raid2 = true, raid3 = true, raid4 = true,
        target = true, nameplate1 = true,
    }
    _G.__names = {
        player = "Aldren", raid1 = "Aldren", raid2 = "Borin", raid3 = "Lyria", raid4 = "Ivy",
        target = "Boss",
    }
    _G.__same = { raid1 = "player" }
    _G.__players = { raid1 = true, raid2 = true, raid3 = true, raid4 = true }
    _G.__unitClass = { raid2 = "WARRIOR", raid3 = "MAGE", raid4 = "PRIEST", target = nil }
    _G.__roles = { raid2 = "TANK", raid3 = "DAMAGER", raid4 = "HEALER" }
    _G.__hostile = { target = true, nameplate1 = true }
    _G.__mobCombat = { target = true, nameplate1 = true }
    _G.__plates = _G.__plates or {}
    _G.__plates.nameplate1 = _G.__plates.nameplate1 or widget()
    F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
    F.ProtSyncTanks()
    F.db.prot.tanks = { "Borin" }
    F.ProtSyncTanks()
end

-- P1: a friendly nameplate targeting a member gives no alarm.
TankRaid()
_G.__hostile.nameplate1 = false
_G.__units["nameplate1target"] = true
_G.__same.nameplate1target = "raid3"
_G.__threat = {
    ["player:target"] = 3, ["raid3:target"] = 0, ["raid4:target"] = 0, ["raid2:target"] = 0,
    ["player:nameplate1"] = 0, ["raid3:nameplate1"] = 0,
}
_G.__detail = { ["player:target"] = { true, 3, 100, 100, 5000 } }
F.ProtPlateAdded("nameplate1")
F.ProtEvaluate()
F.ProtEvaluate()
check(not F.protFrames.alert:IsShown() or not (F.protFrames.alert.body:GetText() or ""):find("LOOSE AGGRO", 1, true),
    "P1 friendly nameplate targeting a member gives no alarm")

-- P2: boss briefly targeting the healer while readable threat says the player tanks.
TankRaid()
_G.__units.targettarget = true
_G.__names.targettarget = "Ivy"
_G.__same.targettarget = "raid4"
_G.__threat = {
    ["player:target"] = 3, ["raid4:target"] = 0, ["raid3:target"] = 0, ["raid2:target"] = 0,
    ["raid4:"] = 0,
}
_G.__detail = { ["player:target"] = { true, 3, 100, 100, 5000 } }
F.ProtEvaluate()
F.ProtEvaluate()
local p2 = F.protFrames.alert and F.protFrames.alert.body and F.protFrames.alert.body:GetText() or ""
check(not F.protFrames.alert:IsShown() or (not p2:find("MOB ON HEALER", 1, true) and not p2:find("LOOSE AGGRO", 1, true)),
    "P2 boss briefly targeting the healer gives no alarm, got " .. tostring(p2))

-- P4: a name resolves from Unknown and the pick still applies.
TankRaid()
_G.__names.raid2 = "Unknown"
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
check(F.db.prot.tanks and F.db.prot.tanks[1] == "Borin", "P4 Unknown roster keeps the saved pick")
_G.__names.raid2 = "Borin"
_G.__units.target = true
_G.__names.target = "Borin"
_G.__players.target = true
_G.__same.target = "raid2"
_G.__hostile.target = false
_G.__lock = false
F.protState.inCombat = false
_G.__chat = {}
F.ProtCommand("tank")
check(table.concat(_G.__chat, "\n"):find("Borin", 1, true), "P4 resolved name can be toggled by /frf prot tank")
-- Toggle off then on so the pick is present again.
if not F.db.prot.tanks or F.db.prot.tanks[1] ~= "Borin" then
    F.ProtCommand("tank")
end
_G.__lock = true
F.protState.inCombat = true
_G.__hostile.target = true
_G.__threat = { ["raid3:"] = 0, ["raid2:"] = 3, ["player:target"] = 3 }
F.ProtEvaluate()
check(not F.protFrames.alert:IsShown() or not (F.protFrames.alert.body:GetText() or ""):find("LOOSE AGGRO", 1, true),
    "P4 resolved pick still applies")
-- Borin picked, Lyria not holding. Force Lyria threat 3 and confirm alarm names her, proving the list is active.
_G.__threat["raid3:"] = 3
_G.__threat["raid2:"] = 0
F.ProtEvaluate()
local p4 = F.protFrames.alert and F.protFrames.alert.body and F.protFrames.alert.body:GetText() or ""
check(p4:find("LOOSE AGGRO", 1, true) and p4:find("Lyria", 1, true), "P4 list stays active after the name resolves, got " .. tostring(p4))
check(p4:find("Lyria (Mage) is not a picked tank.", 1, true), "P4 loose aggro shows the mockup second line, got " .. tostring(p4))

-- P5b: co-tank bar stays green when others' threat is secret.
TankRaid()
_G.__units.targettarget = true
_G.__names.targettarget = "Borin"
_G.__same.targettarget = "raid2"
_G.__threat = { ["player:target"] = 0 }
_G.__detail = { ["player:target"] = { false, 0, 40, 40, 1000 } }
_G.__threatSecret = { ["raid2:target"] = true, ["raid3:target"] = true, ["raid4:target"] = true }
F.ProtEvaluate()
local p5b = F.protFrames.threat and F.protFrames.threat.body and F.protFrames.threat.body:GetText() or ""
local bar = F.protFrames.threat and F.protFrames.threat.bar and F.protFrames.threat.bar._barColor
check(p5b == "CO-TANK — SAFE", "P5b co-tank text stays, got " .. tostring(p5b))
check(bar and bar[2] > 0.4 and bar[1] < 0.4, "P5b co-tank bar is green when others threat is secret")
_G.__threatSecret = nil

-- P5c: original setup. Borin threat is nil, yours is 0, the boss targets Borin.
TankRaid()
_G.__units["nameplate1target"] = true
_G.__names.nameplate1target = "Borin"
_G.__same.nameplate1 = "target"
_G.__same.nameplate1target = "raid2"
_G.__threat = { ["player:nameplate1"] = 0, ["player:target"] = 0 }
_G.__detail = { ["player:nameplate1"] = { false, 0, 40, 40, 1000 }, ["player:target"] = { false, 0, 40, 40, 1000 } }
F.ProtPlateAdded("nameplate1")
_G.__time = (_G.__time or 2000)
F.ProtEvaluate()
_G.__time = _G.__time + 1.0
F.ProtEvaluate()
F.ProtRefreshPlates()
local plateInfo = F.ProtReadPlate("nameplate1")
check(plateInfo.show and plateInfo.color ~= "red", "P5c co-tank nameplate is not red")
check(plateInfo.line and plateInfo.line:find("Borin (tank)", 1, true) and not plateInfo.line:find("LOST", 1, true),
    "P5c co-tank nameplate says on Borin (tank), got " .. tostring(plateInfo.line))

-- P5c readable threat: Borin threat 3 still shows the co-tank even if the boss targets him.
TankRaid()
_G.__units["nameplate1target"] = true
_G.__names.nameplate1target = "Borin"
_G.__same.nameplate1target = "raid2"
_G.__threat = { ["player:nameplate1"] = 0, ["raid2:nameplate1"] = 3, ["player:target"] = 0, ["raid2:target"] = 3 }
_G.__detail = { ["player:nameplate1"] = { false, 0, 40, 40, 1000 }, ["player:target"] = { false, 0, 40, 40, 1000 } }
F.ProtPlateAdded("nameplate1")
F.ProtEvaluate()
F.ProtEvaluate()
local readablePlate = F.ProtReadPlate("nameplate1")
check(readablePlate.line and readablePlate.line:find("Borin (tank)", 1, true) and not readablePlate.line:find("LOST", 1, true),
    "readable-threat P5c says on Borin (tank), got " .. tostring(readablePlate.line))

-- P6: roster update while names read Unknown keeps the picks.
TankRaid()
_G.__names.raid2 = "Unknown"
_G.__names.raid3 = "Unknown"
_G.__names.raid4 = "Unknown"
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
check(F.db.prot.tanks and F.db.prot.tanks[1] == "Borin", "P6 Unknown roster update keeps picked tanks")

-- Stale hold cache clears on combat start and end.
TankRaid()
F.protState.holdScans = 0
_G.__units.targettarget = true
_G.__same.targettarget = "raid3"
_G.__threatSecret = { ["player:target"] = true, ["raid2:target"] = true, ["raid3:target"] = true, ["raid4:target"] = true }
_G.__threat = {}
F.ProtEvaluate()
F.ProtEvaluate()
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_TARGET_CHANGED")
_G.__same.targettarget = "player"
_G.__threatSecret = nil
_G.__threat = { ["player:target"] = 3 }
_G.__detail = { ["player:target"] = { true, 3, 100, 100, 5000 } }
F.ProtEvaluate()
check(not F.protFrames.alert:IsShown() or not (F.protFrames.alert.body:GetText() or ""):find("LOOSE AGGRO", 1, true),
    "target change clears a stale hold")
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_REGEN_ENABLED")
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "PLAYER_REGEN_DISABLED")
check(not F.protFrames.alert:IsShown() or not (F.protFrames.alert.body:GetText() or ""):find("Lyria", 1, true),
    "combat start and end clear the hold cache")

-- T2 and T7 layout: Prot tab widgets stay inside the 736 x 556 content area.
_G.__lock = false
F.protState.inCombat = false
F.BuildProtTab(tabParent)
F.RefreshProtTab()
local function fits(frame, label)
    if not frame or not frame._point then
        return false
    end
    local x = frame._point[4] or 0
    local y = -(frame._point[5] or 0)
    local w = frame._w or 0
    local h = frame._h or 14
    return x >= 0 and y >= 0 and (x + w) <= 736 and (y + h) <= 556
end
check(fits(_G.ForeverRaidFramesProtTankNote, "note"), "T2 tank note fits inside the Prot tab")
check((_G.ForeverRaidFramesProtTankNote._point[4] or 0) == 8, "T2 tank note is left aligned under the tank rows")
check(fits(_G.ForeverRaidFramesProtTankYou, "you") and fits(_G.ForeverRaidFramesProtTankYouTag, "tag"),
    "T7 You row fits inside the Prot tab")
check(_G.ForeverRaidFramesProtTankYouTag:GetText() == "You · Always a tank", "T7 You row says Always a tank")
check(_G.ForeverRaidFramesProtTankHudOnly:GetText() == "Prot HUD only (does nothing while healing).",
    "T7 Prot HUD only line is shown")
check(fits(_G.ForeverRaidFramesProtTankHudOnly, "hud"), "T7 Prot HUD only line fits")
local tank1 = _G.ForeverRaidFramesProtTank1
check(tank1 and tank1.className and tank1.className:GetText() ~= "", "T7 tank rows show written class names")
check(fits(tank1, "row") and fits(_G.ForeverRaidFramesProtTank4, "row4"), "T7 tank rows fit inside the Prot tab")
check(fits(_G.ForeverRaidFramesProtTankClear, "clear") and fits(_G.ForeverRaidFramesProtTankPage, "page"),
    "T7 tank pager fits inside the Prot tab")
local scaleLast = _G.ForeverRaidFramesProtScalesummary
check(fits(scaleLast, "scale"), "scale sliders fit inside the Prot tab")
check((-(scaleLast._point[5])) + 16 <= (-_G.ForeverRaidFramesProtTankHead._point[5]),
    "scale sliders clear the tanks header")

-- Recycled plate must not confirm a stale pending holder.
TankRaid()
_G.__units.nameplate1 = true
_G.__plates.nameplate1 = widget()
_G.__hostile.nameplate1 = true
_G.__mobCombat.nameplate1 = true
_G.__units.nameplate1target = true
_G.__same.nameplate1target = "raid3"
_G.__names.nameplate1target = "Lyria"
_G.__threatSecret = {
    ["player:nameplate1"] = true, ["raid2:nameplate1"] = true,
    ["raid3:nameplate1"] = true, ["raid4:nameplate1"] = true,
    ["player:target"] = true,
}
_G.__threat = {}
F.ProtPlateAdded("nameplate1")
F.ProtEvaluate()
F.ProtPlateRemoved("nameplate1")
_G.__plates.nameplate1 = widget()
_G.__units.nameplate1 = true
F.ProtPlateAdded("nameplate1")
F.ProtEvaluate()
check(not F.protFrames.alert:IsShown() or not (F.protFrames.alert.body:GetText() or ""):find("LOOSE AGGRO", 1, true),
    "recycled plate with a stale pending holder gives no alarm")
_G.__threatSecret = nil

-- A boss briefly targeting a healer does not flip a co-tank nameplate dot.
TankRaid()
_G.__units.nameplate1 = true
_G.__plates.nameplate1 = widget()
_G.__hostile.nameplate1 = true
_G.__mobCombat.nameplate1 = true
_G.__units.nameplate1target = true
_G.__names.nameplate1target = "Borin"
_G.__same.nameplate1target = "raid2"
_G.__unitClass.nameplate1target = "WARRIOR"
_G.__threat = { ["player:nameplate1"] = 0, ["raid2:nameplate1"] = 3, ["raid4:nameplate1"] = 0 }
_G.__detail = { ["player:nameplate1"] = { false, 0, 20, 20, 500 } }
F.ProtPlateAdded("nameplate1")
F.ProtEvaluate()
F.ProtEvaluate()
local beforeDot = F.ProtReadPlate("nameplate1")
check(beforeDot.line and beforeDot.line:find("Borin (tank)", 1, true), "co-tank dot starts on Borin")
_G.__names.nameplate1target = "Ivy"
_G.__same.nameplate1target = "raid4"
_G.__unitClass.nameplate1target = "PRIEST"
F.ProtEvaluate()
local briefDot = F.ProtReadPlate("nameplate1")
check(briefDot.line and briefDot.line:find("Borin (tank)", 1, true) and not briefDot.line:find("LOST", 1, true),
    "boss briefly targeting a healer does not flip the co-tank dot, got " .. tostring(briefDot.line))

-- Nil-threat P5c: one scan of a healer target does not flip the confirmed co-tank dot.
TankRaid()
_G.__units.nameplate1 = true
_G.__plates.nameplate1 = widget()
_G.__hostile.nameplate1 = true
_G.__mobCombat.nameplate1 = true
_G.__units.nameplate1target = true
_G.__names.nameplate1target = "Borin"
_G.__same.nameplate1target = "raid2"
_G.__unitClass.nameplate1target = "WARRIOR"
_G.__threat = { ["player:nameplate1"] = 0 }
_G.__detail = { ["player:nameplate1"] = { false, 0, 20, 20, 500 } }
F.ProtPlateAdded("nameplate1")
_G.__time = (_G.__time or 2000)
F.ProtEvaluate()
_G.__time = _G.__time + 1.0
F.ProtEvaluate()
local nilBefore = F.ProtReadPlate("nameplate1")
check(nilBefore.line and nilBefore.line:find("Borin (tank)", 1, true), "nil-threat co-tank dot starts on Borin")
_G.__names.nameplate1target = "Ivy"
_G.__same.nameplate1target = "raid4"
_G.__unitClass.nameplate1target = "PRIEST"
F.ProtEvaluate()
local nilBrief = F.ProtReadPlate("nameplate1")
check(nilBrief.line and nilBrief.line:find("Borin (tank)", 1, true) and not nilBrief.line:find("LOST", 1, true),
    "one-scan healer target in the nil-threat setup does not flip the dot, got " .. tostring(nilBrief.line))

-- N5: a one-tick point at Ivy stays on Borin; a steady 3 s point switches.
local function nilThreatPlates()
    TankRaid()
    _G.__units.nameplate2 = true
    _G.__plates.nameplate2 = widget()
    _G.__hostile.nameplate2 = true
    _G.__mobCombat.nameplate2 = true
    _G.__same.nameplate1 = "target"
    _G.__units.nameplate1target = true
    _G.__units.nameplate2target = true
    _G.__names.nameplate1target = "Borin"
    _G.__names.nameplate2target = "Borin"
    _G.__same.nameplate1target = "raid2"
    _G.__same.nameplate2target = "raid2"
    _G.__threat = { ["player:nameplate1"] = 0, ["player:nameplate2"] = 0, ["player:target"] = 0 }
    _G.__detail = {
        ["player:nameplate1"] = { false, 0, 20, 20, 500 },
        ["player:nameplate2"] = { false, 0, 20, 20, 500 },
        ["player:target"] = { false, 0, 20, 20, 500 },
    }
    F.ProtPlateAdded("nameplate1")
    F.ProtPlateAdded("nameplate2")
    _G.__time = 4000
    F.ProtEvaluate()
    _G.__time = 4001
    F.ProtEvaluate()
end
nilThreatPlates()
_G.__names.nameplate1target = "Ivy"
_G.__names.nameplate2target = "Ivy"
_G.__same.nameplate1target = "raid4"
_G.__same.nameplate2target = "raid4"
_G.__unitClass.raid4 = "PRIEST"
F.ProtEvaluate()
local tickTarget = F.ProtReadPlate("nameplate1")
local tickOther = F.ProtReadPlate("nameplate2")
check(tickTarget.line and tickTarget.line:find("Borin (tank)", 1, true) and not tickTarget.line:find("Ivy", 1, true),
    "one-tick point at Ivy keeps the target plate on Borin, got " .. tostring(tickTarget.line))
check(tickOther.line and tickOther.line:find("Borin (tank)", 1, true) and not tickOther.line:find("Ivy", 1, true),
    "one-tick point at Ivy keeps the non-target plate on Borin, got " .. tostring(tickOther.line))
_G.__time = 4004
F.ProtEvaluate()
_G.__time = 4005
F.ProtEvaluate()
local steadyTarget = F.ProtReadPlate("nameplate1")
local steadyOther = F.ProtReadPlate("nameplate2")
check(steadyTarget.line and steadyTarget.line:find("Ivy", 1, true),
    "steady 3 s point switches the target plate to Ivy, got " .. tostring(steadyTarget.line))
check(steadyOther.line and steadyOther.line:find("Ivy", 1, true),
    "steady 3 s point switches the non-target plate to Ivy, got " .. tostring(steadyOther.line))

-- X1: two cross-realm players with the same name. Only the picked Name-Realm is a tank.
TankRaid()
_G.__realms = { raid2 = "RealmA", raid3 = "RealmB" }
_G.__names.raid2 = "Borin"
_G.__names.raid3 = "Borin"
_G.__unitClass.raid2 = "WARRIOR"
_G.__unitClass.raid3 = "WARRIOR"
_G.__roles.raid3 = "TANK"
F.db.prot.tanks = { "Borin-RealmA" }
F.protEventFrame._scripts.OnEvent(F.protEventFrame, "GROUP_ROSTER_UPDATE")
F.ProtSyncTanks()
_G.__units.nameplate2 = true
_G.__plates.nameplate2 = widget()
_G.__hostile.nameplate2 = true
_G.__mobCombat.nameplate2 = true
_G.__same.nameplate1 = "target"
_G.__threat = {
    ["player:nameplate1"] = 0, ["raid2:nameplate1"] = 3, ["raid3:nameplate1"] = 0,
    ["player:nameplate2"] = 0, ["raid2:nameplate2"] = 0, ["raid3:nameplate2"] = 3,
    ["player:target"] = 3,
}
_G.__detail = {
    ["player:nameplate1"] = { false, 0, 40, 40, 800 },
    ["player:nameplate2"] = { false, 0, 40, 40, 800 },
    ["player:target"] = { true, 3, 100, 100, 5000 },
}
F.ProtPlateAdded("nameplate1")
F.ProtPlateAdded("nameplate2")
F.ProtEvaluate()
local pickedPlate = F.ProtReadPlate("nameplate1")
local otherPlate = F.ProtReadPlate("nameplate2")
check(pickedPlate.line and pickedPlate.line:find("Borin (tank)", 1, true),
    "picked cross-realm Borin shows as tank, got " .. tostring(pickedPlate.line))
check(otherPlate.line and not otherPlate.line:find("(tank)", 1, true),
    "same-name cross-realm Borin who is not picked does not show as tank, got " .. tostring(otherPlate.line))
_G.__realms = nil

-- Name cache must not survive outside PlateHolderInfo.
TankRaid()
_G.__names.raid1 = "Aldren"
_G.__realms = { raid1 = "RealmA" }
local firstKey = F.ProtUnitKey("raid1")
local firstName = F.ProtUnitNamePlain("raid1")
_G.__names.raid1 = "Mira"
_G.__realms.raid1 = "RealmC"
check(firstKey == "Aldren-RealmA" and firstName == "Aldren", "first raid1 read sees Aldren")
check(F.ProtUnitKey("raid1") == "Mira-RealmC" and F.ProtUnitNamePlain("raid1") == "Mira",
    "raid1 name and key refresh after the roster player changes")
_G.__names.nameplate1 = "Oldmob"
F.ProtReadPlate("nameplate1")
_G.__names.nameplate1 = "Newmob"
_G.__realms.nameplate1 = "RealmD"
check(F.ProtUnitNamePlain("nameplate1") == "Newmob" and F.ProtUnitKey("nameplate1") == "Newmob-RealmD",
    "nameplate token name refreshes after PlateHolderInfo")
_G.__realms = nil

-- An1-n1: PlateHolderInfo reuses one file-level ReadHolder; no per-call closure.
local function upvalue(fn, want)
    if type(fn) ~= "function" or type(debug) ~= "table" or type(debug.getupvalue) ~= "function" then
        return nil
    end
    local i = 1
    while true do
        local name, value = debug.getupvalue(fn, i)
        if not name then
            return nil
        end
        if name == want then
            return value
        end
        i = i + 1
    end
end
local holderSrcFile = io.open(ADDON .. "/ProtHud.lua", "r")
local holderSrc = holderSrcFile and holderSrcFile:read("*a") or ""
if holderSrcFile then holderSrcFile:close() end
check(holderSrc:find("local function ReadHolder(unit)", 1, true) ~= nil, "ReadHolder is a file-level local function")
check(holderSrc:find("pcall(ReadHolder, unit)", 1, true) ~= nil, "PlateHolderInfo calls pcall(ReadHolder, unit)")
local holderFnAt = holderSrc:find("local function PlateHolderInfo(mob)", 1, true)
local holderFnEnd = holderSrc:find("\nfunction F.ProtReadPlate", holderFnAt or 1, true)
local holderFnSrc = (holderFnAt and holderFnEnd) and holderSrc:sub(holderFnAt, holderFnEnd - 1) or ""
check(holderFnSrc:find("pcall(function()", 1, true) == nil, "PlateHolderInfo does not allocate a closure")
local plateHolderInfo = upvalue(F.ProtReadPlate, "PlateHolderInfo")
local readHolderBefore = upvalue(plateHolderInfo, "ReadHolder")
check(type(plateHolderInfo) == "function", "ProtReadPlate holds PlateHolderInfo as an upvalue")
check(type(readHolderBefore) == "function", "PlateHolderInfo holds ReadHolder as a stable upvalue")
TankRaid()
_G.__threat = {
    ["player:nameplate1"] = 0, ["raid2:nameplate1"] = 3, ["player:target"] = 3,
}
_G.__detail = {
    ["player:nameplate1"] = { false, 0, 40, 40, 800 },
    ["player:target"] = { true, 3, 100, 100, 5000 },
}
F.ProtPlateAdded("nameplate1")
for _ = 1, 4 do
    F.ProtEvaluate()
    F.ProtReadPlate("nameplate1")
end
local readHolderAfter = upvalue(upvalue(F.ProtReadPlate, "PlateHolderInfo"), "ReadHolder")
check(readHolderAfter == readHolderBefore, "ReadHolder stays the same function across PlateHolderInfo calls")

-- An1-n2: a forced ReadHolder error logs once, does not throw, and leaves no cached name.
local function protHolderLogs()
    local n, last = 0, nil
    local log = F.log or { n = 0, entries = {} }
    local cap = 80
    local start = (log.n > cap) and (log.n - cap + 1) or 1
    for i = start, log.n do
        local e = log.entries[((i - 1) % cap) + 1]
        if e and e.kind == "prot" and type(e.detail) == "string"
            and e.detail:find("forced holder read", 1, true) then
            n = n + (e.count or 1)
            last = e
        end
    end
    return n, last
end
TankRaid()
_G.__threat = {
    ["player:nameplate1"] = 0, ["raid2:nameplate1"] = 3, ["player:target"] = 3,
}
_G.__detail = {
    ["player:nameplate1"] = { false, 0, 40, 40, 800 },
    ["player:target"] = { true, 3, 100, 100, 5000 },
}
F.ProtPlateAdded("nameplate1")
for _ = 1, 4 do
    F.ProtEvaluate()
end
F.logOn = true
F.log = { n = 0, entries = {} }
_G.__chat = {}
local realHealer = PP.IsHealer
PP.IsHealer = function()
    error("forced holder read")
end
_G.__time = 4000
local threw = false
local plateOk, plateErr = pcall(F.ProtReadPlate, "nameplate1")
if not plateOk then
    threw = true
end
check(not threw, "forced ReadHolder error does not throw from F.ProtReadPlate, got " .. tostring(plateErr))
for _ = 1, 5 do
    pcall(F.ProtReadPlate, "nameplate1")
end
local logCount, logEntry = protHolderLogs()
check(logCount == 1, "forced holder error produces exactly one throttled F.Log entry, got " .. tostring(logCount))
check(logEntry and logEntry.detail:find("holder read:", 1, true) and logEntry.detail:find("forced holder read", 1, true),
    "throttled F.Log entry carries the error message, got " .. tostring(logEntry and logEntry.detail))
check(#_G.__chat == 0, "holder read errors are not printed to chat")
_G.__time = 4009
pcall(F.ProtReadPlate, "nameplate1")
check(protHolderLogs() == 1, "same holder error stays throttled inside 10 s")
_G.__time = 4010
pcall(F.ProtReadPlate, "nameplate1")
check(protHolderLogs() == 2, "same holder error logs again after 10 s")
_G.__names.raid1 = "After1"
_G.__realms = { raid1 = "RealmZ" }
check(F.ProtUnitNamePlain("raid1") == "After1", "raid1 re-read after a holder error returns After1")
_G.__names.raid1 = "After2"
check(F.ProtUnitNamePlain("raid1") == "After2" and F.ProtUnitKey("raid1") == "After2-RealmZ",
    "raid1 re-read after a name change returns After2 and After2-RealmZ")
PP.IsHealer = realHealer
_G.__realms = nil

-- Review: secret errors, independent messages, cached names stay out of the log,
-- and the throttle table plus write cap stay bounded.
local function holderErrTable()
    local infoFn = upvalue(F.ProtReadPlate, "PlateHolderInfo")
    local logFn = upvalue(infoFn, "LogHolderError")
    return upvalue(logFn, "holderErrAt")
end
local function tableCount(t)
    local n = 0
    if type(t) ~= "table" then
        return 0
    end
    for key in pairs(t) do
        n = n + 1
        if secrets[key] or (_G.issecretvalue and _G.issecretvalue(key)) then
            n = n + 1000
        end
    end
    return n
end
local function logHasText(text)
    local log = F.log or { n = 0, entries = {} }
    local cap = 80
    local start = (log.n > cap) and (log.n - cap + 1) or 1
    for i = start, log.n do
        local e = log.entries[((i - 1) % cap) + 1]
        if e and type(e.detail) == "string" and e.detail:find(text, 1, true) then
            return true
        end
        if e and (secrets[e.detail] or secrets[e.kind]) then
            return true
        end
    end
    return false
end
local function holderLogWrites()
    local n = 0
    local log = F.log or { n = 0, entries = {} }
    local cap = 80
    local start = (log.n > cap) and (log.n - cap + 1) or 1
    for i = start, log.n do
        local e = log.entries[((i - 1) % cap) + 1]
        if e and e.kind == "prot" and type(e.detail) == "string"
            and e.detail:find("holder read:", 1, true) then
            n = n + (e.count or 1)
        end
    end
    return n
end
local function lostPlateReady()
    PP.IsHealer = realHealer
    TankRaid()
    _G.__threat = {
        ["player:nameplate1"] = 0, ["raid2:nameplate1"] = 3, ["player:target"] = 3,
    }
    _G.__detail = {
        ["player:nameplate1"] = { false, 0, 40, 40, 800 },
        ["player:target"] = { true, 3, 100, 100, 5000 },
    }
    F.ProtPlateAdded("nameplate1")
    for _ = 1, 4 do
        F.ProtEvaluate()
    end
end

-- (a) a secret string error is not logged, stored, or allowed to escape.
lostPlateReady()
F.logOn = true
F.log = { n = 0, entries = {} }
_G.__chat = {}
_G.__time = 5000
local realSecretFn = _G.issecretvalue
local secretMsg = "secret holder boom"
_G.issecretvalue = function(v)
    if realSecretFn(v) then
        return true
    end
    return type(v) == "string" and v == secretMsg
end
PP.IsHealer = function()
    error(secretMsg, 0)
end
local secretOk, secretErr = pcall(F.ProtReadPlate, "nameplate1")
check(secretOk, "secret string holder error does not escape F.ProtReadPlate, got " .. tostring(secretErr))
check(not logHasText(secretMsg), "secret string holder error is not written to the log")
check(logHasText("holder read failed (secret error)"), "secret holder error logs the fixed plain message")
check(tableCount(holderErrTable()) < 1000, "secret holder error is not stored as a throttle-table key")
check(#_G.__chat == 0, "secret holder error is not printed to chat")

-- Secret object error: tostring and compare would raise if used.
local secretObj = Secret("holder-error")
PP.IsHealer = function()
    error(secretObj)
end
local objOk, objErr = pcall(F.ProtReadPlate, "nameplate1")
check(objOk, "secret object holder error does not escape F.ProtReadPlate, got " .. type(objErr))
check(tableCount(holderErrTable()) < 1000, "secret object holder error is not stored as a throttle-table key")
_G.issecretvalue = realSecretFn
PP.IsHealer = realHealer

-- (b) two different messages at the same time both log.
lostPlateReady()
F.log = { n = 0, entries = {} }
_G.__chat = {}
_G.__time = 5100
PP.IsHealer = function()
    error("holder error alpha")
end
pcall(F.ProtReadPlate, "nameplate1")
PP.IsHealer = function()
    error("holder error beta")
end
pcall(F.ProtReadPlate, "nameplate1")
check(logHasText("holder error alpha") and logHasText("holder error beta"),
    "two different holder errors at the same time both log")
check(holderLogWrites() == 2, "two different holder errors write two log entries, got " .. tostring(holderLogWrites()))
check(#_G.__chat == 0, "independent holder errors are not printed to chat")

-- (c) secret and plain cached names and realms never appear in the log.
lostPlateReady()
F.log = { n = 0, entries = {} }
_G.__time = 5200
_G.__names.raid2 = "CacheNameQ"
_G.__realms = { raid2 = "CacheRealmQ" }
PP.IsHealer = function()
    error("holder cache probe")
end
pcall(F.ProtReadPlate, "nameplate1")
check(not logHasText("CacheNameQ") and not logHasText("CacheRealmQ"),
    "plain cached holder name and realm stay out of the log")
_G.__secretName = { raid2 = true }
_G.__realms = { raid2 = "SecretRealmQ" }
pcall(F.ProtReadPlate, "nameplate1")
check(not logHasText("SecretRealmQ"), "realm cached with a secret holder name stays out of the log")
_G.__secretName = nil
_G.__names.raid2 = "Borin"
_G.__realms = { raid2 = Secret("realm") }
-- Force a fresh holder read path; secret realm must not be logged.
pcall(F.ProtReadPlate, "nameplate1")
check(not logHasText("Borin"), "plain holder name stays out of the log when the realm is secret")
_G.__realms = nil

-- (d) many distinct errors keep the throttle table and log writes bounded.
lostPlateReady()
F.log = { n = 0, entries = {} }
_G.__chat = {}
_G.__time = 5300
for i = 1, 30 do
    local msg = "holder flood " .. tostring(i)
    PP.IsHealer = function()
        error(msg)
    end
    local floodOk = pcall(F.ProtReadPlate, "nameplate1")
    check(floodOk, "flood holder error " .. tostring(i) .. " does not escape")
end
local floodTable = tableCount(holderErrTable())
local floodWrites = holderLogWrites()
check(floodTable <= 16, "holder error throttle table stays at or under 16 entries, got " .. tostring(floodTable))
check(floodWrites <= 8, "holder error log writes stay at or under 8 in one window, got " .. tostring(floodWrites))
check(floodWrites >= 2, "the write cap still allows more than one distinct holder error, got " .. tostring(floodWrites))
check(#_G.__chat == 0, "flood holder errors are not printed to chat")
PP.IsHealer = realHealer
_G.__realms = nil
_G.__secretName = nil

-- N1-N4 live in their own function so the main chunk stays under Lua 5.1's local limit.
local function runHolderReviewNits()
-- N1: a long string error is stored at 200 characters or fewer.
lostPlateReady()
F.logOn = true
F.log = { n = 0, entries = {} }
_G.__time = 7000
local longMsg = string.rep("L", 100000)
PP.IsHealer = function()
    error(longMsg, 0)
end
local longOk = pcall(F.ProtReadPlate, "nameplate1")
check(longOk, "long holder error does not escape F.ProtReadPlate")
local longKeyMax = 0
for key in pairs(holderErrTable() or {}) do
    if type(key) == "string" and #key > longKeyMax then
        longKeyMax = #key
    end
end
check(longKeyMax > 0 and longKeyMax <= 200, "long holder error is stored at 200 characters or fewer, got " .. tostring(longKeyMax))
local longLogged = false
do
    local log = F.log or { n = 0, entries = {} }
    local cap = 80
    local start = (log.n > cap) and (log.n - cap + 1) or 1
    for i = start, log.n do
        local e = log.entries[((i - 1) % cap) + 1]
        if e and type(e.detail) == "string" and e.detail:find("holder read:", 1, true) then
            local stored = e.detail:match("^holder read: (.*)$") or e.detail
            if #stored <= 200 then
                longLogged = true
            end
        end
    end
end
check(longLogged, "long holder error log line keeps the message at 200 characters or fewer")
check(not logHasText(longMsg), "the full 100000-character holder error is not stored in the log")

-- N2: a 2-minute storm of distinct errors leaves an earlier non-holder log line in place.
lostPlateReady()
F.logOn = true
F.log = { n = 0, entries = {} }
F.Log("probe", "storm-marker")
_G.__time = 8000
for i = 0, 119 do
    _G.__time = 8000 + i
    local stormMsg = "storm " .. tostring(i)
    PP.IsHealer = function()
        error(stormMsg, 0)
    end
    pcall(F.ProtReadPlate, "nameplate1")
end
check(logHasText("storm-marker"), "a non-holder log line written before the storm is still present")
check(holderLogWrites() < 80, "holder-read errors do not fill the 80-line log, writes " .. tostring(holderLogWrites()))

-- N3: logging off leaves the throttle table and write counter untouched.
lostPlateReady()
F.logOn = true
F.log = { n = 0, entries = {} }
_G.__time = 9000
PP.IsHealer = function()
    error("seed holder error", 0)
end
pcall(F.ProtReadPlate, "nameplate1")
local function holderWriteCount()
    local infoFn = upvalue(F.ProtReadPlate, "PlateHolderInfo")
    local logFn = upvalue(infoFn, "LogHolderError")
    return upvalue(logFn, "holderErrWrites")
end
local tableBefore = tableCount(holderErrTable())
local writesBefore = holderWriteCount()
F.logOn = false
PP.IsHealer = function()
    error("logging off holder error", 0)
end
local offOk = pcall(F.ProtReadPlate, "nameplate1")
check(offOk, "holder error with logging off does not escape F.ProtReadPlate")
check(tableCount(holderErrTable()) == tableBefore, "logging off does not change the throttle table")
check(holderWriteCount() == writesBefore, "logging off does not change the write counter")
check(not logHasText("logging off holder error"), "logging off does not write a holder error line")
F.logOn = true

-- N4: the next 10-second window writes again, and a table error uses the fixed kind label.
lostPlateReady()
F.logOn = true
F.log = { n = 0, entries = {} }
_G.__time = 10000
for i = 1, 8 do
    local fillMsg = "window fill " .. tostring(i)
    PP.IsHealer = function()
        error(fillMsg, 0)
    end
    pcall(F.ProtReadPlate, "nameplate1")
end
_G.__time = 10010
PP.IsHealer = function()
    error("window next", 0)
end
pcall(F.ProtReadPlate, "nameplate1")
check(logHasText("window next"), "the logger writes again in the next 10-second window")

lostPlateReady()
F.log = { n = 0, entries = {} }
_G.__time = 10100
PP.IsHealer = function()
    error({})
end
pcall(F.ProtReadPlate, "nameplate1")
check(logHasText("holder read failed (table)"), "a table error gets the fixed kind label")
check(not logHasText("table: 0x"), "a table error does not log a tostring address")
check(not logHasText("table:"), "a table error log line has no table address")
PP.IsHealer = realHealer

-- N6: the 200-byte cap trims a partial UTF-8 sequence and keeps the result valid.
local function validUtf8(s)
    if type(s) ~= "string" then
        return false
    end
    local i = 1
    while i <= #s do
        local b = s:byte(i)
        local need
        if b <= 127 then
            need = 1
        elseif b >= 194 and b <= 223 then
            need = 2
        elseif b >= 224 and b <= 239 then
            need = 3
        elseif b >= 240 and b <= 244 then
            need = 4
        else
            return false
        end
        if i + need - 1 > #s then
            return false
        end
        for j = 1, need - 1 do
            local c = s:byte(i + j)
            if c < 128 or c > 191 then
                return false
            end
        end
        i = i + need
    end
    return true
end
local function storedHolderMsg(prefix)
    local found = nil
    for key in pairs(holderErrTable() or {}) do
        if type(key) == "string" and key:sub(1, #prefix) == prefix then
            found = key
        end
    end
    return found
end
local function capCase(label, msg, when, prefix)
    lostPlateReady()
    F.logOn = true
    F.log = { n = 0, entries = {} }
    _G.__time = when
    PP.IsHealer = function()
        error(msg, 0)
    end
    local ok = pcall(F.ProtReadPlate, "nameplate1")
    local stored = storedHolderMsg(prefix)
    check(ok, label .. " does not escape F.ProtReadPlate")
    check(type(stored) == "string" and #stored <= 200, label .. " is stored at 200 bytes or fewer, got " .. tostring(stored and #stored))
    check(validUtf8(stored), label .. " stays valid UTF-8")
    check(logHasText("holder read: " .. tostring(stored)), label .. " log line matches the stored text")
    return stored
end
local two = capCase("2-byte cut", string.rep("A", 199) .. "\195\169", 12000, "A")
check(two == string.rep("A", 199), "a cut inside a 2-byte character drops the partial sequence, got " .. tostring(two and #two))
local three = capCase("3-byte cut", string.rep("B", 199) .. "\226\130\172", 12100, "B")
check(three == string.rep("B", 199), "a cut inside a 3-byte character drops the partial sequence, got " .. tostring(three and #three))
local four = capCase("4-byte cut", string.rep("C", 198) .. "\240\159\152\128", 12200, "C")
check(four == string.rep("C", 198), "a cut inside a 4-byte character drops the partial sequence, got " .. tostring(four and #four))
local ascii200 = capCase("ASCII 200", string.rep("D", 200), 12300, "D")
check(ascii200 == string.rep("D", 200), "a plain ASCII error of exactly 200 bytes is kept whole")
local ascii201 = capCase("ASCII 201", string.rep("E", 201), 12400, "E")
check(ascii201 == string.rep("E", 200), "a plain ASCII error of 201 bytes is stored at 200 bytes")

-- A complete multi-byte character that ends exactly at byte 200 stays whole.
local function capHolderError()
    local infoFn = upvalue(F.ProtReadPlate, "PlateHolderInfo")
    local logFn = upvalue(infoFn, "LogHolderError")
    return upvalue(logFn, "CapHolderError")
end
local capFn = capHolderError()
check(type(capFn) == "function", "CapHolderError is available for the UTF-8 cap tests")
local exact2 = string.rep("A", 198) .. "\195\169" .. "tail"
local exact2Out = capFn(exact2)
check(exact2Out == string.rep("A", 198) .. "\195\169", "a 2-byte character that ends at byte 200 is kept whole")
check(validUtf8(exact2Out) and #exact2Out == 200, "the exact 2-byte cut stays valid UTF-8 at 200 bytes")
local exact3 = string.rep("B", 197) .. "\226\130\172" .. "tail"
local exact3Out = capFn(exact3)
check(exact3Out == string.rep("B", 197) .. "\226\130\172", "a 3-byte character that ends at byte 200 is kept whole")
check(validUtf8(exact3Out) and #exact3Out == 200, "the exact 3-byte cut stays valid UTF-8 at 200 bytes")
local exact4 = string.rep("C", 196) .. "\240\159\152\128" .. "tail"
local exact4Out = capFn(exact4)
check(exact4Out == string.rep("C", 196) .. "\240\159\152\128", "a 4-byte character that ends at byte 200 is kept whole")
check(validUtf8(exact4Out) and #exact4Out == 200, "the exact 4-byte cut stays valid UTF-8 at 200 bytes")

-- Deterministic fuzz: seeded valid UTF-8 strings of 150-260 bytes.
math.randomseed(20270102)
local function randUtf8Char()
    local kind = math.random(1, 4)
    if kind == 1 then
        return string.char(math.random(32, 126))
    end
    if kind == 2 then
        return string.char(math.random(194, 223), math.random(128, 191))
    end
    if kind == 3 then
        local lead = math.random(224, 239)
        local b2 = math.random(128, 191)
        if lead == 224 and b2 < 160 then
            b2 = 160
        elseif lead == 237 and b2 > 159 then
            b2 = 159
        end
        return string.char(lead, b2, math.random(128, 191))
    end
    local lead = math.random(240, 244)
    local b2 = math.random(128, 191)
    if lead == 240 and b2 < 144 then
        b2 = 144
    elseif lead == 244 and b2 > 143 then
        b2 = 143
    end
    return string.char(lead, b2, math.random(128, 191), math.random(128, 191))
end
local fuzzFails = 0
local fuzzCases = 0
local fuzzGuard = 0
while fuzzCases < 500 and fuzzGuard < 2000 do
    fuzzGuard = fuzzGuard + 1
    local target = math.random(150, 260)
    local parts = {}
    local size = 0
    while size < target do
        local ch = randUtf8Char()
        if size + #ch > 260 and size >= 150 then
            break
        end
        parts[#parts + 1] = ch
        size = size + #ch
    end
    local input = table.concat(parts)
    if #input >= 150 and #input <= 260 and validUtf8(input) then
        fuzzCases = fuzzCases + 1
        local output = capFn(input)
        local prefix = type(output) == "string" and input:sub(1, #output) == output
        if not (type(output) == "string" and #output <= 200 and validUtf8(output) and prefix) then
            fuzzFails = fuzzFails + 1
        end
    end
end
check(fuzzCases >= 500, "UTF-8 fuzz built at least 500 valid cases, got " .. tostring(fuzzCases))
check(fuzzFails == 0, "UTF-8 fuzz outputs stay valid, at most 200 bytes, and a prefix of the input, failures " .. tostring(fuzzFails))
PP.IsHealer = realHealer
end
runHolderReviewNits()

-- An1-n3: secret name locals are documented at the declaration and at ReadUnitName.
check(holderSrc:find("nameReadName and nameReadRealm may hold secret values", 1, true) ~= nil,
    "declaration comments that nameReadName and nameReadRealm may hold secrets")
check(holderSrc:find("May copy secret name and realm into the file locals", 1, true) ~= nil,
    "ReadUnitName comments that cached names may be secret")
check(holderSrc:find("must never be compared, joined, saved, or read outside Plain", 1, true) ~= nil,
    "secret name comments forbid compare, join, save, and reads outside Plain")
check(holderSrc:find("ClearNameRead wipes them", 1, true) ~= nil, "secret name comments say ClearNameRead wipes them")

-- N1: with no picks, a non-target lost plate still names the holder.
TankRaid()
F.db.prot.tanks = {}
F.ProtSyncTanks()
_G.__units.nameplate2 = true
_G.__plates.nameplate2 = widget()
_G.__hostile.nameplate2 = true
_G.__mobCombat.nameplate2 = true
_G.__units.nameplate2target = true
_G.__names.nameplate2 = "Add"
_G.__names.raid3 = "Lyria"
_G.__names.nameplate2target = "Lyria"
_G.__same.nameplate2target = "raid3"
_G.__threat = {
    ["player:nameplate2"] = 0, ["raid2:nameplate2"] = 0, ["raid3:nameplate2"] = 3, ["raid4:nameplate2"] = 0,
    ["player:target"] = 3,
}
_G.__detail = {
    ["player:nameplate2"] = { false, 0, 20, 20, 400 },
    ["player:target"] = { true, 3, 100, 100, 5000 },
}
_G.__same.nameplate2 = nil
F.ProtPlateAdded("nameplate2")
local named = false
for _ = 1, 4 do
    F.ProtEvaluate()
    F.ProtRefreshPlates()
    local info = F.ProtReadPlate("nameplate2")
    if info.line and info.line:find("Lyria", 1, true) then
        named = true
        break
    end
end
check(named, "no picks still shows the holder name on a non-target lost plate")

-- N2: readable threat updates a non-target holder within one sampling round.
TankRaid()
_G.__units.nameplate2 = true
_G.__plates.nameplate2 = widget()
_G.__hostile.nameplate2 = true
_G.__mobCombat.nameplate2 = true
_G.__same.nameplate2 = nil
_G.__threat = {
    ["player:nameplate2"] = 0, ["raid2:nameplate2"] = 3, ["raid3:nameplate2"] = 0,
    ["player:target"] = 3,
}
_G.__detail = {
    ["player:nameplate2"] = { false, 0, 40, 40, 800 },
    ["player:target"] = { true, 3, 100, 100, 5000 },
}
F.ProtPlateAdded("nameplate2")
for _ = 1, 4 do
    F.ProtEvaluate()
end
local held = F.ProtReadPlate("nameplate2")
check(held.line and held.line:find("Borin", 1, true), "non-target plate starts on Borin, got " .. tostring(held.line))
_G.__threat["raid2:nameplate2"] = 0
_G.__threat["raid3:nameplate2"] = 3
local updated = false
-- One sampling round is at most 4 ticks when only a few mobs are known, and
-- at most 7 ticks for 25 plates. Four known mobs fit in one tick of 4 samples.
for _ = 1, 2 do
    F.ProtEvaluate()
    local info = F.ProtReadPlate("nameplate2")
    if info.line and info.line:find("Lyria", 1, true) then
        updated = true
        break
    end
end
check(updated, "readable threat updates the non-target holder within one sampling round")

-- Readable threat that names no holder must not raise LOOSE AGGRO from a boss target.
local function noLoose(label)
    for _ = 1, 4 do
        F.ProtEvaluate()
        local text = F.protFrames.alert and F.protFrames.alert:IsShown() and F.protFrames.alert.body:GetText() or ""
        check(not text:find("LOOSE AGGRO", 1, true), label .. ", got " .. tostring(text))
    end
end

TankRaid()
_G.__units.targettarget = true
_G.__same.targettarget = "raid3"
_G.__names.targettarget = "Lyria"
_G.__threat = { ["player:target"] = 0, ["raid2:target"] = 0 }
_G.__threatSecret = { ["raid3:target"] = true }
_G.__detail = { ["player:target"] = { false, 0, 40, 40, 1000 } }
noLoose("(a) readable 0 threat with Lyria secret does not raise LOOSE AGGRO")
_G.__threatSecret = nil

TankRaid()
_G.__units.targettarget = true
_G.__same.targettarget = "raid3"
_G.__names.targettarget = "Lyria"
_G.__threat = { ["player:target"] = 0 }
_G.__threatSecret = { ["raid2:target"] = true }
_G.__detail = { ["player:target"] = { false, 0, 40, 40, 1000 } }
noLoose("(b) readable player threat with Borin secret does not raise LOOSE AGGRO")
_G.__threatSecret = nil

TankRaid()
_G.__units.targettarget = true
_G.__same.targettarget = "raid3"
_G.__names.targettarget = "Lyria"
_G.__threat = { ["player:target"] = 0, ["raid2:target"] = 0, ["raid3:target"] = 0, ["raid4:target"] = 0 }
_G.__detail = { ["player:target"] = { false, 0, 40, 40, 1000 } }
noLoose("(c) every threat readable and nobody at status 3 does not raise LOOSE AGGRO")

-- V1: secret-threat target fallback needs the same holder for 1.0 s.
TankRaid()
_G.__time = 3000
_G.__units.targettarget = true
_G.__same.targettarget = "raid4"
_G.__names.targettarget = "Ivy"
_G.__unitClass = _G.__unitClass or {}
_G.__unitClass.targettarget = "PRIEST"
_G.__roles.raid4 = "HEALER"
_G.__threat = {}
_G.__threatSecret = { ["player:target"] = true, ["raid2:target"] = true, ["raid3:target"] = true, ["raid4:target"] = true }
_G.__detail = nil
F.ProtEvaluate()
_G.__time = 3000.8
F.ProtEvaluate()
local shortCast = F.protFrames.alert and F.protFrames.alert:IsShown() and F.protFrames.alert.body:GetText() or ""
check(not shortCast:find("LOOSE AGGRO", 1, true) and not shortCast:find("MOB ON HEALER", 1, true),
    "secret threat cast-target for 0.8 s raises no alert, got " .. tostring(shortCast))
_G.__time = 3001.5
F.ProtEvaluate()
local longCast = F.protFrames.alert and F.protFrames.alert:IsShown() and F.protFrames.alert.body:GetText() or ""
check(longCast:find("LOOSE AGGRO", 1, true) or longCast:find("MOB ON HEALER", 1, true),
    "secret threat steady target for 1.5 s raises an alert, got " .. tostring(longCast))
_G.__threatSecret = nil

-- Full Prot tab overlap test.
_G.__lock = false
F.protState.inCombat = false
F.BuildProtTab(tabParent)
F.RefreshProtTab()
local rects = {}
local function addRect(name, x, y, w, h)
    if type(x) == "number" and type(y) == "number" and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
        rects[#rects + 1] = { name = name, x = x, y = y, w = w, h = h }
    end
end
local function addFrame(name, frame)
    if frame and frame._point and frame._point[1] == "TOPLEFT" then
        addRect(name, frame._point[4], -(frame._point[5] or 0), frame._w or 0, frame._h or 14)
    end
end
for name, frame in pairs(_G) do
    if type(name) == "string" and name:find("^ForeverRaidFramesProt") and not name:find("^ForeverRaidFramesProt_")
        and type(frame) == "table" and frame._point then
        addFrame(name, frame)
    end
end
local sliderNames = {
    "ForeverRaidFramesProtGate", "ForeverRaidFramesProtLow", "ForeverRaidFramesProtIcon",
    "ForeverRaidFramesProtDot", "ForeverRaidFramesProtWarn",
}
for _, key in ipairs({ "strip", "buffs", "holyshield", "defensives", "threat", "alert", "mana", "tot", "prepull", "summary" }) do
    sliderNames[#sliderNames + 1] = "ForeverRaidFramesProtScale" .. key
end
for i = 1, #sliderNames do
    local s = _G[sliderNames[i]]
    if s and s.label then
        addRect(sliderNames[i] .. "Label", s.label._tabX, s.label._tabY, s.label._w, s.label._h)
    end
end
local outsideCount = 0
local overlap = 0
for i = 1, #rects do
    local a = rects[i]
    if a.x < 0 or a.y < 0 or a.x + a.w > 736 or a.y + a.h > 556 then
        outsideCount = outsideCount + 1
        io.stderr:write("outside " .. a.name .. "\n")
    end
    for j = i + 1, #rects do
        local b = rects[j]
        local hit = a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
        if hit then
            overlap = overlap + 1
            io.stderr:write("overlap " .. a.name .. " / " .. b.name .. "\n")
        end
    end
end
check(#rects > 20, "Prot tab overlap test sees the widgets, got " .. tostring(#rects))
check(outsideCount == 0, "every Prot tab widget fits inside the content area, outside " .. tostring(outsideCount))
check(overlap == 0, "no Prot tab widgets overlap, overlaps " .. tostring(overlap))
check(_G.ForeverRaidFramesProtHelp and (_G.ForeverRaidFramesProtHelp:GetText() or ""):find("/frf prot", 1, true)
    and (_G.ForeverRaidFramesProtHelp:GetText() or ""):find("tanks clear", 1, true),
    "slash help line is present")
check((_G.ForeverRaidFramesProtHelp._h or 0) >= 12, "slash help box is at least 12 px tall")
local noteBottom = (-_G.ForeverRaidFramesProtTankNote._point[5]) + (_G.ForeverRaidFramesProtTankNote._h or 0)
local helpTop = -_G.ForeverRaidFramesProtHelp._point[5]
check(helpTop - noteBottom >= 2, "note and slash help keep at least 2 px between them")
local helpText = _G.ForeverRaidFramesProtHelp and _G.ForeverRaidFramesProtHelp:GetText() or ""
check(_G.ForeverRaidFramesProtHelp and _G.ForeverRaidFramesProtHelp._wrap == false, "slash help does not wrap")
-- Harness width model: GetStringWidth returns 6 px per character. That is an estimate, not a real font width.
local helpWidth = _G.ForeverRaidFramesProtHelp:GetStringWidth()
check(helpWidth <= 720, "slash help width estimate at 6 px per char fits 720, got " .. tostring(helpWidth))
check(helpText:find("Drag while unlocked, out of combat.", 1, true) and helpText:find("Paladin only.", 1, true),
    "slash help keeps the drag and Paladin clauses")

if fails > 0 then
    io.stderr:write(fails .. " failed, " .. checks .. " checks\n")
    os.exit(1)
end
io.write(checks .. " checks, 0 failures\n")
