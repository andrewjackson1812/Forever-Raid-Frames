-- ForeverRaidFrames 0.6.15: range checks (boss 8-yard indicator, player
-- 8-yard count, /frf range readings). Lua 5.1.
-- Run: lua5.1 tests/range_0615.lua

local ROOT = arg[0]:match("^(.*)/tests/range_0615%.lua$") or "."
local ADDON = ROOT .. "/ForeverRaidFrames"

local fails, checks = 0, 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then
        fails = fails + 1
        io.stderr:write("FAIL: " .. msg .. "\n")
    end
end

-- ---------------------------------------------------------------- secret proxy
-- Errors on compare, arithmetic, concat, index and tostring (like audit_0610).
local secrets = setmetatable({}, { __mode = "k" })
local function boom(what) return function() error("secret " .. what, 2) end end
local secret_mt = {
    __eq = boom("compare"), __lt = boom("compare"), __le = boom("compare"),
    __add = boom("arithmetic"), __sub = boom("arithmetic"), __mul = boom("arithmetic"),
    __div = boom("arithmetic"), __pow = boom("arithmetic"), __unm = boom("arithmetic"),
    __concat = boom("concat"), __len = boom("len"), __index = boom("index"),
    __newindex = boom("assign"), __call = boom("call"), __tostring = boom("tostring"),
}
local function Secret()
    local s = setmetatable({}, secret_mt)
    secrets[s] = true
    return s
end
function _G.issecretvalue(v)
    return secrets[v] == true
end

-- ---------------------------------------------------------------- widgets
local created = {}
local function widget(kind)
    local w = { _kind = kind, _shown = false, _scripts = {}, _events = {}, _text = "" }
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
            elseif key == "SetWidth" then
                self._w = a
            elseif key == "SetTextColor" then
                self._color = { a, b, c, d }
            elseif key == "EnableMouse" then
                self._mouse = a
            elseif key == "CreateTexture" or key == "CreateFontString" then
                return widget(key)
            elseif key == "RegisterEvent" or key == "RegisterUnitEvent" then
                self._events[a] = true
            elseif key == "UnregisterEvent" then
                self._events[a] = nil
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "GetWidth" then
                return 100
            elseif key == "GetHeight" then
                return 40
            elseif key == "GetFrameLevel" then
                return 1
            end
            return nil
        end
    end
    setmetatable(w, mt)
    return w
end

function _G.CreateFrame(kind, name)
    local f = widget(kind)
    f._name = name
    if type(name) == "string" then
        _G[name] = f
        created[name] = (created[name] or 0) + 1
    end
    return f
end

