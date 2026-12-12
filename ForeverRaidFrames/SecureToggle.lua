-- ForeverRaidFrames 0.5.0: "Pinned only" and in-combat show/hide.
--
-- Pinned only (db.pinnedOnly, default false): the full raid window, including
-- the split group windows, is hidden; the pinned frames stay shown and keep
-- working. /frf pinned [on|off], the options checkbox and the icon menu row.
--
-- In combat an addon cannot Show or Hide a frame that holds secure buttons.
-- The game's own secure path can: two small buttons made with
-- SecureHandlerClickTemplate ("Raid" and "Pins"), plus two key bindings
-- (Bindings.xml, CLICK bindings). Their restricted snippets call Show/Hide on
-- frame refs, which works in combat. After combat the addon reads the real
-- IsShown state back into db.shown and db.pinnedOnly and starts or stops its
-- updates to match (PLAYER_REGEN_ENABLED). Slash commands, the options window
-- and the minimap icon are insecure, so in combat they save the change and
-- apply it when combat ends, and say to use the buttons or key bindings.
--
-- 0.5.0 review fixes (Claude, Dec 10 2026):
--   MF1 an out-of-combat click is read back too (secureClicked is set first);
--   MF2 only the left button toggles (RegisterForClicks and a button guard);
--   MF3 the buttons work from the off state in combat: "in use" marks do not
--       depend on the on/off flag, and a click in combat writes the flags the
--       screen now shows and starts or stops the updates at once;
--   the latest instruction wins (F.SecureLatestWins) and the two buttons keep
--   the same state through a frame ref to each other.
--
-- 0.6.4 (Tim, Dec 11 2026: "make it default so i can turn on/off in combat"):
-- the minimap icon's left-click now works in combat too, on by default
-- (db.secureMinimap; only an explicit false turns it off, so older saves get it
-- with no migration). A third SecureHandlerClickTemplate button
-- (ForeverRaidFramesMinimapSecure, MinimapButton.lua) sits over the minimap icon
-- and runs the same restricted snippet as the Raid button. The three buttons
-- keep one state through the frame refs sync1..sync3. /frf minimap combat off
-- puts the old (after combat only) left-click back.

local F = _G.ForeverRaidFrames
if type(F) ~= "table" then
    F = {}
    _G.ForeverRaidFrames = F
end

local function Say(msg)
    print("Forever Raid Frames: " .. msg)
end

local function DB()
    return F.db or (F.InitDB and F.InitDB()) or {}
end

function F.PinnedOnly()
    local db = F.db
    return type(db) == "table" and db.pinnedOnly == true
end

-- True when the full raid window (and its split groups) should be drawn.
function F.MainShown()
    return F.IsOn() and not F.PinnedOnly()
end

local function PinCount()
    local db = F.db
    return (type(db) == "table" and type(db.pinOrder) == "table") and #db.pinOrder or 0
end

local NO_PINS = "No pinned frames; pin a player with right-click > Pin to own frame"
-- 0.6.7 (N2): the Raid / Pins buttons are hidden by default (0.6.6).
local USE_SECURE = " To change it now, in combat, left-click the minimap icon, use the key bindings (Key Bindings > Forever Raid Frames), or show the Raid / Pins buttons from the icon menu."

-- ---------------------------------------------------------------- secure buttons

local BTN = {
    raid = "ForeverRaidFramesSecureToggleRaid",
    pins = "ForeverRaidFramesSecureTogglePins",
}
local MAX_GROUPS = 16
local MAX_PINS = 10

-- Restricted snippets. They run inside the secure click, so Show/Hide on the
-- protected frame refs is allowed in combat. Attributes (never starting with
-- "_", which restricted code cannot read):
--   button: frfshown, frfpinned (booleans kept in step out of combat)
--   pin / group window: frfused (true while that pin or split group would be
--   shown if the frames were on; it does not depend on the on/off flag)
local SNIPPET_RAID = [[
  if button ~= "LeftButton" then return end
  local on = self:GetAttribute("frfshown") and true or false
  local pinned = self:GetAttribute("frfpinned") and true or false
  local main = self:GetFrameRef("main")
  if on then
    if main then main:Hide() end
    for i = 1, 16 do
      local g = self:GetFrameRef("group" .. i)
      if g then g:Hide() end
    end
    for i = 1, 10 do
      local p = self:GetFrameRef("pin" .. i)
      if p then p:Hide() end
    end
    self:SetAttribute("frfshown", false)
  else
    for i = 1, 10 do
      local p = self:GetFrameRef("pin" .. i)
      if p and p:GetAttribute("frfused") then p:Show() end
    end
    if not pinned then
      if main then main:Show() end
      for i = 1, 16 do
        local g = self:GetFrameRef("group" .. i)
        if g and g:GetAttribute("frfused") then g:Show() end
      end
    end
    self:SetAttribute("frfshown", true)
  end
  for i = 1, 3 do
    local o = self:GetFrameRef("sync" .. i)
    if o then
      o:SetAttribute("frfshown", self:GetAttribute("frfshown"))
      o:SetAttribute("frfpinned", self:GetAttribute("frfpinned"))
    end
  end
]]

