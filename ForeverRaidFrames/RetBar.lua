-- ForeverRaidFrames 0.5.0 — Ret rotation helper bar (paladin).
-- A 3 x 3 grid of SecureActionButtons, one fixed spell per button (cast by the
-- client's spell name = the highest rank you know). The click comes from you;
-- the addon never casts, never clicks and never presses keys.
--
-- Rules (lessons 1, 33, 35, 62):
--  * Off (the default) = nothing at all: no frames are built, no events are
--    registered, no OnUpdate runs.
--  * Secure buttons are created, given attributes, moved, sized, shown and
--    hidden only out of combat. A change asked for in combat is queued and
--    applied on PLAYER_REGEN_ENABLED.
--  * In combat only our own textures change (glows, gray, notice text) and our
--    own plain overlay frames on UIParent are shown or hidden. The overlays are
--    placed out of combat from the saved bar place (never anchored to a secure
--    button).
--  * Every unit and aura value goes through F.Plain (issecretvalue). Cooldowns
--    in combat come from the NeverSecret isActive / isOnGCD fields.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local RP = _G.ForeverRaidFrames_RetPlan

local BAR = "ForeverRaidFramesRetBar"
local PANEL = "ForeverRaidFramesRetPanel"
local GCD_MAX = 1.51
local TICK = 0.2
local SOUND_GAP = 2.0
local BUFF_SCAN_MAX = 40

local GOLD = { 1.00, 0.82, 0.20 }
local ALT = { 0.35, 0.90, 1.00 }
local GLOW_PX = 3

local retEv = CreateFrame("Frame", "ForeverRaidFramesRetEvents")
F.retEventFrame = retEv

local bar, grip, notice, panel
local buttons = {}   -- key -> secure button
local overlays = {}  -- key -> plain frame on UIParent (the enlarged highlight)
local resolved = {}  -- key -> { known, name, icon, id }
local sealNames = {} -- key -> localized seal name
local sealIds = {}   -- spell id -> seal key
local echoName = RP.ECHO_COMMAND_NAME
local localizedTypes = {}

local R = {
    built = false, pending = false, pendingHide = false, inCombat = false,
    seal = nil, sealSrc = "none", castSeal = nil,
    echo = 0, echoSrc = "none", est = 0, estAt = 0, echoSeen = false, echoTalent = false,
    casting = false, interruptible = nil, castEvents = 0, castTag = "none",
    creature = nil, creatureTag = "none", howUsable = nil,
    lines = "", soundAt = {}, acc = 0, unitEvents = false,
    paint = {}, next = nil, evals = 0,
}
F.retState = R

local function Plain(v)
    return F.Plain(v)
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
    if type(GetTime) ~= "function" then
        return 0
    end
    local t = GetTime()
    local p, tag = Plain(t)
    if tag == "ok" and type(p) == "number" then
        return p
    end
    return 0
end

function F.RetDB()
    local db = F.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.ret) ~= "table" then
        db.ret = RP.NormalizeDB(db.ret)
    end
    return db.ret
end

function F.RetOn()
    local r = F.RetDB()
    return r ~= nil and r.on == true
end

local function Say(msg)
    print("Forever Raid Frames: " .. msg)
end

-- ---------------------------------------------------------------- spells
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

local function SpellInfo(idOrName)
    local S = _G.C_Spell
    if type(S) ~= "table" or type(S.GetSpellInfo) ~= "function" then
        return nil
    end
    local ok, info = pcall(S.GetSpellInfo, idOrName)
    if not ok or info == nil then
        return nil
    end
    local name, id, icon = Field(info, "name"), Field(info, "spellID"), Field(info, "iconID")
    if icon == nil and id ~= nil and type(S.GetSpellTexture) == "function" then
        local ok2, tex = pcall(S.GetSpellTexture, id)
        if ok2 then
            icon = Plain(tex)
        end
    end
    return {
        name = (type(name) == "string" and name ~= "") and name or nil,
        id = type(id) == "number" and id or nil,
        icon = (type(icon) == "number" or type(icon) == "string") and icon or nil,
    }
end

local function Resolve(def)
    local anyAnswer = false
    for i = 1, #def.ids do
        local known = IsKnown(def.ids[i])
        if known ~= nil then
            anyAnswer = true
        end
        if known == true then
            local info = SpellInfo(def.ids[i]) or {}
            return { known = true, id = def.ids[i], name = info.name or def.name, icon = info.icon }
        end
    end
    local byName = SpellInfo(def.name)
    if byName and byName.id then
        local known = IsKnown(byName.id)
        if known ~= nil then
            anyAnswer = true
        end
        if known == true then
            return { known = true, id = byName.id, name = byName.name or def.name, icon = byName.icon }
        end
    end
    if not anyAnswer then
        -- No spellbook API answered: keep the button; the game decides.
        return { known = true, name = def.name, icon = byName and byName.icon or nil, unverified = true }
    end
    return { known = false, name = def.name, icon = byName and byName.icon or nil }
end

