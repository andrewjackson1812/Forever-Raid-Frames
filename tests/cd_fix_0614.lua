-- ForeverRaidFrames 0.6.14: base cooldowns from WoW Forever data, the learned
-- cooldown length saved per character across reloads, and the countdown row
-- clearing as soon as the spell reads ready. Lua 5.1.
-- Run: lua5.1 tests/cd_fix_0614.lua [addon-root]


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
check(F.VERSION == "0.6.17", "version is 0.6.17")

-- ---------------------------------------------------------------- base cooldowns
-- WoW Forever values, checked Dec 13, 2026 on Wowhead Forever spell tooltips
-- (nether.wowhead.com/tooltip/spell/<id>?dataEnv=16) and theforeverera.com.
local FOREVER_CD = {
    holyshock = 10, divinefavor = 120, layonhands = 1200, bop = 300, freedom = 20,
    divineshield = 300, divineprotection = 300, hammerofjustice = 60, hammerofwrath = 6,
    consecration = 8, exorcism = 15, holywrath = 60, divineintervention = 3600,
}
local list = F.FLASH_SPELLS.PALADIN
check(#list == 13, "13 paladin cooldown spells, got " .. tostring(#list))
local seen = 0
for i = 1, #list do
    local def = list[i]
    seen = seen + 1
    check(FOREVER_CD[def.key] ~= nil, "known spell key " .. tostring(def.key))
    check(def.cd == FOREVER_CD[def.key], def.name .. " base cd is " .. tostring(FOREVER_CD[def.key]) .. ", got " .. tostring(def.cd))
end
check(seen == 13, "every list entry checked")

local function hasId(ids, want)
    for i = 1, #ids do
        if ids[i] == want then
            return true
        end
    end
    return false
end
check(hasId(list[1].ids, 1311606), "Holy Shock list has the Forever rank 1 id 1311606")
check(hasId(list[1].ids, 20930) and hasId(list[1].ids, 20929) and hasId(list[1].ids, 20473), "Holy Shock keeps the Classic rank ids")
local slots = F.SPELL_SLOTS and F.SPELL_SLOTS.PALADIN or {}
local shockSlot
for i = 1, #slots do
    if slots[i].key == "shock" then
        shockSlot = slots[i]
    end
end
check(shockSlot ~= nil and hasId(shockSlot.ids, 1311606), "the Holy Shock spell button list has 1311606")
check(shockSlot ~= nil and hasId(shockSlot.ids, 20930) and hasId(shockSlot.ids, 20473), "the Holy Shock spell button keeps the Classic ids")

-- A paladin who knows only Forever rank 1 resolves Holy Shock by its id.
_G.__known = { [1311606] = true, [20216] = true }
F.InitDB()
F.started = true
F.RefreshFlashSpells()
check(F.flashResolved.holyshock.known == true and F.flashResolved.holyshock.id == 1311606,
    "Holy Shock rank 1 (1311606) is found, got " .. tostring(F.flashResolved.holyshock.id))
_G.__known = { [20930] = true, [20216] = true }
F.RefreshFlashSpells()

-- Secret cooldown in combat with nothing learned: Holy Shock counts from 10,
-- Lay on Hands from 1200, Freedom from 20.
local SECRET = {}
_G.__group = true
_G.__lock = true
_G.__time = 5000
F.FlashDB().learned = nil
F.SetFlashEnabled(true)
F.RefreshFlashSpells()
for k in pairs(F.flashResolved) do
    F.flashResolved[k].plainDuration = nil
end
F.db.flash.spells.layonhands = true
F.db.flash.spells.freedom = true
_G.__known[10310] = true
_G.__known[1044] = true
F.RefreshFlashSpells()
for k in pairs(F.flashResolved) do
    F.flashResolved[k].plainDuration = nil
end
_G.__cd[20930] = { duration = 0, startTime = 5000, isActive = false, isOnGCD = false }
_G.__cd[10310] = { duration = 0, startTime = 5000, isActive = false, isOnGCD = false }
_G.__cd[1044] = { duration = 0, startTime = 5000, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
_G.__cd[10310] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
_G.__cd[1044] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
local function hsText()
    -- Holy Shock keeps its slot for the session; find the slot showing its row by
    -- matching among shown slots is ambiguous, so read the row frame directly.
    local row = F.CountdownRowFrame and F.CountdownRowFrame("holyshock")
    return row and row.text:GetText()
end

local function cur()
    return _G.ForeverRaidFramesCdCount1
end

local function rowText(key)
    -- find the shown slot whose text belongs to key by reading every slot
    local texts = {}
    for i = 1, 6 do
        local s = _G["ForeverRaidFramesCdCount" .. i]
        if s and s:IsShown() then
            texts[#texts + 1] = s.text:GetText()
        end
    end
    return texts
end
local function hasText(t)
    local texts = rowText()
    for i = 1, #texts do
        if texts[i] == t then
            return true
        end
    end
    return false
end
check(F.CountdownShown("holyshock") == true, "Holy Shock countdown shows in combat")
check(hasText("10"), "Holy Shock counts from 10, shown: " .. table.concat(rowText(), ","))
check(hasText("1200"), "Lay on Hands counts from 1200 (20 min), shown: " .. table.concat(rowText(), ","))
check(hasText("20"), "Blessing of Freedom counts from 20, shown: " .. table.concat(rowText(), ","))
check(not hasText("30") and not hasText("3600") and not hasText("25"), "no old Classic base (30, 3600, 25) is shown")

-- ---------------------------------------------------------------- learned length survives a reload
F.HideAllCountdowns()
_G.__lock = false
_G.__time = 6000
F.FlashDB().learned = nil
F.RefreshFlashSpells()
-- Out of combat the client gives a plain duration: 9 sec (for example after a talent).
_G.__cd[20930] = { duration = 9, startTime = 6000, isActive = true, isOnGCD = false }
F.ScanCooldowns(true)
local learned = F.db.flash.learned and (F.db.flash.learned or {}).holyshock
check(type(learned) == "table" and (learned or {}).len == 9, "a plain 9 sec length out of combat is saved, got " .. tostring(learned and learned.len))
check(type(learned) == "table" and (learned or {}).id == 20930, "the saved length records the spell id it was learned for")
check((((_G.ForeverRaidFramesDB.flash or {}).learned or {}).holyshock or {}).len == 9, "the saved length is in the SavedVariables table")

-- In combat a secret duration is never stored.
_G.__lock = true
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check((((F.db.flash.learned or {}).holyshock) or {}).len == 9, "a secret duration in combat does not change the saved length")
_G.__cd[20930].isActive = false
F.ScanCooldowns()

-- Reload: a fresh Lua state with the saved table carried over.
local carried = { flash = { learned = { holyshock = { len = (((F.db.flash.learned or {}).holyshock) or {}).len, id = (((F.db.flash.learned or {}).holyshock) or {}).id } } } }
F = loadAddon()
_G.ForeverRaidFramesDB = carried
F.InitDB()
F.started = true
_G.__group = true
_G.__lock = false
F.SetFlashEnabled(true)
F.RefreshFlashSpells()
check(F.flashResolved.holyshock.plainDuration == 9, "after a reload the saved 9 sec length is loaded, got " .. tostring(F.flashResolved.holyshock.plainDuration))
_G.__time = 7000
_G.__cd[20930] = { duration = 0, startTime = 7000, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
_G.__lock = true
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
local slot = _G.ForeverRaidFramesCdCount1
check(F.CountdownShown("holyshock") == true, "after a reload the combat countdown shows")
check(slot.text:GetText() == "9", "after a reload the combat countdown starts at the saved 9, got " .. tostring(slot.text:GetText()))
_G.__cd[20930].isActive = false
F.ScanCooldowns()

-- A saved length learned for another rank is not reused.
F = loadAddon()
_G.ForeverRaidFramesDB = { flash = { learned = { holyshock = { len = 9, id = 1311606 } } } }
F.InitDB()
F.started = true
F.SetFlashEnabled(true)
F.RefreshFlashSpells()
check(F.flashResolved.holyshock.plainDuration == nil, "a saved length from another rank (1311606) is not used for 20930")

-- A bad saved value is ignored.
F = loadAddon()
_G.ForeverRaidFramesDB = { flash = { learned = { holyshock = { len = "9", id = 20930 }, divinefavor = { len = 1, id = 20216 } } } }
F.InitDB()
F.started = true
F.SetFlashEnabled(true)
F.RefreshFlashSpells()
check(F.flashResolved.holyshock.plainDuration == nil, "a non-number saved length is ignored")
check(F.flashResolved.divinefavor.plainDuration == nil, "a saved length at or under the GCD is ignored")

-- A secret value handed to the saver is refused.
check(F.SaveLearnedLength ~= nil and F.SaveLearnedLength("holyshock", 20930, SECRET) == false, "the saver refuses a secret length")
check((((F.db.flash.learned or {}).holyshock) or {}).len == "9", "nothing secret is saved; the stored value is unchanged")

-- ---------------------------------------------------------------- clear when the spell reads ready
_G.__lock = false
_G.__time = 8000
F.FlashDB().learned = nil
F.RefreshFlashSpells()
F.flashResolved.holyshock.plainDuration = nil
F.flashResolved.holyshock.plainId = nil
_G.__cd[20930] = { duration = 0, startTime = 8000, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
_G.__lock = true
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "Holy Shock countdown is running")
check(cur().text:GetText() == "10", "it starts at 10, got " .. tostring(cur().text:GetText()))
-- The spell reads ready (isActive false) after 3 sec while the clock would
-- still show 7: the row also ends whenever the spell reads ready.
_G.__time = 8003
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = false, isOnGCD = false }
F.TickCountdowns()
check(F.CountdownShown("holyshock") ~= true, "the ticker clears the row once the spell reads ready, with 7 sec still on the clock")

-- Same reset, cleared by the scan (SPELL_UPDATE_COOLDOWN) instead of the ticker.
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "a new cooldown shows again")
_G.__time = 8005
local flashesBeforeGCD = F.flashCount or 0
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = true }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "M1: isActive true with isOnGCD true keeps a running row on the scan")
F.TickCountdowns()
check(F.CountdownShown("holyshock") == true, "M1: the ticker keeps a running row while isActive true and isOnGCD true")
check((F.flashCount or 0) == flashesBeforeGCD, "M1: no false ready flash during that GCD")
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "M1: the row is still there after the GCD")
check(cur().text:GetText() == "5", "M1: and it keeps its original clock and reads 5, got " .. tostring(cur().text:GetText()))
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = false, isOnGCD = true }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "isActive false clears the row, even during a GCD")

