-- ForeverRaidFrames 0.7.2: empty status-bar container after a battleground.
-- Lua 5.1. Own model of Forever 1.60.1 StatusTrackingBar containers.
-- Run: lua5.1 tests/hide_bg_honor_bar_072.lua

local ROOT = arg[0]:match("^(.*)/tests/hide_bg_honor_bar_072%.lua$") or "."
local ADDON = ROOT .. "/ForeverRaidFrames"

local fails, checks = 0, 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then
        fails = fails + 1
        io.stderr:write("FAIL: " .. msg .. "\n")
    end
end

-- BarsEnum from Forever 1.60.1 Blizzard_StatusTrackingBar.
-- Forever loads Camelot/StatusTrackingBarConstants.lua: higher priority goes
-- to Status Bar 1. Honor 3, Reputation 2, XP 0. Mainline is the reverse for
-- XP and Honor (XP 4, Honor 2, Reputation 1).
local NONE, REP, HONOR, XP = -1, 1, 2, 4
local CAMELOT_PRIORITY = { [XP] = 0, [REP] = 2, [HONOR] = 3 }
local MAINLINE_PRIORITY = { [REP] = 1, [HONOR] = 2, [XP] = 4 }
local PRIORITY = CAMELOT_PRIORITY

local world = {
    honorWatch = false,
    battlefield = false,
    xpBar = true,
    watchedFaction = nil,
    editMode = false,
    inInstance = false,
    instanceType = "none",
}

local now = 0
local anims = {}
local timers = {}
local finalAlphaAfterScripts = false

local function newObj()
    return {
        _shown = true, _alpha = 1, _scripts = {}, _events = {},
        _hideCalls = 0, _showCalls = 0, _alphaCalls = 0, _getAlphaCalls = 0,
        _isShownCalls = 0,
    }
end

local Frame = {}
function Frame:GetAlpha()
    self._getAlphaCalls = (self._getAlphaCalls or 0) + 1
    return self._alpha
end
function Frame:SetAlpha(a)
    self._alpha = a
    self._alphaCalls = (self._alphaCalls or 0) + 1
end
function Frame:IsShown()
    self._isShownCalls = (self._isShownCalls or 0) + 1
    return self._shown == true
end
function Frame:IsVisible()
    if not self._shown then
        return false
    end
    if self._parent and self._parent.IsVisible then
        return self._parent:IsVisible()
    end
    return true
end
function Frame:Show()
    local was = self._shown
    self._shown = true
    self._showCalls = (self._showCalls or 0) + 1
    if not was and self._scripts.OnShow then
        self._scripts.OnShow(self)
    end
end
function Frame:Hide()
    local was = self._shown
    self._shown = false
    self._hideCalls = (self._hideCalls or 0) + 1
    if was and self._scripts.OnHide then
        self._scripts.OnHide(self)
    end
end
function Frame:SetShown(s)
    if s then self:Show() else self:Hide() end
end
function Frame:GetName()
    return self._name
end
function Frame:GetParent()
    return self._parent
end
function Frame:SetScript(s, fn)
    self._scripts[s] = fn
end
function Frame:GetScript(s)
    return self._scripts[s]
end
function Frame:HookScript(s, fn)
    local prev = self._scripts[s]
    self._scripts[s] = function(...)
        if type(prev) == "function" then
            prev(...)
        end
        if type(fn) == "function" then
            fn(...)
        end
    end
end
function Frame:RegisterEvent(e)
    self._events[e] = true
end
function Frame:UnregisterEvent(e)
    self._events[e] = nil
end
function Frame:UnregisterAllEvents()
    self._events = {}
end
function Frame:IsPlaying()
    return self._playing == true
end
function Frame:Stop()
    if self._playing then
        self._playing = false
        if self._scripts.OnStop then
            self._scripts.OnStop(self, false)
        end
    end
end
function Frame:_start()
    self._playing = true
    self._elapsed = 0
    self._target._alpha = self._from
end
function Frame:Play()
    self:_start()
end
function Frame:Restart()
    if self._playing then
        self:Stop()
    end
    self:_start()
