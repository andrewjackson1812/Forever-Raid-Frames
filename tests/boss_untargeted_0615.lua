-- ForeverRaidFrames 0.6.15 untargeted boss alert tests (nameplate fallback). Lua 5.1.
-- Run: lua5.1 tests/boss_untargeted_0615.lua
--
-- Secret stand-ins error on compare, concat, index, length, and tostring.
-- A secret compared to nil does not call __eq in PUC Lua 5.1 (different
-- types), so the display helper checks issecretvalue before any other use.

local ROOT = arg[0]:match("^(.*)/tests/boss_untargeted_0615%.lua$") or "."
local ADDON = ROOT .. "/ForeverRaidFrames"

local fails = 0
local checks = 0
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
    __lt = function() error("secret compare", 2) end,
    __le = function() error("secret compare", 2) end,
    __add = function() error("secret arithmetic", 2) end,
    __sub = function() error("secret arithmetic", 2) end,
    __mul = function() error("secret arithmetic", 2) end,
    __div = function() error("secret arithmetic", 2) end,
    __mod = function() error("secret arithmetic", 2) end,
    __pow = function() error("secret arithmetic", 2) end,
    __unm = function() error("secret arithmetic", 2) end,
    __concat = function() error("secret concat", 2) end,
    __len = function() error("secret len", 2) end,
    __index = function() error("secret index", 2) end,
    __newindex = function() error("secret assign", 2) end,
    __call = function() error("secret call", 2) end,
    __tostring = function() error("secret tostring", 2) end,
}
local function Secret(label)
    local s = setmetatable({}, secret_mt)
    secrets[s] = label or "secret"
    return s
end
local function IsSecret(v)
    return secrets[v] ~= nil
end

local function widget(kind)
    local w = { _kind = kind, _shown = false, _scripts = {}, _events = {} }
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
            elseif key == "IsShown" or key == "IsVisible" then
                return self._shown == true
            elseif key == "SetText" then
                if _G.__settextThrow and IsSecret(a) then
                    error("settext refused")
                end
                self._text = a
            elseif key == "GetText" then
                return self._text
            elseif key == "SetTexture" then
                self._texture = a
            elseif key == "GetTexture" then
                return self._texture
            elseif key == "SetTextColor" or key == "SetStatusBarColor" or key == "SetColorTexture" then
                self._color = { a, b, c, d }
            elseif key == "SetMinMaxValues" then
                self._min, self._max = a, b
            elseif key == "SetValue" then
                self._value = a
            elseif key == "SetSize" then
                self._w, self._h = a, b
            elseif key == "GetWidth" then
                return self._w or 1920
            elseif key == "GetHeight" then
                return self._h or 1080
            elseif key == "GetEffectiveScale" then
                return 1
            elseif key == "CreateTexture" or key == "CreateFontString" then
                return widget(key)
            elseif key == "RegisterEvent" or key == "RegisterUnitEvent" then
                self._events[a] = true
            elseif key == "UnregisterEvent" then
                self._events[a] = nil
            elseif key == "UnregisterAllEvents" then
                self._events = {}
            elseif key == "GetName" then
                return self._name
            elseif key == "EnableMouse" then
                self._mouse = a ~= false
            elseif key == "SetAlpha" then
                self._alpha = a
            end
            return nil
        end
    end
    setmetatable(w, mt)
    return w
end

function _G.CreateFrame(kind, name)
    local f = widget(kind or "Frame")
    f._name = name
    if type(name) == "string" then
        _G[name] = f
    end
    return f
end

_G.UIParent = _G.CreateFrame("Frame", "UIParent")
_G.UIParent._w = 1920
_G.UIParent._h = 1080
_G.UISpecialFrames = {}
function _G.issecretvalue(v)
    return IsSecret(v)
end
function _G.GetTime()
    return _G.__time or 1000
end
function _G.time()
    return 1000
end
function _G.IsInRaid()
    return _G.__raid == true
end
function _G.print()
end
_G.__sounds = 0
function _G.PlaySound()
    _G.__sounds = _G.__sounds + 1