-- M1: the GCD alone never starts a row.
_G.__time = 8500
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = true }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "M1: the GCD alone (isActive true, isOnGCD true, not on cooldown before) starts no row")
_G.__time = 8501.5
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = false, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "M1: and none appears when that GCD ends")

-- A spell still on cooldown keeps its row through ticks.
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
_G.__time = 9000
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
_G.__time = 9002
F.TickCountdowns()
check(F.CountdownShown("holyshock") == true, "a spell still on cooldown keeps its countdown")
check(cur().text:GetText() == "8", "and it reads 8, got " .. tostring(cur().text:GetText()))

-- The preview and Test samples are not cleared by the ready check.
_G.__lock = false
F.HideAllCountdowns()
F.ShowTestCountdown()
F.TickCountdowns()
check(F.CountdownShown("__test") == true, "the Test sample stays through a tick")


-- ---------------------------------------------------------------- S1: the first read after the cast is the GCD
_G.__group = true
_G.__lock = true
_G.__time = 10000
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = false, isOnGCD = false }
F.ScanCooldowns(true)
F.flashResolved.holyshock.plainDuration = nil
F.flashResolved.holyshock.plainId = nil
F.FlashDB().learned = nil
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = true }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") ~= true, "S1: the GCD read right after the cast starts no row")
_G.__time = 10001.2
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(F.CountdownShown("holyshock") == true, "S1: the row appears when the cooldown read comes")
check(hsText() == "9", "S1: it counts from the cast (10 - 1.2 s), so it reads 9, got " .. tostring(hsText()))
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = false, isOnGCD = false }
F.ScanCooldowns()

