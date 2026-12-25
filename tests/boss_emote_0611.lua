-- ForeverRaidFrames 0.6.11 boss emote and whisper tests. Lua 5.1.
-- Run: lua5.1 tests/boss_emote_0611.lua
--
-- Secret stand-ins error on compare, concat, index, length, and tostring.
-- A secret compared to nil does not call __eq in PUC Lua 5.1 (different
-- types), so the display helper checks issecretvalue before any other use.

local ROOT = arg[0]:match("^(.*)/tests/boss_emote_0611%.lua$") or "."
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

local order = { "LayoutPlan.lua", "RetPlan.lua", "BossPlan.lua", "Core.lua", "BossAlert.lua", "Settings.lua" }
for i = 1, #order do
    local path = ADDON .. "/" .. order[i]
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
check(F and type(F.VERSION) == "string" and F.VERSION:match("^%d+%.%d+%.%d+$") ~= nil, "version is a three-part version, got " .. tostring(F and F.VERSION))
check(BP and BP.EMOTE_HOLD == 4.5, "emote hold is 4.5 seconds")

local toc = assert(io.open(ADDON .. "/ForeverRaidFrames.toc", "r")):read("*a")
check(F and toc:find("## Version: " .. tostring(F.VERSION), 1, true) ~= nil, "toc version matches F.VERSION " .. tostring(F and F.VERSION))

-- Monster emotes are never registered from executable lines.
local function code_has_monster(path)
    for line in io.lines(path) do
        local code = line:gsub("%-%-.*", "")
        if code:find("CHAT_MSG_MONSTER_EMOTE", 1, true) then
            return true
        end
    end
    return false