local SNIPPET_PINS = [[
  if button ~= "LeftButton" then return end
  local on = self:GetAttribute("frfshown") and true or false
  local pinned = self:GetAttribute("frfpinned") and true or false
  local main = self:GetFrameRef("main")
  if pinned and on then
    -- Pinned only off: bring the full raid back.
    if main then main:Show() end
    for i = 1, 16 do
      local g = self:GetFrameRef("group" .. i)
      if g and g:GetAttribute("frfused") then g:Show() end
    end
    self:SetAttribute("frfpinned", false)
  else
    -- Pinned only on (also turns the frames on if they were off).
    if main then main:Hide() end
    for i = 1, 16 do
      local g = self:GetFrameRef("group" .. i)
      if g then g:Hide() end
    end
    for i = 1, 10 do
      local p = self:GetFrameRef("pin" .. i)
      if p and p:GetAttribute("frfused") then p:Show() end
    end
    self:SetAttribute("frfpinned", true)
    self:SetAttribute("frfshown", true)
  end
  for i = 1, 3 do
    local o = self:GetFrameRef("sync" .. i)
    if o then
      o:SetAttribute("frfshown", self:GetAttribute("frfshown"))
      o:SetAttribute("frfpinned", self:GetAttribute("frfpinned"))
    end
  end
]]
-- 0.6.4: the minimap icon's secure left-click. A left-drag that moves the icon
-- marks frfdrag (out of combat only; drags are refused in combat), so the
-- release that ends a drag does not also toggle. Right-click: the icon menu
-- (insecure, PostClick in MinimapButton.lua); the snippet ignores it.
local SNIPPET_MINI = [[
  if button ~= "LeftButton" then return end
  if self:GetAttribute("frfdrag") then
    self:SetAttribute("frfdrag", nil)
    return
  end
]] .. SNIPPET_RAID
F.SECURE_SNIPPETS = { raid = SNIPPET_RAID, pins = SNIPPET_PINS, mini = SNIPPET_MINI }
local KINDS = { "raid", "pins", "mini" }

local buttons = {}
F.secureToggleButtons = buttons
local built = false

