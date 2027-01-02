-- ForeverRaidFrames 0.6.10 audit tests. Lua 5.1.
-- Run: lua5.1 tests/audit_0610.lua
--
-- PUC Lua 5.1 cannot make a value throw inside `if v then` or `v or x`
-- (there is no boolean metamethod). The secret stand-in errors on compare,
-- arithmetic, concat, index, and tostring. A line hook errors if an addon
-- line that truth-tests UnitHealth / UnitHealthMax / UnitHealthPercent /
-- GetNumGroupMembers / GetTime, or compares raw `first` to nil, actually runs.

local ROOT = arg[0]:match("^(.*)/tests/audit_0610%.lua$") or "."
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

-- ---------------------------------------------------------------- secret proxy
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

-- ---------------------------------------------------------------- forbidden lines
local files = {}
local function load_lines(path)
    local t = {}
    local n = 0
    for line in io.lines(path) do
        n = n + 1
        t[n] = line
    end
    files["@" .. path] = t
    return t
end

local function forbidden(line)
    if not line or line:match("^%s*%-%-") then
        return nil
    end
    if line:find("UnitHealth", 1, true) and line:find(" or ", 1, true) then
        return "UnitHealth truth-test"
    end
    if line:find("GetNumGroupMembers", 1, true) and line:find(" or ", 1, true) then
        return "GetNumGroupMembers truth-test"
    end
    if line:find("GetTime", 1, true) and line:find(" or ", 1, true) then
        return "GetTime truth-test"
    end
    if line:find("first", 1, true) and line:find("==", 1, true) and line:find("nil", 1, true) then
        return "raw first == nil"
    end
    return nil
end

local hook_on = false
debug.sethook(function()
    if not hook_on then
        return
    end
    local info = debug.getinfo(2, "Sl")
    if not info or not info.source or not files[info.source] then
        return
    end
    local why = forbidden(files[info.source][info.currentline])
    if why then
        error(why .. " at " .. info.source .. ":" .. tostring(info.currentline), 2)
    end
end, "l")