end
check(code_has_monster(ADDON .. "/BossAlert.lua") == false, "BossAlert does not register monster emotes")
check(code_has_monster(ADDON .. "/BossPlan.lua") == false, "BossPlan does not list monster emotes")
check(#BP.EMOTE_EVENTS == 2, "two boss chat events")
check(BP.EMOTE_EVENTS[1] == "CHAT_MSG_RAID_BOSS_EMOTE", "emote event name")
check(BP.EMOTE_EVENTS[2] == "CHAT_MSG_RAID_BOSS_WHISPER", "whisper event name")

-- ---------------------------------------------------------------- layout
local issues = BP.LayoutIssues()
if #issues > 0 then
    for i = 1, #issues do
        io.stderr:write("LAYOUT: " .. issues[i] .. "\n")
    end
end
check(#issues == 0, "layout plan has zero issues, got " .. tostring(#issues))
local L = _G.ForeverRaidFrames_Layout
local slash = L.SlashWindowRects()
check(slash.window.h <= 620, "slash window stays within 620, got " .. tostring(slash.window.h))

-- ---------------------------------------------------------------- saved defaults
F.InitDB()
check(F.db.bossAlert.emotes == false, "boss emotes default off")
check(F.db.bossAlert.announceEmotes == false, "announce emotes default off")
check(BP.NormalizeDB({}).announceEmotes == false, "missing announceEmotes stays off")
check(BP.NormalizeDB({ announceEmotes = true }).announceEmotes == true, "explicit announceEmotes on is kept")
check(BP.NormalizeDB({ announceEmotes = "yes" }).announceEmotes == false, "non-boolean announceEmotes stays off")
check(BP.NormalizeDB({ enabled = true }).emotes == false, "missing emotes key stays off")
check(BP.NormalizeDB({ enabled = true }).enabled == true, "other saved values stay")
check(BP.NormalizeDB({ emotes = true }).emotes == true, "explicit emotes on is kept")
check(BP.NormalizeDB({ emotes = "yes" }).emotes == false, "non-boolean emotes stays off")
check(F.db.version == 9, "saved data version stays 9")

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
        local key = IsSecret(k) and "?" or tostring(k)
        if IsSecret(k) then
            check(false, "secret key at " .. path)
            hit = true
        end
        if saved_secret(v, path .. "." .. key, seen) then
            hit = true
        end
    end
    return hit
end

local function assert_state_clean(label)
    local seen = {}
    local hit = false
    if saved_secret(F.bossState.slots, label .. ".slots", seen) then
        hit = true
    end
    if saved_secret(F.db, label .. ".db", seen) then
        hit = true
    end
    if saved_secret(F.bossEmoteState, label .. ".emoteState", seen) then
        hit = true
    end
    if not hit then
        check(true, label .. " stored no secret")
    end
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

local function reset_chat()
    _G.__sent = {}
    _G.__sendError = false
    _G.__lockdown = false
    _G.__restricted = false
    _G.__raid = false
    F.bossState.lastTry = nil
    F.bossState.blocks = 0
    F.bossState.holds = 0
    F.bossState.lastResult = "none"
end

local ev = F.bossEmoteEventFrame
local handler = ev:GetScript("OnEvent")
check(type(handler) == "function", "emote event handler installed")

local function events_empty()
    return next(ev._events) == nil
end

-- ---------------------------------------------------------------- off = idle
F.BossApply()
check(events_empty(), "emotes off registers nothing at start")
check(ev._events.CHAT_MSG_MONSTER_EMOTE == nil, "monster emote is not registered")
check(F.bossEmoteState.eventsOn == false, "emote events flag is off")
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
check(slot_count() == 0, "an emote while off does not show")
check(events_empty(), "the off handler stays unregistered")

F.BossCommand("emotes on")
check(F.BossEmotesOn() == true, "slash emotes on")
check(ev._events.CHAT_MSG_RAID_BOSS_EMOTE == true, "raid boss emote registered")
check(ev._events.CHAT_MSG_RAID_BOSS_WHISPER == true, "raid boss whisper registered")
check(ev._events.CHAT_MSG_MONSTER_EMOTE == nil, "monster emote still not registered")
check(F.db.bossAlert.emotes == true, "emotes saved as true")

F.BossHideAll()
handler(ev, "CHAT_MSG_MONSTER_EMOTE", "%s flees in terror.", "Wolf")
check(slot_count() == 0, "a monster emote does not flash")

-- ---------------------------------------------------------------- plain emote with %s
_G.__time = 2000
_G.__sounds = 0
F.db.bossAlert.sound = true
F.db.bossAlert.announce = "off"
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
local frame = F.BossFrame("banner", 1)
check(frame and frame:IsShown() == true, "plain emote frame is shown")
check(frame.spellText:GetText() == "Onyxia takes in a deep breath...", "percent-s replaced with the boss name")
check(frame.kindText:GetText() == "EMOTE", "emote badge")
check(frame.unitText:GetText() == "Boss emote", "emote header")
check(frame.icon:GetTexture() == 134400, "fallback icon")
check(frame.bar._max - frame.bar._min == 4500, "emote stays 4.5 seconds")
check(F.bossState.slots[1].kind == "emote", "slot kind is emote")
check(F.bossState.slots[1].test ~= true, "a real emote is not a test")
check(_G.__sounds == 1, "emote plays one sound")
local gold = frame.bar._color
check(gold and gold[1] == BP.EMOTE_COLOR[1] and gold[2] == BP.EMOTE_COLOR[2], "emote bar uses the emote color")
assert_state_clean("plain emote")

-- no %s
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "The eggs hatch.", "Onyxia")
frame = F.BossFrame("banner", 1)
check(frame.spellText:GetText() == "Onyxia: The eggs hatch.", "sender and text joined when there is no percent-s")
check(frame.kindText:GetText() == "EMOTE", "no-percent-s line is still an emote")

-- percent in the boss name must not be eaten by gsub
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s breathes", "100% Wyrm")
frame = F.BossFrame("banner", 1)
check(frame.spellText:GetText() == "100% Wyrm breathes", "percent in the sender is kept")

-- compact and edge get the same badge (the banner is the default style)
F.SetBossStyle("compact")
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_WHISPER", "Run away, little one!", "Onyxia")
frame = F.BossFrame("compact", 1)
check(frame and frame:IsShown() == true, "compact whisper is shown")
check(frame.kindText:GetText() == "WHISPER", "compact whisper badge")
check(frame.spellText:GetText() == "Onyxia: Run away, little one!", "compact whisper line")
F.SetBossStyle("edge")
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
frame = F.BossFrame("edge", 1)
check(frame and frame:IsShown() == true, "edge emote is shown")
check(frame.kindText:GetText() == "EMOTE", "edge emote badge")
check(F.bossState.edge and F.bossState.edge:IsShown() == true, "edge glow flashes for an emote")
local glow = F.bossState.edge.tex[1]._color
check(glow and glow[1] == BP.EMOTE_COLOR[1] and glow[2] == BP.EMOTE_COLOR[2] and glow[3] == BP.EMOTE_COLOR[3], "edge glow is gold for an emote")
F.SetBossStyle("banner")
F.BossHideAll()

-- empty sender, no percent-s: the text alone
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "A roar shakes the room.", "")
frame = F.BossFrame("banner", 1)
check(frame.spellText:GetText() == "A roar shakes the room.", "empty sender leaves the text")