local function ResolveAll()
    resolved = {}
    sealIds = {}
    for i = 1, #RP.SPELLS do
        local def = RP.SPELLS[i]
        resolved[def.key] = Resolve(def)
    end
    for _, key in ipairs(RP.SEAL_KEYS) do
        local def = RP.BY_KEY[key]
        sealNames[key] = (resolved[key] and resolved[key].name) or def.name
        for j = 1, #def.ids do
            sealIds[def.ids[j]] = key
        end
    end
    local e = SpellInfo(RP.ECHO_COMMAND_ID)
    echoName = (e and e.name) or RP.ECHO_COMMAND_NAME
    R.echoTalent = IsKnown(RP.UNSEALED_WRATH_ID) == true
    local CI = _G.C_CreatureInfo
    if type(CI) == "table" and type(CI.GetCreatureTypeInfo) == "function" then
        for key, id in pairs({ undead = RP.CREATURE_UNDEAD, demon = RP.CREATURE_DEMON }) do
            local ok, info = pcall(CI.GetCreatureTypeInfo, id)
            if ok and info ~= nil then
                local n = Field(info, "name")
                if type(n) == "string" then
                    localizedTypes[key] = n
                end
            end
        end
    end
    F.retResolved = resolved
end

-- "ready" | "cooldown" | nil (cannot tell). Same reading as the cooldown flash
-- (lesson 33): a plain duration when there is one, else isActive / isOnGCD.
local function CooldownState(id)
    local S = _G.C_Spell
    if id == nil or type(S) ~= "table" or type(S.GetSpellCooldown) ~= "function" then
        return nil
    end
    local ok, info = pcall(S.GetSpellCooldown, id)
    if not ok or info == nil then
        return nil
    end
    local duration = Field(info, "duration")
    if type(duration) == "number" then
        return duration <= GCD_MAX and "ready" or "cooldown"
    end
    local active = Field(info, "isActive")
    local onGCD = Field(info, "isOnGCD")
    if active == false or onGCD == true then
        return "ready"
    end
    if active == true then
        return "cooldown"
    end
    return nil
end

local function Usable(r)
    local S = _G.C_Spell
    if not r or type(S) ~= "table" or type(S.IsSpellUsable) ~= "function" then
        return nil
    end
    local ok, usable = pcall(S.IsSpellUsable, r.id or r.name)
    if not ok then
        return nil
    end
    local p, tag = Plain(usable)
    if tag ~= "ok" then
        return nil
    end
    return p == true
end

-- ---------------------------------------------------------------- readings
local function ScanBuffs()
    local seal, echo, sawSecret = nil, nil, false
    if not F.ReadPlayerBuff then
        return nil, nil, true
    end
    for i = 1, BUFF_SCAN_MAX do
        local st, aura = F.ReadPlayerBuff(i)
        if st == "end" then
            break
        end
        if st == "error" or st == "blocked" then
            sawSecret = true
            break
        end
        if st == "secret" then
            sawSecret = true
        elseif st == "ok" then
            local name = Field(aura, "name")
            local sid = Field(aura, "spellId")
            if sid == RP.ECHO_COMMAND_ID or (type(name) == "string" and name == echoName) then
                local apps = Field(aura, "applications")
                echo = (type(apps) == "number" and apps > 0) and apps or 1
            elseif type(sid) == "number" and sealIds[sid] then
                seal = sealIds[sid]
            elseif type(name) == "string" then
                for key, n in pairs(sealNames) do
                    if n == name then
                        seal = key
                    end
                end
                if not seal then
                    for j = 1, #RP.OTHER_SEALS do
                        if RP.OTHER_SEALS[j] == name then
                            seal = "other"
                        end
                    end
                end
            end
        end
    end
    return seal, echo, sawSecret
end

local function ReadSealAndEcho()
    local seal, echo, sawSecret = ScanBuffs()
    if seal then
        R.seal, R.sealSrc = seal, "aura"
    elseif sawSecret and R.castSeal then
        R.seal, R.sealSrc = R.castSeal, "cast"
    elseif sawSecret then
        R.seal, R.sealSrc = nil, "unknown"
    else
        R.seal, R.sealSrc = nil, "aura"
    end
    if echo then
        R.echo, R.echoSrc, R.echoSeen = echo, "aura", true
        R.est, R.estAt = echo, Now()
    elseif not sawSecret then
        R.echo, R.echoSrc = 0, "aura"
        R.est = 0
    else
        if R.est > 0 and Now() - R.estAt > RP.ECHO_DURATION then
            R.est = 0
        end
        R.echo, R.echoSrc = R.est, "est"
    end
end

local function ReadTarget()
    local ex = UnitExists and Plain(UnitExists("target")) == true
    if not ex then
        return false
    end
    local canAttack = _G.UnitCanAttack -- two unit tokens (lesson 25)
    local can = canAttack and Plain(canAttack("player", "target")) == true
    local dead = UnitIsDead and Plain(UnitIsDead("target")) == true
    return can and not dead
end

local function ReadCreature()
    local creatureType = _G.UnitCreatureType
    if type(creatureType) ~= "function" then
        R.creature, R.creatureTag = nil, "none"
        return
    end
    local ok, name, id = pcall(creatureType, "target")
    if not ok then
        R.creature, R.creatureTag = nil, "error"
        return
    end
    local n, nTag = Plain(name)
    local i, iTag = Plain(id)
    if nTag == "secret" or iTag == "secret" then
        R.creature, R.creatureTag = nil, "secret"
        return
    end
    R.creature = RP.ClassifyCreature(n, i, localizedTypes)
    R.creatureTag = R.creature and "ok" or "nil"
end