_G.UIParent = _G.CreateFrame("Frame", "UIParent")
_G.UISpecialFrames = {}
_G.SlashCmdList = {}
local printed = {}
function _G.print(s) printed[#printed + 1] = tostring(s) end
function _G.UnitClass() return "Paladin", "PALADIN" end
function _G.IsInGroup() return _G.__group == true end
function _G.GetTime() return _G.__time or 1000 end
function _G.time() return 1000 end
_G.C_Spell = { GetSpellCooldown = function() return nil end, GetSpellInfo = function() return nil end }
_G.C_SpellBook = { IsSpellKnown = function() return false end }

-- ---------------------------------------------------------------- world model
-- units[u] = { exists, hostile, items = { [itemId] = true/false/nil/"secret"/"error" }, d2, checked, uir }
local W = {}
local calls = { item = {}, interact = 0, request = {}, sound = 0 }
local function reset_world()
    W = { lock = false, units = {}, group = 0, raid = false, pos = 1 }
    calls = { item = {}, interact = 0, request = {}, sound = 0 }
end
reset_world()

function _G.InCombatLockdown()
    if W.lockSecret then return Secret() end
    return W.lock == true
end
function _G.UnitExists(u) local x = W.units[u]; return x ~= nil and x.exists ~= false end
function _G.UnitCanAttack(a, u)
    if a ~= "player" then error("UnitCanAttack needs two unit tokens") end
    local x = W.units[u]
    if not x then return false end
    if x.hostile == "secret" then return Secret() end
    if x.hostile == "error" then error("boom") end
    return x.hostile
end
function _G.UnitIsUnit(a, b)
    local x = W.units[a]
    return x ~= nil and x.same == b
end
function _G.GetNumGroupMembers() if W.groupSecret then return Secret() end return W.group end
function _G.IsInRaid() return W.raid == true end
function _G.UnitDistanceSquared(u)
    local x = W.units[u]
    if not x then return 0, false end
    if x.d2 == "error" then error("boom") end
    if x.d2 == "secret" then return Secret(), Secret() end
    return x.d2 or 0, x.checked == true
end
function _G.UnitInRange(u)
    local x = W.units[u]
    if x and x.uir == "secret" then return Secret(), Secret() end
    if x and x.uir == "error" then error("boom") end
    return true, true
end
function _G.UnitPosition(u)
    if W.pos == "secret" then return Secret() end
    if W.pos == nil then return nil end
    return 1, 2, 0, 1
end
function _G.CheckInteractDistance()
    calls.interact = calls.interact + 1
    error("CheckInteractDistance must not be called")
end
function _G.PlaySound() calls.sound = calls.sound + 1 end
_G.C_Item = {
    IsItemInRange = function(id, u)
        calls.item[#calls.item + 1] = { id = id, unit = u, lock = W.lock }
        local x = W.units[u]
        if not x then return nil end
        local v = x.items and x.items[id]
        if v == "secret" then return Secret() end
        if v == "error" then error("boom") end
        return v
    end,
    RequestLoadItemDataByID = function(id) calls.request[#calls.request + 1] = id end,
}

local order = {
    "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua", "Frames.lua",
    "SpellBar.lua", "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua", "Range.lua", "Settings.lua",
}
for i = 1, #order do
    local fn, err = loadfile(ADDON .. "/" .. order[i])
    if not fn then io.stderr:write("LOAD FAIL " .. tostring(err) .. "\n"); os.exit(1) end
    local ok, runerr = pcall(fn)
    if not ok then io.stderr:write("RUN FAIL " .. order[i] .. " " .. tostring(runerr) .. "\n"); os.exit(1) end
end
local F = _G.ForeverRaidFrames
local L = _G.ForeverRaidFrames_Layout
F.InitDB()
check(F.VERSION == "0.6.15", "version is 0.6.15")

local function itemCallsOn(unit)
    local n = 0
    for i = 1, #calls.item do if calls.item[i].unit == unit then n = n + 1 end end
    return n
end

-- ---------------------------------------------------------------- options defaults
do
    local d = F.RangeDefaults()
    check(d.boss == false and d.players == false and d.marks == false and d.bands == false, "defaults: every feature off")
    check(d.sound == false and d.warn == "show" and d.locked == true, "defaults: no sound, just show, locked")
    F.db.range = { boss = "yes", warn = "loud", locked = 0, pos = { point = 5 } }
    local r = F.RangeDB()
    check(r.boss == false and r.warn == "show" and r.locked == true and r.pos == nil, "bad saved values fall back to defaults")
    check(F.RangeOn() == false, "RangeOn is false by default")
    F.db.range = nil
    F.RangeStart()
    check(created.ForeverRaidFramesRangeEvents == nil, "off: no range event frame is created at login")
    check(created.ForeverRaidFramesRangeIndicator == nil, "off: no indicator is created at login")
end

-- ---------------------------------------------------------------- M1: unlocked after login
do
    reset_world()
    check(created.ForeverRaidFramesRangeIndicator == nil, "M1 setup: indicator not created yet")
    F.db.range = { boss = true, locked = false }
    W.units.target = { hostile = true, items = { [8149] = true } }
    F.RangeStart() -- login
    local ind = _G.ForeverRaidFramesRangeIndicator
    check(ind ~= nil, "M1: indicator created by the first reading after login")
    check(ind and ind._mouse == true, "M1: unlocked saved, indicator takes the mouse after login, got " .. tostring(ind and ind._mouse))
    check(ind and ind:IsShown(), "M1: indicator shown")
    -- S5: text lines have a width inside the box
    check(ind and ind.detail and ind.detail._w == F.RANGE_LINE_W, "S5: second line width " .. tostring(ind and ind.detail and ind.detail._w))
    check(ind and ind.main and ind.main._w == F.RANGE_LINE_W, "S5: main line width")
    check(type(F.RANGE_LINE_W) == "number" and type(F.RANGE_BOX_W) == "number" and F.RANGE_LINE_W < F.RANGE_BOX_W, "S5: line width inside the box")
    F.RangeSet("locked", true)
    check(ind and ind._mouse == false, "M1: lock makes it click-through again")
    F.RangeSet("boss", false)
    F.db.range = nil
end

-- ---------------------------------------------------------------- item bands
do
    reset_world()
    W.units.target = { hostile = true, items = { [8149] = true } }
    check(F.RangeBand("target", true) == "in8", "8 yd item in range: in8")
    W.units.target.items = { [8149] = false, [17626] = true }
    check(F.RangeBand("target", true) == "8to13", "8 out, 13 in: 8to13")
    W.units.target.items = { [8149] = false, [17626] = false }
    check(F.RangeBand("target", true) == "out13", "8 out, 13 out: out13")
    W.units.target.items = { [8149] = false }
    check(F.RangeBand("target", true) == "out8", "8 out, 13 unknown: out8")
    calls.item = {}
    W.units.target.items = { [8149] = false, [17626] = true }
    check(F.RangeBand("target", false) == "out8", "bands off: 8 out is out8")
    check(#calls.item == 1, "bands off: only the 8 yd item is checked, got " .. #calls.item)
    W.units.target.items = { [8149] = 1 }
    check(F.RangeBand("target", true) == "in8", "a 1 answer counts as in range")
    W.units.target.items = { [8149] = 0, [17626] = 0 }
    check(F.RangeBand("target", true) == "out13", "0 answers count as out of range")
    check(F.RangeBandText("in8") == "0-8" and F.RangeBandText("8to13") == "8-13" and F.RangeBandText("out13") == "13+", "band text")
    check(F.RangeBandText(nil) == "?", "unknown band text is ?")
    check(F.RANGE_ITEM_8 == 8149 and F.RANGE_ITEM_13 == 17626 and #F.RANGE_ITEMS == 8, "DBM item table: 8149, 17626, 8 items")
    local yds = {}
    for i = 1, #F.RANGE_ITEMS do yds[#yds + 1] = F.RANGE_ITEMS[i].yd end
    check(table.concat(yds, ",") == "8,13,23,28,33,38,48,103", "DBM classic ranges " .. table.concat(yds, ","))
end

-- ---------------------------------------------------------------- nil / unknown
do
    reset_world()
    F.RangeResetRequests()
    W.units.target = { hostile = true, items = {} }
    local band, why = F.RangeBand("target", true)
    check(band == nil and why == "unknown", "nil 8 yd answer: unknown")
    check(#calls.request == 1 and calls.request[1] == 8149, "nil answer requests the item data once")
    F.RangeBand("target", true)
    check(#calls.request == 1, "the item data is requested only once per session")
    W.units.target.items = { [8149] = "secret" }
    local v, tag = F.RangeItemCheck(8149, "target")
    check(v == nil and tag == "secret", "secret item answer is unknown")
    W.units.target.items = { [8149] = "error" }
    v, tag = F.RangeItemCheck(8149, "target")
    check(v == nil and tag == "error", "an item API error is unknown")
    local saved = _G.C_Item
    _G.C_Item = nil
    v, tag = F.RangeItemCheck(8149, "target")
    check(v == nil and tag == "noapi", "no item API: unknown")
    _G.C_Item = saved
    check(F.RangeBand("focus", true) == nil, "missing unit: no band")
end

-- ---------------------------------------------------------------- friendly in combat
do
    reset_world()
    W.lock = true
    W.units.party1 = { hostile = false, items = { [8149] = true } }
    local band, why = F.RangeBand("party1", true)
    check(band == nil and why == "skipped", "friendly unit in combat: skipped")
    check(itemCallsOn("party1") == 0, "friendly unit in combat: no item call")
    local st, how = F.RangeMemberState("party1")
    check(st == nil and how == "skipped", "member in combat with no distance: skipped, got " .. tostring(how))
    check(itemCallsOn("party1") == 0, "member in combat: still no item call")
    W.units.target = { hostile = true, items = { [8149] = true } }
    check(F.RangeBand("target", true) == "in8", "hostile unit in combat: item check allowed")
    for _, h in ipairs({ "secret", "error" }) do
        W.units.boss1 = { hostile = h, items = { [8149] = true } }
        calls.item = {}
        check(F.RangeBand("boss1", true) == nil, "hostility " .. h .. " in combat: skipped")
        check(itemCallsOn("boss1") == 0, "hostility " .. h .. " in combat: no item call")
    end
    W.lockSecret = true
    W.lock = false
    calls.item = {}
    check(F.RangeBand("party1", true) == nil and itemCallsOn("party1") == 0, "secret lockdown counts as combat")
    W.lockSecret = false
    check(F.RangeBand("party1", true) == "in8", "friendly unit out of combat: item check allowed")
end

-- ---------------------------------------------------------------- UnitDistanceSquared
do
    reset_world()
    W.units.party1 = { hostile = false, d2 = 49, checked = true, items = { [8149] = false } }
    local st, how = F.RangeMemberState("party1")
    check(st == "in" and how == "dist", "plain checked 7 yd: in by dist")
    W.units.party1.d2 = 64
    check(F.RangeMemberState("party1") == "in", "exactly 8 yd: in")
    W.units.party1.d2 = 64.5
    check(F.RangeMemberState("party1") == "out", "8.03 yd: out")
    W.units.party1.d2 = "secret"
    st, how = F.RangeMemberState("party1")
    check(st == "out" and how == "item", "secret distance out of combat: falls back to the 8 yd item")
    local d2, tag = F.RangeDistanceSq("party1")
    check(d2 == nil and tag == "secret", "secret distance is never used")
    W.lock = true
    st, how = F.RangeMemberState("party1")
    check(st == nil, "secret distance in combat: unknown")
    W.lock = false
    W.units.party1.d2 = 4
    W.units.party1.checked = false
    st, how = F.RangeMemberState("party1")
    check(how == "item", "unchecked distance (restricted map) is not used")
    W.units.party1.d2 = "error"
    check(F.RangeDistanceSq("party1") == nil, "distance error is unknown")
    W.units.party1.d2 = 0
    W.units.party1.checked = true
    W.units.party1.items = {}
    check(F.RangeMemberState("party1") == "in", "plain 0 checked distance: in")
end

-- ---------------------------------------------------------------- reading, count, marks
do
    reset_world()
    W.group, W.raid = 4, true
    W.units.raid1 = { hostile = false, d2 = 9, checked = true, same = "player" }
    W.units.raid2 = { hostile = false, d2 = 25, checked = true }
    W.units.raid3 = { hostile = false, d2 = 400, checked = true }
    W.units.raid4 = { hostile = false, checked = false, items = {} }
    local units = F.RangeGroupUnits()
    check(#units == 3, "raid units skip the player, got " .. #units)
    -- UnitIsUnit secret on a restricted map: the raid index from UnitInRaid still skips the player.
    local keepUIU = _G.UnitIsUnit
    _G.UnitIsUnit = function() return Secret() end
    _G.UnitInRaid = function(u) if u == "player" then return 1 end return nil end
    units = F.RangeGroupUnits()
    check(#units == 3 and units[1] == "raid2", "UnitInRaid index skips the player when UnitIsUnit is secret")
    _G.UnitInRaid = function() return Secret() end
    _G.UnitIsUnit = keepUIU
    units = F.RangeGroupUnits()
    check(#units == 3, "secret UnitInRaid: UnitIsUnit fallback skips the player")
    _G.UnitInRaid = nil
    F.db.range = { players = true, marks = true }
    local reading = F.RangeRead()
    check(reading.players.near == 1 and reading.players.known == 2 and reading.players.unknown == 1, "count: 1 near, 2 known, 1 unknown")
    local _, _, ptxt = F.RangeTexts(reading)
    check(ptxt == "Players within 8: 1 (1 ?)", "players line: " .. tostring(ptxt))
    local b2, b3 = { _unit = "raid2", rangeMark = widget("Texture") }, { _unit = "raid3", rangeMark = widget("Texture") }
    F.buttons = { b2, b3 }
    F.RangeTick()
    check(b2.rangeMark:IsShown() and not b3.rangeMark:IsShown(), "marks: only the player within 8 is marked")
    F.db.range.marks = false
    F.RangeTick()
    check(not b2.rangeMark:IsShown(), "marks off: marks hidden")
    W.groupSecret = true
    check(#F.RangeGroupUnits() == 0, "secret group size: no units")
    W.groupSecret = false
    W.group, W.raid = 3, false
    W.units.party1, W.units.party2 = { checked = false }, { checked = false }
    check(#F.RangeGroupUnits() == 2, "party: party1-party2")
    F.buttons = {}
end

-- ---------------------------------------------------------------- boss units and warn
do
    reset_world()
    F.db.range = { boss = true, bands = true, warn = "inside", sound = true }
    W.units.boss1 = { hostile = true, items = { [8149] = true } }
    W.units.target = { hostile = true, items = { [8149] = false, [17626] = false }, same = "boss1" }
    local list = F.RangeBossUnits()
    check(#list == 1 and list[1].unit == "boss1", "target that is boss1 is not listed twice")
    W.units.target.same = nil
    list = F.RangeBossUnits()
    check(#list == 2 and list[2].unit == "target", "boss1 first, then the target")
    W.units.target.hostile = false
    check(#F.RangeBossUnits() == 1, "a friendly target is not a boss unit")
    W.units.target.hostile = true
    local reading = F.RangeRead()
    local main, detail, _, warn = F.RangeTexts(reading)
    check(main == "Boss 1: inside 8 (0-8)", "main line: " .. main)
    check(detail == "Target 13+", "detail line: " .. detail)
    check(warn == true, "warn inside: warning while inside")
    check(F.RangeWarn("outside", "in8") == false and F.RangeWarn("outside", "8to13") == true, "warn outside")
    check(F.RangeWarn("outside", nil) == false and F.RangeWarn("inside", nil) == false, "unknown never warns")
    check(F.RangeWarn("show", "in8") == false, "just show never warns")
    W.units.boss1.items = {}
    main = F.RangeTexts(F.RangeRead())
    check(main == "Boss 1: ?", "unknown boss band shows ?: " .. main)
    -- sound once per warning start
    W.units.boss1.items = { [8149] = true }
    F.RangeTick(); F.RangeTick()
    check(calls.sound == 1, "sound plays once when the warning starts, got " .. calls.sound)
    W.units.boss1.items = { [8149] = false, [17626] = true }
    F.RangeTick()
    W.units.boss1.items = { [8149] = true }
    F.RangeTick()
    check(calls.sound == 1, "S3: a new warning start within 3 s of the last sound is silent, got " .. calls.sound)
    _G.__time = 1004
    W.units.boss1.items = { [8149] = false, [17626] = true }
    F.RangeTick()
    W.units.boss1.items = { [8149] = true }
    F.RangeTick()
    check(calls.sound == 2, "sound again on a warning start 3 s or more after the last sound, got " .. calls.sound)
    _G.__time = nil
    F.db.range.sound = false
    W.units.boss1.items = { [8149] = false }
    F.RangeTick()
    W.units.boss1.items = { [8149] = true }
    F.RangeTick()
    check(calls.sound == 2, "sound off: no sound")
end

-- ---------------------------------------------------------------- throttle and on/off
do
    reset_world()
    F.db.range = nil
    local slash = _G.SlashCmdList.FOREVERRAIDFRAMES
    check(type(slash) == "function", "slash handler registered")
    W.units.target = { hostile = true, items = { [8149] = true } }
    slash("range boss on")
    check(F.RangeDB().boss == true, "/frf range boss on")
    local ev = _G.ForeverRaidFramesRangeEvents
    check(ev ~= nil and ev._events.PLAYER_TARGET_CHANGED == true, "on: target event registered")
    check(ev._scripts.OnUpdate ~= nil, "on with a hostile target: OnUpdate runs")
    local before = F.rangeTicks or 0
    check(F.RangeOnUpdate(nil, 0.2) == false and F.RangeOnUpdate(nil, 0.2) == false, "no reading before 0.5 s")
    check(F.RangeOnUpdate(nil, 0.2) == true, "a reading after 0.6 s")
    check((F.rangeTicks or 0) == before + 1, "one reading per throttle window")
    check(F.RangeOnUpdate(nil, 0.1) == false, "throttle restarts after a reading")
    check(F.RangeOnUpdate(nil, nil) == false, "nil dt does not error")
    W.units.target = nil
    ev._scripts.OnEvent(ev, "PLAYER_TARGET_CHANGED")
    check(ev._scripts.OnUpdate == nil, "no target: OnUpdate stops")
    check(not _G.ForeverRaidFramesRangeIndicator:IsShown(), "no target: indicator hidden")
    W.units.target = { hostile = true, items = { [8149] = true } }
    ev._scripts.OnEvent(ev, "PLAYER_TARGET_CHANGED")
    check(ev._scripts.OnUpdate ~= nil and _G.ForeverRaidFramesRangeIndicator:IsShown(), "target again: running and shown")
    slash("range unlock")
    check(F.RangeDB().locked == false and _G.ForeverRaidFramesRangeIndicator._mouse == true, "unlock: indicator takes the mouse")
    slash("range lock")
    check(F.RangeDB().locked == true and _G.ForeverRaidFramesRangeIndicator._mouse == false, "lock: click-through")
    slash("range warn outside")
    check(F.RangeDB().warn == "outside", "/frf range warn outside")
    slash("range bands on"); slash("range sound on"); slash("range players on"); slash("range marks on")
    local r = F.RangeDB()
    check(r.bands and r.sound and r.players and r.marks, "bands, sound, players, marks on by slash")
    slash("range boss off"); slash("range players off")
    check(next(ev._events) == nil, "both off: no events registered")
    check(ev._scripts.OnUpdate == nil, "both off: no OnUpdate")
    check(not _G.ForeverRaidFramesRangeIndicator:IsShown(), "both off: indicator hidden")
    printed = {}
    slash("range nonsense")
    check(printed[1] and printed[1]:find("/frf range", 1, true) ~= nil, "unknown range command prints the usage")
    slash("range options")
    check(_G.ForeverRaidFramesRangePanel and _G.ForeverRaidFramesRangePanel:IsShown(), "/frf range options opens the window")
    _G.ForeverRaidFramesRangeBoss._scripts.OnClick()
    check(F.RangeDB().boss == true, "window: Boss check turns it on")
    _G.ForeverRaidFramesRangeBoss._scripts.OnClick()
    check(F.RangeDB().boss == false, "window: Boss check turns it off")
    _G.ForeverRaidFramesRangeWarnInside._scripts.OnClick()
    check(F.RangeDB().warn == "inside", "window: Inside 8 chip")
    _G.ForeverRaidFramesRangePanelClose._scripts.OnClick()
    check(not _G.ForeverRaidFramesRangePanel:IsShown(), "window: X closes it")
    local inSpecial = false
    for _, n in ipairs(_G.UISpecialFrames) do if n == "ForeverRaidFramesRangePanel" then inSpecial = true end end
    check(inSpecial, "window closes on Escape (UISpecialFrames)")
end

-- ---------------------------------------------------------------- /frf range never errors
do
    local slash = _G.SlashCmdList.FOREVERRAIDFRAMES
    local function diag(label)
        printed = {}
        local ok, err = pcall(slash, "range")
        check(ok, label .. ": /frf range raised " .. tostring(err))
        check(#printed >= 2, label .. ": printed " .. #printed .. " lines")
        check(calls.interact == 0, label .. ": CheckInteractDistance never called")
        return table.concat(printed, "\n")
    end
    reset_world()
    local out = diag("nothing to read")
    check(out:find("No target, boss or group member", 1, true) ~= nil, "nothing to read: says so")
    check(out:find("Map restricted: no", 1, true) ~= nil, "UnitPosition answered: not restricted")
    -- every API missing
    local keep = {}
    for _, n in ipairs({ "UnitExists", "UnitCanAttack", "UnitDistanceSquared", "UnitInRange", "UnitPosition",
        "GetNumGroupMembers", "IsInRaid", "UnitIsUnit", "InCombatLockdown", "C_Item" }) do
        keep[n] = _G[n]
        _G[n] = nil
    end
    out = diag("every API missing")
    check(out:find("Item API: none", 1, true) ~= nil, "every API missing: item API none")
    for n, v in pairs(keep) do _G[n] = v end
    -- every API errors
    reset_world()
    W.pos = "secret"
    W.group, W.raid = 3, false
    W.units.target = { hostile = true, items = { [8149] = "error" }, d2 = "error", uir = "error" }
    W.units.boss1 = { hostile = "error", items = {}, d2 = "secret", uir = "secret" }
    W.units.party1 = { hostile = false, d2 = "secret", uir = "secret", items = { [8149] = "secret" } }
    W.units.party2 = { hostile = false, d2 = 16, checked = true, uir = "secret" }
    out = diag("errors and secrets")
    check(out:find("Map restricted: unknown (UnitPosition secret)", 1, true) ~= nil, "secret UnitPosition reported")
    check(out:find("UnitInRange secret", 1, true) ~= nil, "UnitInRange shown as secret")
    check(out:find("UnitInRange error", 1, true) ~= nil, "UnitInRange error shown")
    check(out:find("8=error", 1, true) ~= nil, "item error shown")
    check(out:find("within 8: in by dist", 1, true) ~= nil, "plain distance shown for party2")
    -- in combat, restricted map, friendly members: no friendly item calls
    reset_world()
    W.lock, W.pos = true, nil
    W.group, W.raid = 7, true
    W.units.target = { hostile = true, items = { [8149] = false, [17626] = true }, uir = "secret" }
    for i = 1, 6 do W.units["raid" .. i] = { hostile = false, checked = false, uir = "secret", items = { [8149] = true } } end
    out = diag("in combat")
    check(out:find("In combat: yes", 1, true) ~= nil, "in combat reported")
    check(out:find("Map restricted: yes (UnitPosition nil)", 1, true) ~= nil, "restricted map reported")
    check(out:find("items skipped (friendly unit in combat)", 1, true) ~= nil, "friendly items skipped in combat")
    check(out:find("band 8-13", 1, true) ~= nil, "hostile target band in combat")
    for i = 1, 6 do check(itemCallsOn("raid" .. i) == 0, "in combat: no item call on raid" .. i) end
    local members = 0
    for line in out:gmatch("[^\n]+") do if line:find("^raid%d") then members = members + 1 end end
    check(members == F.RANGE_DIAG_MEMBERS, "at most 5 group members listed, got " .. members)
    -- out of combat, all 8 items are read for the target
    reset_world()
    W.units.target = { hostile = true, items = { [8149] = false, [17626] = false, [17757] = true } }
    out = diag("out of combat")
    check(out:find("8=out 13=out 23=in", 1, true) ~= nil, "item readings listed: " .. out)
    check(itemCallsOn("target") >= 8, "every item read for the target")
end

-- ---------------------------------------------------------------- layout
do
    local list, w, h = L.RangeRectList()
    local issues = L.RectIssues(list, w, h)
    check(#issues == 0, "Range checks window rects: " .. table.concat(issues, "; "))
    local s = L.SettingsRects()
    local slist = {}
    for k, v in pairs(s) do
        if type(v) == "table" and k ~= "window" and k ~= "titleBar" and k ~= "title" and k ~= "slash" and k ~= "close" then
            slist[#slist + 1] = v
        end
    end
    local si = L.RectIssues(slist, s.window.w, s.window.h)
    check(#si == 0, "options window rects with the Range checks chip: " .. table.concat(si, "; "))
    check(L.SlashWindowRects(#L.COMMANDS).window.h < 600, "Slash commands window under 600 px: " .. L.SlashWindowRects(#L.COMMANDS).window.h)
    check(L.CMD_ROW_H - 14 >= 4, "slash row gap at least 4 px")
    local found = 0
    for _, c in ipairs(L.COMMANDS) do if c[1]:find("^/frf range") then found = found + 1 end end
    check(found == 2, "two /frf range rows in the command list")
    check(L.RangeRects().marks.label == "Mark players within 8 (needs the player count)", "N5: marks label says it needs the player count")
end

-- ---------------------------------------------------------------- static
do
    local f = io.open(ADDON .. "/Range.lua", "r")
    local src = f:read("*a")
    f:close()
    local code = src:gsub("%-%-[^\n]*", "")
    check(not code:find("CheckInteractDistance", 1, true), "Range.lua never calls CheckInteractDistance")
    check(not code:find("GameTooltip", 1, true), "no GameTooltip")
    check(not code:find("SetAttribute", 1, true), "no secure attributes")
    local toc = io.open(ADDON .. "/ForeverRaidFrames.toc"):read("*a")
    check(toc:find("BossAlert.lua\nRange.lua\nSettings.lua", 1, true) ~= nil, "TOC loads Range.lua after BossAlert, before Settings")
    check(toc:find("## Version: 0.6.15", 1, true) ~= nil, "TOC version 0.6.15")
end



-- ---------------------------------------------------------------- R1 fixes: S1, S2, S4
do
    reset_world()
    _G.UnitIsDeadOrGhost = function(u) local x = W.units[u]; if x and x.dead == "secret" then return Secret() end return x ~= nil and x.dead == true end
    _G.UnitIsConnected = function(u) local x = W.units[u]; if x and x.conn == "secret" then return Secret() end return not (x and x.conn == false) end
    W.group, W.raid = 6, true
    W.units.raid1 = { hostile = false, d2 = 9, checked = true, same = "player" }
    W.units.raid2 = { hostile = false, d2 = 25, checked = true } -- near, alive
    W.units.raid3 = { hostile = false, d2 = 16, checked = true, dead = true } -- dead body near
    W.units.raid4 = { hostile = false, d2 = 16, checked = true, conn = false } -- disconnected near
    W.units.raid5 = { hostile = false, checked = false, items = {}, conn = false } -- disconnected, unknown
    W.units.raid6 = { hostile = false, d2 = 400, checked = true, dead = "secret" } -- secret dead: kept
    _G.UnitInRaid = function(u) if u == "player" then return 1 end return nil end
    F.db.range = { players = true }
    local rd = F.RangeRead()
    check(rd.players.near == 1, "S2: dead body and disconnected member not counted near, got " .. rd.players.near)
    check(rd.players.unknown == 0, "S2: disconnected unknown member not counted unknown, got " .. rd.players.unknown)
    check(rd.players.known == 2, "S2: alive raid2 and secret-dead raid6 known, got " .. rd.players.known)
    check(rd.players.leftOut == 3, "S2: three left out, got " .. tostring(rd.players.leftOut))
    local _, _, pt = F.RangeTexts(rd)
    check(pt == "Players within 8: 1", "S2 line: " .. tostring(pt))
    check(type(F.RangeMemberLeftOut) == "function" and F.RangeMemberLeftOut("raid3") == true and F.RangeMemberLeftOut("raid2") == false, "S2: RangeMemberLeftOut")
    -- S1
    for i = 2, 6 do W.units["raid" .. i] = { hostile = false, checked = false, items = {} } end
    rd = F.RangeRead()
    _, _, pt = F.RangeTexts(rd)
    check(pt == "Players within 8: ?", "S1: out of combat unknown stays '?', got " .. tostring(pt))
    W.lock = true
    rd = F.RangeRead()
    check(rd.players.known == 0 and rd.players.unknown == 5, "S1 setup: all unknown in combat")
    _, _, pt = F.RangeTexts(rd)
    check(pt == "Players within 8: ? (in combat)", "S1: in combat unknown says why, got " .. tostring(pt))
    W.lock = false
    -- all left out: no line
    for i = 2, 6 do W.units["raid" .. i].dead = true end
    rd = F.RangeRead()
    _, _, pt = F.RangeTexts(rd)
    check(pt == "", "S2: group of only dead members shows no player line, got " .. tostring(pt))
    _G.UnitIsDeadOrGhost, _G.UnitIsConnected, _G.UnitInRaid = nil, nil, nil
    F.db.range = nil
end

-- S4
do
    reset_world()
    W.units.boss1 = { hostile = true, items = { [8149] = true } }
    W.units.boss2 = { hostile = true, items = { [8149] = false, [17626] = false } }
    W.units.target = { hostile = true, items = { [8149] = false, [17626] = false }, same = "boss2" }
    local list = F.RangeBossUnits()
    check(#list == 2 and list[1].unit == "boss2" and list[2].unit == "boss1", "S4: target boss2 comes first, got " .. tostring(list[1] and list[1].unit))
    F.db.range = { boss = true, bands = true, warn = "outside" }
    local main, detail, _, warn = F.RangeTexts(F.RangeRead())
    check(main == "Boss 2: outside 8 (13+)", "S4: main line follows the targeted boss: " .. main)
    check(detail == "Boss 1 0-8", "S4: boss1 on the second line: " .. detail)
    check(warn == true, "S4: warning follows the targeted boss")
    W.units.target.same = "boss1"
    list = F.RangeBossUnits()
    check(list[1].unit == "boss1" and list[2].unit == "boss2", "S4: target boss1 stays first")
    W.units.target.same = nil
    list = F.RangeBossUnits()
    check(#list == 3 and list[1].unit == "boss1" and list[3].unit == "target", "S4: a hostile target that is no boss unit stays last")
    -- boss nameplate that is the target goes first
    local keepPlates = F.BossPlateUnits
    F.BossPlateUnits = function() return { "nameplate3" } end
    W.units.boss1, W.units.boss2 = nil, nil
    W.units.nameplate3 = { hostile = true, items = { [8149] = true }, same = "target" }
    W.units.target.same = "nameplate3"
    list = F.RangeBossUnits()
    check(#list == 1 and list[1].unit == "target", "S4: targeted boss nameplate listed once (as your target), got " .. #list .. " " .. tostring(list[1] and list[1].unit))
    W.units.boss1 = { hostile = true, items = { [8149] = true } }
    list = F.RangeBossUnits()
    check(#list == 2 and list[1].unit == "boss1", "S4: a targeted non-boss-like target folded with its plate stays after boss1")
    _G.UnitClassification = function(u) return (u == "target") and "worldboss" or "normal" end
    list = F.RangeBossUnits()
    check(#list == 2 and list[1].unit == "target" and list[2].unit == "boss1", "S4: targeted world boss (folded with its plate) comes before boss1, got " .. tostring(list[1] and list[1].unit))
    _G.UnitClassification = nil
    local keepUIU = _G.UnitIsUnit
    _G.UnitIsUnit = function() return Secret() end
    local okS, l2 = pcall(F.RangeBossUnits)
    check(okS and l2[1].unit == "boss1", "S4: secret UnitIsUnit moves nothing and does not error")
    _G.UnitIsUnit = keepUIU
    F.BossPlateUnits = keepPlates
    F.db.range = nil
end

-- Claude R2 S1 / M1
do
    reset_world()
    local keepPlates = F.BossPlateUnits
    F.BossPlateUnits = function() return { "nameplate3" } end
    W.units.nameplate3 = { hostile = true, items = { [8149] = true } }
    local list = F.RangeBossUnits()
    check(#list == 1 and list[1].label == "Boss plate", "R2 S1: plate label is 'Boss plate', got " .. tostring(list[1] and list[1].label))
    W.units.target = { hostile = true, items = { [8149] = false } }
    list = F.RangeBossUnits()
    check(#list == 2 and list[1].unit == "nameplate3" and list[2].unit == "target", "R2 M1: a trash target comes after the boss plate, got " .. tostring(list[1] and list[1].unit))
    -- the trash target's own plate is never listed twice
    W.units.nameplate3.same = "target"
    W.units.target.same = "nameplate3"
    list = F.RangeBossUnits()
    check(#list == 1 and list[1].unit == "target", "R2 M1: a targeted trash unit and its own (boss-like) plate list once, got " .. #list)
    W.units.nameplate3.same, W.units.target.same = nil, nil
    _G.UnitClassification = function(u) return (u == "target") and "worldboss" or "normal" end
    list = F.RangeBossUnits()
    check(#list == 2 and list[1].unit == "target", "R2 M1: a boss-like target still goes before the plates, got " .. tostring(list[1] and list[1].unit))
    _G.UnitClassification = nil
    F.BossPlateUnits = keepPlates
end

-- N4, M1 and N3 run in fresh processes (the indicator is created once per process).
do
    local stub = [==[
local created = {}
local function widget(kind)
    local w = { _scripts = {}, _events = {}, _shown = false, _text = "" }
    setmetatable(w, { __index = function(_, key)
        if type(key) ~= "string" or not key:match("^[A-Z]") then return nil end
        return function(self, a, b)
            if key == "SetScript" then self._scripts[a] = b
            elseif key == "Show" then self._shown = true
            elseif key == "Hide" then self._shown = false
            elseif key == "IsShown" then return self._shown
            elseif key == "SetText" then self._text = a
            elseif key == "GetText" then return self._text
            elseif key == "EnableMouse" then self._mouse = a
            elseif key == "CreateTexture" or key == "CreateFontString" then return widget(key)
            elseif key == "RegisterEvent" then self._events[a] = true
            elseif key == "UnregisterEvent" then self._events[a] = nil
            elseif key == "UnregisterAllEvents" then self._events = {}
            elseif key == "GetFrameLevel" then return 1
            end
        end
    end })
    return w
end
function CreateFrame(kind, name) local f = widget(kind); if name then _G[name] = f; created[name] = (created[name] or 0) + 1 end; return f end
UIParent = CreateFrame("Frame", "UIParent")
UISpecialFrames = {}
SlashCmdList = {}
function print() end
function UnitClass() return "Paladin", "PALADIN" end
function IsInGroup() return false end
TIME = 1000
function GetTime() return TIME end
function time() return 1000 end
C_Spell = { GetSpellCooldown = function() return nil end, GetSpellInfo = function() return nil end }
C_SpellBook = { IsSpellKnown = function() return false end }
function InCombatLockdown() return false end
UNITS = {}
function UnitExists(u) return UNITS[u] == true end
function UnitCanAttack(a, u) return UNITS[u] == true end
function UnitIsUnit() return false end
function GetNumGroupMembers() return 0 end
function IsInRaid() return false end
C_Item = { IsItemInRange = function() return true end, RequestLoadItemDataByID = function() end }
]==]
    -- R6 N2: use lua5.1, else lua when "lua -v" reports 5.1; if neither
    -- exists, the child checks are skipped with a message, not failed.
    LUA51 = nil
    local function version_has_51(cmd)
        local p = io.popen(cmd .. " -v 2>&1")
        if not p then return false end
        local v = p:read("*l") or ""
        p:close()
        return v:find("Lua 5.1", 1, true) ~= nil
    end
    if version_has_51("lua5.1") then
        LUA51 = "lua5.1"
    elseif version_has_51("lua") then
        LUA51 = "lua"
    end
    skippedChildren = 0
    local function childcheck(result, msg)
        if result == nil and not LUA51 then
            return -- R6 N2: skipped, reported once at the end
        end
        check(result, msg)
    end
    local function child(body)
        if not LUA51 then
            skippedChildren = skippedChildren + 1
            return nil
        end
        local tmp = os.tmpname()
        local f = io.open(tmp, "w")
        f:write(stub)
        f:write("local ADDON = " .. string.format("%q", ADDON) .. "\n")
        f:write([[
for _, n in ipairs({ "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua", "Frames.lua", "SpellBar.lua", "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua", "Range.lua", "Settings.lua" }) do
    assert(loadfile(ADDON .. "/" .. n))()
end
local F = ForeverRaidFrames
F.InitDB()
local fails = 0
local function ck(c, m) if not c then fails = fails + 1; io.stderr:write("FAIL (child): " .. m .. "\n") end end
]])
        f:write(body)
        f:write("\nif fails > 0 then os.exit(1) end\n")
        f:close()
        local ok = os.execute(LUA51 .. " " .. tmp)
        os.remove(tmp)
        return ok == true or ok == 0
    end
    childcheck(child([[
F.db.range = { boss = false, players = false, locked = true }
SlashCmdList.FOREVERRAIDFRAMES("range unlock")
ck(F.RangeDB().locked == false, "N4: unlock saved")
ck(created.ForeverRaidFramesRangeIndicator == nil, "N4: unlock while both off creates no indicator")
F.RangeSet("locked", true)
F.RangeSet("locked", false)
ck(created.ForeverRaidFramesRangeIndicator == nil, "N4: window Unlock while both off creates no indicator")
UNITS.target = true
SlashCmdList.FOREVERRAIDFRAMES("range boss on")
local ind = ForeverRaidFramesRangeIndicator
ck(ind ~= nil and ind._mouse == true, "M1: first check turned on while unlocked: mouse on")
]]), "N4/M1 child process passed")
    childcheck(child([[
F.db.range = { boss = true, locked = false }
UNITS.target = true
F.RangeStart()
local ind = ForeverRaidFramesRangeIndicator
ck(ind ~= nil and ind._mouse == true, "M1: unlocked after login takes the mouse, got " .. tostring(ind and ind._mouse))
]]), "M1 child process passed")
    childcheck(child([[
F.db.range = { boss = true, locked = true }
UNITS.target = true
F.RangeStart()
local ev = ForeverRaidFramesRangeEvents
local t0 = F.rangeTicks or 0
ck(t0 == 1, "N3 setup: login read once, got " .. t0)
for i = 1, 5 do ev._scripts.OnEvent(ev, "GROUP_ROSTER_UPDATE") end
ck((F.rangeTicks or 0) - t0 == 0, "N3: 5 events in the same 0.1 s as the last reading do not read again, got " .. ((F.rangeTicks or 0) - t0))
TIME = 1000.05
ev._scripts.OnEvent(ev, "GROUP_ROSTER_UPDATE")
ck((F.rangeTicks or 0) - t0 == 0, "N3: an event 0.05 s later does not read, got " .. ((F.rangeTicks or 0) - t0))
TIME = 1000.2
ev._scripts.OnEvent(ev, "GROUP_ROSTER_UPDATE")
ck((F.rangeTicks or 0) - t0 == 1, "N3: an event 0.2 s later reads, got " .. ((F.rangeTicks or 0) - t0))
UNITS.target = nil
TIME = 1000.21
ev._scripts.OnEvent(ev, "PLAYER_TARGET_CHANGED")
ck(ev._scripts.OnUpdate == nil, "N3: target gone stops the ticker even inside the gap")
UNITS.target = true
TIME = 1000.22
ev._scripts.OnEvent(ev, "PLAYER_TARGET_CHANGED")
ck(ev._scripts.OnUpdate ~= nil and (F.rangeTicks or 0) - t0 == 2, "N3: restarting the ticker reads at once, got " .. ((F.rangeTicks or 0) - t0))
]]), "N3 child process passed")
    childcheck(child([[
F.db.range = { players = true, locked = true }
F.RangeStart()
local ev = ForeverRaidFramesRangeEvents
ck(ev._events.UNIT_HEALTH == true and ev._events.UNIT_CONNECTION == true, "R2 N3: member events registered while the player count is on")
F.db.range.players = false
F.db.range.boss = true
F.RangeApply()
ck(ev._events.UNIT_HEALTH == nil and ev._events.UNIT_CONNECTION == nil, "R2 N3: member events dropped when the player count is off")
]]), "R2 N3 events child process passed")
    childcheck(child([[
F.db.range = { players = true, locked = true }
function GetNumGroupMembers() return 2 end
UNITS.party1 = true
local dead = true
function UnitIsDeadOrGhost(u) return u == "party1" and dead end
F.RangeStart()
local ev = ForeverRaidFramesRangeEvents
ck(ev._scripts.OnUpdate == nil, "R2 N3 setup: the only other member dead, locked: ticker stopped")
dead = false
TIME = 2001
ev._scripts.OnEvent(ev, "UNIT_HEALTH", "party1")
ck(ev._scripts.OnUpdate ~= nil, "R2 N3: a member resurrected (UNIT_HEALTH) restarts the ticker")
dead = true
TIME = 2002
ev._scripts.OnEvent(ev, "UNIT_HEALTH", "party1")
-- Claude R3 M1: a member event while the ticker runs reads nothing; the
-- next ticker tick sees the death and stops it.
ck(ev._scripts.OnUpdate ~= nil, "R3 M1: UNIT_HEALTH while running does not read")
if ev._scripts.OnUpdate then ev._scripts.OnUpdate(ev, 0.5) end
ck(ev._scripts.OnUpdate == nil, "R2 N3: dead again stops it on the next tick")
dead = false
TIME = 2003
ev._scripts.OnEvent(ev, "UNIT_CONNECTION", "party1")
ck(ev._scripts.OnUpdate ~= nil, "R2 N3: a member back online (UNIT_CONNECTION) restarts the ticker")
]]), "R2 N3 restart child process passed")
    childcheck(child([[
F.db.range = { players = true, locked = true }
function GetNumGroupMembers() return 2 end
UNITS.party1 = true
F.RangeStart()
local ev = ForeverRaidFramesRangeEvents
ck(ev._scripts.OnUpdate ~= nil and F.rangeRunning == true, "R3 M1 setup: ticker running")
TIME = 3000
local t0 = F.rangeTicks or 0
for i = 1, 60 do
    TIME = 3000 + i / 60
    ev._scripts.OnEvent(ev, "UNIT_HEALTH", (i % 2 == 0) and "raid7" or "nameplate3")
end
ck((F.rangeTicks or 0) - t0 == 0, "R3 M1: 60 UNIT_HEALTH events over 1 s with the ticker running add 0 readings, got " .. ((F.rangeTicks or 0) - t0))
]]), "R3 M1 stream child process passed")
    childcheck(child([[
F.db.range = { players = true, locked = true }
function GetNumGroupMembers() return 2 end
UNITS.party1 = true
local dead = true
function UnitIsDeadOrGhost(u) return u == "party1" and dead end
F.RangeStart()
local ev = ForeverRaidFramesRangeEvents
ck(ev._scripts.OnUpdate == nil, "R3 M1 setup: only other member dead, ticker stopped")
dead = false
TIME = 4000
ev._scripts.OnEvent(ev, "UNIT_HEALTH", "nameplate2")
ck(ev._scripts.OnUpdate == nil, "R3 M1: a nameplate UNIT_HEALTH does not restart the stopped ticker")
TIME = 4001
local okS = pcall(function() ev._scripts.OnEvent(ev, "UNIT_HEALTH", nil) end)
ck(okS and ev._scripts.OnUpdate == nil, "R3 M1: a nil unit token is ignored without error")
TIME = 4002
ev._scripts.OnEvent(ev, "UNIT_HEALTH", "party1")
ck(ev._scripts.OnUpdate ~= nil, "R3 M1: a stopped ticker still restarts on UNIT_HEALTH after the dead member is rezzed")
]]), "R3 M1 restart child process passed")
    childcheck(child([[
F.db.range = { players = true, locked = true }
function GetNumGroupMembers() return 2 end
UNITS.party1 = true
local dead = true
function UnitIsDeadOrGhost(u) return u == "party1" and dead end
F.RangeStart()
local ev = ForeverRaidFramesRangeEvents
ck(ev._scripts.OnUpdate == nil, "R4 setup: only other member dead, ticker stopped")
dead = false
local n = 0
for _, u in ipairs({ "player", "partypet1", "raidpet7", "raid", "party", "raid7target" }) do
    n = n + 1
    TIME = 5000 + n
    ev._scripts.OnEvent(ev, "UNIT_HEALTH", u)
    ck(ev._scripts.OnUpdate == nil, "R4 S1/N2: UNIT_HEALTH for " .. u .. " does not restart the ticker")
    -- Claude R5 N1: stop the readings again, so each token is tested on its
    -- own stopped ticker and one bad token cannot fail the later ones.
    dead = true
    if ev._scripts.OnUpdate then ev._scripts.OnUpdate(ev, 0.5) end
    ck(ev._scripts.OnUpdate == nil, "R5 N1: readings stopped again after " .. u)
    dead = false
end
-- R4 S2: a secret unit token (issecretvalue true) is dropped
issecretvalue = function(v) return v == "raid7" end
TIME = 5100
local okS = pcall(function() ev._scripts.OnEvent(ev, "UNIT_HEALTH", "raid7") end)
ck(okS and ev._scripts.OnUpdate == nil, "R4 S2: a secret unit token (issecretvalue) is ignored")
issecretvalue = nil
TIME = 5101
ev._scripts.OnEvent(ev, "UNIT_CONNECTION", "raid7")
ck(ev._scripts.OnUpdate ~= nil, "R4 N2: a real raidN member token still restarts the ticker")
]]), "R4 member filter child process passed")
end
if not LUA51 then
    io.stdout:write("range_0615: skipped " .. skippedChildren .. " child-process checks: no Lua 5.1 command found (tried lua5.1, then lua)\n")
end
io.stdout:write(string.format("range_0615: %d checks, %d failed", checks, fails) .. "\n")
if fails > 0 then os.exit(1) end