-- empty or whitespace sender with %s becomes "The boss", with no leading space
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "")
frame = F.BossFrame("banner", 1)
check(frame.spellText:GetText() == "The boss takes in a deep breath...", "empty sender fills percent-s with The boss")
check(frame.spellText:GetText():sub(1, 1) ~= " ", "empty percent-s line has no leading space")
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "  %s takes in a deep breath...  ", "   ")
frame = F.BossFrame("banner", 1)
check(frame.spellText:GetText() == "The boss takes in a deep breath...", "whitespace sender and padding still read The boss")

-- ---------------------------------------------------------------- whisper plain and secret
F.BossHideAll()
_G.__sounds = 0
_G.__time = 3000
handler(ev, "CHAT_MSG_RAID_BOSS_WHISPER", "Run away, little one!", "Onyxia")
frame = F.BossFrame("banner", 1)
check(frame:IsShown() == true, "plain whisper is shown")
check(frame.spellText:GetText() == "Onyxia: Run away, little one!", "plain whisper line")
check(frame.kindText:GetText() == "WHISPER", "whisper badge")
check(frame.unitText:GetText() == "Boss whisper", "whisper header")
local red = frame.bar._color
check(red and red[1] == BP.WHISPER_COLOR[1] and red[2] == BP.WHISPER_COLOR[2] and red[3] == BP.WHISPER_COLOR[3], "whisper bar is the urgent color")
check(frame.border[1]._color[1] == BP.WHISPER_COLOR[1], "whisper border is urgent")
assert_state_clean("plain whisper")

local secretText = Secret("whisper-text")
local secretSender = Secret("whisper-sender")
F.BossHideAll()
local ok = pcall(handler, ev, "CHAT_MSG_RAID_BOSS_WHISPER", secretText, "Onyxia")
check(ok == true, "secret whisper text does not raise")
frame = F.BossFrame("banner", 1)
check(frame:IsShown() == true, "secret whisper still shows")
check(rawequal(frame.spellText:GetText(), secretText), "secret whisper text is passed straight to SetText")
check(frame.kindText:GetText() == "WHISPER", "secret whisper still has the badge")
check(frame.unitText:GetText() == "Onyxia", "secret whisper puts the plain sender in the header")
assert_state_clean("secret whisper")

-- ---------------------------------------------------------------- secret text, secret sender, both
F.BossHideAll()
local secretLine = Secret("emote-text")
ok = pcall(handler, ev, "CHAT_MSG_RAID_BOSS_EMOTE", secretLine, "Onyxia")
check(ok == true, "secret emote text does not raise")
frame = F.BossFrame("banner", 1)
check(frame:IsShown() == true, "secret emote still shows")
check(rawequal(frame.spellText:GetText(), secretLine), "secret emote text is not formatted")
check(frame.kindText:GetText() == "EMOTE", "secret emote badge")
check(frame.unitText:GetText() == "Onyxia", "secret text keeps the plain sender in the header")
assert_state_clean("secret text")

F.BossHideAll()
ok = pcall(handler, ev, "CHAT_MSG_RAID_BOSS_EMOTE", "The room shakes.", secretSender)
check(ok == true, "secret sender does not raise")
frame = F.BossFrame("banner", 1)
check(frame.spellText:GetText() == "The room shakes.", "secret sender is not joined onto the text")
check(rawequal(frame.unitText:GetText(), secretSender), "secret sender is passed to the header")
check(frame:IsShown() == true, "plain text with a secret sender still shows")
assert_state_clean("secret sender")