-- Is the target casting or channeling right now? A secret first return still
-- means "yes"; notInterruptible is used only when it is plain.
local function QueryCast()
    local casting, interruptible, tag = false, nil, "none"
    local function try(fn, niIndex)
        if type(fn) ~= "function" then
            return false
        end
        local res = { pcall(fn, "target") }
        if not res[1] then
            tag = "error"
            return false
        end
        local first = res[2]
        -- Never compare first itself: a secret spell name errors on == nil.
        -- A secret name still means a cast is happening.
        local _, t = Plain(first)
        if t == "nil" then
            return false
        end
        tag = t
        local ni, niTag = Plain(res[niIndex + 1])
        if niTag == "ok" and type(ni) == "boolean" then
            interruptible = not ni
        end
        return true
    end
    if try(_G.UnitCastingInfo, 8) or try(_G.UnitChannelInfo, 7) then
        casting = true
    end
    return casting, interruptible, tag
end

-- ---------------------------------------------------------------- frames
local function NewGlow(btn, color, sub)
    local g = {}
    for e = 1, 4 do
        local t = btn:CreateTexture(nil, "OVERLAY")
        t:SetDrawLayer("OVERLAY", sub)
        t:SetColorTexture(color[1], color[2], color[3], 1)
        t:Hide()
        g[e] = t
    end
    g[1]:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    g[1]:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    g[1]:SetHeight(GLOW_PX)
    g[2]:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    g[2]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    g[2]:SetHeight(GLOW_PX)
    g[3]:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    g[3]:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
    g[3]:SetWidth(GLOW_PX)
    g[4]:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 0, 0)
    g[4]:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
    g[4]:SetWidth(GLOW_PX)
    return g
end

local function ShowGlow(g, on)
    for e = 1, 4 do
        if on then g[e]:Show() else g[e]:Hide() end
    end
end

local function SaveSpot()
    if not bar or F.InLockdown() then
        return
    end
    local left, lTag = Plain(bar:GetLeft())
    local top, tTag = Plain(bar:GetTop())
    local W = UIParent and Plain(UIParent:GetWidth())
    local H = UIParent and Plain(UIParent:GetHeight())
    if lTag ~= "ok" or tTag ~= "ok" or type(left) ~= "number" or type(top) ~= "number"
        or type(W) ~= "number" or type(H) ~= "number" or W <= 0 or H <= 0 then
        return
    end
    local r = F.RetDB()
    r.fx = math.max(0, math.min(1, left / W))
    r.fy = math.max(0, math.min(1, top / H))
    F.Save()
    F.Log("ret", "moved")
end