end
function Frame:_finish()
    self._playing = false
    if self._setFinal and not finalAlphaAfterScripts then
        self._target._alpha = self._to
    end
    if self._scripts.OnFinished then
        self._scripts.OnFinished(self, false)
    end
    if self._setFinal and finalAlphaAfterScripts then
        self._target._alpha = self._to
    end
end
function Frame:_tick(dt)
    if not self._playing then
        return
    end
    self._elapsed = self._elapsed + dt
    local p = math.min(1, self._elapsed / self._duration)
    self._target._alpha = self._from + (self._to - self._from) * p
    if p >= 1 then
        self:_finish()
    end
end
function Frame:CreateAnimationGroup()
    local g = newObj()
    setmetatable(g, { __index = Frame })
    g._parent = self
    g._target = self
    g._duration = 0.5
    g._from, g._to, g._setFinal = 0, 1, true
    anims[#anims + 1] = g
    return g
end

local function wrap(o)
    setmetatable(o, { __index = Frame })
    return o
end

local function advance(seconds)
    local left = seconds
    local step = 0.05
    while left > 1e-9 do
        local dt = math.min(step, left)
        now = now + dt
        for i = 1, #anims do
            anims[i]:_tick(dt)
        end
        local due, keep = {}, {}
        for i = 1, #timers do
            local t = timers[i]
            t.left = t.left - dt
            if t.left <= 1e-9 then
                due[#due + 1] = t
            else
                keep[#keep + 1] = t
            end
        end
        timers = keep
        for i = 1, #due do
            due[i].fn()
        end
        left = left - dt
    end
end

_G.StatusTrackingBarInfo = {
    BarsEnum = { None = NONE, Reputation = REP, Honor = HONOR, Experience = XP },
}

local function makeBar(container, barIndex)
    local bar = wrap(newObj())
    bar._parent = container
    bar._shown = false
    bar.barIndex = barIndex
    bar.UpdateAll = function() end
    return bar
end

local function makeContainer(name, mgr)
    local c = wrap(newObj())
    c._name = name
    c._parent = mgr
    c._shown = false
    c._alpha = 0
    c.bars = {}
    c.shownBarIndex = NONE
    c.pendingBarToShowIndex = nil
    c.isInEditMode = false
    c.bars[REP] = makeBar(c, REP)
    c.bars[HONOR] = makeBar(c, HONOR)
    c.bars[XP] = makeBar(c, XP)
    local fi = c:CreateAnimationGroup()
    fi._from, fi._to = 0, 1
    fi:SetScript("OnFinished", function(self)
        self:GetParent():CheckIfStillAnimating()
    end)
    c.FadeInAnimation = fi
    local fo = c:CreateAnimationGroup()
    fo._from, fo._to = 1, 0
    fo:SetScript("OnFinished", function(self)
        local barContainer = self:GetParent()
        if barContainer.pendingBarToShowIndex then
            barContainer:FadeIn()
            return
        end
        barContainer:UpdateShownState()
        barContainer:CheckIfStillAnimating()
    end)
    c.FadeOutAnimation = fo
    local ml = c:CreateAnimationGroup()
    ml._from, ml._to = 1, 0
    ml:SetScript("OnFinished", function(self)
        local barContainer = self:GetParent()
        if barContainer.pendingBarToShowIndex then
            barContainer:FadeIn()
            return
        end
        barContainer:UpdateShownState()
        barContainer:CheckIfStillAnimating()
    end)
    c.MaxLevelFadeOutAnimation = ml
    return c
end

function _G.CreateFrame(_, name)
    local f = wrap(newObj())
    f._name = name
    f._shown = false
    if type(name) == "string" then
        _G[name] = f
    end
    return f
end

function _G.hooksecurefunc(tbl, method, hook)
    local orig = tbl[method]
    tbl[method] = function(...)
        local r = orig(...)
        hook(...)
        return r
    end
end

function _G.IsInInstance()
    return world.inInstance == true, world.instanceType
end
function _G.IsWatchingHonorAsXP()
    return world.honorWatch == true
end
function _G.IsInActiveWorldPVP()
    return false
end
_G.C_PvP = {
    IsActiveBattlefield = function()
        return world.battlefield == true
    end,
}
_G.C_Timer = {
    After = function(sec, fn)
        timers[#timers + 1] = { left = math.max(sec, 0.0001), fn = fn }
    end,
}
function _G.GetTime()
    return now
end

local mgr = wrap(newObj())
mgr._name = "StatusTrackingBarManager"
mgr._shown = true
local main = makeContainer("MainStatusTrackingBarContainer", mgr)
local secondary = makeContainer("SecondaryStatusTrackingBarContainer", mgr)
_G.StatusTrackingBarManager = mgr
_G.MainStatusTrackingBarContainer = main
_G.SecondaryStatusTrackingBarContainer = secondary
mgr.MainStatusTrackingBarContainer = main
mgr.SecondaryStatusTrackingBarContainer = secondary
mgr.barContainers = { main, secondary }
mgr.shownBarIndices = {}

function main:GetShownBar()
    return self.bars[self.shownBarIndex]
end
secondary.GetShownBar = main.GetShownBar

function main:ApplyPendingBarToShow()
    if not self.pendingBarToShowIndex then
        return
    end
    if self.shownBarIndex == self.pendingBarToShowIndex then
        self.pendingBarToShowIndex = nil
        return
    end
    local oldBar = self:GetShownBar()
    if oldBar then
        oldBar:Hide()
    end
    local newBar = self.bars[self.pendingBarToShowIndex]
    if newBar then
        newBar:UpdateAll()
        newBar:Show()
    end
    self.shownBarIndex = self.pendingBarToShowIndex
    self.pendingBarToShowIndex = nil
end
secondary.ApplyPendingBarToShow = main.ApplyPendingBarToShow

function main:UpdateShownState()
    self:SetShown(self.shownBarIndex ~= NONE or self.isInEditMode)
end
secondary.UpdateShownState = main.UpdateShownState

function main:CheckIfStillAnimating()
end
secondary.CheckIfStillAnimating = main.CheckIfStillAnimating

function main:FadeIn()
    self:ApplyPendingBarToShow()
    self:UpdateShownState()
    if self.shownBarIndex == NONE then
        return
    end
    if self.FadeInAnimation:IsPlaying() or self:GetAlpha() >= 1 then
        return
    end
    if self.FadeOutAnimation:IsPlaying() or self.MaxLevelFadeOutAnimation:IsPlaying() then
        self.FadeOutAnimation:Stop()
        self.MaxLevelFadeOutAnimation:Stop()
    end
    self.FadeInAnimation:Restart()
end
secondary.FadeIn = main.FadeIn

function main:FadeOut()
    if self.FadeOutAnimation:IsPlaying() or self.MaxLevelFadeOutAnimation:IsPlaying() or self:GetAlpha() <= 0 then
        return
    end
    if self.FadeInAnimation:IsPlaying() then
        self.FadeInAnimation:Stop()
    end
    self.FadeOutAnimation:Restart()
end
secondary.FadeOut = main.FadeOut

function main:SetShownBar(barIndex)
    if self.shownBarIndex == barIndex then
        self.pendingBarToShowIndex = nil
        return
    end
    self.pendingBarToShowIndex = barIndex
    -- Forever 1.60.1: alpha 0 is treated as not visible.
    if (not self:IsVisible()) or self:GetAlpha() <= 0 then
        if self.pendingBarToShowIndex == NONE then
            self:ApplyPendingBarToShow()
        else
            self:FadeIn()
        end
    else
        self:FadeOut()
    end
end
secondary.SetShownBar = main.SetShownBar

function main:IsAnimating()
    return self.FadeInAnimation:IsPlaying()
        or self.FadeOutAnimation:IsPlaying()
        or self.MaxLevelFadeOutAnimation:IsPlaying()
end
secondary.IsAnimating = main.IsAnimating

local function canShow(barIndex)
    if barIndex == REP then
        return world.watchedFaction ~= nil
    elseif barIndex == HONOR then
        return world.honorWatch or world.battlefield
    elseif barIndex == XP then
        return world.xpBar
    end
    return false
end

function mgr:UpdateBarsShown()
    for i = 1, #self.barContainers do
        if self.barContainers[i]:IsAnimating() then
            return
        end
    end
    local want = {}
    for _, idx in ipairs({ XP, HONOR, REP }) do
        if canShow(idx) then
            want[#want + 1] = idx
        end
    end
    table.sort(want, function(a, b)
        return (PRIORITY[a] or -1) > (PRIORITY[b] or -1)
    end)
    while #want > #self.barContainers do
        table.remove(want)
    end
    for i = 1, #self.barContainers do
        local newIndex = want[i] or NONE
        self.barContainers[i]:SetShownBar(newIndex)
    end
    self.shownBarIndices = want
end

_G.EditModeManagerFrame = {
    IsEditModeActive = function()
        return world.editMode == true
    end,
    EnterEditMode = function()
        world.editMode = true
        main.isInEditMode = true
        secondary.isInEditMode = true
        main:UpdateShownState()
        secondary:UpdateShownState()
    end,
    ExitEditMode = function()
        world.editMode = false
        main.isInEditMode = false
        secondary.isInEditMode = false
        main:UpdateShownState()
        secondary:UpdateShownState()
    end,
}

local function kidsShown(c)
    local n = 0
    for _, bar in pairs(c.bars) do
        if bar._shown then
            n = n + 1
        end
    end
    return n
end

local function containerVisible(c)
    return c:IsVisible() and (c._alpha or 0) > 0.01
end

local function honorVisible()
    for i = 1, #mgr.barContainers do
        local c = mgr.barContainers[i]
        if containerVisible(c) and c.shownBarIndex == HONOR then
            return true, c
        end
    end
    return false
end

local function emptyVisible()
    for i = 1, #mgr.barContainers do
        local c = mgr.barContainers[i]
        if containerVisible(c) and kidsShown(c) == 0 then
            return true, c
        end
    end
    return false
end

local function barVisible(idx)
    for i = 1, #mgr.barContainers do
        local c = mgr.barContainers[i]
        if containerVisible(c) and c.shownBarIndex == idx then
            return true, c
        end
    end
    return false
end

local function containerHolds(container, idx)
    return container.shownBarIndex == idx
end

local function blizzardHideShow()
    local n = 0
    for i = 1, #mgr.barContainers do
        n = n + (mgr.barContainers[i]._hideCalls or 0) + (mgr.barContainers[i]._showCalls or 0)
    end
    return n
end

local addonFrames = {}
local baseCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name)
    local f = baseCreate(kind, name)
    addonFrames[#addonFrames + 1] = f
    return f
end

local function loadHonorBar()
    local fn, err = loadfile(ADDON .. "/HonorBar.lua")
    if not fn then
        io.stderr:write("LOAD FAIL " .. tostring(err) .. "\n")
        os.exit(1)
    end
    local ok, runerr = pcall(fn)
    if not ok then
        io.stderr:write("RUN FAIL HonorBar.lua\n" .. tostring(runerr) .. "\n")
        os.exit(1)
    end
end

_G.ForeverRaidFrames = {
    VERSION = "0.7.2",
    db = { hideBgHonorBar = false },
    Log = function() end,
    Save = function() end,
    InitDB = function(self)
        self.db = self.db or { hideBgHonorBar = false }
    end,
}
loadHonorBar()
local F = _G.ForeverRaidFrames

local function addonEvent(ev)
    for i = 1, #addonFrames do
        local f = addonFrames[i]
        if f._events and f._events[ev] and f._scripts.OnEvent then
            f._scripts.OnEvent(f, ev)
        end
    end
end

local function blizzardEvent()
    mgr:UpdateBarsShown()
end

local function fireWorldEvents()
    blizzardEvent()
    addonEvent("PLAYER_ENTERING_WORLD")
    addonEvent("ZONE_CHANGED_NEW_AREA")
    advance(2)
end

local function resetWorld()
    world.honorWatch = false
    world.battlefield = false
    world.xpBar = true
    world.watchedFaction = nil
    world.editMode = false
    world.inInstance = false
    world.instanceType = "none"
    finalAlphaAfterScripts = false
    now = 0
    timers = {}
    for i = 1, #anims do
        anims[i]._playing = false
    end
    for i = 1, #mgr.barContainers do
        local c = mgr.barContainers[i]
        c._shown = false
        c._alpha = 0
        c.shownBarIndex = NONE
        c.pendingBarToShowIndex = nil
        c.isInEditMode = false
        c._hideCalls, c._showCalls = 0, 0
        c._alphaCalls, c._getAlphaCalls, c._isShownCalls = 0, 0, 0
        for _, bar in pairs(c.bars) do
            bar._shown = false
        end
    end
    F.db.hideBgHonorBar = false
    F.BgHonorStart()
end

local function touchCounts()
    local alpha, geta, shown, hide, show = 0, 0, 0, 0, 0
    for i = 1, #mgr.barContainers do
        local c = mgr.barContainers[i]
        alpha = alpha + (c._alphaCalls or 0)
        geta = geta + (c._getAlphaCalls or 0)
        shown = shown + (c._isShownCalls or 0)
        hide = hide + (c._hideCalls or 0)
        show = show + (c._showCalls or 0)
    end
    return alpha, geta, shown, hide, show
end

local function enterBG()
    world.battlefield = true
    world.inInstance = true
    world.instanceType = "pvp"
    fireWorldEvents()
end

local function leaveBG(battlefieldFirst)
    if battlefieldFirst then
        world.battlefield = false
        blizzardEvent()
    end
    world.inInstance = false
    world.instanceType = "none"
    blizzardEvent()
    addonEvent("PLAYER_ENTERING_WORLD")
    addonEvent("ZONE_CHANGED_NEW_AREA")
    if not battlefieldFirst then
        world.battlefield = false
        blizzardEvent()
        addonEvent("PLAYER_ENTERING_WORLD")
        addonEvent("ZONE_CHANGED_NEW_AREA")
    end
    advance(2)
end

check(type(F.SetHideBgHonorBar) == "function", "SetHideBgHonorBar exists")
check(type(F.ApplyBgHonorBar) == "function", "ApplyBgHonorBar exists")

-- Option off from the start: never read or write the status bars.
resetWorld()
world.xpBar = false
mgr:UpdateBarsShown()
advance(2)
enterBG()
leaveBG(false)
-- Blizzard itself reads alpha and shows or hides containers. Zero the
-- counters, then run only addon entry points.
for i = 1, #mgr.barContainers do
    local c = mgr.barContainers[i]
    c._alphaCalls, c._getAlphaCalls, c._isShownCalls = 0, 0, 0
    c._hideCalls, c._showCalls = 0, 0
end
F.ApplyBgHonorBar()
F.BgHonorStart()
F.SetHideBgHonorBar(false)
addonEvent("PLAYER_ENTERING_WORLD")
addonEvent("ZONE_CHANGED_NEW_AREA")
local a1, g1, s1, h1, sh1 = touchCounts()
check(a1 == 0, "option off from the start never calls SetAlpha on status bars")
check(g1 == 0, "option off from the start never calls GetAlpha on status bars")
check(s1 == 0, "option off from the start never calls IsShown on status bars")
check(h1 == 0 and sh1 == 0, "option off from the start never Hide/Show status bars")

-- Required: leftover empty container, option off, then turn the option on.
resetWorld()
world.xpBar = false
main._shown = true
main._alpha = 1
main.shownBarIndex = NONE
secondary._shown = false
secondary._alpha = 0
secondary.shownBarIndex = NONE
F.db.hideBgHonorBar = false
F.SetHideBgHonorBar(true)
advance(1)
check(not emptyVisible(), "turning the option on hides a leftover empty container")
check(main._alpha == 0, "leftover empty container alpha is 0 after turning the option on")

local function runLeaveCase(label, xpBar, battlefieldFirst)
    resetWorld()
    world.honorWatch = false
    world.xpBar = xpBar
    F.SetHideBgHonorBar(true)
    fireWorldEvents()
    if xpBar then
        check(barVisible(XP), label .. ": XP visible before the battleground")
    else
        check(not emptyVisible() and not honorVisible(), label .. ": no status bar before the battleground")
    end
    enterBG()
    check(not honorVisible(), label .. ": Honor hidden inside the battleground")
    if xpBar then
        check(barVisible(XP), label .. ": XP stays visible inside the battleground")
        if PRIORITY == CAMELOT_PRIORITY then
            check(containerHolds(main, HONOR), label .. ": Camelot puts Honor on Status Bar 1 in the battleground")
            check(containerHolds(secondary, XP), label .. ": Camelot puts XP on Status Bar 2 in the battleground")
        else
            check(containerHolds(main, XP), label .. ": Mainline puts XP on Status Bar 1 in the battleground")
            check(containerHolds(secondary, HONOR), label .. ": Mainline puts Honor on Status Bar 2 in the battleground")
        end
    end
    leaveBG(battlefieldFirst)
    check(not emptyVisible(), label .. ": no empty container after leaving the battleground")
    check(not honorVisible(), label .. ": Honor stays hidden after leaving the battleground")
    if xpBar then
        check(barVisible(XP), label .. ": XP stays visible after leaving the battleground")
        check(containerHolds(main, XP), label .. ": XP is on Status Bar 1 after leaving the battleground")
    elseif PRIORITY == CAMELOT_PRIORITY or PRIORITY == MAINLINE_PRIORITY then
        check(containerHolds(main, NONE), label .. ": Status Bar 1 is the empty container after leaving")
    end
end

runLeaveCase("level 60 no XP, battlefield false after leave events", false, false)
runLeaveCase("level 60 no XP, battlefield false before leave events", false, true)
runLeaveCase("with XP bar, battlefield false after leave events", true, false)
runLeaveCase("with XP bar, battlefield false before leave events", true, true)

-- Second battleground in the same session.
resetWorld()
world.honorWatch = false
world.xpBar = false
F.SetHideBgHonorBar(true)
fireWorldEvents()
enterBG()
leaveBG(false)
check(not emptyVisible(), "first battleground leave leaves no empty container")
enterBG()
check(not honorVisible(), "second battleground still hides Honor")
leaveBG(true)
check(not emptyVisible(), "second battleground leave leaves no empty container")

-- Watched reputation returns after the battleground.
resetWorld()
world.honorWatch = false
world.xpBar = false
world.watchedFaction = "Stormwind"
F.SetHideBgHonorBar(true)
fireWorldEvents()
check(barVisible(REP), "reputation visible before the battleground")
enterBG()
check(not honorVisible(), "Honor hidden in the battleground with reputation watched")
check(barVisible(REP), "reputation stays visible in the battleground")
leaveBG(false)
check(not emptyVisible(), "reputation session: no empty container after the battleground")
check(barVisible(REP), "watched reputation is visible again after the battleground")

-- /reload inside and after a battleground.
resetWorld()
world.honorWatch = false
world.xpBar = false
F.SetHideBgHonorBar(true)
fireWorldEvents()
enterBG()
check(not honorVisible(), "Honor hidden before reload inside the battleground")
F.BgHonorStart()
fireWorldEvents()
check(not honorVisible(), "/reload inside the battleground keeps Honor hidden")
check(not emptyVisible(), "/reload inside the battleground leaves no empty container")
leaveBG(false)
check(not emptyVisible(), "leave after in-BG reload leaves no empty container")
F.BgHonorStart()
fireWorldEvents()
check(not emptyVisible(), "/reload after the battleground leaves no empty container")
check(not honorVisible(), "/reload after the battleground keeps Honor hidden")

-- Turning the option off after leaving restores a wanted bar and shows no empty frame.
resetWorld()
world.honorWatch = false
world.xpBar = true
F.SetHideBgHonorBar(true)
fireWorldEvents()
enterBG()
leaveBG(false)
check(not emptyVisible(), "before toggle off: no empty container")
F.SetHideBgHonorBar(false)
advance(1)
check(not emptyVisible(), "turning the option off after leaving shows no empty frame")
check(barVisible(XP), "turning the option off after leaving restores the XP bar")

resetWorld()
world.honorWatch = true
world.xpBar = false
F.SetHideBgHonorBar(true)
fireWorldEvents()
check(not honorVisible(), "watched Honor is hidden before toggle off")
F.SetHideBgHonorBar(false)
advance(1)
check(honorVisible(), "turning the option off brings a wanted Honor bar back")
check(not emptyVisible(), "turning the option off with Honor wanted shows no empty frame")

resetWorld()
world.honorWatch = false
world.xpBar = false
world.watchedFaction = "Stormwind"
F.SetHideBgHonorBar(true)
fireWorldEvents()
enterBG()
leaveBG(true)
F.SetHideBgHonorBar(false)
advance(1)
check(barVisible(REP), "turning the option off after the battleground restores reputation")
check(not emptyVisible(), "turning the option off with reputation watched shows no empty frame")

-- Off then on, and on then off, after a battleground.
resetWorld()
world.honorWatch = false
world.xpBar = false
F.SetHideBgHonorBar(true)
fireWorldEvents()
enterBG()
leaveBG(false)
F.SetHideBgHonorBar(false)
advance(1)
check(not emptyVisible(), "off after the battleground shows no empty frame")
F.SetHideBgHonorBar(true)
advance(1)
check(not emptyVisible(), "off then on after the battleground shows no empty frame")
F.SetHideBgHonorBar(false)
advance(1)
check(not emptyVisible(), "on then off after the battleground shows no empty frame")

resetWorld()
world.honorWatch = false
world.xpBar = true
F.SetHideBgHonorBar(true)
fireWorldEvents()
enterBG()
leaveBG(true)
F.SetHideBgHonorBar(false)
F.SetHideBgHonorBar(true)
advance(1)
check(not emptyVisible(), "XP session off then on after the battleground shows no empty frame")
check(barVisible(XP), "XP session off then on keeps the XP bar visible")
F.SetHideBgHonorBar(false)
advance(1)
check(barVisible(XP), "XP session on then off restores the XP bar")
check(not emptyVisible(), "XP session on then off shows no empty frame")

-- Hypothesis B: fade-in must end hidden for either setToFinalAlpha order.
local function runFadeOrder(after)
    resetWorld()
    finalAlphaAfterScripts = after
    world.honorWatch = true
    world.xpBar = true
    F.SetHideBgHonorBar(true)
    fireWorldEvents()
    local tag = after and "final alpha after OnFinished" or "final alpha before OnFinished"
    check(not honorVisible(), tag .. ": login leaves Honor hidden")
    check(barVisible(XP), tag .. ": login leaves XP visible")
    world.honorWatch = false
    blizzardEvent()
    addonEvent("ZONE_CHANGED_NEW_AREA")
    advance(2)
    check(not emptyVisible(), tag .. ": unwatching Honor leaves no empty container")
    world.honorWatch = true
    blizzardEvent()
    advance(2)
    check(not honorVisible(), tag .. ": watching Honor again ends hidden")
end
runFadeOrder(false)
runFadeOrder(true)

-- Edit Mode still shows containers; leaving hides Honor again.
resetWorld()
world.honorWatch = true
world.xpBar = false
F.SetHideBgHonorBar(true)
fireWorldEvents()
check(not honorVisible(), "Honor hidden before Edit Mode")
_G.EditModeManagerFrame:EnterEditMode()
advance(1)
check(honorVisible(), "Edit Mode shows the Honor bar")
_G.EditModeManagerFrame:ExitEditMode()
advance(1)
check(not honorVisible(), "leaving Edit Mode hides Honor again")

-- Camelot: Honor stays on Status Bar 1 when the XP bar goes away.
PRIORITY = CAMELOT_PRIORITY
resetWorld()
world.honorWatch = true
world.xpBar = true
F.SetHideBgHonorBar(true)
fireWorldEvents()
check(containerHolds(main, HONOR), "Camelot: Honor hidden on Status Bar 1")
check(containerHolds(secondary, XP) and barVisible(XP), "Camelot: XP visible on Status Bar 2")
world.xpBar = false
blizzardEvent()
advance(2)
check(not honorVisible(), "Camelot: Honor stays hidden on Status Bar 1 after XP goes away")
check(containerHolds(main, HONOR), "Camelot: Honor remains on Status Bar 1")
check(not emptyVisible(), "Camelot: dropping XP leaves no empty container")

-- Mainline order: Honor on Status Bar 2, then moves to Status Bar 1.
PRIORITY = MAINLINE_PRIORITY
resetWorld()
world.honorWatch = true
world.xpBar = true
F.SetHideBgHonorBar(true)
fireWorldEvents()
check(containerHolds(secondary, HONOR), "Mainline: Honor hidden on Status Bar 2")
check(containerHolds(main, XP) and barVisible(XP), "Mainline: XP visible on Status Bar 1")
world.xpBar = false
blizzardEvent()
advance(2)
check(not honorVisible(), "Mainline: Honor moved to Status Bar 1 stays hidden")
check(containerHolds(main, HONOR), "Mainline: Honor is on Status Bar 1 after the move")
check(not emptyVisible(), "Mainline: moving Honor to Status Bar 1 leaves no empty container")

-- Mainline XP-plus-Honor battleground leave still hides the empty Status Bar 2.
runLeaveCase("Mainline with XP bar, battlefield false after leave events", true, false)
runLeaveCase("Mainline with XP bar, battlefield false before leave events", true, true)
PRIORITY = CAMELOT_PRIORITY

-- N1: after the option has been on, a later fade with the option off schedules no timer.
resetWorld()
world.honorWatch = true
world.xpBar = false
F.SetHideBgHonorBar(true)
fireWorldEvents()
advance(1)
F.SetHideBgHonorBar(false)
advance(1)
local afterCalls = 0
local savedAfter = _G.C_Timer.After
_G.C_Timer.After = function(sec, fn)
    afterCalls = afterCalls + 1
    savedAfter(sec, fn)
end
world.honorWatch = false
blizzardEvent()
advance(0.6)
check(afterCalls == 0, "N1: a fade with the option off schedules no defer timer")
world.honorWatch = true
blizzardEvent()
advance(0.6)
check(afterCalls == 0, "N1: watching Honor again with the option off schedules no defer timer")
_G.C_Timer.After = savedAfter

-- N2: a timer.After error does not escape, and a later fade can schedule again.
resetWorld()
world.honorWatch = true
world.xpBar = false
F.SetHideBgHonorBar(true)
fireWorldEvents()
advance(1)
_G.C_Timer.After = function()
    error("timer.After failed")
end
world.honorWatch = false
local fadeOk, fadeErr = pcall(function()
    blizzardEvent()
    advance(0.6)
end)
check(fadeOk, "N2: timer.After error does not escape the fade OnFinished hook, got " .. tostring(fadeErr))
afterCalls = 0
_G.C_Timer.After = function(sec, fn)
    afterCalls = afterCalls + 1
    savedAfter(sec, fn)
end
world.honorWatch = true
blizzardEvent()
advance(0.6)
check(afterCalls >= 1, "N2: a later fade still schedules the defer timer after timer.After failed")
advance(2)
check(not honorVisible(), "N2: Honor stays hidden after the defer timer recovers")
_G.C_Timer.After = savedAfter

check(blizzardHideShow() >= 0, "model recorded Blizzard Show/Hide from its own bar logic")

local src = io.open(ADDON .. "/HonorBar.lua", "r"):read("*a")
check(src ~= nil, "HonorBar.lua exists")
if src then
    local code = src:gsub("%-%-[^\n]*", "")
    check(not code:find(":Hide%(%)"), "honor-bar helpers never call Hide()")
    check(not code:find(":Show%(%)"), "honor-bar helpers never call Show()")
    check(code:find("SetAlpha", 1, true) ~= nil, "honor-bar helpers hide with SetAlpha")
    check(code:find("shownBarIndex", 1, true) ~= nil, "honor-bar helpers read shownBarIndex")
    check(code:find("OnUpdate", 1, true) == nil, "honor-bar helpers add no OnUpdate")
end

io.write(string.format("hide_bg_honor_bar_072: %d checks, %d failures\n", checks, fails))
if fails > 0 then
    os.exit(1)
end