F.BossHideAll()
ok = pcall(handler, ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", secretSender)
check(ok == true, "percent-s with a secret sender does not raise")
frame = F.BossFrame("banner", 1)
check(frame.spellText:GetText() == "The boss takes in a deep breath...", "percent-s with a secret sender uses The boss")
check(rawequal(frame.unitText:GetText(), secretSender), "secret sender still fills the header")
check(not IsSecret(frame.spellText:GetText()), "the percent-s line stayed plain")
assert_state_clean("percent-s secret sender")

F.BossHideAll()
local bothText = Secret("both-text")
local bothSender = Secret("both-sender")
ok = pcall(handler, ev, "CHAT_MSG_RAID_BOSS_EMOTE", bothText, bothSender)
check(ok == true, "both-secret payload does not raise")
frame = F.BossFrame("banner", 1)
check(frame:IsShown() == true, "both-secret emote still shows")
check(rawequal(frame.spellText:GetText(), bothText), "both-secret passes text through")
check(rawequal(frame.unitText:GetText(), bothSender), "both-secret passes the sender to the header")
check(F.bossState.slots[1] ~= nil, "both-secret still takes a slot")
assert_state_clean("both secret")

-- SetText refuses the secret: the flash still happens, and nothing is saved.
F.BossHideAll()
_G.__settextThrow = true
local refused = Secret("refused")
ok = pcall(handler, ev, "CHAT_MSG_RAID_BOSS_EMOTE", refused, "Onyxia")
_G.__settextThrow = false
check(ok == true, "a SetText refusal is contained")
frame = F.BossFrame("banner", 1)
check(frame:IsShown() == true, "the frame still shows when SetText refuses")
check(F.bossState.slots[1] ~= nil and F.bossState.slots[1].kind == "emote", "the slot still flashes")
check(not IsSecret(frame.spellText:GetText()), "a refused SetText does not leave a secret behind by another path")
assert_state_clean("settext refusal")

-- ---------------------------------------------------------------- sound gap
F.BossHideAll()
_G.__time = 4000
_G.__sounds = 0
F.db.bossAlert.sound = true
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "First.", "Onyxia")
handler(ev, "CHAT_MSG_RAID_BOSS_WHISPER", "Second.", "Onyxia")
check(_G.__sounds == 1, "two alerts inside the sound gap play once")
_G.__time = 4000 + 2.0
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "Third.", "Onyxia")
check(_G.__sounds == 2, "a later alert plays again after the gap")
_G.__sounds = 0
F.db.bossAlert.sound = false
_G.__time = 5000
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "Quiet.", "Onyxia")
check(_G.__sounds == 0, "sound off plays nothing")
F.db.bossAlert.sound = true

-- fade after the hold
F.BossHideAll()
_G.__time = 6000
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
frame = F.BossFrame("banner", 1)
local update = frame:GetScript("OnUpdate")
check(type(update) == "function", "alert OnUpdate is running")
_G.__time = 6000 + 4.6
update(frame)
check(F.bossState.slots[1] and F.bossState.slots[1].fadeAt ~= nil, "the emote starts fading after the hold")
_G.__time = 6000 + 4.6 + 0.4
update(frame)
check(F.bossState.slots[1] == nil, "the emote hides after the fade")
check(frame:IsShown() == false, "the frame hides after the fade")