local function Build()
    if bar then
        return true
    end
    if F.InLockdown() then
        R.pending = true
        return false
    end
    bar = CreateFrame("Frame", BAR, UIParent)
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:Hide()
    grip = CreateFrame("Frame", BAR .. "Grip", bar)
    grip:EnableMouse(true)
    grip:RegisterForDrag("LeftButton")
    local gbg = grip:CreateTexture(nil, "BACKGROUND")
    gbg:SetAllPoints()
    gbg:SetColorTexture(0.10, 0.12, 0.15, 0.85)
    local glabel = grip:CreateFontString(nil, "OVERLAY")
    glabel:SetFontObject(GameFontHighlightSmall)
    glabel:SetPoint("CENTER")
    glabel:SetText("Ret")
    grip.label = glabel
    grip:SetScript("OnDragStart", function()
        local r = F.RetDB()
        if F.InLockdown() or (r and r.lock) then
            return
        end
        bar:StartMoving()
    end)
    grip:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        SaveSpot()
        F.RetApplySecure()
    end)
    grip:SetScript("OnEnter", function(self)
        if not F.ShowOwnTip then
            return
        end
        local r = F.RetDB()
        local lines = { "Ret rotation bar" }
        if r and r.lock then
            lines[#lines + 1] = { "Locked. /frf ret unlock to move it.", 0.8, 0.8, 0.8 }
        else
            lines[#lines + 1] = { "Drag here to move (out of combat). /frf ret lock", 0.8, 0.8, 0.8 }
        end
        F.ShowOwnTip(self, lines)
    end)
    grip:SetScript("OnLeave", function()
        if F.HideOwnTip then
            F.HideOwnTip()
        end
    end)
    for i = 1, #RP.SPELLS do
        local def = RP.SPELLS[i]
        local btn = CreateFrame("Button", BAR .. "_" .. def.key, bar, "SecureActionButtonTemplate")
        btn:RegisterForClicks("AnyUp")
        -- 0.6.3: run on mouse-up whatever ActionButtonUseKeyDown says (see SpellBar.lua).
        btn:SetAttribute("useOnKeyDown", false)
        local edge = btn:CreateTexture(nil, "BACKGROUND")
        edge:SetAllPoints()
        edge:SetColorTexture(0.05, 0.05, 0.06, 1)
        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
        btn.icon = icon
        local dim = btn:CreateTexture(nil, "OVERLAY")
        dim:SetDrawLayer("OVERLAY", 1)
        dim:SetAllPoints(icon)
        dim:SetColorTexture(0, 0, 0, 0.55)
        dim:Hide()
        btn.dim = dim
        local text = btn:CreateFontString(nil, "OVERLAY")
        text:SetFontObject(GameFontHighlightSmall)
        text:SetPoint("CENTER")
        text:SetWordWrap(false)
        btn.text = text
        btn.glow = NewGlow(btn, GOLD, 4)
        btn.alt = NewGlow(btn, ALT, 3)
        btn._key = def.key
        btn:SetScript("OnEnter", function(self)
            local r = resolved[self._key]
            if not r or not F.ShowOwnTip then
                return
            end
            F.ShowOwnTip(self, {
                (type(r.name) == "string") and r.name or "",
                { "Click to cast (highest rank you know).", 0.8, 0.8, 0.8 },
            })
        end)
        btn:SetScript("OnLeave", function()
            if F.HideOwnTip then
                F.HideOwnTip()
            end
        end)
        buttons[def.key] = btn
        -- The enlarged highlight: a plain frame on UIParent, never anchored to
        -- the secure button (lesson 35), mouse off so the click reaches the button.
        local ov = CreateFrame("Frame", BAR .. "Big_" .. def.key, UIParent)
        ov:SetFrameStrata("HIGH")
        ov:EnableMouse(false)
        local obg = ov:CreateTexture(nil, "BACKGROUND")
        obg:SetAllPoints()
        obg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        local oic = ov:CreateTexture(nil, "ARTWORK")
        oic:SetPoint("TOPLEFT", ov, "TOPLEFT", GLOW_PX, -GLOW_PX)
        oic:SetPoint("BOTTOMRIGHT", ov, "BOTTOMRIGHT", -GLOW_PX, GLOW_PX)
        ov.icon = oic
        ov:Hide()
        overlays[def.key] = ov
    end
    notice = CreateFrame("Frame", BAR .. "Notice", UIParent)
    notice:SetFrameStrata("HIGH")
    notice:EnableMouse(false)
    local nfs = notice:CreateFontString(nil, "OVERLAY")
    nfs:SetFontObject(GameFontNormalLarge)
    nfs:SetAllPoints()
    nfs:SetJustifyH("CENTER")
    nfs:SetJustifyV("BOTTOM")
    nfs:SetTextColor(1.0, 0.85, 0.35, 1)
    notice.text = nfs
    notice:Hide()
    F.retBar, F.retButtons, F.retOverlays, F.retNotice = bar, buttons, overlays, notice
    return true
end

local function ApplyAttributes(btn, r)
    btn:SetAttribute("*type1", nil)
    btn:SetAttribute("*spell1", nil)
    if r and r.known and type(r.name) == "string" then
        btn:SetAttribute("*type1", "spell")
        btn:SetAttribute("*spell1", r.name)
    end
end

local function ClearPaint()
    for key, btn in pairs(buttons) do
        ShowGlow(btn.glow, false)
        ShowGlow(btn.alt, false)
        btn.dim:Hide()
        if btn.icon.SetDesaturated then
            btn.icon:SetDesaturated(false)
        end
        if overlays[key] then
            overlays[key]:Hide()
        end
    end
    R.paint = {}
    R.next = nil
    if notice then
        notice:Hide()
        notice.text:SetText("")
    end
    R.lines = ""
end

-- Out of combat only: build, resolve spells, place and size everything.
function F.RetApplySecure()
    if not F.RetOn() then
        return false
    end
    if F.InLockdown() then
        R.pending = true
        F.Log("ret", "queued secure apply")
        return false
    end
    if not Build() then
        return false
    end
    R.pending = false
    ResolveAll()
    local r = F.RetDB()
    local g = RP.GridRects(r.size)
    local W = Plain(UIParent:GetWidth())
    local H = Plain(UIParent:GetHeight())
    W = (type(W) == "number" and W > 0) and W or 1024
    H = (type(H) == "number" and H > 0) and H or 768
    local fx, fy = r.fx, r.fy
    if fx == nil or fy == nil then
        fx, fy = RP.DefaultFractions(g.w, W)
    end
    local left, top = fx * W, fy * H
    bar:SetSize(g.w, g.h)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    grip:ClearAllPoints()
    grip:SetPoint("TOPLEFT", bar, "TOPLEFT", g.grip.x, -g.grip.y)
    grip:SetSize(g.grip.w, g.grip.h)
    local shownCount = 0
    for i = 1, #RP.SPELLS do
        local def = RP.SPELLS[i]
        local btn, res, cell = buttons[def.key], resolved[def.key], g.cells[def.key]
        ApplyAttributes(btn, res)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", bar, "TOPLEFT", cell.x, -cell.y)
        btn:SetSize(cell.w, cell.h)
        if res and res.icon then
            btn.icon:SetTexture(res.icon)
            btn.icon:Show()
            btn.text:Hide()
        else
            btn.icon:Hide()
            btn.text:SetText(def.label)
            btn.text:Show()
        end
        local ov = overlays[def.key]
        local big = RP.EnlargedRect(cell)
        ov:ClearAllPoints()
        ov:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left + big.x, top - big.y)
        ov:SetSize(big.w, big.h)
        if res and res.icon then
            ov.icon:SetTexture(res.icon)
        end
        if res and res.known then
            btn:Show()
            shownCount = shownCount + 1
        else
            btn:Hide()
        end
    end
    notice:ClearAllPoints()
    notice:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left + g.notice.x, top - g.notice.y)
    notice:SetSize(g.notice.w, g.notice.h)
    bar:Show()
    R.built = true
    R.shown = shownCount
    ClearPaint()
    F.Log("ret", "applied " .. shownCount .. " buttons")
    return true