-- S1: a GCD seen long before (more than 1.6 s) is not used as the start.
_G.__time = 11000
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = true }
F.ScanCooldowns()
_G.__time = 11003
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = true, isOnGCD = false }
F.ScanCooldowns()
check(hsText() == "10", "S1: a GCD 3 s earlier is not used as the start, reads 10, got " .. tostring(hsText()))
_G.__cd[20930] = { duration = SECRET, startTime = SECRET, isActive = false, isOnGCD = false }
F.ScanCooldowns()

-- ---------------------------------------------------------------- S2: talents change clears saved lengths
_G.__lock = false
F.FlashDB().learned = { holyshock = { len = 9, id = 20930 } }
F.RefreshFlashSpells()
check(F.flashResolved.holyshock.plainDuration == 9, "S2: a saved 9 is loaded before the talent change")
local ev = F.cooldownEventFrame
check(ev._events.PLAYER_TALENT_UPDATE == true, "S2: PLAYER_TALENT_UPDATE is registered while alerts are on")
local onEvent = ev:GetScript("OnEvent")
check(type(onEvent) == "function", "S2: the cooldown event frame has an OnEvent script")
-- R2 (Claude S1): a respec that changes a tracked rank clears the saved lengths;
-- the same event with no rank change (login, a gained point) does not.
-- R4 (Claude M1): start at Sacred Duty 0 again (the first-pick case the R3
-- change hid). Another talent, Holy Shock, has a point, so the tree is loaded.
_G.__sdRank = 0
_G.GetTalentInfo = function(tab, idx)
    if tab == 1 and idx == 1 then
        return "Sacred Duty", 1, 1, 1, _G.__sdRank, 2
    end
    if tab == 1 and idx == 2 then
        return "Holy Shock", 1, 1, 2, 1, 1
    end
    return nil