-- ---------------------------------------------------------------- raid announce safety
reset_chat()
F.db.bossAlert.announce = "raid"
F.db.bossAlert.announceEmotes = false
F.db.bossAlert.announceText = "Move now"
F.db.bossAlert.emotes = true
F.BossApply()
_G.__raid = true
_G.__time = 7000
F.BossHideAll()
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
check(#_G.__sent == 0, "emote does not announce when Announce emotes is off")

F.BossCommand("announceemotes on")
check(F.db.bossAlert.announceEmotes == true, "slash announceemotes on")
F.bossState.lastTry = nil
handler(ev, "CHAT_MSG_RAID_BOSS_WHISPER", "Run away, little one!", "Onyxia")
check(#_G.__sent == 0, "a whisper never raid-announces")
_G.__time = 7100
handler(ev, "CHAT_MSG_RAID_BOSS_WHISPER", "Still personal.", "Onyxia")
check(#_G.__sent == 0, "a later whisper still does not announce")

handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
check(#_G.__sent == 1, "emote announces when announce and Announce emotes are on")
check(_G.__sent[1].msg == "Move now", "announce sends only the saved message")
check(_G.__sent[1].channel == "RAID", "announce uses raid chat")
check(_G.__sent[1].msg:find("Onyxia", 1, true) == nil, "announce does not include the boss name")
check(_G.__sent[1].msg:find("breath", 1, true) == nil, "announce does not include the emote")
check(type(_G.__sent[1].msg) == "string", "announce text is a plain string")
assert_state_clean("announce")

_G.__time = 7102
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "Again.", "Onyxia")
check(#_G.__sent == 1, "a second emote inside the announce gap does not send")
check(F.bossState.lastResult == "throttle", "rate limit result")

_G.__time = 7110
_G.__lockdown = true
local blocks = F.bossState.blocks
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
check(#_G.__sent == 1, "chat lockdown does not send")
check(F.bossState.lastResult == BP.HELD_CHAT, "lockdown is a hold")
check(F.bossState.blocks == blocks, "a hold does not count as a failure")
check(F.db.bossAlert.announce == "raid", "a hold leaves announce on")

_G.__lockdown = false
_G.__restricted = true
_G.__time = 7120
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "Restricted.", "Onyxia")
check(#_G.__sent == 1, "addon chat restricted does not send")
check(F.bossState.lastResult == BP.HELD_RESTRICTED, "restricted is a hold")

_G.__restricted = false
_G.__raid = false
_G.__time = 7130
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "Not a raid.", "Onyxia")
check(#_G.__sent == 1, "outside a raid nothing is sent")
check(F.bossState.lastResult == "notraid", "no raid result")

_G.__raid = true
_G.__sendError = true
F.bossState.blocks = 0
F.bossState.lastTry = nil
for n = 1, 3 do
    _G.__time = 8000 + (n - 1) * 6
    handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "Fail " .. n, "Onyxia")
end
check(#_G.__sent == 1, "a send error does not record a message")
check(F.db.bossAlert.announce == "off", "three real send errors turn announce off")
_G.__sendError = false
_G.__time = 9000
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
check(#_G.__sent == 1, "announce stays off after it turns itself off")

-- ---------------------------------------------------------------- test emote
reset_chat()
F.db.bossAlert.announce = "raid"
F.db.bossAlert.announceText = "Move now"
_G.__raid = true
_G.__time = 10000
F.BossHideAll()
local before = #_G.__sent
F.BossCommand("testemote")
frame = F.BossFrame("banner", 1)
local whisper = F.BossFrame("banner", 2)
check(frame and frame:IsShown() == true, "test emote shows")
check(frame.spellText:GetText() == "Onyxia takes in a deep breath...", "test emote uses the breath line")
check(frame.kindText:GetText() == "EMOTE", "test emote badge")
check(F.bossState.slots[1].test == true, "test emote is marked as a test")
check(whisper and whisper:IsShown() == true, "test emote also shows a whisper")
check(whisper.kindText:GetText() == "WHISPER", "test whisper badge")
check(whisper.spellText:GetText() == "Onyxia: Run away, little one!", "test whisper line")
check(#_G.__sent == before, "the test does not announce")
assert_state_clean("test emote")

-- the preview works while the feature is off
F.BossCommand("emotes off")
check(F.BossEmotesOn() == false, "slash emotes off")
check(events_empty(), "emotes off unregisters both chat events")
check(F.db.bossAlert.emotes == false, "emotes saved as false")
check(F.bossState.slots[1] and F.bossState.slots[1].test == true, "turning emotes off keeps the preview")
F.BossHideAll()
F.BossTestEmote()
check(F.BossFrame("banner", 1):IsShown() == true, "Test Emote works while the feature is off")
check(events_empty(), "the preview does not register events")

F.OpenBossPanel()
check(F.bossUI.emotes and F.bossUI.emotes.label:GetText() == "Boss emotes", "panel has a Boss emotes toggle")
check(F.bossUI.announceEmotes and F.bossUI.announceEmotes.label:GetText() == "Announce emotes", "panel has Announce emotes")
check(F.bossUI.testEmote and F.bossUI.testEmote.label:GetText() == "Test Emote", "panel has Test Emote")
check(#BP.LayoutIssues() == 0, "layout still has zero issues with Announce emotes")
F.BossHideAll()
F.bossUI.testEmote:GetScript("OnClick")()
check(F.BossFrame("banner", 1).spellText:GetText() == "Onyxia takes in a deep breath...", "panel Test Emote shows the breath line")

-- cast flash off does not drop a live emote while emotes are on
F.BossHideAll()
F.SetBossEmotes(true)
F.SetBossEnabled(false)
_G.__time = 11000
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
check(F.bossState.slots[1] ~= nil, "emote shows while cast flash is off")
F.BossApply()
check(F.bossState.slots[1] ~= nil, "applying with cast flash off keeps the emote")
check(ev._events.CHAT_MSG_RAID_BOSS_EMOTE == true, "emote events stay registered")

-- colors stay put when a later alert paints, and the edge glow follows the kind
F.SetBossStyle("banner")
F.SetBossEnabled(true)
F.SetBossEmotes(true)
F.db.bossAlert.announce = "off"
F.BossHideAll()
_G.__time = 12000
F.BossShowEmote("CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia", true, 1)
F.BossShowEmote("CHAT_MSG_RAID_BOSS_WHISPER", "Run away, little one!", "Onyxia", true, 2)
_G.UnitCastingInfo = function()
    local now = (_G.__time or 0) * 1000
    return "Shadow Bolt", nil, 136197, now, now + 3000
end
_G.UnitName = function()
    return "Onyxia"
end
local castEv = F.bossEventFrame
local cast = castEv:GetScript("OnEvent")
_G.__time = 12010
cast(castEv, "UNIT_SPELLCAST_START", "boss1")
local emoteFrame = F.BossFrame("banner", 1)
local whisperFrame = F.BossFrame("banner", 2)
local castFrame = F.BossFrame("banner", 3)
check(emoteFrame.bar._color[1] == BP.EMOTE_COLOR[1] and emoteFrame.bar._color[2] == BP.EMOTE_COLOR[2], "slot 1 stays gold after a cast shows")
check(emoteFrame.border[1]._color[2] == BP.EMOTE_COLOR[2], "slot 1 border stays gold")
check(whisperFrame.bar._color[1] == BP.WHISPER_COLOR[1] and whisperFrame.bar._color[2] == BP.WHISPER_COLOR[2], "slot 2 stays red after a cast shows")
check(whisperFrame.border[1]._color[1] == BP.WHISPER_COLOR[1], "slot 2 border stays red")
check(castFrame and castFrame.bar._color[2] == F.db.bossAlert.color[2], "slot 3 uses the saved cast color")
check(F.bossState.slots[1].kind == "emote", "the emote slot is still an emote")
check(F.bossState.slots[2].kind == "whisper", "the whisper slot is still a whisper")
check(F.bossState.slots[3].kind == "cast", "the cast took the free slot")

F.SetBossStyle("edge")
F.BossHideAll()
_G.__time = 13000
F.BossShowEmote("CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia", true, 1)
glow = F.bossState.edge.tex[1]._color
check(glow[1] == BP.EMOTE_COLOR[1] and glow[2] == BP.EMOTE_COLOR[2], "edge glow turns gold for an emote")
F.BossShowEmote("CHAT_MSG_RAID_BOSS_WHISPER", "Run.", "Onyxia", true, 2)
glow = F.bossState.edge.tex[1]._color
check(glow[1] == BP.WHISPER_COLOR[1] and glow[2] == BP.WHISPER_COLOR[2], "edge glow turns red when a whisper is up")
F.BossHideAll()
_G.__time = 13100
cast(castEv, "UNIT_SPELLCAST_START", "boss1")
glow = F.bossState.edge.tex[1]._color
check(glow[1] == F.db.bossAlert.color[1] and glow[2] == F.db.bossAlert.color[2], "edge glow returns to the saved color for a cast")

-- a third boss cast must not evict a live emote
F.SetBossStyle("banner")
F.BossHideAll()
_G.__time = 14000
handler(ev, "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia")
_G.__time = 14001
cast(castEv, "UNIT_SPELLCAST_START", "boss1")
_G.__time = 14002
cast(castEv, "UNIT_SPELLCAST_START", "boss2")
_G.__time = 14003
cast(castEv, "UNIT_SPELLCAST_START", "boss3")
local emoteStill = false
for i = 1, BP.SLOTS do
    local s = F.bossState.slots[i]
    if s and s.kind == "emote" then
        emoteStill = true
        check(F.BossFrame("banner", i).spellText:GetText() == "Onyxia takes in a deep breath...", "the live emote text stayed")
    end
end
check(emoteStill, "a third boss cast leaves the live emote up")
check(slot_count() == 3, "three slots stay filled")

-- reset keeps the emotes switch and clears Announce emotes
F.db.bossAlert.emotes = true
F.db.bossAlert.announceEmotes = true
F.db.bossAlert.enabled = false
F.ResetBossAlert()
check(F.db.bossAlert.emotes == true, "reset keeps boss emotes on")
check(F.db.bossAlert.announceEmotes == false, "reset turns Announce emotes off")
check(F.db.bossAlert.enabled == false, "reset keeps cast flash off")

io.write(string.format("boss_emote_0611: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