local function MakeToggle(kind, label, x)
    if type(_G.SecureHandlerSetFrameRef) ~= "function" then
        return nil
    end
    local ok, b = pcall(CreateFrame, "Button", BTN[kind], UIParent, "SecureHandlerClickTemplate,BackdropTemplate")
    if not ok or not b then
        ok, b = pcall(CreateFrame, "Button", BTN[kind], UIParent, "SecureHandlerClickTemplate")
    end
    if not ok or not b then
        return nil
    end
    b:SetSize(44, 20)
    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, -8)
    b:SetFrameStrata("MEDIUM")
    b:SetMovable(true)
    b:SetClampedToScreen(true)
    pcall(b.RegisterForClicks, b, "LeftButtonUp")
    pcall(b.RegisterForDrag, b, "RightButton")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.10, 0.11, 0.14, 0.9)
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlightSmall)
    fs:SetPoint("CENTER", b, "CENTER", 0, 0)
    fs:SetText(label)
    b.label = fs
    b:SetScript("OnDragStart", function(self)
        if F.InLockdown() then
            return
        end
        self:StartMoving()
    end)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if F.InLockdown() then
            return
        end
        F.SaveTogglePlace()
    end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        if kind == "raid" then
            GameTooltip:SetText("Toggle raid frames (works in combat)")
        else
            GameTooltip:SetText("Toggle pinned only (works in combat)")
        end
        GameTooltip:AddLine("Left-click toggles. Right-drag moves both buttons.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
    -- After the secure click. The click is always read back (MF1: an out of
    -- combat click used to skip the read back and the next push wrote the old
    -- flags over the new state). Out of combat the sync runs right away; in
    -- combat the flags are made to match the screen now and the read back and
    -- layout wait for PLAYER_REGEN_ENABLED.
    b:HookScript("PostClick", function(self)
        F.secureClicked = true
        if F.InLockdown() then
            F.SecureClickInCombat(self)
            return
        end
        if F.SyncSecureToggles then
            F.SyncSecureToggles("click")
        end
    end)
    b:SetAttribute("_onclick", F.SECURE_SNIPPETS[kind])
    buttons[kind] = b
    return b
end

function F.SaveTogglePlace()
    local b = buttons.raid
    local db = F.db
    if not b or not db or F.InLockdown() then
        return
    end
    local W = UIParent:GetWidth()
    local H = UIParent:GetHeight()
    local l, t = b:GetLeft(), b:GetTop()
    if type(W) == "number" and type(H) == "number" and W > 0 and H > 0 and type(l) == "number" and type(t) == "number" then
        db.togglePos = { fx = math.max(0, math.min(1, l / W)), fy = math.max(0, math.min(1, t / H)) }
        F.Save()
    end
end

local function PlaceToggles()
    local b = buttons.raid
    local db = F.db
    if not b or F.InLockdown() then
        return
    end
    local pos = db and db.togglePos
    if type(pos) == "table" and type(pos.fx) == "number" and type(pos.fy) == "number" then
        local W, H = UIParent:GetWidth(), UIParent:GetHeight()
        if type(W) == "number" and type(H) == "number" then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.fx * W, pos.fy * H)
        end
    end
end