end

local function HideAllOutOfCombat()
    ClearPaint()
    R.built = false -- nothing paints until the next out-of-combat apply
    if bar and not F.InLockdown() then
        bar:Hide()
        R.pendingHide = false
    elseif bar then
        R.pendingHide = true
    end
end

-- ---------------------------------------------------------------- paint
local function PlayAlert(kind)
    local r = F.RetDB()
    if not r or not r.sound then
        return
    end
    local t = Now()
    if R.soundAt[kind] and t - R.soundAt[kind] < SOUND_GAP then
        return
    end
    R.soundAt[kind] = t
    local kit = (_G.SOUNDKIT and _G.SOUNDKIT.RAID_WARNING) or 8959
    if PlaySound then
        pcall(PlaySound, kit)
    end
end

local function Paint(out, ready)
    for key, btn in pairs(buttons) do
        local res = resolved[key]
        if res and res.known then
            local primary = out.next == key
            local alt = (key == "righteousness" and out.swap == "toRighteousness")
                or (key == "command" and out.swap == "toCommand")
                or (key == "exorcism" and out.exo)
                or (key == "hoj" and out.stun)
            local dimmed = (not primary) and ready[key] == false
            local p = R.paint[key]
            if not p or p.primary ~= primary or p.alt ~= alt or p.dimmed ~= dimmed then
                ShowGlow(btn.glow, primary)
                ShowGlow(btn.alt, alt and not primary)
                if dimmed then btn.dim:Show() else btn.dim:Hide() end
                if btn.icon.SetDesaturated then
                    btn.icon:SetDesaturated(dimmed)
                end
                if primary then overlays[key]:Show() else overlays[key]:Hide() end
                R.paint[key] = { primary = primary, alt = alt, dimmed = dimmed }
            end
        end
    end
    local text = table.concat(out.lines, "\n")
    if text ~= R.lines then
        local before = R.lines
        R.lines = text
        notice.text:SetText(text)
        if text == "" then
            notice:Hide()
        else
            notice:Show()
            if out.stun and not before:find("Stun!", 1, true) then
                PlayAlert("stun")
            end
            if out.swap == "toRighteousness" and not before:find("Righteousness", 1, true) then
                PlayAlert("swap")
            elseif out.swap == "toCommand" and not before:find("back to Command", 1, true) then
                PlayAlert("swap")
            end
        end
    end
    R.next = out.next
end

function F.RetEvaluate()
    if not F.RetOn() or not R.built or not bar then
        return
    end
    if not R.inCombat then
        ClearPaint()
        return
    end
    R.evals = R.evals + 1
    ReadSealAndEcho()
    local hasTarget = ReadTarget()
    if hasTarget then
        ReadCreature()
    else
        R.creature, R.creatureTag = nil, "none"
    end
    local known, ready = {}, {}
    for key, res in pairs(resolved) do
        if res.known then
            known[key] = true
            local st = CooldownState(res.id or res.name)
            local usable = Usable(res)
            if st == "cooldown" or usable == false then
                ready[key] = false
            elseif st == "ready" then
                ready[key] = true
            end
        end
    end
    R.howUsable = Usable(resolved.wrath)
    local s = {
        inCombat = true, hasTarget = hasTarget, known = known, ready = ready,
        seal = R.seal, echo = R.echo, echoTalent = R.echoTalent or R.echoSeen,
        howUsable = R.howUsable, creature = R.creature,
        casting = R.casting, interruptible = R.interruptible,
    }
    local out = RP.Next(s)
    Paint(out, ready)
end

local function OnTick(_, elapsed)
    R.acc = R.acc + (elapsed or 0)
    if R.acc < TICK then
        return
    end
    R.acc = 0
    F.RetEvaluate()
end

-- ---------------------------------------------------------------- events
local PLAIN_EVENTS = {
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
    "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "SPELLS_CHANGED", "PLAYER_SWING",
    "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_ENTERING_WORLD",
}
local PLAYER_EVENTS = { "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED" }
local TARGET_EVENTS = {
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
}
F.RET_EVENTS = { plain = PLAIN_EVENTS, player = PLAYER_EVENTS, target = TARGET_EVENTS }

local function RegisterUnit(ev, unit)
    if type(retEv.RegisterUnitEvent) == "function" then
        local ok = pcall(retEv.RegisterUnitEvent, retEv, ev, unit)
        if ok then
            R.unitEvents = true
            return
        end
    end
    R.unitEvents = false
    retEv:RegisterEvent(ev)
end

local function RegisterAll()
    for i = 1, #PLAIN_EVENTS do
        retEv:RegisterEvent(PLAIN_EVENTS[i])
    end
    for i = 1, #PLAYER_EVENTS do
        RegisterUnit(PLAYER_EVENTS[i], "player")
    end
    for i = 1, #TARGET_EVENTS do
        RegisterUnit(TARGET_EVENTS[i], "target")
    end
end

local function StartTicker()
    R.acc = 0
    retEv:SetScript("OnUpdate", OnTick)
end

local function StopTicker()
    retEv:SetScript("OnUpdate", nil)
end