end
F.RefreshTalentRanks()
if type(onEvent) == "function" then
    onEvent(ev, "PLAYER_TALENT_UPDATE")
end
check(F.db.flash.learned ~= nil and F.db.flash.learned.holyshock ~= nil, "S1: PLAYER_TALENT_UPDATE with no rank change keeps db.flash.learned")
check(F.flashResolved.holyshock.plainDuration == 9, "S1: and keeps the in-memory learned length")
_G.__sdRank = 2
if type(onEvent) == "function" then
    onEvent(ev, "PLAYER_TALENT_UPDATE")
end
check(F.db.flash.learned == nil, "S2: PLAYER_TALENT_UPDATE with a changed rank (Sacred Duty 0 -> 2, first pick) clears db.flash.learned")
check(F.flashResolved.holyshock.plainDuration == nil, "S2: and drops the in-memory learned length")
_G.GetTalentInfo = nil
F.SetFlashEnabled(false)
check(ev._events.PLAYER_TALENT_UPDATE == nil, "S2: alerts off unregisters PLAYER_TALENT_UPDATE")
F.SetFlashEnabled(true)

-- ---------------------------------------------------------------- N4: the resolved rank changes mid-session
_G.__known = { [1311606] = true, [20216] = true }
F.FlashDB().learned = { holyshock = { len = 8, id = 20930 } }
F.RefreshFlashSpells()
check(F.flashResolved.holyshock.id == 1311606, "N4: only rank 1 is known now")
F.flashResolved.holyshock.plainDuration = 9
F.flashResolved.holyshock.plainId = 1311606
F.FlashDB().learned = { holyshock = { len = 7, id = 20930 } }
_G.__known = { [20930] = true, [20216] = true }
F.RefreshFlashSpells()
check(F.flashResolved.holyshock.id == 20930, "N4: rank 4 is resolved again")
check(F.flashResolved.holyshock.plainDuration == 7, "N4: the rank change drops the old in-memory length and loads the saved 7 for the new rank, got " .. tostring(F.flashResolved.holyshock.plainDuration))
F.flashResolved.holyshock.plainDuration = 7
F.RefreshFlashSpells()
check(F.flashResolved.holyshock.plainDuration == 7, "N4: the same rank keeps its in-memory length")
F.FlashDB().learned = nil

io.write(string.format("cd_fix_0614: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