-- Frame refs for the snippets. Out of combat only.
function F.RefreshSecureRefs()
    if not built or F.InLockdown() then
        return
    end
    for _, kind in ipairs(KINDS) do
        local b = buttons[kind]
        if b then
            if F.root then
                _G.SecureHandlerSetFrameRef(b, "main", F.root)
            end
            local groups = F.groupWins or {}
            for col = 1, MAX_GROUPS do
                if groups[col] then
                    _G.SecureHandlerSetFrameRef(b, "group" .. col, groups[col])
                end
            end
            for slot = 1, MAX_PINS do
                local p = _G["ForeverRaidFramesPin" .. slot]
                if p then
                    _G.SecureHandlerSetFrameRef(b, "pin" .. slot, p)
                end
            end
            -- The other toggle buttons: a click keeps all their states the same
            -- (0.6.4: sync1..sync3, the minimap icon's secure button included).
            local n = 0
            for _, k2 in ipairs(KINDS) do
                local o = buttons[k2]
                if o and k2 ~= kind then
                    n = n + 1
                    _G.SecureHandlerSetFrameRef(b, "sync" .. n, o)
                end
            end
        end
    end
end

-- Out of combat: make the button attributes and the "in use" marks match the
-- saved flags and what is really laid out.
function F.PushSecureState()
    if not built or F.InLockdown() then
        return
    end
    local on = F.IsOn()
    local pinned = F.PinnedOnly()
    for _, kind in ipairs(KINDS) do
        local b = buttons[kind]
        if b then
            b:SetAttribute("frfshown", on)
            b:SetAttribute("frfpinned", pinned)
        end
    end
    local db = F.db or {}
    local order = db.pinOrder or {}
    for slot = 1, MAX_PINS do
        local p = _G["ForeverRaidFramesPin" .. slot]
        if p then
            -- 0.5.0 review MF3: "would be shown if the frames were on", whatever
            -- the on/off flag is now, so a click from the off state brings them.
            p:SetAttribute("frfused", order[slot] and true or false)
        end
    end
    -- gw.frfLaid is set by the layout (Frames.lua): the group has a place in the
    -- current split layout. It does not follow the window's own shown flag,
    -- which a secure hide clears.
    local split = db.split == true
    for _, gw in pairs(F.groupWins or {}) do
        gw:SetAttribute("frfused", (split and gw.frfLaid == true) and true or false)
    end
    F.RefreshSecureRefs()
    -- 0.6.6 (Tim, Dec 11 2026: "make a toggle to show them within the addon
    -- icon"): the two buttons are hidden by default; only an explicit true shows
    -- them (the icon menu row or /frf pinned buttons).
    local show = db.secureButtons == true
    for _, kind in ipairs({ "raid", "pins" }) do
        local b = buttons[kind]
        if b then
            if show then b:Show() else b:Hide() end
            if b.label then
                if kind == "raid" then
                    b.label:SetText(on and "Raid" or "Raid: off")
                else
                    b.label:SetText(pinned and "Pins: only" or "Pins")
                end
            end
        end
    end
    -- 0.6.4: the minimap icon's secure button follows the icon (place, shown).
    if F.PlaceMinimapSecure then
        F.PlaceMinimapSecure()
    end
end

-- Create the toggle buttons (out of combat). Returns true when they exist.
-- 0.6.4: the minimap icon's secure button (out of combat; retried until made).
local function EnsureMini()
    if buttons.mini or F.InLockdown() or not F.MakeMinimapSecure then
        return
    end
    local m = F.MakeMinimapSecure(SNIPPET_MINI)
    if m then
        buttons.mini = m
        F.RefreshSecureRefs()
    end
end

function F.EnsureSecureToggles()
    if built then
        EnsureMini()
        return true
    end
    if F.InLockdown() then
        F.pendingSecure = true
        return false
    end
    if type(_G.SecureHandlerSetFrameRef) ~= "function" then
        F.secureTogglesMissing = true
        return false
    end
    local a = MakeToggle("raid", "Raid", 420)
    local b = MakeToggle("pins", "Pins", 466)
    if not a or not b then
        F.secureTogglesMissing = true
        return false
    end
    -- The second button follows the first.
    b:ClearAllPoints()
    b:SetPoint("LEFT", a, "RIGHT", 2, 0)
    built = true
    PlaceToggles()
    EnsureMini()
    return true
end

-- ---------------------------------------------------------------- read back

local function RootShown()
    return F.root ~= nil and F.root:IsShown() == true
end

local function AnyPinShown()
    local db = F.db or {}
    local n = (type(db.pinOrder) == "table") and #db.pinOrder or 0
    for slot = 1, n do
        local p = _G["ForeverRaidFramesPin" .. slot]
        if p and p:IsShown() then
            return true
        end
    end
    return false
end

-- After combat (or after an out-of-combat secure click): copy what the secure
-- buttons really did into db.shown and db.pinnedOnly. Returns true if a flag changed.
function F.ReadBackSecureState()
    if not built or not F.db or not F.secureClicked then
        return false
    end
    F.secureClicked = nil
    local db = F.db
    local wasOn, wasPinned = F.IsOn(), F.PinnedOnly()
    local before = F.secureBefore
    F.secureBefore = nil
    if before then
        -- A click in combat already wrote the flags; compare with what they were.
        wasOn, wasPinned = before.on, before.pinned
    end
    local on, pinned
    if RootShown() then
        on, pinned = true, false
    elseif AnyPinShown() then
        on, pinned = true, true
    else
        -- Nothing visible: either off, or pinned only with no pins. The
        -- buttons' own attributes tell which.
        local b = buttons.raid
        local a = b and b:GetAttribute("frfshown")
        on = a and true or false
        pinned = (b and b:GetAttribute("frfpinned")) and true or false
        if not on then
            pinned = wasPinned
        end
    end
    if on == wasOn and pinned == wasPinned then
        if before then
            db.shown = on
            db.pinnedOnly = pinned
            F.Save()
        end
        return false
    end
    db.shown = on
    db.pinnedOnly = pinned
    F.Save()
    F.Log("secure", "read back shown=" .. tostring(on) .. " pinnedOnly=" .. tostring(pinned))
    return true
end

-- In combat, right after a secure click (PostClick). The click already showed or
-- hid the frames; make the insecure flags and the updates match what the screen
-- now shows (0.5.0 review MF3), so a click that turns the frames on in combat
-- repaints them, and one that turns them off stops the work. Only addon data
-- and the event registration are touched: both are allowed in combat. The read
-- back and the layout still run when combat ends (secureClicked / secureBefore).
function F.SecureClickInCombat(btn)
    local db = F.db
    if type(db) ~= "table" or not btn then
        return
    end
    if not F.secureBefore then
        F.secureBefore = { on = F.IsOn(), pinned = F.PinnedOnly() }
    end
    local on = btn:GetAttribute("frfshown") and true or false
    local pinned = btn:GetAttribute("frfpinned") and true or false
    db.shown = on
    db.pinnedOnly = pinned
    F.Save()
    if F.ApplyEventState then
        F.ApplyEventState()
    end
    if on and F.UpdateDisplays then
        F.UpdateDisplays()
    end
end

-- A slash command, the options window, the icon menu or the minimap icon that
-- changes on/off or Pinned only in combat is newer than any earlier secure click:
-- drop the pending read back so the saved flags win when combat ends.
function F.SecureLatestWins()
    F.secureClicked = nil
    F.secureBefore = nil
end

-- Bring the saved flags, events and frames in line after a secure click.
function F.SyncSecureToggles(why)
    if F.InLockdown() then
        return
    end
    local changed = F.ReadBackSecureState()
    if F.ApplyEventState then
        F.ApplyEventState()
    end
    if F.IsOn() then
        if changed and F.ApplySecure then
            F.ApplySecure()
        end
    else
        if F.HideFrames then
            F.HideFrames()
        end
    end
    F.PushSecureState()
    if F.RefreshSettings then
        F.RefreshSettings()
    end
    if changed then
        local state
        if not F.IsOn() then
            state = "off. Nothing runs until they are shown again."
        elseif F.PinnedOnly() then
            state = "pinned only: the full raid is hidden, pinned frames stay."
        else
            state = "on."
        end
        Say("raid frames " .. state)
    end
end

-- ---------------------------------------------------------------- pinned only

local function NoPinsNote()
    if F.PinnedOnly() and F.IsOn() and PinCount() == 0 then
        Say(NO_PINS .. ".")
    end
end

-- Out of combat: apply the saved flags to the frames.
function F.ApplyPinnedOnly()
    if F.InLockdown() then
        F.pendingSecure = true
        return
    end
    if not F.IsOn() then
        return
    end
    if F.root then
        if F.PinnedOnly() then
            F.root:Hide()
        else
            F.root:Show()
        end
    end
    F.PushSecureState()
end

function F.SetPinnedOnly(on, quiet)
    local db = DB()
    on = on and true or false
    local changed = (db.pinnedOnly == true) ~= on
    db.pinnedOnly = on
    F.Save()
    local word = on and "on" or "off"
    if F.InLockdown() then
        F.SecureLatestWins()
        F.pendingSecure = true
        if not quiet then
            Say("Pinned only " .. word .. " is saved; it changes when you leave combat." .. USE_SECURE)
        end
        return
    end
    if F.IsOn() then
        if F.ApplySecure then
            F.ApplySecure()
        end
        F.ApplyPinnedOnly()
    else
        F.PushSecureState()
    end
    if not quiet and changed then
        if on then
            Say("Pinned only on: the full raid is hidden; pinned frames stay." .. (F.IsOn() and "" or " (The frames are off right now.)"))
        else
            Say("Pinned only off: the full raid is shown again.")
        end
    end
    if on then
        NoPinsNote()
    end
    if F.RefreshSettings then
        F.RefreshSettings()
    end
end

function F.PinnedCommand(rest)
    rest = string.lower(rest or "")
    rest = string.gsub(rest, "^%s+", "")
    rest = string.gsub(rest, "%s+$", "")
    local on
    if rest == "" or rest == "toggle" then
        on = not F.PinnedOnly()
    elseif rest == "on" then
        on = true
    elseif rest == "off" then
        on = false
    elseif rest == "buttons" or rest == "buttons on" or rest == "buttons off" then
        local db = DB()
        local show = rest ~= "buttons off"
        if rest == "buttons" then
            show = not F.SecureButtonsShown()
        end
        db.secureButtons = show
        F.Save()
        if F.InLockdown() then
            F.pendingSecure = true
            -- 0.6.7 (SF1): with the frames off, keep PLAYER_REGEN_ENABLED
            -- registered so the change applies when combat ends.
            -- 0.6.8 (Claude's 0.6.7 nit N1): only when the frames are off; with
            -- them on, PLAYER_REGEN_ENABLED is already registered and
            -- ApplyEventState would restart the cooldown flash scan.
            if not F.IsOn() and F.ApplyEventState then
                F.ApplyEventState()
            end
            Say("toggle buttons " .. (show and "shown" or "hidden") .. " when you leave combat.")
        else
            F.PushSecureState()
            Say("toggle buttons " .. (show and "shown." or "hidden. The key bindings still work."))
        end
        return
    else
        Say("unknown Pinned only command. Try /frf pinned, /frf pinned on, /frf pinned off, /frf pinned buttons.")
        return
    end
    F.SetPinnedOnly(on)
end

-- Called from ApplySecure's IsOn branch, after the layout (out of combat).
function F.AfterSecureLayout()
    F.EnsureSecureToggles()
    if F.root then
        if F.PinnedOnly() then
            F.root:Hide()
        end
    end
    F.PushSecureState()
end

-- Called from ToggleWindow (insecure on/off), after it did its own work.
function F.AfterToggleWindow(show)
    if F.InLockdown() then
        Say("To show or hide them now, in combat, left-click the minimap icon, use the key bindings (Key Bindings > Forever Raid Frames), or show the Raid / Pins buttons from the icon menu.")
        return
    end
    if show and F.PinnedOnly() and F.root then
        F.root:Hide()
        NoPinsNote()
    end
    F.PushSecureState()
end

-- Called from PLAYER_REGEN_ENABLED before the queued secure apply.
function F.SecureCombatEnd()
    if F.InLockdown() then
        return
    end
    F.EnsureSecureToggles()
    -- 0.6.4: the minimap icon moved or changed in combat; follow it now.
    if F.minimapSecureLater and F.PlaceMinimapSecure then
        F.PlaceMinimapSecure()
    end
    if F.ReadBackSecureState() then
        if F.ApplyEventState then
            F.ApplyEventState()
        end
        if F.IsOn() then
            -- Turned on, or taken out of Pinned only, in combat by a secure toggle:
            -- lay out and update now.
            F.pendingSecure = true
        end
        if not F.IsOn() and F.HideFrames then
            F.HideFrames()
        end
    end
end

-- 0.6.6: true when the two Raid / Pins buttons are shown (hidden by default).
function F.SecureButtonsShown()
    local db = F.db
    return type(db) == "table" and db.secureButtons == true
end

-- 0.6.6: the minimap icon menu row "Raid / Pins buttons" (IconMenu.lua).
function F.ToggleSecureButtons()
    F.PinnedCommand(F.SecureButtonsShown() and "buttons off" or "buttons on")
end

-- 0.6.4: /frf minimap combat [on|off]. On (the default): the minimap icon's
-- left-click shows or hides the frames in combat too. Off: the old insecure
-- left-click (in combat it is saved and applied when combat ends).
function F.SecureMinimapOn()
    local db = F.db
    return not (type(db) == "table" and db.secureMinimap == false)
end

function F.MinimapCommand(rest)
    rest = string.lower(rest or "")
    rest = string.gsub(rest, "^%s+", "")
    rest = string.gsub(rest, "%s+$", "")
    local db = DB()
    local on
    if rest == "combat" or rest == "combat toggle" then
        on = not F.SecureMinimapOn()
    elseif rest == "combat on" then
        on = true
    elseif rest == "combat off" then
        on = false
    else
        Say("minimap left-click in combat is " .. (F.SecureMinimapOn() and "on" or "off") .. ". Try /frf minimap combat on or /frf minimap combat off.")
        return
    end
    db.secureMinimap = on
    F.Save()
    if F.InLockdown() then
        F.pendingSecure = true
        -- 0.6.7 (SF1): with the frames off, keep PLAYER_REGEN_ENABLED registered.
        -- 0.6.8 (Claude's 0.6.7 nit N1): only when the frames are off (see
        -- PinnedCommand above).
        if not F.IsOn() and F.ApplyEventState then
            F.ApplyEventState()
        end
        Say("minimap left-click in combat " .. (on and "on" or "off") .. " when you leave combat.")
        return
    end
    F.EnsureSecureToggles()
    F.PushSecureState()
    if on then
        Say("minimap left-click in combat on: it shows or hides the frames in combat too.")
    else
        Say("minimap left-click in combat off: in combat a left-click is saved and applied when combat ends.")
    end
end

-- Called at PLAYER_LOGIN, after the frames are set up.
function F.SecureToggleStart()
    if F.EnsureSecureToggles() then
        F.PushSecureState()
    end
end

_G.BINDING_HEADER_FOREVERRAIDFRAMES = "Forever Raid Frames"
_G["BINDING_NAME_CLICK ForeverRaidFramesSecureToggleRaid:LeftButton"] = "Toggle raid frames"
_G["BINDING_NAME_CLICK ForeverRaidFramesSecureTogglePins:LeftButton"] = "Toggle pinned only"