-- Turn on: events, then the bar (now, or when combat ends).
local function Enable()
    if not F.started then
        return
    end
    retEv:UnregisterAllEvents()
    RegisterAll()
    R.inCombat = F.InLockdown()
    R.pendingHide = false
    if R.inCombat then
        R.pending = true
        StartTicker()
    else
        F.RetApplySecure()
    end
end

-- Turn off: nothing keeps running. A bar shown in combat can only hide when
-- combat ends, so PLAYER_REGEN_ENABLED alone stays registered until then.
local function Disable()
    StopTicker()
    retEv:UnregisterAllEvents()
    R.pending = false
    R.inCombat = false
    R.casting = false
    HideAllOutOfCombat()
    if R.pendingHide then
        retEv:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end

-- Called once from PLAYER_LOGIN (Core.lua).
function F.RetStart()
    if F.RetOn() then
        Enable()
    end
end

local function UnitOk(unit, want)
    if R.unitEvents then
        return true
    end
    local u, tag = Plain(unit)
    return tag == "ok" and u == want
end

retEv:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
    if not F.RetOn() then
        -- Off: only a queued hide may still be waiting for combat to end.
        if event == "PLAYER_REGEN_ENABLED" and bar then
            if not F.InLockdown() then
                bar:Hide()
                R.pendingHide = false
                retEv:UnregisterAllEvents()
            end
        else
            retEv:UnregisterAllEvents()
        end
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        R.inCombat = true
        StartTicker()
        F.RetEvaluate()
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        R.inCombat = false
        StopTicker()
        R.casting = false
        if R.pending then
            F.RetApplySecure()
        end
        ClearPaint()
        return
    end
    if event == "SPELLS_CHANGED" or event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED"
        or event == "PLAYER_ENTERING_WORLD" then
        F.RetApplySecure()
        return
    end
    if event == "PLAYER_TARGET_CHANGED" then
        R.casting, R.interruptible, R.castTag = QueryCast()
        F.RetEvaluate()
        return
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not UnitOk(arg1, "player") then
            return
        end
        local sid, tag = Plain(arg3)
        if tag == "ok" and type(sid) == "number" and sealIds[sid] then
            R.castSeal = sealIds[sid]
        end
        F.RetEvaluate()
        return
    end
    if event == "PLAYER_SWING" then
        local st, tag = Plain(arg2)
        if tag == "ok" and st == 0 then -- Enum.PlayerSwingType.MainHand
            local t = Now()
            if R.est > 0 and t - R.estAt > RP.ECHO_DURATION then
                R.est = 0
            end
            if R.seal == "command" then
                R.est = math.min(RP.ECHO_MAX, R.est + 1)
                R.estAt = t
            elseif R.est > 0 then
                R.est = 0
            end
        end
        F.RetEvaluate()
        return
    end
    if event == "UNIT_AURA" then
        if UnitOk(arg1, "player") then
            F.RetEvaluate()
        end
        return
    end
    if event:sub(1, 15) == "UNIT_SPELLCAST_" then
        if not UnitOk(arg1, "target") then
            return
        end
        R.castEvents = R.castEvents + 1
        if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
            local _, ni, tag = QueryCast()
            R.casting, R.interruptible, R.castTag = true, ni, tag
        elseif event == "UNIT_SPELLCAST_INTERRUPTIBLE" then
            R.interruptible = true
        elseif event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" then
            R.interruptible = false
        else
            R.casting, R.interruptible = false, nil
        end
        F.RetEvaluate()
        return
    end
    -- SPELL_UPDATE_COOLDOWN, SPELL_UPDATE_USABLE
    F.RetEvaluate()
end)

-- ---------------------------------------------------------------- settings
function F.SetRetOn(on)
    local r = F.RetDB()
    if not r then
        return
    end
    on = on and true or false
    if r.on == on then
        return
    end
    r.on = on
    F.Save()
    F.Log("ret", on and "on" or "off")
    if on then
        Enable()
    else
        Disable()
    end
    if F.RefreshSettings then F.RefreshSettings() end
    if F.RefreshRetPanel then F.RefreshRetPanel() end
end

function F.SetRetLock(on)
    local r = F.RetDB()
    if not r then
        return
    end
    r.lock = on and true or false
    F.Save()
    if F.RefreshRetPanel then F.RefreshRetPanel() end
end

function F.SetRetSound(on)
    local r = F.RetDB()
    if not r then
        return
    end
    r.sound = on and true or false
    F.Save()
    if F.RefreshRetPanel then F.RefreshRetPanel() end
end

function F.SetRetSize(v)
    local r = F.RetDB()
    if not r then
        return
    end
    r.size = RP.ClampSize(v)
    F.Save()
    F.RetApplySecure()
    if F.RefreshRetPanel then F.RefreshRetPanel() end
end

function F.ResetRetPlace()
    local r = F.RetDB()
    if not r then
        return
    end
    r.fx, r.fy = nil, nil
    F.Save()
    F.RetApplySecure()
end