end
_G.__sent = {}
_G.C_ChatInfo = {
    SendChatMessage = function(msg, channel)
        if _G.__sendError then
            error("send failed")
        end
        _G.__sent[#_G.__sent + 1] = { msg = msg, channel = channel }
    end,
    InChatMessagingLockdown = function()
        return _G.__lockdown == true
    end,
    AreOutgoingAddonChatMessagesRestricted = function()
        return _G.__restricted == true
    end,
}


local order = { "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua", "BossAlert.lua", "Range.lua" }
local sources = {}
for i = 1, #order do
    local path = ADDON .. "/" .. order[i]
    sources[order[i]] = path
    local fn, err = loadfile(path)
    if not fn then
        io.stderr:write("LOAD FAIL " .. path .. " " .. tostring(err) .. "\n")
        os.exit(1)
    end
    local ok, runerr = pcall(fn)
    if not ok then
        io.stderr:write("RUN FAIL " .. path .. "\n" .. tostring(runerr) .. "\n")
        os.exit(1)
    end
end

local F = _G.ForeverRaidFrames
local BP = _G.ForeverRaidFrames_BossPlan
check(F and BP, "addon loaded")
local toc = assert(io.open(ADDON .. "/ForeverRaidFrames.toc", "r")):read("*a")
check(toc:find("## Interface: 16001", 1, true) ~= nil, "toc interface is 16001")
check(toc:find("## Version: " .. tostring(F.VERSION), 1, true) ~= nil, "toc version matches F.VERSION " .. tostring(F.VERSION))
check(F.VERSION == "0.6.15", "version stays 0.6.15, got " .. tostring(F.VERSION))

-- ---------------------------------------------------------------- unit model
-- A token maps to a mob id. Level, classification, enemy flag and the cast are
-- per mob id. UnitIsUnit compares mob ids, or answers with a secret.
local mobOf, mobs = {}, {}
local isUnitMode = "plain" -- "plain" | "secret" | "error"
local function mob(id, t)
    mobs[id] = t
end
local function reset_units()
    mobOf, mobs = {}, {}
    isUnitMode = "plain"
    _G.__plates = nil
end
function _G.UnitExists(u)
    return mobOf[u] ~= nil
end
function _G.UnitCanAttack(a, u)
    if a ~= "player" then
        error("UnitCanAttack needs two unit tokens")
    end
    local m = mobs[mobOf[u]]
    if m and m.secretEnemy then
        return Secret("canattack")
    end
    return m ~= nil and m.enemy == true
end
function _G.UnitLevel(u)
    local m = mobs[mobOf[u]]
    if not m then
        return nil
    end
    if m.secretLevel then
        return Secret("level")
    end
    return m.level
end
function _G.UnitClassification(u)
    local m = mobs[mobOf[u]]
    return m and m.class or "normal"
end
function _G.UnitIsUnit(a, b)
    if isUnitMode == "secret" then
        return Secret("isunit")
    elseif isUnitMode == "error" then
        error("UnitIsUnit refused")
    end
    if mobOf[a] == nil or mobOf[b] == nil then
        return false
    end
    return mobOf[a] == mobOf[b]
end
function _G.UnitName(u)
    local m = mobs[mobOf[u]]
    return m and m.name or "Unknown"
end
function _G.UnitCastingInfo(u)
    local m = mobs[mobOf[u]]
    if not m or not m.cast then
        return nil
    end
    local c = m.cast
    if c.secret then
        return Secret("spell"), nil, Secret("icon"), Secret("start"), Secret("end")
    end
    local now = (_G.__time or 0) * 1000
    return c.name, nil, 136197, now, now + 3000
end
function _G.UnitChannelInfo(u)
    return nil
end
function _G.GetCVar(name)
    if name == "nameplateShowEnemies" then
        return _G.__enemyPlates
    end
    if name == "nameplateMaxDistance" then
        return _G.__plateDist
    end
    return nil
end
_G.__enemyPlates = "1"
function _G.GetNumGroupMembers()
    return 0
end
function _G.InCombatLockdown()
    return false
end

-- the fixed raid boss and a trash mob
local function onyxia(cast)
    return { enemy = true, level = -1, class = "worldboss", name = "Onyxia", cast = cast }
end
local function trash(cast)
    return { enemy = true, level = 60, class = "elite", name = "Whelp", cast = cast }
end

-- ---------------------------------------------------------------- helpers
local ev = F.bossEventFrame
local handler = ev:GetScript("OnEvent")
check(type(handler) == "function", "boss event handler installed")
local function fire(event, unit)
    handler(ev, event, unit)
end
local function cast_start(unit)
    fire("UNIT_SPELLCAST_START", unit)
end
local function slot_count()
    local n = 0
    for i = 1, BP.SLOTS do
        if F.bossState.slots[i] then
            n = n + 1
        end
    end
    return n
end
local function slot_units()
    local t = {}
    for i = 1, BP.SLOTS do
        local s = F.bossState.slots[i]
        if s then
            t[#t + 1] = s.unit
        end
    end
    table.sort(t)
    return table.concat(t, ",")
end
local function sent_count()
    return #_G.__sent
end
local function reset_run()
    F.BossHideAll()
    _G.__sent = {}
    _G.__sendError = false
    _G.__lockdown = false
    _G.__restricted = false
    _G.__raid = false
    F.bossState.lastTry = nil
    F.bossState.blocks = 0
    F.bossState.holds = 0
    F.bossState.lastResult = "none"
    F.bossState.fired = { boss = 0, nameplate = 0, target = 0, focus = 0 }
    F.bossState.lastFire = nil
    F.bossState.plateAdds = 0
    F.bossState.plateRemoves = 0
    _G.__time = (_G.__time or 1000) + 100
end
local function events_empty(frame)
    return next(frame._events) == nil
end
local function saved_secret(value, path, seen)
    if IsSecret(value) then
        check(false, "secret stored at " .. path)
        return true
    end
    if type(value) ~= "table" then
        return false
    end
    if seen[value] then
        return false
    end
    seen[value] = true
    local hit = false
    for k, v in pairs(value) do
        if IsSecret(k) then
            check(false, "secret key at " .. path)
            hit = true
        end
        if saved_secret(v, path .. "." .. (IsSecret(k) and "?" or tostring(k)), seen) then
            hit = true
        end
    end
    return hit
end
local function assert_clean(label)
    local seen = {}
    local hit = saved_secret(F.bossState.slots, label .. ".slots", seen)
    hit = saved_secret(F.bossState.lastFire, label .. ".lastFire", seen) or hit
    hit = saved_secret(F.bossState.fired, label .. ".fired", seen) or hit
    hit = saved_secret(F.db, label .. ".db", seen) or hit
    if not hit then
        check(true, label .. " stored no secret")
    end
end

F.InitDB()
check(F.db.version == 9, "saved data version stays 9")

-- ---------------------------------------------------------------- defaults
check(BP.Defaults().nameplates == true, "nameplates default on")
check(BP.NormalizeDB({}).nameplates == true, "a 0.6.14 save (no key) gets the nameplate fallback")
check(BP.NormalizeDB({ nameplates = false }).nameplates == false, "explicit off is kept")
check(BP.NormalizeDB({ nameplates = true }).nameplates == true, "explicit on is kept")
check(F.db.bossAlert.nameplates == true, "fresh db has nameplates on")
check(BP.IsNameplateUnit("nameplate1") and BP.IsNameplateUnit("nameplate40"), "nameplateN tokens")
check(not BP.IsNameplateUnit("boss1") and not BP.IsNameplateUnit("nameplate") and not BP.IsNameplateUnit("target")
    and not BP.IsNameplateUnit("nameplate1target") and not BP.IsNameplateUnit(nil) and not BP.IsNameplateUnit(5),
    "other tokens are not nameplates")
check(BP.IsBossUnit("nameplate1") == false, "a nameplate is not a bossN token")
check(#BP.NAMEPLATE_EVENTS == 2 and BP.NAMEPLATE_EVENTS[1] == "NAME_PLATE_UNIT_ADDED"
    and BP.NAMEPLATE_EVENTS[2] == "NAME_PLATE_UNIT_REMOVED", "the two nameplate events")

-- ---------------------------------------------------------------- off = idle
F.db.bossAlert.enabled = false
F.db.bossAlert.emotes = false
F.db.bossAlert.debuffs = false
F.BossApply()
check(events_empty(ev), "flash off registers no events (cast, nameplate or target)")
check(events_empty(F.bossEmoteEventFrame), "emotes off registers nothing")
check(events_empty(F.bossDebuffEventFrame), "debuffs off registers nothing")
check(F.bossState.plateEventsOn == false, "plate events flag off")
check(ev._scripts.OnUpdate == nil, "no OnUpdate on the boss event frame")
reset_units()
mobOf.nameplate3 = "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("nameplate3")
check(slot_count() == 0, "a nameplate cast while the flash is off shows nothing")
check(events_empty(ev), "the off handler stays unregistered")

F.BossCommand("on")
check(F.BossOn() == true, "slash on")
check(ev._events.UNIT_SPELLCAST_START == true, "cast start registered")
check(ev._events.NAME_PLATE_UNIT_ADDED == true and ev._events.NAME_PLATE_UNIT_REMOVED == true, "nameplate events registered when on")
check(F.bossState.plateEventsOn == true, "plate events flag on")
check(ev._events.CHAT_MSG_RAID_BOSS_EMOTE == nil, "no chat events on the cast frame")
F.SetBossEnabled(false)
check(events_empty(ev), "turning the flash off unregisters every event, nameplate ones too")
check(F.bossState.plateEventsOn == false, "plate events flag off again")
F.SetBossEnabled(true)

-- ---------------------------------------------------------------- 1 plate boss, nothing targeted
reset_units()
reset_run()
F.db.bossAlert.announce = "off"
mobOf.nameplate3 = "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("nameplate3")
check(slot_count() == 1, "an untargeted boss nameplate cast shows one alert, got " .. slot_count())
check(slot_units() == "nameplate3", "the slot belongs to nameplate3")
check(F.BossFrame("banner", 1).spellText:GetText() == "Fireball", "the alert shows the spell name")
check(F.bossState.slots[1].bossLike == true, "slot marked boss-like")
check(F.bossState.fired.nameplate == 1 and F.bossState.fired.boss == 0, "fired counters say nameplate")
check(F.bossState.lastFire and F.bossState.lastFire.unit == "nameplate3" and F.bossState.lastFire.source == "nameplate", "last fire is nameplate3")
local logged = false
for i = 1, F.log.n do
    local e = F.log.entries[((i - 1) % 80) + 1]
    if e and e.kind == "boss" and e.detail:find("cast nameplate3 (nameplate, boss-like)", 1, true) then
        logged = true
    end
end
check(logged, "the log names the nameplate unit that fired")
-- the cast ends
fire("UNIT_SPELLCAST_STOP", "nameplate3")
check(F.bossState.slots[1].fadeAt ~= nil, "the cast stop fades the nameplate alert")

-- a second cast of the same boss on the same plate reuses its slot
reset_run()
cast_start("nameplate3")
_G.__time = _G.__time + 5
cast_start("nameplate3")
check(slot_count() == 1, "the same plate reuses its slot")

-- ---------------------------------------------------------------- trash plate
reset_units()
reset_run()
mobOf.nameplate5 = "whelp"
mob("whelp", trash({ name = "Flame Breath" }))
cast_start("nameplate5")
check(slot_count() == 0, "a trash nameplate cast is ignored while Trash casts is off")
F.db.bossAlert.announce = "raid"
_G.__raid = true
F.db.bossAlert.trash = true
cast_start("nameplate5")
check(slot_count() == 0, "Claude R2 S2: a trash nameplate never flashes, even with Trash casts on, got " .. slot_count())
check(sent_count() == 0, "a trash nameplate cast does not raid-announce")
F.db.bossAlert.announceTrash = true
reset_run()
F.db.bossAlert.announce = "raid"
_G.__raid = true
cast_start("nameplate5")
check(sent_count() == 0, "Claude R2 M3: a trash nameplate never announces, even with Announce trash on, got " .. sent_count())
F.db.bossAlert.trash = false
F.db.bossAlert.announceTrash = false

-- a friendly plate never flashes
reset_units()
reset_run()
mobOf.nameplate7 = "healer"
mob("healer", { enemy = false, level = -1, class = "worldboss", name = "Friend", cast = { name = "Heal" } })
cast_start("nameplate7")
check(slot_count() == 0, "a friendly nameplate never flashes")

-- ---------------------------------------------------------------- announce for the plate boss
reset_units()
reset_run()
F.db.bossAlert.announce = "raid"
F.db.bossAlert.announceText = "Boss is casting - get ready!"
_G.__raid = true
mobOf.nameplate3 = "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("nameplate3")
check(sent_count() == 1, "a boss nameplate cast raid-announces once, got " .. sent_count())
check(_G.__sent[1] and _G.__sent[1].msg == "Boss is casting - get ready!" and _G.__sent[1].channel == "RAID", "only the saved message goes to RAID")
_G.__time = _G.__time + 1
fire("UNIT_SPELLCAST_STOP", "nameplate3")
_G.__time = _G.__time + 1
cast_start("nameplate3")
check(sent_count() == 1, "the 5 second announce throttle holds (BP.ANNOUNCE_GAP)")
_G.__time = _G.__time + BP.ANNOUNCE_GAP + 1
fire("UNIT_SPELLCAST_STOP", "nameplate3")
cast_start("nameplate3")
check(sent_count() == 2, "after the gap it announces again")
-- chat lockdown holds without counting
reset_run()
F.db.bossAlert.announce = "raid"
_G.__raid = true
_G.__lockdown = true
cast_start("nameplate3")
check(sent_count() == 0 and F.bossState.holds == 1 and F.bossState.blocks == 0, "chat lockdown holds the plate announce without a block")
_G.__lockdown = false
-- not in a raid
reset_run()
F.db.bossAlert.announce = "raid"
_G.__raid = false
cast_start("nameplate3")
check(sent_count() == 0, "no announce outside a raid")
F.db.bossAlert.announce = "off"

-- a target / focus cast keeps Claude SF1: it announces only with Announce trash on
reset_units()
reset_run()
F.db.bossAlert.announce = "raid"
_G.__raid = true
mobOf.target = "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("target")
check(slot_count() == 1 and slot_units() == "target", "a targeted boss still flashes")
check(sent_count() == 0, "a skull-level target cast does not announce without Announce trash (SF1)")
check(F.bossState.fired.target == 1, "fired counter says target")
check(F.bossState.slots[1].bossLike == false, "a target slot keeps its trash-tier eviction order")
F.db.bossAlert.announceTrash = true
reset_run()
F.db.bossAlert.announce = "raid"
_G.__raid = true
cast_start("target")
check(sent_count() == 1, "a target cast announces with Announce trash on")
F.db.bossAlert.announceTrash = false
reset_units()
reset_run()
F.db.bossAlert.announce = "raid"
_G.__raid = true
F.db.bossAlert.trash = true
mobOf.target = "whelp"
mob("whelp", trash({ name = "Flame Breath" }))
cast_start("target")
check(slot_count() == 1, "trash target flashes with Trash casts on")
check(sent_count() == 0, "a trash target does not announce (Announce trash off)")
F.db.bossAlert.trash = false
F.db.bossAlert.announce = "off"

-- ---------------------------------------------------------------- dedupe: target + plate
reset_units()
reset_run()
mobOf.target, mobOf.nameplate3 = "ony", "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("target")
cast_start("nameplate3")
check(slot_count() == 1, "target then plate (same cast) shows once, got " .. slot_count())
check(slot_units() == "nameplate3", "the plate wins over target")
reset_run()
cast_start("nameplate3")
cast_start("target")
check(slot_count() == 1 and slot_units() == "nameplate3", "plate then target shows once (the plate)")
-- another moment: the target's own later cast does not make a second slot while the plate slot is live
_G.__time = _G.__time + 1
cast_start("target")
check(slot_count() == 1, "a later target event for the same unit is still one alert")
-- the target changes: the plate alert stays (its own cast goes on)
fire("PLAYER_TARGET_CHANGED")
check(slot_count() == 1 and F.bossState.slots[1].fadeAt == nil, "changing target does not drop the plate alert")
-- different units at the same moment both show
reset_units()
reset_run()
mobOf.target, mobOf.nameplate3 = "a", "b"
mob("a", onyxia({ name = "Fireball" }))
mob("b", onyxia({ name = "Wing Buffet" }))
cast_start("target")
cast_start("nameplate3")
check(slot_count() == 2, "two different boss-like units each show, got " .. slot_count())

-- trash with Trash casts on: the same whelp on target and plate is still one alert
reset_units()
reset_run()
F.db.bossAlert.trash = true
mobOf.target, mobOf.nameplate5 = "whelp", "whelp"
mob("whelp", trash({ name = "Flame Breath" }))
cast_start("target")
cast_start("nameplate5")
check(slot_count() == 1 and slot_units() == "target", "a trash cast on target and plate shows once (the target; plates are boss-like only), got " .. slot_units())
reset_run()
cast_start("nameplate5")
cast_start("target")
check(slot_count() == 1 and slot_units() == "target", "a trash cast on plate then target shows once (the target), got " .. slot_units())
F.db.bossAlert.trash = false

-- ---------------------------------------------------------------- dedupe: bossN + plate (+ target)
reset_units()
reset_run()
mobOf.boss1, mobOf.nameplate3, mobOf.target = "ony", "ony", "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("boss1")
cast_start("nameplate3")
cast_start("target")
check(slot_count() == 1 and slot_units() == "boss1", "boss1 then plate then target shows once as boss1, got " .. slot_units())
reset_run()
cast_start("target")
cast_start("nameplate3")
cast_start("boss1")
check(slot_count() == 1 and slot_units() == "boss1", "target, plate, then boss1 ends as one boss1 alert, got " .. slot_units())
reset_run()
cast_start("nameplate3")
cast_start("boss1")
check(slot_count() == 1 and slot_units() == "boss1", "plate then boss1 ends as one boss1 alert")
check(F.bossState.fired.boss == 1, "boss1 counted")
-- a plate for a different mob next to boss1 still shows
reset_units()
reset_run()
mobOf.boss1, mobOf.nameplate3 = "ony", "other"
mob("ony", onyxia({ name = "Fireball" }))
mob("other", onyxia({ name = "Wing Buffet" }))
cast_start("boss1")
cast_start("nameplate3")
check(slot_count() == 2, "a different boss-like plate next to boss1 shows too")
-- an unwatched boss1 does not own the cast
reset_units()
reset_run()
F.db.bossAlert.watch.boss1 = false
mobOf.boss1, mobOf.nameplate3 = "ony", "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("boss1")
cast_start("nameplate3")
check(slot_count() == 1 and slot_units() == "nameplate3", "an unwatched boss1 does not hide the plate cast")
F.db.bossAlert.watch.boss1 = true

-- ---------------------------------------------------------------- secret values
reset_units()
reset_run()
-- UnitIsUnit answers a secret: the same-moment rule decides, nothing is compared
isUnitMode = "secret"
mobOf.target, mobOf.nameplate3 = "ony", "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("nameplate3")
cast_start("target")
check(slot_count() == 1, "secret UnitIsUnit: plate then target at the same moment is one alert, got " .. slot_count())
reset_run()
cast_start("target")
cast_start("nameplate3")
check(slot_count() == 1, "secret UnitIsUnit: target then plate at the same moment is one alert, got " .. slot_count())
-- a different moment with a secret answer: no same-moment match, each shows
reset_run()
cast_start("target")
_G.__time = _G.__time + 1
cast_start("nameplate3")
check(slot_count() == 2, "secret UnitIsUnit at different moments does not drop either")
isUnitMode = "error"
reset_run()
local okErr = pcall(function()
    cast_start("nameplate3")
    cast_start("target")
end)
check(okErr, "an erroring UnitIsUnit never raises out of the handler")
isUnitMode = "plain"
-- secret spell, icon, times
reset_units()
reset_run()
mobOf.nameplate3 = "ony"
mob("ony", onyxia({ secret = true }))
local okSecret = pcall(function()
    cast_start("nameplate3")
end)
check(okSecret, "a secret cast on a plate raises nothing")
check(slot_count() == 1, "a secret cast name is still a cast")
check(IsSecret(F.BossFrame("banner", 1).spellText:GetText()), "the secret name went straight to SetText")
assert_clean("secret plate cast")
-- secret level: not boss-like, so trash rules decide
reset_units()
reset_run()
mobOf.nameplate3 = "ony"
mob("ony", { enemy = true, secretLevel = true, class = "elite", name = "X", cast = { name = "Fireball" } })
cast_start("nameplate3")
check(slot_count() == 0, "a secret level is not boss-like: ignored with Trash casts off")
-- secret enemy flag: not an enemy
reset_units()
reset_run()
mobOf.nameplate3 = "ony"
mob("ony", { enemy = true, secretEnemy = true, level = -1, class = "worldboss", name = "X", cast = { name = "Fireball" } })
cast_start("nameplate3")
check(slot_count() == 0, "a secret UnitCanAttack is not an enemy")
-- a secret unit token in the event is ignored (never compared)
local okTok = pcall(function()
    handler(ev, "UNIT_SPELLCAST_START", Secret("unit"))
    handler(ev, "NAME_PLATE_UNIT_ADDED", Secret("unit"))
    handler(ev, "NAME_PLATE_UNIT_REMOVED", Secret("unit"))
end)
check(okTok, "a secret unit token raises nothing")
check(slot_count() == 0, "a secret unit token shows nothing")
assert_clean("secret token")

-- ---------------------------------------------------------------- plate added / removed
reset_units()
reset_run()
F.db.bossAlert.announce = "raid"
_G.__raid = true
-- the boss is already casting when its plate appears: flash, but no announce
mobOf.nameplate4 = "ony"
mob("ony", onyxia({ name = "Fireball" }))
fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
check(slot_count() == 1 and slot_units() == "nameplate4", "a boss plate that is already casting flashes when it appears")
check(sent_count() == 0, "the catch-up flash does not raid-announce")
check(F.bossState.plateAdds == 1, "plate add counted")
-- adding the same plate again does not restart it
local started = F.bossState.slots[1].startedAt
_G.__time = _G.__time + 1
fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
check(F.bossState.slots[1].startedAt == started, "a repeated add does not restart the alert")
-- removal fades it (the token may be reused by another mob)
fire("NAME_PLATE_UNIT_REMOVED", "nameplate4")
check(F.bossState.slots[1].fadeAt ~= nil, "removing the plate fades its alert")
check(F.bossState.plateRemoves == 1, "plate removal counted")
-- a trash plate never catches up, even with Trash casts on
reset_units()
reset_run()
F.db.bossAlert.trash = true
mobOf.nameplate5 = "whelp"
mob("whelp", trash({ name = "Flame Breath" }))
fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
check(slot_count() == 0, "a trash plate does not catch up a cast in progress")
F.db.bossAlert.trash = false
-- a plate that is not casting shows nothing
reset_units()
reset_run()
mobOf.nameplate4 = "ony"
mob("ony", onyxia(nil))
fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
check(slot_count() == 0, "an idle boss plate shows nothing")
-- a plate for the same unit as boss1 is owned by boss1
reset_units()
reset_run()
mobOf.boss1, mobOf.nameplate4 = "ony", "ony"
mob("ony", onyxia({ name = "Fireball" }))
fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
check(slot_count() == 0, "a plate of boss1 does not catch up (boss1 owns it)")

-- ---------------------------------------------------------------- nameplates switch
reset_units()
reset_run()
mobOf.nameplate3 = "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("nameplate3")
check(slot_count() == 1, "plate alert up before switching off")
F.BossCommand("nameplates off")
check(F.db.bossAlert.nameplates == false, "slash nameplates off saves false")
check(ev._events.NAME_PLATE_UNIT_ADDED == nil and ev._events.NAME_PLATE_UNIT_REMOVED == nil, "nameplates off unregisters the two nameplate events")
check(ev._events.UNIT_SPELLCAST_START == true, "the cast events stay for boss1-boss5, target and focus")
check(F.bossState.plateEventsOn == false, "plate flag off")
check(slot_count() == 0, "switching nameplates off removes a live plate alert")
cast_start("nameplate3")
check(slot_count() == 0, "with nameplates off a plate cast is ignored")
mobOf.target = "ony"
cast_start("target")
check(slot_count() == 1 and slot_units() == "target", "target still works with nameplates off")
F.BossCommand("nameplates on")
check(F.db.bossAlert.nameplates == true and ev._events.NAME_PLATE_UNIT_ADDED == true, "slash nameplates on registers them again")
F.SetBossNameplates(false)
check(ev._events.NAME_PLATE_UNIT_ADDED == nil, "SetBossNameplates(false) unregisters")
F.SetBossNameplates(true)
-- reset keeps the fallback on
F.db.bossAlert.nameplates = false
F.ResetBossAlert()
check(F.db.bossAlert.nameplates == true, "reset brings the nameplate fallback back on")
check(ev._events.NAME_PLATE_UNIT_ADDED == true, "reset registers the nameplate events (flash is on)")

-- ---------------------------------------------------------------- boss emotes need no target
reset_units()
reset_run()
F.db.bossAlert.emotes = true
F.db.bossAlert.announceEmotes = false
F.BossApply()
local eev = F.bossEmoteEventFrame
check(eev._events.CHAT_MSG_RAID_BOSS_EMOTE == true and eev._events.CHAT_MSG_RAID_BOSS_WHISPER == true, "emote events registered")
check(next(mobOf) == nil, "nothing targeted, no boss1, no plates")
eev:GetScript("OnEvent")(eev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
check(slot_count() == 1, "a boss emote shows with nothing targeted")
check(F.BossFrame("banner", 1).spellText:GetText() == "Onyxia takes in a deep breath...", "the deep breath line shows")
-- the emote path never asks about a unit
local emoteTargetCalls = 0
local oldExists, oldCan = _G.UnitExists, _G.UnitCanAttack
_G.UnitExists = function(...) emoteTargetCalls = emoteTargetCalls + 1 return oldExists(...) end
_G.UnitCanAttack = function(...) emoteTargetCalls = emoteTargetCalls + 1 return oldCan(...) end
F.BossHideAll()
eev:GetScript("OnEvent")(eev, "CHAT_MSG_RAID_BOSS_WHISPER", "Run!", "Onyxia")
check(slot_count() == 1 and emoteTargetCalls == 0, "the emote path calls no unit API")
_G.UnitExists, _G.UnitCanAttack = oldExists, oldCan
F.db.bossAlert.emotes = false
F.BossApply()

-- ---------------------------------------------------------------- status and the unit lists
reset_units()
reset_run()
mobOf.nameplate3, mobOf.nameplate9, mobOf.nameplate12 = "ony", "whelp", "healer"
mob("ony", onyxia({ name = "Fireball" }))
mob("whelp", trash(nil))
mob("healer", { enemy = false, level = -1, class = "worldboss" })
-- no C_NamePlate: scans nameplate1..40
_G.C_NamePlate = nil
local all = F.BossPlateUnits(false)
local bossOnly = F.BossPlateUnits(true)
check(#all == 2 and #bossOnly == 1 and bossOnly[1] == "nameplate3", "scan finds the enemy plates and only the boss-like one")
-- with C_NamePlate.GetNamePlates
_G.C_NamePlate = { GetNamePlates = function()
    return { { namePlateUnitToken = "nameplate3" }, { namePlateUnitToken = "nameplate9" }, { namePlateUnitToken = Secret("tok") }, {} }
end }
local viaApi = F.BossPlateUnits(true)
check(#viaApi == 1 and viaApi[1] == "nameplate3", "GetNamePlates path: secret and empty plates skipped")
_G.C_NamePlate = { GetNamePlates = function() error("no plates") end }
check(#F.BossPlateUnits(true) == 1, "an erroring GetNamePlates falls back to the scan")
_G.C_NamePlate = nil

cast_start("nameplate3")
local lines = F.BossStatusLines()
local text = table.concat(lines, "\n")
check(text:find("Nameplate fallback: on", 1, true) ~= nil, "status says the fallback is on")
check(text:find("events registered: yes", 1, true) ~= nil, "status says the events are registered")
check(text:find("boss1-boss5 units now: none", 1, true) ~= nil, "status says there is no boss1")
check(text:find("Boss-like enemy nameplates now: 1", 1, true) ~= nil, "status counts the boss-like plate")
check(text:find("nameplate 1", 1, true) ~= nil, "status counts the nameplate cast")
check(text:find("last cast shown: nameplate3 (nameplate, boss-like)", 1, true) ~= nil, "status names the unit that fired")
check(text:find("Enemy nameplates setting: on", 1, true) ~= nil, "status reads the enemy nameplates setting")
_G.__enemyPlates = "0"
text = table.concat(F.BossStatusLines(), "\n")
check(text:find("Enemy nameplates are off", 1, true) ~= nil, "status warns when enemy nameplates are off")
_G.__enemyPlates = nil
text = table.concat(F.BossStatusLines(), "\n")
check(text:find("setting: unknown", 1, true) ~= nil, "an unreadable setting is reported as unknown")
_G.__enemyPlates = "1"
mobOf.boss2 = "ony"
check(table.concat(F.BossStatusLines(), "\n"):find("boss1-boss5 units now: boss2", 1, true) ~= nil, "status lists an existing boss unit")
mobOf.boss2 = nil
local printed = {}
local realPrint = _G.print
_G.print = function(s) printed[#printed + 1] = s end
F.BossCommand("status")
check(#printed >= 4 and printed[1]:find("boss cast flash: on", 1, true) ~= nil, "/frf boss status prints the lines")
F.BossCommand("nameplates")
check(printed[#printed]:find("nameplate fallback is on", 1, true) ~= nil, "/frf boss nameplates reports the state")
F.BossCommand("bogus")
check(printed[#printed]:find("status", 1, true) ~= nil and printed[#printed]:find("nameplates on|off", 1, true) ~= nil, "the help line lists status and nameplates")
_G.print = realPrint

-- ---------------------------------------------------------------- Range boss indicator fallback
reset_units()
F.db.range = nil
local R = F.RangeDB()
R.boss = true
mobOf.nameplate3 = "ony"
mob("ony", onyxia(nil))
local list = F.RangeBossUnits()
check(#list == 1 and list[1].unit == "nameplate3", "range indicator reads a boss nameplate when nothing else exists")
mobOf.target = "ony"
list = F.RangeBossUnits()
check(#list == 1 and list[1].unit == "target", "target and plate of the same boss list once (target)")
mobOf.target = "other"
mob("other", { enemy = true, level = 60, class = "elite" })
list = F.RangeBossUnits()
check(#list == 2 and list[1].unit == "nameplate3" and list[2].unit == "target", "Claude R2 M1: a different hostile (trash) target comes after the boss plate, got " .. tostring(list[1] and list[1].unit))
mobOf.boss1 = "ony"
list = F.RangeBossUnits()
check(#list == 2 and list[1].unit == "boss1", "boss1 and its plate list once")
mobOf.boss1, mobOf.target = nil, nil
check(F.rangeEventFrame == nil or F.rangeEventFrame._events.NAME_PLATE_UNIT_ADDED == nil, "range plate events are not registered before Apply")
F.RangeApply()
check(F.rangeEventFrame._events.NAME_PLATE_UNIT_ADDED == true and F.rangeEventFrame._events.NAME_PLATE_UNIT_REMOVED == true, "range registers the plate events while the boss indicator is on")
R.boss = false
R.players = true
F.RangeApply()
check(F.rangeEventFrame._events.NAME_PLATE_UNIT_ADDED == nil, "range plate events go away with the boss indicator")
R.players = false
F.RangeApply()
check(events_empty(F.rangeEventFrame), "range off: no events")

-- ---------------------------------------------------------------- static safety scan
local function code_lines(name)
    local t = {}
    for line in io.lines(sources[name]) do
        t[#t + 1] = (line:gsub("%-%-.*", ""))
    end
    return t
end
for _, name in ipairs({ "BossAlert.lua", "BossPlan.lua", "Range.lua" }) do
    local bad = 0
    for _, line in ipairs(code_lines(name)) do
        if line:find("CheckInteractDistance", 1, true) or line:find("COMBAT_LOG", 1, true)
            or line:find("SetCVar", 1, true) or line:find("RunScript", 1, true)
            or line:find("SetPropagateKeyboardInput", 1, true) then
            bad = bad + 1
        end
    end
    check(bad == 0, name .. " has no forbidden call")
end
local reg = 0
for _, line in ipairs(code_lines("BossAlert.lua")) do
    if line:find("NAME_PLATE", 1, true) and line:find("RegisterEvent", 1, true) then
        reg = reg + 1
    end
end
check(reg == 0, "no nameplate event is registered by a literal name (only through BP.NAMEPLATE_EVENTS)")


-- ---------------------------------------------------------------- Claude R2
-- M2: target cast, 1 s later the same boss's plate appears mid-cast: one alert
reset_units()
reset_run()
mobOf.target, mobOf.nameplate3 = "ony", "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("target")
check(slot_count() == 1 and slot_units() == "target", "R2 M2 setup: the targeted boss cast shows on target")
_G.__time = _G.__time + 1
fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
check(slot_count() == 1 and slot_units() == "target", "R2 M2: a plate added mid-cast while the same unit is shown from target adds no second alert, got " .. slot_count() .. " " .. slot_units())
-- focus
reset_units()
reset_run()
F.db.bossAlert.watch.focus = true
mobOf.focus, mobOf.nameplate3 = "ony", "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("focus")
check(slot_count() == 1 and slot_units() == "focus", "R2 M2 setup: the focused boss cast shows on focus, got " .. slot_units())
_G.__time = _G.__time + 1
fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
check(slot_count() == 1 and slot_units() == "focus", "R2 M2: same with a live focus slot, got " .. slot_count() .. " " .. slot_units())
F.db.bossAlert.watch.focus = nil
-- boss1 with secret UnitIsUnit
reset_units()
reset_run()
mobOf.boss1, mobOf.nameplate3 = "ony", "ony"
mob("ony", onyxia({ name = "Fireball" }))
cast_start("boss1")
isUnitMode = "secret"
_G.__time = _G.__time + 1
fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
check(slot_count() == 1 and slot_units() == "boss1", "R2 M2: live boss1 slot with secret UnitIsUnit: no second alert, got " .. slot_count() .. " " .. slot_units())
isUnitMode = "plain"
-- a different boss plate appearing while target casts still catches up
reset_units()
reset_run()
mobOf.target, mobOf.nameplate3 = "other", "ony"
mob("other", { enemy = true, level = 60, class = "elite" })
mob("ony", onyxia({ name = "Fireball" }))
cast_start("target")
_G.__time = _G.__time + 1
fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
check(slot_count() == 1 and slot_units() == "nameplate3", "R2 M2: a plate of a different unit still catches up (and drops nothing wrongly), got " .. slot_count() .. " " .. slot_units())

-- S4: plate boss-like = worldboss, or skull level and elite
reset_units()
reset_run()
mobOf.nameplate6 = "highmob"
mob("highmob", { enemy = true, level = -1, class = "normal", cast = { name = "Strike" } })
cast_start("nameplate6")
check(slot_count() == 0, "R2 S4: a skull-level normal plate is not boss-like, got " .. slot_count())
mobOf.nameplate6 = "highelite"
mob("highelite", { enemy = true, level = -1, class = "elite", cast = { name = "Strike" } })
cast_start("nameplate6")
check(slot_count() == 1, "R2 S4: a skull-level elite plate is boss-like, got " .. slot_count())
reset_run()
mobOf.nameplate6 = "wb"
mob("wb", { enemy = true, level = 62, class = "worldboss", cast = { name = "Strike" } })
cast_start("nameplate6")
check(slot_count() == 1, "R2 S4: a worldboss plate is boss-like, got " .. slot_count())
reset_run()
mobOf.nameplate6 = "highmob"
check(#F.BossPlateUnits(true) == 0, "R2 S4: BossPlateUnits skips a skull-level normal plate")

-- S3: status shows the nameplate max distance
_G.__plateDist = "41"
local st = table.concat(F.BossStatusLines(), "\n")
check(st:find("nameplateMaxDistance): 41 yd", 1, true) ~= nil, "R2 S3: status shows nameplateMaxDistance: " .. st)
_G.__plateDist = nil
st = table.concat(F.BossStatusLines(), "\n")
check(st:find("nameplateMaxDistance): unknown", 1, true) ~= nil, "R2 S3: unknown distance reported")

io.write(string.format("boss_untargeted_0615: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
