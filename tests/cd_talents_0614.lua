-- ForeverRaidFrames 0.6.14: talent-adjusted base cooldowns (Sacred Duty,
-- Guardian's Favor, Improved Hammer of Justice, Purifying Power). Lua 5.1.
-- Run: lua5.1 tests/cd_talents_0614.lua [addon-root]

local ROOT = arg[0]:match("^(.*)/tests/cd_countdown_0613%.lua$") or "."
local ADDON = ROOT .. "/ForeverRaidFrames"

local fails, checks = 0, 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then
        fails = fails + 1
        io.stderr:write("FAIL: " .. msg .. "\n")
    end
end

local function widget()
    local w = { _shown = false, _scripts = {}, _events = {}, _text = "" }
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
            elseif key == "Show" then
                self._shown = true
            elseif key == "Hide" then
                self._shown = false
            elseif key == "IsShown" then
                return self._shown == true
            elseif key == "SetText" then
                self._text = a
            elseif key == "GetText" then
                return self._text
            elseif key == "SetPoint" then
                self._point = { a, b, c, d, e }
            elseif key == "GetPoint" then
                local p = self._point or {}
                return p[1], p[2], p[3], p[4], p[5]
            elseif key == "SetScale" then
                self._scale = a
            elseif key == "SetAlpha" then
                self._alpha = a
            elseif key == "SetSize" or key == "SetWidth" or key == "SetHeight" then
                self._w, self._h = a, b or self._h
            elseif key == "GetWidth" then
                return self._w or 100
            elseif key == "GetHeight" then
                return self._h or 40
            elseif key == "CreateTexture" or key == "CreateFontString" then
                return widget()
            elseif key == "RegisterEvent" or key == "RegisterUnitEvent" then
                self._events[a] = true
            elseif key == "UnregisterEvent" then
                self._events[a] = nil
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "SetTexture" then
                self._texture = a
            elseif key == "SetCooldown" then
                self._swipe = { a, b }
            elseif key == "SetHideCountdownNumbers" then
                self._hideNumbers = a
            end
            return nil
        end
    end
    setmetatable(w, mt)
    return w
end

function _G.CreateFrame(_, name)
    local f = widget()
    f._name = name
    if type(name) == "string" then
        _G[name] = f
    end
    return f
end

_G.UIParent = _G.CreateFrame("Frame", "UIParent")
_G.UISpecialFrames = {}
function _G.print() end
function _G.UnitClass()
    return "Paladin", "PALADIN"
end
function _G.IsInGroup()
    return _G.__group == true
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

_G.__cd = {}
_G.C_Spell = {
    GetSpellCooldown = function(id)
        return _G.__cd[id]
    end,
    GetSpellInfo = function(id)
        if id == 20930 or id == "Holy Shock" then
            return { name = "Holy Shock", spellID = 20930, iconID = 135928 }
        end
        if id == 20216 or id == "Divine Favor" then
            return { name = "Divine Favor", spellID = 20216, iconID = 135915 }
        end
        return nil
    end,
}
_G.C_SpellBook = {
    IsSpellKnown = function(id)
        return id == 20930 or id == 20216
    end,
}

local SECRET = {}
function _G.issecretvalue(v)
    return v == SECRET
end

-- Which ids the fake spellbook knows (default: Holy Shock rank 4 and Divine Favor).
_G.__known = { [20930] = true, [20216] = true }
_G.C_SpellBook.IsSpellKnown = function(id)
    return _G.__known[id] == true
end
_G.C_Spell.GetSpellInfo = function(id)
    local names = {
        [20930] = "Holy Shock", [20929] = "Holy Shock", [20473] = "Holy Shock", [1311606] = "Holy Shock",
        [20216] = "Divine Favor", [10310] = "Lay on Hands", [1044] = "Blessing of Freedom",
    }
    if type(id) == "number" and names[id] then
        return { name = names[id], spellID = id, iconID = 135928 }
    end
    return nil
end

local order2 = {
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua", "Frames.lua",
    "SpellBar.lua", "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua",
}
local function loadAddon()
    _G.ForeverRaidFrames = nil
    for i = 1, #order2 do
        local path = ADDON .. "/" .. order2[i]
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
    return _G.ForeverRaidFrames
end

local F = loadAddon()
check(F.VERSION == "0.6.20", "version is 0.6.20")

-- ---------------------------------------------------------------- talents (0.6.14)
-- Forever talent values from theforeverera.com talent pages (build 1.60.1.71346):
--   Sacred Duty 1/2: Divine Shield, Divine Protection -30/-60 s
--   Guardian's Favor 1/2: Blessing of Protection -60/-120 s
--   Improved Hammer of Justice 1/2/3: Hammer of Justice -5/-10/-15 s
--   Purifying Power 1/2: Exorcism, Holy Wrath -17%/-33%
-- Mock trait tree: one node per talent, names via definition spell ids.
local TALENTS = {
    { name = "Sacred Duty", spell = 900001, max = 2 },
    { name = "Guardian's Favor", spell = 20174, max = 2 },
    { name = "Improved Hammer of Justice", spell = 20487, max = 3 },
    { name = "Purifying Power", spell = 900004, max = 2 },
    { name = "Holy Shock", spell = 1311606, max = 1 },
}
local rankOf = {}
local traitCalls = 0
_G.C_SpecializationInfo = {
    GetActiveSpecGroup = function() return 1 end,
    GetCombatConfigIDForSpecGroup = function(g) traitCalls = traitCalls + 1; return 77 end,
}
_G.C_Traits = {
    GetConfigInfo = function(c) return { ID = c, treeIDs = { 5, 6, 7 } } end,
    GetTreeNodes = function(t) if t == 5 then local n = {}; for i = 1, 6 do n[i] = 100 + i end; return n end; return {} end,
    GetNodeInfo = function(c, n)
        local i = n - 100
        if i == 6 then -- R5 S1: a free node, granted with nothing bought
            if _G.__freeNode then
                return { currentRank = 1, ranksPurchased = 0, entryIDs = { 206 }, activeEntry = nil }
            end
            return nil
        end
        return { currentRank = rankOf[TALENTS[i].name] or 0, entryIDs = { 200 + i }, activeEntry = nil }
    end,
    GetEntryInfo = function(c, e) return { definitionID = 300 + (e - 200) } end,
    GetDefinitionInfo = function(d) if d == 306 then return { spellID = 900006 } end; return { spellID = TALENTS[d - 300].spell } end,
}
_G.C_Spell.GetSpellName = function(id)
    for i = 1, #TALENTS do if TALENTS[i].spell == id then return TALENTS[i].name end end
    return nil
end

local SPELLS = {
    divineshield = 642, divineprotection = 498, bop = 1022, hammerofjustice = 853,
    exorcism = 879, holywrath = 2812, layonhands = 633,
}
do
    local names = { [642] = "Divine Shield", [498] = "Divine Protection", [1022] = "Blessing of Protection",
        [853] = "Hammer of Justice", [879] = "Exorcism", [2812] = "Holy Wrath", [633] = "Lay on Hands" }
    local prev = _G.C_Spell.GetSpellInfo
    _G.C_Spell.GetSpellInfo = function(id)
        if names[id] then return { name = names[id], spellID = id, iconID = 1 } end
        return prev(id)
    end
    for _, id in pairs(SPELLS) do _G.__known[id] = true end
end

_G.__lock = false
_G.__group = true
F.InitDB()
F.started = true
F.SetFlashEnabled(true)
for key in pairs(SPELLS) do F.db.flash.spells[key] = true end

local function setRanks(t)
    rankOf = t
    F.RefreshTalentRanks()
    F.StartCooldownFlash()
end

local function cdOf(key)
    return F.TalentCooldown(key, (function()
        for i = 1, #F.FLASH_SPELLS.PALADIN do
            if F.FLASH_SPELLS.PALADIN[i].key == key then return F.FLASH_SPELLS.PALADIN[i].cd end
        end
    end)())
end

setRanks({})
check(F.TalentsRead() == true, "talent ranks are read out of combat through the trait API")
check(F.TalentRank("Sacred Duty") == 0, "Sacred Duty 0 when not taken")
check(cdOf("divineshield") == 300, "Divine Shield with Sacred Duty off is 300, got " .. tostring(cdOf("divineshield")))
check(cdOf("divineprotection") == 300, "Divine Protection with Sacred Duty off is 300")

setRanks({ ["Sacred Duty"] = 1 })
check(F.TalentRank("Sacred Duty") == 1, "Sacred Duty rank 1 read")
check(cdOf("divineshield") == 270, "Divine Shield with Sacred Duty 1 is 270, got " .. tostring(cdOf("divineshield")))
check(cdOf("divineprotection") == 270, "Divine Protection with Sacred Duty 1 is 270")

setRanks({ ["Sacred Duty"] = 2 })
check(cdOf("divineshield") == 240, "Divine Shield with Sacred Duty 2 is 240 (a minute less), got " .. tostring(cdOf("divineshield")))
check(cdOf("divineprotection") == 240, "Divine Protection with Sacred Duty 2 is 240")
check(cdOf("holyshock") == 10, "Holy Shock is not changed by talents, stays 10")
check(cdOf("layonhands") == 1200, "Lay on Hands stays 1200 (Improved Lay on Hands is not in Forever)")

setRanks({ ["Guardian's Favor"] = 1 })
check(cdOf("bop") == 240, "Blessing of Protection with Guardian's Favor 1 is 240, got " .. tostring(cdOf("bop")))
check(cdOf("divineshield") == 300, "Divine Shield back to 300 after Sacred Duty is removed")
setRanks({ ["Guardian's Favor"] = 2 })
check(cdOf("bop") == 180, "Blessing of Protection with Guardian's Favor 2 is 180, got " .. tostring(cdOf("bop")))

for r = 1, 3 do
    setRanks({ ["Improved Hammer of Justice"] = r })
    check(cdOf("hammerofjustice") == 60 - 5 * r, "Hammer of Justice with Improved Hammer of Justice " .. r .. " is " .. (60 - 5 * r) .. ", got " .. tostring(cdOf("hammerofjustice")))
end

setRanks({ ["Purifying Power"] = 1 })
check(cdOf("exorcism") == 12, "R2 N2: Exorcism with Purifying Power 1 is 12 (12.45 rounded), got " .. tostring(cdOf("exorcism")))
check(cdOf("holywrath") == 50, "R2 N2: Holy Wrath with Purifying Power 1 is 50 (49.8 rounded), got " .. tostring(cdOf("holywrath")))
setRanks({ ["Purifying Power"] = 2 })
check(cdOf("exorcism") == 10, "R2 N2: Exorcism with Purifying Power 2 is 10 (10.05 rounded), got " .. tostring(cdOf("exorcism")))
check(cdOf("holywrath") == 40, "R2 N2: Holy Wrath with Purifying Power 2 is 40 (40.2 rounded), got " .. tostring(cdOf("holywrath")))

-- In combat the talents are not read again; the last out-of-combat read stays.
setRanks({ ["Sacred Duty"] = 2 })
local before = traitCalls
_G.__lock = true
rankOf = {}
F.RefreshTalentRanks()
F.StartCooldownFlash()
check(traitCalls == before, "in combat the trait API is not called")
check(cdOf("divineshield") == 240, "in combat the last out-of-combat Sacred Duty 2 still gives 240, got " .. tostring(cdOf("divineshield")))
_G.__lock = false

-- Combat countdown in combat uses the talent-adjusted base when nothing is learned.
F.HideAllCountdowns()
F.FlashDB().learned = nil
F.RefreshFlashSpells()
for k in pairs(F.flashResolved) do F.flashResolved[k].plainDuration = nil end
local dsId = F.flashResolved.divineshield and F.flashResolved.divineshield.id
check(dsId ~= nil, "Divine Shield resolved, got " .. tostring(dsId))
_G.__cd[dsId] = { duration = 0, startTime = 7000, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
_G.__lock = true
_G.__time = 7000
_G.__cd[dsId] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
local dsRow = F.CountdownRowFrame("divineshield")
check(dsRow ~= nil and dsRow.text:GetText() == "240", "combat countdown for Divine Shield with Sacred Duty 2 starts at 240, got " .. tostring(dsRow and dsRow.text:GetText()))

-- A learned plain length still wins over the talent-adjusted base.
_G.__lock = false
F.HideAllCountdowns()
F.FlashDB().learned = { divineshield = { len = 250, id = dsId } }
F.flashResolved.divineshield.plainDuration = nil
F.RefreshFlashSpells()
_G.__cd[dsId] = { duration = 0, startTime = 8000, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
_G.__lock = true
_G.__time = 8000
_G.__cd[dsId] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
dsRow = F.CountdownRowFrame("divineshield")
check(dsRow ~= nil and dsRow.text:GetText() == "250", "a learned plain 250 overrides the talent-adjusted 240, got " .. tostring(dsRow and dsRow.text:GetText()))

-- PLAYER_TALENT_UPDATE out of combat rereads the ranks and clears learned lengths (S2).
_G.__lock = false
local ev = F.cooldownEventFrame
local onEvent = ev and ev:GetScript("OnEvent")
rankOf = { ["Sacred Duty"] = 1 }
if type(onEvent) == "function" then onEvent(ev, "PLAYER_TALENT_UPDATE") end
check(cdOf("divineshield") == 270, "PLAYER_TALENT_UPDATE rereads Sacred Duty 1, Divine Shield 270, got " .. tostring(cdOf("divineshield")))
check(F.db.flash.learned == nil, "S2: a changed rank (0 -> 1) still clears learned lengths")

-- Fallback: classic GetTalentInfo by name when the trait API is missing.
local savedTraits = _G.C_Traits
_G.C_Traits = nil
_G.GetTalentInfo = function(tab, idx)
    if tab == 2 and idx == 1 then return "Sacred Duty", 1, 2, 4, 2, 2 end
    if tab == 2 and idx == 2 then return "Guardian's Favor", 1, 2, 2, 1, 2 end
    return nil
end
F.RefreshTalentRanks()
F.StartCooldownFlash()
check(cdOf("divineshield") == 240, "fallback GetTalentInfo: Sacred Duty 2 gives 240, got " .. tostring(cdOf("divineshield")))
check(cdOf("bop") == 240, "fallback GetTalentInfo: Guardian's Favor 1 gives 240, got " .. tostring(cdOf("bop")))
_G.GetTalentInfo = nil
_G.C_Traits = savedTraits


-- ---------------------------------------------------------------- R2 items
_G.__lock = false
setRanks({ ["Sacred Duty"] = 2 })

-- S1: PLAYER_TALENT_UPDATE with the same ranks keeps the saved lengths.
F.FlashDB().learned = { divineshield = { len = 250, id = 642 } }
local ev2 = F.cooldownEventFrame
local onEv = ev2:GetScript("OnEvent")
onEv(ev2, "PLAYER_TALENT_UPDATE")
check(F.db.flash.learned ~= nil, "R2 S1: same ranks: learned lengths are kept")
rankOf = { ["Sacred Duty"] = 2, ["Holy Shock"] = 1 } -- a rank that does not change a cooldown
onEv(ev2, "PLAYER_TALENT_UPDATE")
check(F.db.flash.learned ~= nil, "R2 S1: a gained point in an untracked talent keeps them")
rankOf = { ["Sacred Duty"] = 1 }
onEv(ev2, "PLAYER_TALENT_UPDATE")
check(F.db.flash.learned == nil, "R2 S1: Sacred Duty 2 -> 1 clears them")
F.FlashDB().learned = { divineshield = { len = 250, id = 642 } }
onEv(ev2, "TRAIT_CONFIG_UPDATED")
check(F.db.flash.learned ~= nil, "R2 S1: TRAIT_CONFIG_UPDATED with the same ranks keeps them")
rankOf = { ["Sacred Duty"] = 2 }
onEv(ev2, "SPELLS_CHANGED")
check(F.db.flash.learned ~= nil, "R3 N1: SPELLS_CHANGED no longer reads talents, so it does not clear them")
onEv(ev2, "TRAIT_CONFIG_UPDATED")
check(F.db.flash.learned == nil, "R2 S1: a rank change seen on TRAIT_CONFIG_UPDATED clears them")
check(cdOf("divineshield") == 240, "R2 S1: and the new rank is used")

-- R3 S1: a login read that finds every tracked rank at 0, then the real ranks.
F = loadAddon()
F.InitDB()
F.started = true
rankOf = {}
F.SetFlashEnabled(true)
local evL = F.cooldownEventFrame
local onL = evL:GetScript("OnEvent")
onL(evL, "PLAYER_ENTERING_WORLD")
check(F.TalentRank("Sacred Duty") == 0, "R3 S1: the login read finds Sacred Duty 0")
F.FlashDB().learned = { divineshield = { len = 250, id = 642 } }
rankOf = { ["Sacred Duty"] = 2, ["Guardian's Favor"] = 2 }
onL(evL, "TRAIT_CONFIG_UPDATED")
check(F.db.flash.learned ~= nil, "R3 S1: ranks arriving after an empty login read do not wipe learned lengths")
check(cdOf("divineshield") == 240, "R3 S1: and the real rank is used")
F.FlashDB().learned = { divineshield = { len = 250, id = 642 } }
rankOf = { ["Sacred Duty"] = 1, ["Guardian's Favor"] = 2 }
onL(evL, "PLAYER_TALENT_UPDATE")
check(F.db.flash.learned == nil, "R3 S1: a later real change (Sacred Duty 2 -> 1) still clears them")

-- R4 M1 / N1: a first pick of a tracked talent from an empty tracked set, with
-- other points spent, clears the saved lengths.
F = loadAddon()
F.InitDB()
F.started = true
rankOf = { ["Holy Shock"] = 1 }
F.SetFlashEnabled(true)
local evP = F.cooldownEventFrame
local onP = evP:GetScript("OnEvent")
onP(evP, "PLAYER_ENTERING_WORLD")
check(F.TalentRank("Guardian's Favor") == 0, "R4 M1: no tracked talent at the start")
F.FlashDB().learned = { bop = { len = 300, id = 1022 } }
F.RefreshFlashSpells()
rankOf = { ["Holy Shock"] = 1, ["Guardian's Favor"] = 2 }
onP(evP, "PLAYER_TALENT_UPDATE")
check(F.db.flash.learned == nil, "R4 N1: a first pick (Guardian's Favor 0 -> 2) with other points spent clears the lengths")
check(cdOf("bop") == 180, "R4 M1: Blessing of Protection then uses 180, got " .. tostring(cdOf("bop")))
-- The same first pick with the classic GetTalentInfo fallback.
F = loadAddon()
F.InitDB()
F.started = true
local savedTraits4 = _G.C_Traits
_G.C_Traits = nil
_G.__gfRank = 0
_G.GetTalentInfo = function(tab, idx)
    if tab == 2 and idx == 1 then return "Holy Shock", 1, 2, 1, 1, 1 end
    if tab == 2 and idx == 2 then return "Guardian's Favor", 1, 2, 2, _G.__gfRank, 2 end
    return nil
end
F.SetFlashEnabled(true)
local evC = F.cooldownEventFrame
local onC = evC:GetScript("OnEvent")
onC(evC, "PLAYER_ENTERING_WORLD")
F.FlashDB().learned = { bop = { len = 300, id = 1022 } }
_G.__gfRank = 2
onC(evC, "PLAYER_TALENT_UPDATE")
check(F.db.flash.learned == nil, "R4 M1: classic fallback: first pick with other points spent clears the lengths")
-- Classic fallback, empty login read (nothing spent), then the real ranks: keep.
F = loadAddon()
F.InitDB()
F.started = true
_G.__emptyLogin = true
_G.GetTalentInfo = function(tab, idx)
    if _G.__emptyLogin then
        if tab == 2 and (idx == 1 or idx == 2) then return (idx == 1) and "Holy Shock" or "Guardian's Favor", 1, 2, idx, 0, 2 end
        return nil
    end
    if tab == 2 and idx == 1 then return "Holy Shock", 1, 2, 1, 1, 1 end
    if tab == 2 and idx == 2 then return "Guardian's Favor", 1, 2, 2, 2, 2 end
    return nil
end
F.SetFlashEnabled(true)
local evE = F.cooldownEventFrame
local onE = evE:GetScript("OnEvent")
onE(evE, "PLAYER_ENTERING_WORLD")
F.FlashDB().learned = { bop = { len = 180, id = 1022 } }
_G.__emptyLogin = false
onE(evE, "PLAYER_TALENT_UPDATE")
check(F.db.flash.learned ~= nil, "R4 M1: classic fallback: an empty login read then the real ranks keeps the lengths")
_G.GetTalentInfo = nil
_G.C_Traits = savedTraits4
-- Reset for the S1 block below.
F = loadAddon()
F.InitDB()
F.started = true
F.SetFlashEnabled(true)
rankOf = { ["Sacred Duty"] = 2 }
F.RefreshTalentRanks()
F.StartCooldownFlash()
local ev2 = F.cooldownEventFrame
local onEv = ev2:GetScript("OnEvent")
-- A rank change in combat is not read, so nothing is cleared.
F.FlashDB().learned = { divineshield = { len = 250, id = 642 } }
_G.__lock = true
rankOf = {}
onEv(ev2, "PLAYER_TALENT_UPDATE")
check(F.db.flash.learned ~= nil, "R2 S1: in combat nothing is read or cleared")
_G.__lock = false

-- S3: roster updates do not walk the talent tree; the four talent events do.
-- A fresh load, so the first read is the one made when alerts are switched on.
F = loadAddon()
F.InitDB()
F.started = true
F.SetFlashEnabled(true)
rankOf = { ["Sacred Duty"] = 2 }
local ev3 = F.cooldownEventFrame
local onEv3 = ev3:GetScript("OnEvent")
local c0 = traitCalls
onEv3(ev3, "GROUP_ROSTER_UPDATE")
onEv3(ev3, "RAID_ROSTER_UPDATE")
check(traitCalls == c0, "R2 S3: GROUP_ROSTER_UPDATE and RAID_ROSTER_UPDATE do not read talents")
F.StartCooldownFlash()
check(traitCalls == c0, "R2 S3: StartCooldownFlash does not read talents")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do
    local before2 = traitCalls
    onEv3(ev3, e)
    check(traitCalls > before2, "R2 S3: " .. e .. " reads talents")
end
check(ev3._events.TRAIT_CONFIG_UPDATED == true, "R2 S3: TRAIT_CONFIG_UPDATED is registered")
check(ev3._events.PLAYER_ENTERING_WORLD == true and ev3._events.SPELLS_CHANGED == true and ev3._events.PLAYER_TALENT_UPDATE == true, "R2 S3: the other talent events are registered")
check(F.TalentRank("Sacred Duty") == 2, "R2 S3: the first read after load gives Sacred Duty 2")
do
    local b = traitCalls
    onEv3(ev3, "SPELLS_CHANGED")
    check(traitCalls == b, "R3 N1: SPELLS_CHANGED does not read talents")
end

-- S2: apostrophe variants, case, id match, and the /frf talents report.
local variants = { "Guardian's Favor", "Guardian\226\128\153s Favor", "Guardian\226\128\152s Favor", "Guardian\194\180s Favor", "Guardian`s Favor", "GUARDIAN'S FAVOR" }
for i = 1, #variants do
    TALENTS[2].name = variants[i]
    rankOf = { [variants[i]] = 2 }
    _G.C_Spell.GetSpellName = function(id)
        for k = 1, #TALENTS do if TALENTS[k].spell == id then return TALENTS[k].name end end
        return nil
    end
    F.RefreshTalentRanks()
    check(F.TalentRank("Guardian's Favor") == 2, "R2 S2: client name variant " .. i .. " matches Guardian's Favor")
end
TALENTS[2].name = "Guardian's Favor"
-- Matched by spell id when the client name is not English.
TALENTS[2].name = "Favor del Guardi\195\161n"
rankOf = { ["Favor del Guardi\195\161n"] = 1 }
F.RefreshTalentRanks()
check(F.TalentRank("Guardian's Favor") == 0, "R2 S2: the English name alone does not match a Spanish name")
check(F.TalentRank("Guardian's Favor", { 20174 }) == 1, "R2 S2: the spell id 20174 matches it anyway")
check(cdOf("bop") == 240, "R2 S2: Blessing of Protection uses the id match, 240 with rank 1, got " .. tostring(cdOf("bop")))
TALENTS[2].name = "Guardian's Favor"
rankOf = { ["Sacred Duty"] = 1, ["Guardian's Favor"] = 2 }
F.RefreshTalentRanks()
local lines = F.TalentReport()
local joined = table.concat(lines, "\n")
check(lines[1]:find("talents read: yes", 1, true) ~= nil, "R2 S2: the report says talents were read")
check(lines[1]:find("points spent: yes", 1, true) ~= nil, "R5 S2: the report says points are spent, got " .. tostring(lines[1]))
check(joined:find("Sacred Duty: rank 1", 1, true) ~= nil and joined:find("Guardian's Favor: rank 2", 1, true) ~= nil, "R2 S2: the report lists the ranks found")
check(joined:find("Purifying Power: rank 0", 1, true) ~= nil, "R2 S2: and shows a talent with no rank as 0")
local printed = {}
local oldPrint = _G.print
_G.print = function(a) printed[#printed + 1] = a end
F.PrintTalents()
_G.print = oldPrint
check(#printed >= 5 and printed[1]:find("Forever Raid Frames: talents read", 1, true) == 1, "R2 S2: /frf talents prints the report")


-- R3 S2: rank 2 and 3 spell ids match too.
TALENTS[2].name = "Favor del Guardi\195\161n"
TALENTS[2].spell = 20175
rankOf = { ["Favor del Guardi\195\161n"] = 2 }
F.RefreshTalentRanks()
check(F.TalentRank("Guardian's Favor", { 20174, 20175 }) == 2, "R3 S2: Guardian's Favor rank 2 id 20175 matches")
check(cdOf("bop") == 180, "R3 S2: Blessing of Protection 180 with Guardian's Favor rank 2 by id, got " .. tostring(cdOf("bop")))
TALENTS[2].name = "Guardian's Favor"
TALENTS[2].spell = 20174
for _, id in ipairs({ 20488, 20489 }) do
    TALENTS[3].name = "Martillo mejorado"
    TALENTS[3].spell = id
    local rk = id == 20488 and 2 or 3
    rankOf = { ["Martillo mejorado"] = rk }
    F.RefreshTalentRanks()
    check(F.TalentRank("Improved Hammer of Justice", { 20487, 20488, 20489 }) == rk, "R3 S2: Improved Hammer of Justice id " .. id .. " matches rank " .. rk)
    check(cdOf("hammerofjustice") == 60 - 5 * rk, "R3 S2: Hammer of Justice cooldown for rank " .. rk .. ", got " .. tostring(cdOf("hammerofjustice")))
end
TALENTS[3].name = "Improved Hammer of Justice"
TALENTS[3].spell = 20487


-- R5 S1: a login read with only a free node (currentRank 1, ranksPurchased 0), then the real ranks.
F = loadAddon()
F.InitDB()
F.started = true
_G.__freeNode = true
rankOf = {}
F.SetFlashEnabled(true)
local evF = F.cooldownEventFrame
local onF = evF:GetScript("OnEvent")
onF(evF, "PLAYER_ENTERING_WORLD")
check(F.TalentReport()[1]:find("points spent: no", 1, true) ~= nil, "R5 S1: a free node alone does not count as points spent")
F.FlashDB().learned = { bop = { len = 180, id = 1022 } }
rankOf = { ["Holy Shock"] = 1, ["Guardian's Favor"] = 2 }
onF(evF, "TRAIT_CONFIG_UPDATED")
check(F.db.flash.learned ~= nil, "R5 S1: real ranks after a login read with only a free node keep the lengths")
check(F.TalentReport()[1]:find("points spent: yes", 1, true) ~= nil, "R5 S2: once the real ranks load, the report says points spent: yes")
_G.__freeNode = false

-- R6 N1: the fallback still works for nodes with no ranksPurchased field.
F = loadAddon()
F.InitDB()
F.started = true
_G.__noPurchased = true
rankOf = { ["Holy Shock"] = 1, ["Guardian's Favor"] = 2 }
F.SetFlashEnabled(true)
local evN = F.cooldownEventFrame
evN:GetScript("OnEvent")(evN, "PLAYER_ENTERING_WORLD")
check(F.TalentReport()[1]:find("points spent: yes", 1, true) ~= nil, "R6 N1: nodes with no ranksPurchased fall back to currentRank, points spent: yes, got " .. tostring(F.TalentReport()[1]))
rankOf = {}
evN:GetScript("OnEvent")(evN, "TRAIT_CONFIG_UPDATED")
check(F.TalentReport()[1]:find("points spent: no", 1, true) ~= nil, "R6 N1: nodes with no ranksPurchased and rank 0 say points spent: no, got " .. tostring(F.TalentReport()[1]))
_G.__noPurchased = false

io.stdout:write(string.format("cd_talents_0614: %d checks, %d failed", checks, fails) .. "\n")
if fails > 0 then os.exit(1) end