local function PrintRetLog()
    local r = F.RetDB() or {}
    Say("Ret helper " .. (r.on and "on" or "off") .. ", size " .. tostring(r.size) .. " px, "
        .. (r.lock and "locked" or "unlocked") .. ", sound " .. (r.sound and "on" or "off") .. ".")
    print("  built=" .. tostring(R.built) .. " buttons=" .. tostring(R.shown or 0)
        .. " pending=" .. tostring(R.pending) .. " inCombat=" .. tostring(R.inCombat)
        .. " unitEvents=" .. tostring(R.unitEvents))
    print("  seal=" .. tostring(R.seal) .. " (" .. R.sealSrc .. ") echo=" .. tostring(R.echo)
        .. " (" .. R.echoSrc .. ") unsealedWrath=" .. tostring(R.echoTalent) .. " echoSeen=" .. tostring(R.echoSeen))
    print("  target type=" .. tostring(R.creature) .. " (" .. R.creatureTag .. ") casting=" .. tostring(R.casting)
        .. " interruptible=" .. tostring(R.interruptible) .. " (" .. R.castTag .. ") castEvents=" .. R.castEvents)
    print("  hammerOfWrathUsable=" .. tostring(R.howUsable) .. " next=" .. tostring(R.next)
        .. " evaluations=" .. R.evals)
end

-- /frf ret ... (rest = text after "ret", lower case)
function F.RetCommand(rest)
    rest = rest or ""
    if rest == "" then
        F.ToggleRetPanel()
        return
    end
    if rest == "on" or rest == "off" or rest == "toggle" then
        local on = rest == "on"
        if rest == "toggle" then
            on = not F.RetOn()
        end
        F.SetRetOn(on)
        if on and F.InLockdown() then
            Say("Ret rotation bar on. It appears when you leave combat.")
        elseif not on and F.InLockdown() then
            Say("Ret rotation bar off. It hides when you leave combat.")
        else
            Say("Ret rotation bar " .. (on and "on." or "off."))
        end
        return
    end
    if rest == "lock" or rest == "unlock" then
        F.SetRetLock(rest == "lock")
        Say("Ret rotation bar " .. (rest == "lock" and "locked." or "unlocked: drag the Ret strip on top to move it."))
        return
    end
    if rest == "reset" then
        F.ResetRetPlace()
        Say("Ret rotation bar moved back to the default spot" .. (F.InLockdown() and " when combat ends." or "."))
        return
    end
    if rest == "sound" then
        local cur = F.RetDB()
        rest = (cur and cur.sound) and "sound off" or "sound on"
    end
    if rest == "sound on" or rest == "sound off" then
        F.SetRetSound(rest == "sound on")
        Say("Ret alert sound " .. (rest == "sound on" and "on." or "off."))
        return
    end
    local n = rest:match("^size%s+(%d+)$")
    if n then
        F.SetRetSize(tonumber(n))
        local r = F.RetDB()
        Say("Ret button size " .. tostring(r and r.size) .. " px (" .. RP.SIZE_MIN .. "-" .. RP.SIZE_MAX .. ")"
            .. (F.InLockdown() and ", applied when combat ends." or "."))
        return
    end
    if rest == "log" then
        PrintRetLog()
        return
    end
    Say("unknown Ret command. Try /frf ret on, off, toggle, lock, unlock, reset, size 32-64, sound on, off, log.")
end

-- ---------------------------------------------------------------- panel
local panelUI = {}

local function MakeText(parent, rect, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(font or GameFontHighlightSmall)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    fs:SetSize(rect.w, rect.h)
    return fs
end

local function MakeButton(parent, name, rect, label, onClick)
    local b = CreateFrame("Button", name, parent)
    b:EnableMouse(true)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    b:SetSize(rect.w, rect.h)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.10, 0.12, 0.15, 1)
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlightSmall)
    fs:SetPoint("CENTER")
    fs:SetText(label)
    b.label = fs
    b:SetScript("OnClick", onClick)
    return b
end

local function MakeCheck(parent, name, rect, label, onClick)
    local b = CreateFrame("Button", name, parent)
    b:EnableMouse(true)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    b:SetSize(rect.w, rect.h)
    local box = b:CreateTexture(nil, "ARTWORK")
    box:SetSize(16, 16)
    box:SetPoint("LEFT", b, "LEFT", 0, 0)
    box:SetColorTexture(0.18, 0.20, 0.24, 1)
    local check = b:CreateFontString(nil, "OVERLAY")
    check:SetFontObject(GameFontHighlight)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    b.check = check
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontNormal)
    fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
    fs:SetWidth(rect.w - 28)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

local function SetCheck(b, on)
    if b and b.check then
        local want = on and "X" or ""
        if b.check:GetText() ~= want then
            b.check:SetText(want)
        end
    end
end

local function RefreshPanel()
    if not panel then
        return
    end
    local r = F.RetDB() or {}
    SetCheck(panelUI.on, r.on)
    SetCheck(panelUI.lock, r.lock)
    SetCheck(panelUI.sound, r.sound)
    panelUI.size:SetText(tostring(r.size) .. " px")
    local line
    if not r.on then
        line = "Off: nothing runs."
    elseif R.pending then
        line = "On: the bar appears (or changes) when you leave combat."
    else
        line = "On: " .. tostring(R.shown or 0) .. " of " .. #RP.SPELLS .. " spells known on this character."
    end
    panelUI.status:SetText(line .. " " .. ((date and date("%H:%M:%S")) or ""))
end
F.RefreshRetPanel = function()
    if panel and panel:IsShown() then
        RefreshPanel()
    end
end