-- ---------------------------------------------------------------- wow stubs
local function widget(kind)
    local w = {
        _kind = kind, _shown = false, _scripts = {}, _text = nil,
        _w = 100, _h = 40, _level = 1, _stopped = 0, _attrs = {},
    }
    local mt = {}
    function mt.__index(_, key)
        -- Only WoW-style method names. Missing data fields stay nil, the way
        -- a real frame works. Otherwise `_pinName` would look set.
        if type(key) ~= "string" or not key:match("^[A-Z]") then
            return nil
        end
        return function(self, a, b, c, d, e)
            if key == "SetScript" then
                self._scripts[a] = b
                return
            elseif key == "GetScript" then
                return self._scripts[a]
            elseif key == "HookScript" then
                return
            elseif key == "Show" then
                self._shown = true
                return
            elseif key == "Hide" then
                self._shown = false
                return
            elseif key == "IsShown" or key == "IsVisible" then
                return self._shown == true
            elseif key == "SetText" then
                self._text = a
                return
            elseif key == "GetText" then
                return self._text
            elseif key == "SetSize" then
                self._w, self._h = a, b
                return
            elseif key == "SetWidth" then
                self._w = a
                return
            elseif key == "SetHeight" then
                self._h = a
                return
            elseif key == "SetWordWrap" then
                self._wrap = a
                return
            elseif key == "SetFrameStrata" then
                self._strata = a
                return
            elseif key == "GetFrameStrata" then
                return self._strata
            elseif key == "GetWidth" then
                return self._w
            elseif key == "GetHeight" then
                return self._h
            elseif key == "SetFrameLevel" then
                self._level = a
                return
            elseif key == "GetFrameLevel" then
                return self._level
            elseif key == "GetEffectiveScale" then
                return 1
            elseif key == "GetStringWidth" then
                return (type(self._text) == "string") and (#self._text * 6) or 40
            elseif key == "CreateTexture" or key == "CreateFontString" or key == "CreateMaskTexture" then
                return widget(key)
            elseif key == "SetMinMaxValues" then
                self._min, self._max = a, b
                return
            elseif key == "SetValue" then
                self._value = a
                return
            elseif key == "SetPoint" then
                self._point = { a, b, c, d, e }
                return
            elseif key == "GetPoint" then
                local p = self._point
                if p then
                    return p[1], p[2], p[3], p[4], p[5]
                end
                return "TOPLEFT", _G.UIParent, "TOPLEFT", 0, 0
            elseif key == "GetLeft" then
                return 10
            elseif key == "GetRight" then
                return 30
            elseif key == "GetTop" then
                return 100
            elseif key == "GetBottom" then
                return 60
            elseif key == "GetCenter" then
                return 20, 80
            elseif key == "StartMoving" then
                self._moving = true
                return
            elseif key == "StopMovingOrSizing" then
                self._moving = false
                self._stopped = self._stopped + 1
                return
            elseif key == "SetAttribute" then
                self._attrs = self._attrs or {}
                self._attrs[a] = b
                return
            elseif key == "GetAttribute" then
                return self._attrs and self._attrs[a]
            elseif key == "GetName" then
                return self._name
            elseif key == "IsMouseOver" then
                return false
            elseif key == "EnableMouse" then
                self._mouse = a ~= false
                return
            elseif key == "RegisterEvent" or key == "UnregisterEvent" or key == "UnregisterAllEvents"
                or key == "RegisterUnitEvent" or key == "RegisterForClicks" or key == "RegisterForDrag" then
                return true
            end
            return nil
        end
    end
    setmetatable(w, mt)
    return w
end

function _G.CreateFrame(kind, name, parent, template)
    local f = widget(kind or "Frame")
    f._name = name
    f._parent = parent
    f._template = template
    if type(name) == "string" then
        _G[name] = f
    end
    return f
end

_G.UIParent = _G.CreateFrame("Frame", "UIParent")
_G.UIParent._w = 1920
_G.UIParent._h = 1080
_G.UISpecialFrames = {}
_G.SlashCmdList = {}
_G.__lock = false
function _G.InCombatLockdown()
    return _G.__lock
end
function _G.issecretvalue(v)
    return IsSecret(v)
end
_G.GameTooltip = widget("GameTooltip")
function _G.GameTooltip.SetOwner()
    error("global GameTooltip used")
end
function _G.GameTooltip.AddLine()
    error("global GameTooltip used")
end
function _G.GameTooltip.Show()
    error("global GameTooltip used")
end
_G.C_UnitAuras = {}
_G.__debuffReads = 0
function _G.C_UnitAuras.GetDebuffDataByIndex()
    _G.__debuffReads = _G.__debuffReads + 1
    return nil
end
function _G.C_UnitAuras.GetBuffDataByIndex()
    return nil
end
function _G.UnitName(unit)
    return _G.__names and _G.__names[unit] or nil
end
function _G.UnitGUID(unit)
    return _G.__guids and _G.__guids[unit] or nil
end
function _G.UnitHealth()
    return _G.__health
end
function _G.UnitHealthMax()
    return _G.__max
end
function _G.UnitHealthPercent()
    return _G.__pct
end
function _G.UnitHealthMissing()
    return nil
end
function _G.UnitExists()
    return _G.__exists ~= false
end
function _G.UnitIsConnected()
    return true
end
function _G.UnitIsDead()
    return false
end
function _G.UnitIsGhost()
    return false
end
function _G.GetTime()
    return _G.__time or 100
end
function _G.time()
    return 1000
end
function _G.IsInRaid()
    return _G.__raid == true
end
function _G.IsInGroup()
    return _G.__group == true
end
function _G.GetNumGroupMembers()
    return _G.__members
end
function _G.GetRaidRosterInfo(i)
    local row = _G.__roster and _G.__roster[i]
    if not row then
        return nil
    end
    return row.name, nil, row.subgroup, nil, nil, row.class
end
function _G.UnitClass()
    return "Paladin", "PALADIN"
end
function _G.UnitCanAttack()
    return _G.__canAttack
end
function _G.UnitCastingInfo()
    return _G.__castName
end
function _G.UnitChannelInfo()
    return nil
end
function _G.print()
end

local order = {
    "LayoutPlan.lua", "RetPlan.lua", "ProtPlan.lua", "BossPlan.lua", "RaidDebuffData.lua", "Core.lua", "HonorBar.lua", "Frames.lua",
    "SpellBar.lua", "MemberPick.lua", "Pins.lua", "UnitMenu.lua", "PinsPanel.lua",
    "CooldownFlash.lua", "ProcAlert.lua", "AlertLook.lua", "RetBar.lua", "ProtHud.lua",
    "SecureToggle.lua", "BossAlert.lua", "RaidDebuffFocus.lua", "Range.lua", "ManaRemind.lua", "Settings.lua", "MinimapButton.lua",
    "IconMenu.lua",
}
for i = 1, #order do
    local path = ADDON .. "/" .. order[i]
    load_lines(path)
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
check(F and type(F.VERSION) == "string" and F.VERSION:match("^%d+%.%d+%.%d+$") ~= nil, "version is a three-part version, got " .. tostring(F and F.VERSION))
local toc0614 = io.open(ADDON .. "/ForeverRaidFrames.toc", "r")
local tocText0614 = toc0614 and toc0614:read("*a") or ""
if toc0614 then toc0614:close() end
check(F and tocText0614:find("## Version: " .. tostring(F.VERSION), 1, true) ~= nil, "toc version matches F.VERSION " .. tostring(F and F.VERSION))

-- Static scan: the bad lines must not exist, even on a path the tests skip.
local scanned = 0
for i = 1, #order do
    local path = ADDON .. "/" .. order[i]
    local t = files["@" .. path]
    for n = 1, #t do
        scanned = scanned + 1
        local why = forbidden(t[n])
        check(not why, path .. ":" .. n .. " " .. tostring(why) .. " :: " .. t[n])
    end
end

local function run(label, fn)
    hook_on = true
    local ok, err = pcall(fn)
    hook_on = false
    if not ok then
        fails = fails + 1
        checks = checks + 1
        io.stderr:write("FAIL: " .. label .. ": " .. tostring(err) .. "\n")
        return false
    end
    return true
end

F.InitDB()
F.db.shown = true
F.logOn = true

-- ---------------------------------------------------------------- health
local function barButton(unit)
    local btn = {
        _unit = unit,
        _index = 1,
        nameText = widget("FontString"),
        pctText = widget("FontString"),
        healthBar = widget("StatusBar"),
        debuffs = {},
    }
    btn.healthBar.fill = widget("Texture")
    for d = 1, 4 do
        btn.debuffs[d] = { tex = widget("Texture"), border = widget("Texture") }
    end
    return btn
end

run("secret health", function()
    local hp, mx = Secret("hp"), Secret("mx")
    _G.__health, _G.__max, _G.__pct = hp, mx, Secret("pct")
    _G.__names = { raid1 = "Alpha" }
    local btn = barButton("raid1")
    F.UpdateUnitButton(btn, false)
    check(rawequal(btn.healthBar._value, hp), "secret health passed to SetValue")
    check(rawequal(btn.healthBar._max, mx), "secret max passed to SetMinMaxValues")
    check(btn.pctText._text == "", "secret percent clears the text")
end)

run("nil health falls back", function()
    _G.__health, _G.__max, _G.__pct = nil, nil, nil
    _G.__names = { raid1 = "Alpha" }
    local btn = barButton("raid1")
    F.UpdateUnitButton(btn, false)
    check(btn.healthBar._value == 0, "nil health is 0")
    check(btn.healthBar._max == 1, "nil max is 1")
end)

run("plain health", function()
    _G.__health, _G.__max, _G.__pct = 40, 80, 50
    _G.__names = { raid1 = "Alpha" }
    local btn = barButton("raid1")
    F.UpdateUnitButton(btn, false)
    check(btn.healthBar._value == 40, "plain health value")
    check(btn.healthBar._max == 80, "plain max value")
    check(btn.pctText._text == "50%", "plain percent text")
    check(btn.nameText._text == "Alpha", "short name kept")
end)

run("long name shortened", function()
    _G.__health, _G.__max, _G.__pct = 1, 1, 100
    _G.__names = { raid1 = "Thunderfuryblessed" }
    local btn = barButton("raid1")
    F.UpdateUnitButton(btn, false)
    local shown = btn.nameText._text
    check(type(shown) == "string" and #shown < #"Thunderfuryblessed", "long name shortened")
    check(shown:sub(-1) == ".", "shortened name ends with a dot")
end)

-- ---------------------------------------------------------------- debuff split
run("health event skips debuffs", function()
    _G.__debuffReads = 0
    _G.__health, _G.__max, _G.__pct = 10, 10, 100
    _G.__names = { raid1 = "Alpha" }
    F.auraBlocked = false
    F.BuildFrames()
    local btn = F.buttons[1]
    btn._unit = "raid1"
    local ev = F.eventFrame
    local handler = ev._scripts.OnEvent
    check(type(handler) == "function", "event handler installed")
    handler(ev, "UNIT_HEALTH", "raid1")
    check(_G.__debuffReads == 0, "UNIT_HEALTH did not read debuffs, reads=" .. tostring(_G.__debuffReads))
    handler(ev, "UNIT_AURA", "raid1")
    check(_G.__debuffReads > 0, "UNIT_AURA did read debuffs")
end)

-- ---------------------------------------------------------------- group size and GetTime
run("secret group count", function()
    _G.__raid = true
    _G.__members = Secret("n")
    local mode, units = F.CollectUnits()
    check(mode == "raid", "raid mode")
    check(#units == 0, "secret count does not build a roster")
end)

run("nil group count is zero", function()
    _G.__raid = true
    _G.__members = nil
    local _, units = F.CollectUnits()
    check(#units == 0, "nil count is an empty raid")
end)

run("plain group count", function()
    _G.__raid = true
    _G.__members = 2
    _G.__roster = {
        { name = "Alpha", subgroup = 1, class = "PALADIN" },
        { name = "Beta", subgroup = 1, class = "PRIEST" },
    }
    local _, units = F.CollectUnits()
    check(#units == 2, "two raid members, got " .. tostring(#units))
end)

run("InGroup secret count", function()
    _G.__group = nil
    _G.IsInGroup = nil
    _G.__members = Secret("n")
    local ok = F.InGroup()
    check(ok == false, "secret member count is not in a group")
    _G.IsInGroup = function() return _G.__group == true end
end)

run("secret GetTime", function()
    _G.__time = Secret("t")
    F.db.bossAlert = F.db.bossAlert or {}
    F.db.bossAlert.announce = "raid"
    F.db.bossAlert.announceText = "ready"
    local result = F.BossAnnounce("boss1")
    check(result ~= nil, "announce survived a secret GetTime")
    _G.__time = 100
end)

-- ---------------------------------------------------------------- log dedupe
run("log dedupe before alloc", function()
    F.log.n = 0
    F.log.entries = {}
    F.Log("secret", "health raid1")
    F.Log("secret", "health raid1")
    F.Log("secret", "health raid1")
    check(F.log.n == 1, "three identical logs are one entry, n=" .. tostring(F.log.n))
    check(F.log.entries[1].count == 3, "duplicate count is 3")
end)

-- ---------------------------------------------------------------- ret cast
run("secret cast name", function()
    F.db.ret = { on = true }
    _G.__castName = Secret("spell")
    local ev = F.retEventFrame
    ev._scripts.OnEvent(ev, "PLAYER_TARGET_CHANGED", "target")
    check(F.retState.casting == true, "secret cast name means casting")
    check(F.retState.castTag == "secret", "cast tag is secret")
    _G.__castName = nil
    ev._scripts.OnEvent(ev, "PLAYER_TARGET_CHANGED", "target")
    check(F.retState.casting == false, "nil cast name is not casting")
    check(F.retState.castTag == "nil" or F.retState.castTag == "none", "nil cast tag")
end)

-- ---------------------------------------------------------------- enemy
run("enemy unknown", function()
    _G.__canAttack = nil
    check(F.BossUnitIsEnemy("target") == false, "nil attack check is not an enemy")
    _G.__canAttack = Secret("atk")
    check(F.BossUnitIsEnemy("target") == false, "secret attack check is not an enemy")
    _G.__canAttack = false
    check(F.BossUnitIsEnemy("target") == false, "friendly is not an enemy")
    _G.__canAttack = true
    check(F.BossUnitIsEnemy("target") == true, "enemy is an enemy")
end)

-- ---------------------------------------------------------------- pin click catcher
run("pin catcher", function()
    _G.__lock = false
    _G.__exists = true
    _G.__names = { raid1 = "Tanky" }
    _G.__guids = { raid1 = "Guid-Tanky" }
    _G.__health, _G.__max, _G.__pct = 50, 100, 50
    F.db.shown = true
    F.db.pinOrder = { "Tanky" }
    F.db.pins = { Tanky = {} }
    F.db.frameSize = "compact"
    F.buttons = { { _unit = "raid1", _name = "Tanky" } }
    F.LayoutPins()
    local catcher = _G.ForeverRaidFramesPinCatch1
    local sq = _G.ForeverRaidFramesPinUnit1
    check(catcher ~= nil, "catcher created out of combat")
    check(catcher:IsShown() == false, "catcher hidden when the pin matches")
    check(sq._pinGUID == "Guid-Tanky", "plain guid stored at layout")
    _G.__names.raid1 = "Other"
    _G.__guids.raid1 = "Guid-Other"
    F.UpdatePins()
    check(catcher:IsShown() == true, "catcher shown when name and guid differ")
    check(rawget(sq, "_attrs").unit == "raid1", "unit attribute stays raid1")
    _G.__names.raid1 = "Tanky"
    _G.__guids.raid1 = "Guid-Tanky"
    F.UpdatePins()
    check(catcher:IsShown() == false, "catcher hidden when identity matches again")
    _G.__names.raid1 = Secret("name")
    _G.__guids.raid1 = "Guid-Other"
    F.UpdatePins()
    check(catcher:IsShown() == true, "plain guid mismatch shows the catcher when the name is secret")
    _G.__guids.raid1 = "Guid-Tanky"
    F.UpdatePins()
    check(catcher:IsShown() == false, "matching guid hides the catcher")
    check(catcher._strata == "MEDIUM", "click catcher strata is MEDIUM")
end)

-- ---------------------------------------------------------------- utf-8 names
run("utf-8 fit name", function()
    local L = _G.ForeverRaidFrames_Layout
    -- Ärwendolïn: Ä and ï are two bytes each. 10 characters, 12 bytes.
    local name = "\195\132rwendol\195\175n"
    local function valid_utf8(s)
        local i = 1
        while i <= #s do
            local b = s:byte(i)
            local len = 1
            if b >= 240 and b <= 247 then
                len = 4
            elseif b >= 224 and b <= 239 then
                len = 3
            elseif b >= 192 and b <= 223 then
                len = 2
            elseif b >= 128 then
                return false
            end
            if i + len - 1 > #s then
                return false
            end
            for j = 1, len - 1 do
                local c = s:byte(i + j)
                if not c or c < 128 or c >= 192 then
                    return false
                end
            end
            i = i + len
        end
        return true
    end
    -- Width that fits 11 characters. A byte cut would split ï (byte 11 of 12).
    local fitted = L.FitName(name, 76, 11)
    check(fitted == name, "Ärwendolïn is kept whole when the characters fit")
    check(valid_utf8(fitted), "kept name is valid UTF-8")
    local cut = L.FitName(name, 16, 11)
    check(cut == "\195\132.", "cut keeps the whole first letter, got " .. tostring(cut))
    check(valid_utf8(cut), "truncated Ärwendolïn is valid UTF-8")
    check(cut ~= (name:sub(1, 1) .. "."), "cut does not keep a broken first byte")
end)

-- ---------------------------------------------------------------- drag cancel
run("drag cancel", function()
    _G.__lock = false
    F.BuildFrames()
    local root = F.root
    local title = F.titleBar
    local start = title._scripts.OnDragStart
    local stop = title._scripts.OnDragStop
    check(type(start) == "function", "title drag start exists")
    root:SetPoint("TOPLEFT", _G.UIParent, "TOPLEFT", 15, -25)
    start()
    check(root._frfDragging == true, "main window drag flag set")
    local before = root._stopped
    F.StopFrameDrags()
    check(root._frfDragging == false, "drag flag cleared")
    check(root._stopped == before + 1, "StopMovingOrSizing called as combat starts")
    check(F.db.x == 15 and F.db.y == -25, "drag cancel saved the window point")
    check(F.db.point == "TOPLEFT", "drag cancel saved the anchor")
    local gw = _G.CreateFrame("Frame", "ForeverRaidFramesGroupDragTest")
    gw._key = "g9"
    gw._frfDragging = true
    gw:SetPoint("TOPLEFT", _G.UIParent, "TOPLEFT", 40, -80)
    F.groupWins[9] = gw
    F.StopFrameDrags()
    check(F.db.groupPos and F.db.groupPos.g9 and F.db.groupPos.g9.x == 40, "group drag cancel saved x")
    check(F.db.groupPos.g9.y == -80, "group drag cancel saved y")
    _G.__lock = true
    root._frfDragging = true
    local stopped = root._stopped
    stop()
    check(root._stopped == stopped, "OnDragStop skips StopMovingOrSizing in lockdown")
    gw._frfDragging = true
    local gstopped = gw._stopped
    gw._scripts = gw._scripts or {}
    F.StopFrameDrags()
    check(gw._stopped == gstopped, "StopFrameDrags skips StopMovingOrSizing in lockdown")
    _G.__lock = false
end)

-- ---------------------------------------------------------------- overflow log
run("sixth group member logged", function()
    F.log.n = 0
    F.log.entries = {}
    local L = _G.ForeverRaidFrames_Layout
    local units = {}
    for i = 1, 6 do
        units[i] = { unit = "raid" .. i, subgroup = 1, index = i, classFile = "WARRIOR" }
    end
    local placed = L.PlaceUnits("raid", units, "raid")
    check(#placed == 5, "only five of a group are placed, got " .. tostring(#placed))
    local found = false
    for i = 1, F.log.n do
        local e = F.log.entries[i]
        if e and e.kind == "layout" and type(e.detail) == "string" and e.detail:find("raid6", 1, true) then
            found = true
        end
    end
    check(found, "sixth player was logged")
end)

-- ---------------------------------------------------------------- bindings
run("bindings xml", function()
    local f = assert(io.open(ADDON .. "/Bindings.xml", "r"))
    local xml = f:read("*a")
    f:close()
    local bodies = 0
    for body in xml:gmatch("<Binding%s[^>]*>(.-)</Binding>") do
        bodies = bodies + 1
        check(body:match("^%s*$") ~= nil, "binding body is empty, got [" .. body .. "]")
    end
    check(bodies == 2, "two bindings, got " .. tostring(bodies))
    check(not xml:find("\n%s*%-%- Toggle", 1) , "lua comment is not inside a binding")
    check(xml:find("<Binding ", 1, true) ~= nil, "binding elements present")
end)

-- ---------------------------------------------------------------- tooltip border and wrap
run("own tip border and wrap", function()
    local owner = _G.CreateFrame("Frame", "ForeverRaidFramesTipOwner")
    local long = string.rep("Holy Shock ", 30)
    F.ShowOwnTip(owner, { long, { "Short line", 0.6, 0.75, 1 } })
    local tip = _G.ForeverRaidFramesOwnTip
    check(tip ~= nil, "private tooltip exists")
    check(type(tip._edges) == "table" and #tip._edges == 4, "tooltip has four border edges")
    local thin = 0
    for i = 1, #tip._edges do
        if tip._edges[i]._w == 1 or tip._edges[i]._h == 1 then
            thin = thin + 1
        end
    end
    check(thin == 4, "each border edge is 1 px")
    check(tip._w ~= nil and tip._w <= 296, "tooltip width is capped, got " .. tostring(tip._w))
    check(tip._lines[1]._wrap == true, "long line word-wraps")
    check(tip._lines[1]._w == 280, "wrapped line width is the max")
    check(tip._lines[2]._wrap == false, "short line does not wrap")
end)

-- ---------------------------------------------------------------- tooltip not global
run("no GameTooltip calls", function()
    for i = 1, #order do
        local path = ADDON .. "/" .. order[i]
        local t = files["@" .. path]
        for n = 1, #t do
            local line = t[n]
            if not line:match("^%s*%-%-") and line:find("GameTooltip", 1, true) then
                check(false, "GameTooltip reference " .. path .. ":" .. n)
            end
        end
    end
    check(true, "addon lua does not call GameTooltip")
end)

-- The proxy errors if something compares or stringifies it.
run("proxy throws on compare and concat", function()
    local s = Secret("probe")
    local other = Secret("other")
    local eqok, eqerr = pcall(function() return s == other end)
    check(eqok == false, "secret == throws")
    check(type(eqerr) == "string" and eqerr:find("secret compare", 1, true) ~= nil, "compare error text")
    local catok = pcall(function() return s .. "x" end)
    check(catok == false, "secret concat throws")
    local idxok = pcall(function() return s.field end)
    check(idxok == false, "secret index throws")
end)

io.write(string.format("audit_0610: %d checks, %d failures, %d source lines scanned\n", checks, fails, scanned))
if fails > 0 then
    os.exit(1)
end