local function BuildPanel()
    if panel then
        return
    end
    local r = RP.PanelRects()
    panel = CreateFrame("Frame", PANEL, UIParent)
    panel:SetFrameStrata("DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(panel)
    end
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetSize(r.window.w, r.window.h)
    panel:SetPoint("CENTER", UIParent, "CENTER", -240, 0)
    panel:Hide()
    if type(_G.UISpecialFrames) == "table" then
        local frames, found = _G.UISpecialFrames, false
        for i = 1, #frames do
            if frames[i] == PANEL then
                found = true
            end
        end
        if not found then
            frames[#frames + 1] = PANEL
        end
    end
    local titleBar = CreateFrame("Frame", PANEL .. "Title", panel)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        panel:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        panel:StopMovingOrSizing()
        if F.MarkOptionsMoved then
            F.MarkOptionsMoved(panel)
        end
    end)
    titleBar:SetPoint("TOPLEFT", panel, "TOPLEFT", r.titleBar.x, -r.titleBar.y)
    titleBar:SetSize(r.titleBar.w, r.titleBar.h)
    if F.PaintOptionsChrome then
        F.PaintOptionsChrome(panel, titleBar)
    else
        local bg = panel:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.07, 0.08, 0.11, 1)
        local tbg = titleBar:CreateTexture(nil, "ARTWORK")
        tbg:SetAllPoints()
        tbg:SetColorTexture(0.11, 0.13, 0.16, 1)
    end
    local title = titleBar:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(GameFontNormal)
    title:SetPoint("LEFT", titleBar, "LEFT", 12, 0)
    title:SetText("Ret rotation helper")
    local closeBtn = CreateFrame("Button", PANEL .. "Close", titleBar)
    closeBtn:EnableMouse(true)
    if type(closeBtn.RegisterForClicks) == "function" then
        closeBtn:RegisterForClicks("LeftButtonUp")
    end
    if type(closeBtn.SetFrameLevel) == "function" and type(titleBar.GetFrameLevel) == "function" then
        closeBtn:SetFrameLevel((titleBar:GetFrameLevel() or 1) + 5)
    end
    closeBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", r.close.x, -r.close.y)
    closeBtn:SetSize(r.close.w, r.close.h)
    local cfs = closeBtn:CreateFontString(nil, "OVERLAY")
    cfs:SetFontObject(GameFontHighlight)
    cfs:SetPoint("CENTER")
    cfs:SetText("X")
    closeBtn:SetScript("OnClick", function()
        panel:Hide()
    end)
    F.retPanelClose = closeBtn

    panelUI.on = MakeCheck(panel, PANEL .. "On", r.on, "Ret rotation bar on (click-to-cast grid)", function()
        F.RetCommand(F.RetOn() and "off" or "on")
        RefreshPanel()
    end)
    panelUI.lock = MakeCheck(panel, PANEL .. "Lock", r.lock, "Lock the bar", function()
        local rr = F.RetDB()
        F.RetCommand((rr and rr.lock) and "unlock" or "lock")
        RefreshPanel()
    end)
    panelUI.sound = MakeCheck(panel, PANEL .. "Sound", r.sound, "Alert sound", function()
        local rr = F.RetDB()
        F.RetCommand((rr and rr.sound) and "sound off" or "sound on")
        RefreshPanel()
    end)
    local sizeLabel = MakeText(panel, r.sizeLabel, GameFontHighlightSmall)
    sizeLabel:SetText("Button size")
    MakeButton(panel, PANEL .. "SizeDown", r.sizeDown, "-", function()
        local rr = F.RetDB()
        F.RetCommand("size " .. tostring(((rr and rr.size) or RP.SIZE_DEFAULT) - RP.SIZE_STEP))
        RefreshPanel()
    end)
    panelUI.size = MakeText(panel, r.sizeValue, GameFontHighlightSmall, "CENTER")
    MakeButton(panel, PANEL .. "SizeUp", r.sizeUp, "+", function()
        local rr = F.RetDB()
        F.RetCommand("size " .. tostring(((rr and rr.size) or RP.SIZE_DEFAULT) + RP.SIZE_STEP))
        RefreshPanel()
    end)
    MakeButton(panel, PANEL .. "Reset", r.reset, "Reset place", function()
        F.RetCommand("reset")
        RefreshPanel()
    end)
    local help = MakeText(panel, r.help, GameFontDisableSmall)
    help:SetWordWrap(true)
    help:SetJustifyV("TOP")
    help:SetText(RP.HELP)
    panelUI.status = MakeText(panel, r.status, GameFontHighlightSmall)
    panelUI.status:SetWordWrap(true)
    local slash = MakeText(panel, r.slash, GameFontDisableSmall)
    slash:SetText("Opens with: /frf ret. Also: /frf ret on, off, toggle, lock, unlock, reset, size 32-64, sound on, off, log")
    slash:SetWordWrap(true)
    F.retPanel = panel
end

function F.OpenRetPanel()
    BuildPanel()
    RefreshPanel()
    if F.PlaceConfigSubWindow then
        local placed = F.PlaceConfigSubWindow(panel)
        if placed == "default" and not panel._frfUserMoved then
            panel:ClearAllPoints()
            panel:SetPoint("CENTER", UIParent, "CENTER", -240, 0)
        end
    end
    panel:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(panel)
    elseif panel.Raise then
        panel:Raise()
    end
end

function F.ToggleRetPanel()
    if panel and panel:IsShown() then
        panel:Hide()
        return
    end
    F.OpenRetPanel()
end
