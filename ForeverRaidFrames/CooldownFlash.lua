-- ForeverRaidFrames 0.6.19 — cooldown-ready flash (paladin).
-- 0.6.19: Show boxes out of combat, independent On CD size/opacity, and
-- separate On CD / Avail picks per spell.
-- 0.6.18: a ready flash can stay up until the spell is used (default On).
-- 0.6.17: each tracked spell can play an optional ready sound (default Off).
-- When a cooldown you picked becomes ready, the spell's icon and name flash in
-- the middle of the screen. Each spell has its own on/off toggle
-- (/frf flash opens the list). Works in combat (lesson 33): startTime and
-- duration go secret in combat, so readiness comes from the NeverSecret
-- isActive / isOnGCD fields, read one at a time. The flash is the addon's own
-- plain frame on UIParent; it never touches action buttons (lesson 35).
-- Only in combat, and only while you are in a party or raid (never solo).
-- Out of combat nothing pops; states are still tracked silently so entering
-- combat never flashes a cooldown that came back earlier.
-- 0.6.12: independent of the raid frames. Hiding the frames does not stop
-- this. Off (the Alerts on switch) means nothing runs: no event, no poll.
-- 0.6.13: a ticked spell shows a countdown as soon as you cast it. The global
-- cooldown does not. In combat, duration and startTime are secret, so the
-- countdown keeps a plain start (GetTime when it left ready) and the last
-- plain length seen out of combat, or the spell's base cooldown. The row
-- sits under the ready flash. It hides out of combat and comes back with
-- the time still left.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local L = _G.ForeverRaidFrames_Layout

-- Paladin cooldowns. ids: every rank, highest first. on: default toggle.
-- cd: base cooldown in seconds on WoW Forever, used when combat hides the
-- real duration. A plain duration seen out of combat replaces it, and that
-- learned length is saved per character (db.flash.learned, 0.6.14).
-- 0.6.14: checked against WoW Forever data on Dec 13, 2026 (Wowhead Forever
-- spell tooltips, nether.wowhead.com/tooltip/spell/<id>?dataEnv=16, and
-- theforeverera.com/en/spells/paladin/<spell>/). Holy Shock 10 (was 30; Forever
-- adds rank 1, spell 1311606), Lay on Hands 1200 (was 3600), Blessing of
-- Freedom 20 (was 25).
F.FLASH_SPELLS = {
    PALADIN = {
        { key = "holyshock", name = "Holy Shock", ids = { 20930, 20929, 20473, 1311606 }, on = true, cd = 10 },
        { key = "divinefavor", name = "Divine Favor", ids = { 20216 }, on = true, cd = 120 },
        { key = "layonhands", name = "Lay on Hands", ids = { 10310, 2800, 633 }, on = false, cd = 1200 },
        { key = "bop", name = "Blessing of Protection", ids = { 10278, 5599, 1022 }, on = false, cd = 300 },
        { key = "freedom", name = "Blessing of Freedom", ids = { 1044 }, on = false, cd = 20 },
        { key = "divineshield", name = "Divine Shield", ids = { 1020, 642 }, on = false, cd = 300 },
        { key = "divineprotection", name = "Divine Protection", ids = { 5573, 498 }, on = false, cd = 300 },
        { key = "hammerofjustice", name = "Hammer of Justice", ids = { 10308, 5589, 5588, 853 }, on = false, cd = 60 },
        { key = "hammerofwrath", name = "Hammer of Wrath", ids = { 24239, 24274, 24275 }, on = false, cd = 6 },
        { key = "consecration", name = "Consecration", ids = { 20924, 20923, 20922, 20116, 26573 }, on = false, cd = 8 },
        { key = "exorcism", name = "Exorcism", ids = { 10314, 10313, 10312, 5615, 5614, 879 }, on = false, cd = 15 },
        { key = "holywrath", name = "Holy Wrath", ids = { 10318, 2812 }, on = false, cd = 60 },
        { key = "divineintervention", name = "Divine Intervention", ids = { 19752 }, on = false, cd = 3600 },
    },
}

local GCD_MAX = 1.51 -- a plain duration this short is the global cooldown (lesson 33)
local POLL_EVERY = 0.2
local FLASH_TIME = 1.2

local state = {}       -- key -> "ready" | "cooldown"
F.flashState = state
F.flashResolved = {}   -- key -> { id, name, icon, known }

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

local function PlayerClass()
    if not UnitClass then
        return nil
    end
    local _, file = UnitClass("player")
    local f, tag = Plain(file)
    if tag == "ok" and type(f) == "string" then
        return f
    end
    return nil
end

function F.FlashList()
    local class = PlayerClass()
    return class and F.FLASH_SPELLS[class] or nil
end

-- Saved toggles (per character). Missing keys take the list's default.
function F.FlashDB()
    local db = F.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.flash) ~= "table" then
        db.flash = {}
    end
    if db.flash.enabled ~= false then
        db.flash.enabled = true
    end
    if type(db.flash.spells) ~= "table" then
        db.flash.spells = {}
    end
    if F.NormalizeFlashStay then
        F.NormalizeFlashStay(db.flash)
    elseif db.flash.stayUntilUsed ~= false then
        db.flash.stayUntilUsed = true
    end
    if F.NormalizeFlashBoxes then
        F.NormalizeFlashBoxes(db.flash)
    elseif db.flash.showBoxesOoc ~= true then
        db.flash.showBoxesOoc = false
    end
    if F.NormalizeFlashSpellPicks then
        F.NormalizeFlashSpellPicks(db.flash)
    end
    return db.flash
end

-- 0.6.19: missing showBoxesOoc is Off. Only a saved true turns it on.
function F.NormalizeFlashBoxes(fdb)
    if type(fdb) ~= "table" then
        return
    end
    if fdb.showBoxesOoc ~= true then
        fdb.showBoxesOoc = false
    end
end

-- 0.6.18: missing stayUntilUsed is On. Only a saved false turns it off.
function F.NormalizeFlashStay(fdb)
    if type(fdb) ~= "table" then
        return
    end
    if fdb.stayUntilUsed ~= false then
        fdb.stayUntilUsed = true
    end
end

-- 0.6.17: curated ready sounds. kit is the SOUNDKIT field; fallback is the
-- Classic / Forever 1.60.1 numeric id used when SOUNDKIT is missing.
F.FLASH_SOUNDS = {
    { key = "none", name = "Off" },
    { key = "readycheck", name = "Ready Check", kit = "READY_CHECK", fallback = 8960 },
    { key = "raidwarning", name = "Raid Warning", kit = "RAID_WARNING", fallback = 8959 },
    { key = "alarm", name = "Alarm Clock", kit = "ALARM_CLOCK_WARNING_3", fallback = 12889 },
    { key = "mapping", name = "Map Ping", kit = "MAP_PING", fallback = 3175 },
    { key = "levelup", name = "Level Up", kit = "LEVELUP", fallback = 888 },
    { key = "bell", name = "Bell / Auction", kit = "AUCTION_WINDOW_OPEN", fallback = 5274 },
    { key = "tell", name = "Tell / Whisper", kit = "TELL_MESSAGE", fallback = 3081 },
}
F.FLASH_SOUND_GAP = 1.75

local SOUND_BY_KEY = {}
for i = 1, #F.FLASH_SOUNDS do
    SOUND_BY_KEY[F.FLASH_SOUNDS[i].key] = F.FLASH_SOUNDS[i]
end

local soundAt = {} -- key -> GetTime() of the last ready sound

function F.NormalizeFlashSounds(fdb)
    if type(fdb) ~= "table" then
        return
    end
    if type(fdb.sounds) ~= "table" then
        fdb.sounds = {}
        return
    end
    for key, value in pairs(fdb.sounds) do
        if type(key) ~= "string" or type(value) ~= "string" or not SOUND_BY_KEY[value] or value == "none" then
            fdb.sounds[key] = nil
        end
    end
end

function F.FlashSoundEntry(key)
    if type(key) ~= "string" then
        return F.FLASH_SOUNDS[1]
    end
    return SOUND_BY_KEY[key] or F.FLASH_SOUNDS[1]
end

function F.FlashSoundName(key)
    return F.FlashSoundEntry(key).name
end

function F.FlashSoundKit(key)
    local entry = F.FlashSoundEntry(key)
    if not entry or entry.key == "none" or not entry.fallback then
        return nil
    end
    local kits = _G.SOUNDKIT
    if type(kits) == "table" and type(entry.kit) == "string" and type(kits[entry.kit]) == "number" then
        return kits[entry.kit]
    end
    return entry.fallback
end

function F.FlashSpellSound(spellKey)
    local fdb = F.FlashDB()
    if not fdb or type(spellKey) ~= "string" then
        return "none"
    end
    local v = fdb.sounds and fdb.sounds[spellKey]
    if type(v) == "string" and SOUND_BY_KEY[v] then
        return v
    end
    return "none"
end

function F.SetFlashSpellSound(spellKey, soundKey)
    local fdb = F.FlashDB()
    if not fdb or type(spellKey) ~= "string" then
        return
    end
    if type(fdb.sounds) ~= "table" then
        fdb.sounds = {}
    end
    if type(soundKey) ~= "string" or not SOUND_BY_KEY[soundKey] or soundKey == "none" then
        fdb.sounds[spellKey] = nil
    else
        fdb.sounds[spellKey] = soundKey
    end
    if F.Save then
        F.Save()
    end
end

function F.CycleFlashSpellSound(spellKey)
    local cur = F.FlashSpellSound(spellKey)
    local idx = 1
    for i = 1, #F.FLASH_SOUNDS do
        if F.FLASH_SOUNDS[i].key == cur then
            idx = i
            break
        end
    end
    local nextEntry = F.FLASH_SOUNDS[(idx % #F.FLASH_SOUNDS) + 1]
    F.SetFlashSpellSound(spellKey, nextEntry.key)
    F.PreviewFlashSpellSound(spellKey)
    return nextEntry.key
end

local function PlayKit(kit)
    if type(kit) ~= "number" then
        return false
    end
    if type(_G.PlaySound) ~= "function" then
        return false
    end
    local ok = pcall(_G.PlaySound, kit, "Master")
    return ok == true
end

-- force: preview / Test, skip the anti-spam gap so the player can hear it.
function F.PlayFlashSpellSound(spellKey, force)
    local choice = F.FlashSpellSound(spellKey)
    local kit = F.FlashSoundKit(choice)
    if not kit then
        return false
    end
    if force ~= true then
        local t
        if type(_G.GetTime) == "function" then
            local p, tag = Plain(_G.GetTime())
            if tag == "ok" and type(p) == "number" then
                t = p
            end
        end
        local last = soundAt[spellKey]
        if type(t) == "number" and type(last) == "number" and (t - last) < F.FLASH_SOUND_GAP then
            return false
        end
        if type(t) == "number" then
            soundAt[spellKey] = t
        end
    end
    return PlayKit(kit)
end

function F.PreviewFlashSpellSound(spellKey)
    return F.PlayFlashSpellSound(spellKey, true)
end

-- Nil means on, so an older save with no key still shows the countdown.
function F.FlashCountdownOn()
    local fdb = F.FlashDB()
    if not fdb then
        return false
    end
    return fdb.countdown ~= false
end

function F.SetFlashCountdown(on)
    local fdb = F.FlashDB()
    if not fdb then
        return
    end
    fdb.countdown = on and true or false
    F.Save()
    if not fdb.countdown then
        F.HideAllCountdowns()
    elseif F.ScanCooldowns then
        F.ScanCooldowns(true)
    end
end

function F.FlashStayUntilUsed()
    local fdb = F.FlashDB()
    if not fdb then
        return true
    end
    return fdb.stayUntilUsed ~= false
end

function F.SetFlashStayUntilUsed(on)
    local fdb = F.FlashDB()
    if not fdb then
        return
    end
    fdb.stayUntilUsed = on and true or false
    F.Save()
    if not fdb.stayUntilUsed and F.ClearAllReadyPending then
        F.ClearAllReadyPending()
    end
end

function F.FlashShowBoxesOoc()
    local fdb = F.FlashDB()
    if not fdb then
        return false
    end
    return fdb.showBoxesOoc == true
end

function F.SetFlashShowBoxesOoc(on)
    local fdb = F.FlashDB()
    if not fdb then
        return
    end
    fdb.showBoxesOoc = on and true or false
    F.Save()
    if F.RefreshOocBoxes then
        F.RefreshOocBoxes()
    end
    if F.RefreshFlashPanel then
        F.RefreshFlashPanel()
    end
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
end

local function SpellDefaultOn(key)
    local list = F.FlashList() or {}
    for i = 1, #list do
        if list[i].key == key then
            return list[i].on == true
        end
    end
    -- FlashList is empty until the player class is known. Paladin defaults
    -- still apply so a save can migrate before the first class read.
    local pal = F.FLASH_SPELLS and F.FLASH_SPELLS.PALADIN or {}
    for i = 1, #pal do
        if pal[i].key == key then
            return pal[i].on == true
        end
    end
    return false
end

-- 0.6.19: a legacy boolean fdb.spells[key] fills both On CD and Avail when
-- the new tables have no entry for that key.
function F.NormalizeFlashSpellPicks(fdb)
    if type(fdb) ~= "table" then
        return
    end
    if type(fdb.spells) ~= "table" then
        fdb.spells = {}
    end
    if type(fdb.spellCd) ~= "table" then
        fdb.spellCd = {}
    end
    if type(fdb.spellAvail) ~= "table" then
        fdb.spellAvail = {}
    end
    -- Keep missing keys missing so a later legacy fdb.spells[key] write still
    -- fills both On CD and Avail. Only coerce values that are already saved.
    for key, value in pairs(fdb.spellCd) do
        if type(key) ~= "string" then
            fdb.spellCd[key] = nil
        else
            fdb.spellCd[key] = value == true
        end
    end
    for key, value in pairs(fdb.spellAvail) do
        if type(key) ~= "string" then
            fdb.spellAvail[key] = nil
        else
            fdb.spellAvail[key] = value == true
        end
    end
end

local function SpellPickOn(tableName, key)
    local fdb = F.FlashDB()
    if not fdb or type(key) ~= "string" then
        return false
    end
    local picks = fdb[tableName]
    if type(picks) == "table" and picks[key] ~= nil then
        return picks[key] == true
    end
    local legacy = fdb.spells and fdb.spells[key]
    if legacy ~= nil then
        return legacy == true
    end
    return SpellDefaultOn(key)
end

function F.FlashSpellCdOn(key)
    return SpellPickOn("spellCd", key)
end

function F.FlashSpellAvailOn(key)
    return SpellPickOn("spellAvail", key)
end

-- True if either On CD or Avail is enabled, so older callers stay clean.
function F.FlashSpellOn(key)
    return F.FlashSpellCdOn(key) or F.FlashSpellAvailOn(key)
end

local function WriteSpellPicks(key, cdOn, availOn)
    local fdb = F.FlashDB()
    if not fdb or type(key) ~= "string" then
        return
    end
    if type(fdb.spellCd) ~= "table" then
        fdb.spellCd = {}
    end
    if type(fdb.spellAvail) ~= "table" then
        fdb.spellAvail = {}
    end
    fdb.spellCd[key] = cdOn and true or false
    fdb.spellAvail[key] = availOn and true or false
    fdb.spells[key] = (cdOn or availOn) and true or false
end

function F.SetFlashSpellCd(key, on)
    WriteSpellPicks(key, on and true or false, F.FlashSpellAvailOn(key))
    F.Save()
    state[key] = nil
    if not on then
        F.HideSpellCountdown(key)
    end
    F.ScanCooldowns(true)
end

function F.SetFlashSpellAvail(key, on)
    WriteSpellPicks(key, F.FlashSpellCdOn(key), on and true or false)
    F.Save()
    state[key] = nil
    if not on and F.ClearReadyPendingKey then
        F.ClearReadyPendingKey(key)
    end
    F.ScanCooldowns(true)
end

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
    return { name = Field(info, "name"), id = Field(info, "spellID"), icon = Field(info, "iconID") }
end

-- The spell's own icon from the client (C_Spell.GetSpellTexture), used when
-- GetSpellInfo gave none.
local function SpellTexture(id)
    local S = _G.C_Spell
    if type(S) ~= "table" or type(S.GetSpellTexture) ~= "function" or id == nil then
        return nil
    end
    local ok, tex = pcall(S.GetSpellTexture, id)
    if not ok then
        return nil
    end
    local p, tag = Plain(tex)
    if tag == "ok" and (type(p) == "number" or type(p) == "string") then
        return p
    end
    return nil
end
F.SpellTexture = SpellTexture

local function Resolve(def)
    for i = 1, #def.ids do
        if IsKnown(def.ids[i]) == true then
            local info = SpellInfo(def.ids[i]) or {}
            return { known = true, id = def.ids[i], name = info.name or def.name, icon = info.icon or SpellTexture(def.ids[i]) }
        end
    end
    local byName = SpellInfo(def.name)
    if byName and type(byName.id) == "number" and IsKnown(byName.id) == true then
        return { known = true, id = byName.id, name = byName.name or def.name, icon = byName.icon or SpellTexture(byName.id) }
    end
    return { known = false, name = def.name, icon = byName and byName.icon or nil }
end

function F.RefreshFlashSpells()
    local list = F.FlashList()
    local prev = F.flashResolved or {}
    F.flashResolved = {}
    if not list then
        return
    end
    for i = 1, #list do
        local key = list[i].key
        local row = Resolve(list[i])
        local old = prev[key]
        -- N4 (Claude R1): a new rank mid-session drops the old in-memory
        -- length, so the saved length for the new rank can be loaded below.
        local rankChanged = type(old) == "table" and old.id ~= nil and row.id ~= nil and old.id ~= row.id
        if type(old) == "table" then
            if type(old.plainDuration) == "number" and not rankChanged then
                row.plainDuration = old.plainDuration
                row.plainId = old.plainId
            end
            if type(old.cdStart) == "number" then
                row.cdStart = old.cdStart
            end
            if type(old.activeSince) == "number" then
                row.activeSince = old.activeSince
            end
        end
        if row.plainDuration == nil then
            -- 0.6.14: nothing learned this session yet; use the length saved on
            -- this character, if it was learned for the same rank.
            local saved = F.LoadLearnedLength and F.LoadLearnedLength(key, row.id)
            if saved then
                row.plainDuration = saved
                row.plainId = row.id
            end
        end
        F.flashResolved[key] = row
    end
end

-- "ready" | "cooldown" | "gcd" | nil (cannot tell).
-- "gcd" (0.6.14 R1, Claude M1): in combat, isActive == true and isOnGCD ==
-- true. The spell may be on its own cooldown while the global cooldown from
-- another cast runs, so this is not treated as ready by itself.
local function ReadState(id)
    local S = _G.C_Spell
    if type(S) ~= "table" or type(S.GetSpellCooldown) ~= "function" then
        return nil
    end
    local ok, info = pcall(S.GetSpellCooldown, id)
    if not ok or info == nil then
        return nil
    end
    -- Out of combat the duration is plain: use it (GCD is not a cooldown).
    -- A missing isOnGCD falls back to this same short-duration check.
    local duration = Field(info, "duration")
    if type(duration) == "number" then
        if duration <= GCD_MAX then
            return "ready"
        end
        return "cooldown"
    end
    -- In combat: NeverSecret fields only.
    local active = Field(info, "isActive")
    local onGCD = Field(info, "isOnGCD")
    if active == false then
        return "ready"
    end
    if active == true and onGCD == true then
        return "gcd"
    end
    if onGCD == true then
        return "ready"
    end
    if active == true then
        return "cooldown"
    end
    return nil
end

-- M1: "gcd" counts as the spell's own cooldown only when it was already on
-- cooldown; otherwise it is just the global cooldown (never starts a countdown).
local function SettleState(raw, before)
    if raw ~= "gcd" then
        return raw
    end
    if before == "cooldown" then
        return "cooldown"
    end
    return "ready"
end

-- ---------------------------------------------------------------- flash frame
local flash

local function EnsureFlash()
    if flash then
        return flash
    end
    flash = CreateFrame("Frame", "ForeverRaidFramesCooldownFlash", UIParent)
    flash:SetFrameStrata("HIGH")
    flash:SetSize(220, 96)
    -- S2: keep the 56 px icon draggable, and leave the rest of the 220 x 96
    -- frame click-through so a staying ready alert does not eat world clicks.
    if flash.SetHitRectInsets then
        flash:SetHitRectInsets(82, 82, 0, 40)
    end
    flash:SetPoint("CENTER", UIParent, "CENTER", 0, 140) -- moved by F.ApplyAlertLook
    flash:SetMovable(true)
    flash:SetClampedToScreen(true)
    if F.ArmAlertDrag then
        F.ArmAlertDrag(flash, function(self)
            if F.SaveLiveAlertPlace then
                F.SaveLiveAlertPlace("flash", self, 0)
            end
        end)
    else
        flash:EnableMouse(true)
    end
    local icon = flash:CreateTexture(nil, "ARTWORK")
    icon:SetSize(56, 56)
    icon:SetPoint("TOP", flash, "TOP", 0, 0)
    flash.icon = icon
    local glow = flash:CreateTexture(nil, "BACKGROUND")
    glow:SetPoint("TOPLEFT", icon, "TOPLEFT", -4, 4)
    glow:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 4, -4)
    glow:SetColorTexture(1.0, 0.85, 0.35, 0.9)
    flash.glow = glow
    local text = flash:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(GameFontNormalLarge)
    text:SetPoint("TOP", icon, "BOTTOM", 0, -6)
    text:SetWordWrap(false)
    flash.text = text
    flash:Hide()
    return flash
end
F.EnsureFlashFrame = EnsureFlash

-- 0.6.18: ordered ready-until-used queue. Keys are spell def.key values.
F.readyPending = {}
local readySet = {}
local flashStayKey = nil

local function StopFade()
    if F.alertPreview then
        return -- the preview is showing this frame
    end
    if flash then
        flash:SetScript("OnUpdate", nil)
        if F.FinishAlertDrag then
            F.FinishAlertDrag(flash, function(self)
                if F.SaveLiveAlertPlace then
                    F.SaveLiveAlertPlace("flash", self, 0)
                end
            end)
        end
        flash:Hide()
    end
    -- S2: an out-of-combat Test fade can restore the OOC placeholders.
    if not F.alertPreview and F.FlashInCombat and not F.FlashInCombat()
        and F.RefreshOocBoxes then
        F.RefreshOocBoxes()
    end
end

-- stay: 0.6.18 live ready flash that remains at full look alpha until used.
-- Test, preview samples, and stayUntilUsed off keep the 1.2 s fade.
function F.ShowFlash(name, icon, stay)
    if F.alertPreview then
        return -- the preview is open: leave the sample alone
    end
    local f = EnsureFlash()
    if f.SetHitRectInsets then
        f:SetHitRectInsets(82, 82, 0, 40)
    end
    if f.oocTag then
        f.oocTag:Hide()
    end
    if f.oocBorder then
        for i = 1, #f.oocBorder do
            f.oocBorder[i]:Hide()
        end
    end
    local look = F.ApplyAlertLook and F.ApplyAlertLook("flash", f) or 1
    if icon then
        f.icon:SetTexture(icon)
        f.icon:Show()
    else
        f.icon:Hide()
    end
    f.text:SetText((name or "") .. " ready")
    f.elapsed = 0
    f:SetAlpha(look)
    f:Show()
    if stay == true then
        f:SetScript("OnUpdate", nil)
    else
        flashStayKey = nil
        f:SetScript("OnUpdate", function(self, dt)
            -- S2: pause the 1.2 s fade while the player is dragging the flash.
            if self.isDragging == true then
                return
            end
            self.elapsed = (self.elapsed or 0) + (dt or 0)
            local left = 1 - (self.elapsed / FLASH_TIME)
            if left <= 0 then
                StopFade()
                -- A Test or /frf flash test in combat must not drop a ready
                -- flash that is still waiting to be used.
                if #F.readyPending > 0 and F.FlashStayUntilUsed()
                    and F.FlashActive() and F.FlashInCombat() then
                    F.ShowMostRecentReadyPending()
                end
                return
            end
            self:SetAlpha(left * look)
        end)
    end
    F.flashCount = (F.flashCount or 0) + 1
    F.Log("flash", tostring(name))
end

local function ReadyPendingCount()
    return #F.readyPending
end

local function WipeReadyPending()
    for k in pairs(readySet) do
        readySet[k] = nil
    end
    for i = #F.readyPending, 1, -1 do
        F.readyPending[i] = nil
    end
end

local function ShowStayFlash(key)
    local r = key and F.flashResolved and F.flashResolved[key]
    local name = (r and r.name) or key
    local icon = r and r.icon
    flashStayKey = key
    F.ShowFlash(name, icon, true)
end

function F.AddReadyPending(key)
    if type(key) ~= "string" then
        return
    end
    if readySet[key] then
        for i = 1, #F.readyPending do
            if F.readyPending[i] == key then
                table.remove(F.readyPending, i)
                break
            end
        end
    else
        readySet[key] = true
    end
    F.readyPending[#F.readyPending + 1] = key
end

function F.ReadyPendingHas(key)
    return type(key) == "string" and readySet[key] == true
end

function F.ShowMostRecentReadyPending()
    local key = F.readyPending[#F.readyPending]
    if not key then
        flashStayKey = nil
        StopFade()
        return
    end
    ShowStayFlash(key)
end

function F.ClearReadyPendingKey(key)
    if type(key) ~= "string" or not readySet[key] then
        return
    end
    readySet[key] = nil
    for i = #F.readyPending, 1, -1 do
        if F.readyPending[i] == key then
            table.remove(F.readyPending, i)
        end
    end
    if flashStayKey == key then
        F.ShowMostRecentReadyPending()
    elseif ReadyPendingCount() == 0 and flashStayKey then
        flashStayKey = nil
        StopFade()
    end
end

function F.ClearAllReadyPending()
    WipeReadyPending()
    if flashStayKey then
        flashStayKey = nil
        StopFade()
    end
end

local function CastValueMatches(key, value)
    local p, tag = Plain(value)
    if tag ~= "ok" then
        return false
    end
    local r = F.flashResolved and F.flashResolved[key]
    if r then
        if r.id ~= nil and p == r.id then
            return true
        end
        if type(r.name) == "string" and p == r.name then
            return true
        end
    end
    local list = F.FlashList() or {}
    for i = 1, #list do
        local def = list[i]
        if def.key == key then
            if type(def.name) == "string" and p == def.name then
                return true
            end
            if type(p) == "number" and type(def.ids) == "table" then
                for j = 1, #def.ids do
                    if def.ids[j] == p then
                        return true
                    end
                end
            end
            break
        end
    end
    return false
end

-- Immediate hide when the player casts a staying ready spell.
function F.OnFlashSpellCast(unitArg, a, b, c, d)
    if not F.FlashStayUntilUsed() or F.alertPreview then
        return
    end
    if ReadyPendingCount() == 0 then
        return
    end
    local unit, tag = Plain(unitArg)
    if tag ~= "ok" or unit ~= "player" then
        return
    end
    local keys = {}
    for i = 1, #F.readyPending do
        keys[i] = F.readyPending[i]
    end
    for i = 1, #keys do
        local key = keys[i]
        if CastValueMatches(key, a) or CastValueMatches(key, b) or CastValueMatches(key, c) or CastValueMatches(key, d) then
            F.ClearReadyPendingKey(key)
        end
    end
end

-- ---------------------------------------------------------------- scanning
local poll

local function StopPoll()
    if poll then
        poll:SetScript("OnUpdate", nil)
        poll:Hide()
    end
end

local function StartPoll()
    if not poll then
        poll = CreateFrame("Frame", "ForeverRaidFramesCooldownPoll", UIParent)
    end
    if poll._running then
        poll:Show()
        return
    end
    poll.acc = 0
    poll:Show()
    poll:SetScript("OnUpdate", function(self, dt)
        self.acc = (self.acc or 0) + (dt or 0)
        if self.acc < POLL_EVERY then
            return
        end
        self.acc = 0
        F.ScanCooldowns()
    end)
end

-- Like the frames: only in a party or raid, never solo.
function F.InGroup()
    local fn = _G.IsInGroup
    if type(fn) == "function" then
        local ok, v = pcall(fn)
        local p, tag = Plain(v)
        if ok and tag == "ok" then
            return p == true
        end
    end
    if type(_G.GetNumGroupMembers) ~= "function" then
        return false
    end
    local n = _G.GetNumGroupMembers()
    local p, tag = Plain(n)
    if tag == "nil" then
        p, tag = 0, "ok"
    end
    return tag == "ok" and type(p) == "number" and p > 0
end

function F.FlashActive()
    -- 0.6.12: the raid frames' on/off switch is not this switch.
    if not F.InGroup() then
        return false
    end
    local fdb = F.FlashDB()
    return fdb ~= nil and fdb.enabled == true and F.FlashList() ~= nil
end

local function InCombat()
    if F.InLockdown and F.InLockdown() then
        return true
    end
    if _G.UnitAffectingCombat then
        local ok, v = pcall(_G.UnitAffectingCombat, "player")
        local p, tag = Plain(v)
        return ok and tag == "ok" and p == true
    end
    return false
end
F.FlashInCombat = InCombat

-- silent: record states without flashing (login, new spells, combat start).
function F.ScanCooldowns(silent)
    if not F.FlashActive() then
        StopPoll()
        F.ClearAllReadyPending()
        return
    end
    local inCombat = InCombat()
    if inCombat and flash and flash.oocTag and flash.oocTag.IsShown and flash.oocTag:IsShown()
        and F.HideOocBoxes then
        F.HideOocBoxes()
    end
    if not inCombat then
        silent = true
        F.ClearAllReadyPending()
    end
    local list = F.FlashList()
    local anyCooldown = false
    for i = 1, #list do
        local def = list[i]
        local r = F.flashResolved[def.key]
        local cdOn = F.FlashSpellCdOn(def.key)
        local availOn = F.FlashSpellAvailOn(def.key)
        if r and r.known and (cdOn or availOn) then
            local before = state[def.key]
            local raw = ReadState(r.id)
            local now = SettleState(raw, before)
            if F.NoteSpellClock then
                F.NoteSpellClock(def.key, r.id, before, now, raw)
            end
            if now ~= nil then
                if now == "ready" and before == "cooldown" and not silent then
                    if availOn then
                        if F.FlashStayUntilUsed() then
                            F.AddReadyPending(def.key)
                            F.ShowMostRecentReadyPending()
                        else
                            F.ShowFlash(r.name, r.icon)
                        end
                        if not F.alertPreview then
                            F.PlayFlashSpellSound(def.key)
                        end
                    end
                end
                state[def.key] = now
            end
            if state[def.key] == "cooldown" then
                anyCooldown = true
                if F.ReadyPendingHas(def.key) then
                    F.ClearReadyPendingKey(def.key)
                end
                if inCombat and F.FlashCountdownOn() and cdOn and not F.alertPreview then
                    F.ShowSpellCountdown(def.key, r, now)
                else
                    F.HideSpellCountdown(def.key)
                end
            else
                F.HideSpellCountdown(def.key)
            end
            if not availOn and F.ReadyPendingHas(def.key) then
                F.ClearReadyPendingKey(def.key)
            end
        else
            state[def.key] = nil
            F.HideSpellCountdown(def.key)
            if F.ReadyPendingHas(def.key) then
                F.ClearReadyPendingKey(def.key)
            end
        end
    end
    if not inCombat then
        F.HideLiveCountdowns()
        if F.RefreshOocBoxes then
            F.RefreshOocBoxes()
        end
    end
    -- Some clients send no event when a cooldown ends: poll only in combat
    -- while waiting. Out of combat nothing pops, so there is nothing to poll.
    -- 0.6.18: keep polling while a ready flash is waiting to be used.
    if (anyCooldown or ReadyPendingCount() > 0) and inCombat then
        StartPoll()
    else
        StopPoll()
    end
end

-- ---------------------------------------------------------------- countdown (0.6.13)
local CD_ICON = 48
local CD_GAP = 8
local CD_TEXT = 16
local holder
local slotFrames = {}
local ArmCountdownDrag
local cdRows = {}
local slotOf = {} -- key -> slot index, stable so a swipe stays on its spell
local layoutSig

local function Now()
    if type(GetTime) ~= "function" then
        return nil
    end
    local p, tag = Plain(GetTime())
    if tag == "ok" and type(p) == "number" then
        return p
    end
    return nil
end

function F.FormatCountdown(left)
    if type(left) ~= "number" then
        return ""
    end
    if left < 0 then
        left = 0
    end
    if left < 3 then
        return string.format("%.1f", math.floor(left * 10 + 0.5) / 10)
    end
    return tostring(math.ceil(left - 0.0001))
end

-- Side by side, left to right. The test checks these rects do not overlap.
function F.CountdownSlotRects(n)
    n = n or 1
    if n < 1 then
        n = 1
    end
    local pitch = CD_ICON + CD_GAP
    local rects = {}
    for i = 1, n do
        rects[i] = { x = (i - 1) * pitch, y = 0, w = CD_ICON, h = CD_ICON + 4 + CD_TEXT }
    end
    return rects
end

local function CooldownInfo(id)
    local S = _G.C_Spell
    if type(S) ~= "table" or type(S.GetSpellCooldown) ~= "function" or id == nil then
        return nil
    end
    local ok, info = pcall(S.GetSpellCooldown, id)
    if not ok or type(info) ~= "table" then
        return nil
    end
    return info
end

local function PlainCooldown(info)
    if type(info) ~= "table" then
        return nil, nil
    end
    local duration = Field(info, "duration")
    local start = Field(info, "startTime")
    if type(start) ~= "number" then
        start = Field(info, "start")
    end
    if type(duration) ~= "number" then
        return nil, nil
    end
    return duration, start
end

-- 0.6.14: Forever paladin talents that change a cooldown on the flash list.
-- Sources (theforeverera.com talent pages, build 1.60.1.71346):
--   Sacred Duty rank 1/2: Divine Shield and Divine Protection -30 s / -60 s
--     https://theforeverera.com/en/talents/paladin/sacred-duty/
--   Guardian's Favor rank 1/2: Blessing of Protection -60 s / -120 s
--     https://theforeverera.com/en/talents/paladin/guardians-favor/
--   Improved Hammer of Justice rank 1/2/3: Hammer of Justice -5 / -10 / -15 s
--     https://theforeverera.com/en/talents/paladin/improved-hammer-of-justice/
--   Purifying Power rank 1/2: Exorcism and Holy Wrath -17% / -33%
--     https://theforeverera.com/en/talents/paladin/purifying-power/
-- Improved Lay on Hands is not in the Forever trees
-- (https://theforeverera.com/en/talents/paladin/improved-lay-on-hands/).
-- Light's Vigil makes the next Holy Shock free; that is handled by the
-- clear-on-ready rule, not by a length change.
-- R2 (Claude S2): ids are the rank 1 talent spell ids where Wowhead Forever
-- lists one (Guardian's Favor 20174, Improved Hammer of Justice 20487; no id
-- was found for Sacred Duty or Purifying Power). An id match wins, then the
-- name, compared without case and with any apostrophe variant treated alike.
local TALENT_CD = {
    divineshield = { { name = "Sacred Duty", flat = { 30, 60 } } },
    divineprotection = { { name = "Sacred Duty", flat = { 30, 60 } } },
    bop = { { name = "Guardian's Favor", ids = { 20174, 20175 }, flat = { 60, 120 } } },
    hammerofjustice = { { name = "Improved Hammer of Justice", ids = { 20487, 20488, 20489 }, flat = { 5, 10, 15 } } },
    exorcism = { { name = "Purifying Power", pct = { 0.17, 0.33 } } },
    holywrath = { { name = "Purifying Power", pct = { 0.17, 0.33 } } },
}
local talentRanks = {}   -- normalized talent name -> rank last read out of combat
local talentIds = {}     -- talent spell id -> rank last read out of combat
local talentRead = false
local talentAnySpent = false -- R4: the last read had at least one point spent anywhere
local talentSource = "none"

-- Lower case, and every apostrophe variant (straight, curly, grave, acute) becomes a straight one.
local function NormName(n)
    if type(n) ~= "string" then
        return nil
    end
    n = string.lower(n)
    n = (n:gsub("\226\128\153", "'"))
    n = (n:gsub("\226\128\152", "'"))
    n = (n:gsub("\194\180", "'"))
    n = (n:gsub("`", "'"))
    return n
end

local function PlainField(t, k)
    if type(t) ~= "table" then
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

local function SpellNameOf(id)
    if type(id) ~= "number" then
        return nil
    end
    local S = _G.C_Spell
    if type(S) == "table" and type(S.GetSpellName) == "function" then
        local ok, n = pcall(S.GetSpellName, id)
        local p = ok and Plain(n)
        if type(p) == "string" and p ~= "" then
            return p
        end
    end
    if type(_G.GetSpellInfo) == "function" then
        local ok, n = pcall(_G.GetSpellInfo, id)
        local p = ok and Plain(n)
        if type(p) == "string" and p ~= "" then
            return p
        end
    end
    return nil
end

-- Forever (camelot) uses trait trees: the active talent config comes from
-- C_SpecializationInfo.GetCombatConfigIDForSpecGroup(active spec group), the
-- same call Blizzard_PlayerSpells/Camelot uses. The rank is currentRank.
local function ReadTraitRanks(out, ids)
    local SI, T = _G.C_SpecializationInfo, _G.C_Traits
    if type(SI) ~= "table" or type(T) ~= "table" then
        return false
    end
    if type(SI.GetCombatConfigIDForSpecGroup) ~= "function" or type(T.GetConfigInfo) ~= "function"
        or type(T.GetTreeNodes) ~= "function" or type(T.GetNodeInfo) ~= "function"
        or type(T.GetEntryInfo) ~= "function" or type(T.GetDefinitionInfo) ~= "function" then
        return false
    end
    local group = 1
    if type(SI.GetActiveSpecGroup) == "function" then
        local ok, g = pcall(SI.GetActiveSpecGroup)
        g = ok and Plain(g)
        if type(g) == "number" and g >= 1 then
            group = g
        end
    end
    local ok, configID = pcall(SI.GetCombatConfigIDForSpecGroup, group)
    configID = ok and Plain(configID)
    if type(configID) ~= "number" then
        return false
    end
    local okc, config = pcall(T.GetConfigInfo, configID)
    local trees = okc and PlainField(config, "treeIDs")
    if type(trees) ~= "table" then
        return false
    end
    local found = false
    local spent = false
    for ti = 1, #trees do
        local treeID = Plain(trees[ti])
        local okn, nodes = pcall(T.GetTreeNodes, treeID)
        if okn and type(nodes) == "table" then
            for ni = 1, #nodes do
                local nodeID = Plain(nodes[ni])
                local oki, node = pcall(T.GetNodeInfo, configID, nodeID)
                if oki and type(node) == "table" then
                    local rank = PlainField(node, "currentRank")
                    -- R4 (Claude M1): any point spent anywhere means the tree is loaded.
                    -- R5 (Claude S1): a free or granted node has currentRank above 0
                    -- but ranksPurchased 0, so use ranksPurchased where it exists.
                    local bought = PlainField(node, "ranksPurchased")
                    if type(bought) ~= "number" then
                        bought = rank
                    end
                    if type(bought) == "number" and bought > 0 then
                        spent = true
                    end
                    local entries = PlainField(node, "entryIDs")
                    local active = PlainField(node, "activeEntry")
                    local entryID = PlainField(active, "entryID")
                    if entryID == nil and type(entries) == "table" then
                        entryID = Plain(entries[1])
                    end
                    if type(entryID) == "number" then
                        local oke, entry = pcall(T.GetEntryInfo, configID, entryID)
                        local defID = oke and PlainField(entry, "definitionID")
                        if type(defID) == "number" then
                            local okd, def = pcall(T.GetDefinitionInfo, defID)
                            local name = okd and PlainField(def, "overrideName")
                            if type(name) ~= "string" or name == "" then
                                name = okd and SpellNameOf(PlainField(def, "spellID"))
                            end
                            local spellId = okd and PlainField(def, "spellID")
                            if type(name) == "string" and type(rank) == "number" then
                                out[NormName(name)] = rank
                                if type(spellId) == "number" then
                                    ids[spellId] = rank
                                end
                                found = true
                            end
                        end
                    end
                end
            end
        end
    end
    return found, spent
end

-- Fallback: the classic tab/index talent API, by name.
local function ReadClassicTalentRanks(out)
    local getInfo = _G.GetTalentInfo
    local CSI = _G.C_SpecializationInfo
    local found = false
    local spent = false
    for tab = 1, 3 do
        local misses = 0
        for idx = 1, 40 do
            local name, rank
            if type(getInfo) == "function" then
                local ok, n, _, _, _, r = pcall(getInfo, tab, idx)
                if ok then
                    name, rank = Plain(n), Plain(r)
                end
            elseif type(CSI) == "table" and type(CSI.GetTalentInfo) == "function" then
                local ok, info = pcall(CSI.GetTalentInfo, { specializationIndex = tab, talentIndex = idx })
                if ok and type(info) == "table" then
                    name, rank = PlainField(info, "name"), PlainField(info, "rank")
                end
            end
            if type(name) == "string" and name ~= "" then
                misses = 0
                if type(rank) == "number" then
                    out[NormName(name)] = rank
                    found = true
                    if rank > 0 then
                        spent = true -- R4 (Claude M1)
                    end
                end
            else
                misses = misses + 1
                if misses >= 3 then
                    break
                end
            end
        end
    end
    return found, spent
end

-- Read talent ranks out of combat only. In combat the last read stays.
function F.RefreshTalentRanks()
    if InCombat() then
        return false
    end
    local out, ids = {}, {}
    local source = "trait"
    local ok, spent = ReadTraitRanks(out, ids)
    if not ok then
        out, ids = {}, {}
        source = "classic"
        ok, spent = ReadClassicTalentRanks(out)
    end
    if ok then
        talentRanks = out
        talentIds = ids
        talentRead = true
        talentSource = source
        talentAnySpent = spent == true
    end
    return ok
end

-- Rank of one talent: by spell id when ids are given and one matches, else by name.
function F.TalentRank(name, ids)
    if type(ids) == "table" then
        for i = 1, #ids do
            local r = talentIds[ids[i]]
            if type(r) == "number" then
                return r > 0 and r or 0
            end
        end
    end
    local r = talentRanks[NormName(name)]
    if type(r) == "number" and r > 0 then
        return r
    end
    return 0
end

-- The ranks of the talents that change a cooldown here, by display name.
local function TrackedRanks()
    local out = {}
    for _, mods in pairs(TALENT_CD) do
        for i = 1, #mods do
            out[mods[i].name] = F.TalentRank(mods[i].name, mods[i].ids)
        end
    end
    return out
end

-- /frf talents: what was read, so a name that does not match shows up.
function F.TalentReport()
    local lines = {}
    local count = 0
    for _ in pairs(talentRanks) do
        count = count + 1
    end
    -- R5 (Claude S2): show whether the last read found points spent.
    lines[1] = string.format("talents read: %s (source: %s, %d named talents found, points spent: %s)",
        talentRead and "yes" or "no", talentSource, count, talentAnySpent and "yes" or "no")
    -- R3 (Claude N3): read the tracked ranks once.
    local ranks = TrackedRanks()
    local names = {}
    for name in pairs(ranks) do
        names[#names + 1] = name
    end
    table.sort(names)
    for i = 1, #names do
        lines[#lines + 1] = string.format("%s: rank %d", names[i], ranks[names[i]])
    end
    return lines
end

function F.PrintTalents()
    if F.RefreshTalentRanks then
        F.RefreshTalentRanks()
    end
    local lines = F.TalentReport()
    for i = 1, #lines do
        print("Forever Raid Frames: " .. lines[i])
    end
end

-- R2 (Claude S1, S3): read the talents on the four talent events only. True
-- when a tracked rank changed since the last read (a first read is not a change).
function F.ReadTalentsChanged()
    local had = talentRead
    local before = TrackedRanks()
    local spentBefore = talentAnySpent
    local ok = F.RefreshTalentRanks()
    if not ok or not had then
        return false
    end
    -- R4 (Claude R4 M1, narrowing R3 S1): a login read can come back before the
    -- trait data loads, with no point spent anywhere. Skip the change check
    -- only then. If the previous read had points spent but no tracked talent,
    -- a first pick of a tracked talent is a real change and clears the lengths.
    if not spentBefore then
        return false
    end
    local after = TrackedRanks()
    for name, rank in pairs(after) do
        if before[name] ~= rank then
            return true
        end
    end
    return false
end

function F.TalentsRead()
    return talentRead
end

-- Base cooldown after the talents that change it (never below 0).
function F.TalentCooldown(key, base)
    local mods = TALENT_CD[key]
    if not mods or type(base) ~= "number" then
        return base
    end
    local cd = base
    for i = 1, #mods do
        local m = mods[i]
        local rank = F.TalentRank(m.name, m.ids)
        if rank > 0 then
            if m.flat then
                local v = m.flat[math.min(rank, #m.flat)]
                if type(v) == "number" then
                    cd = cd - v
                end
            end
            if m.pct then
                local v = m.pct[math.min(rank, #m.pct)]
                if type(v) == "number" then
                    cd = cd * (1 - v)
                end
            end
        end
    end
    if cd ~= base then
        -- R2 (Claude N2): whole seconds, so the clock never starts at 10.05.
        cd = math.floor(cd + 0.5)
    end
    if cd < 0 then
        cd = 0
    end
    return cd
end

local function BaseCooldown(key)
    local list = F.FlashList()
    if not list then
        return nil
    end
    for i = 1, #list do
        if list[i].key == key and type(list[i].cd) == "number" then
            return F.TalentCooldown(key, list[i].cd)
        end
    end
    return nil
end

-- S2 (Claude R1): drop every saved and in-memory learned length.
function F.ClearLearnedLengths()
    local fdb = F.FlashDB and F.FlashDB()
    if fdb then
        fdb.learned = nil
        if F.Save then
            F.Save()
        end
    end
    for _, row in pairs(F.flashResolved or {}) do
        if type(row) == "table" then
            row.plainDuration = nil
            row.plainId = nil
        end
    end
end

-- 0.6.14: learned plain lengths, saved per character (SavedVariablesPerCharacter).
-- Only a plain number read through Field() ever reaches here, so a secret
-- duration in combat is never stored. Each entry keeps the spell id it was
-- learned for, so a new rank (a different cooldown) does not reuse it.
local LEARNED_MAX = 4 * 3600

local function LearnedTable(create)
    local fdb = F.FlashDB and F.FlashDB()
    if not fdb then
        return nil
    end
    if type(fdb.learned) ~= "table" then
        if not create then
            return nil
        end
        fdb.learned = {}
    end
    return fdb.learned
end

local function GoodLength(v)
    return type(v) == "number" and v == v and v > GCD_MAX and v <= LEARNED_MAX
end

function F.LoadLearnedLength(key, id)
    local t = LearnedTable(false)
    local e = t and t[key]
    if type(e) ~= "table" or not GoodLength(e.len) then
        return nil
    end
    if id ~= nil and e.id ~= nil and e.id ~= id then
        return nil
    end
    return e.len
end

function F.SaveLearnedLength(key, id, len)
    local p = Plain(len)
    if not GoodLength(p) then
        return false
    end
    local pid = Plain(id)
    local t = LearnedTable(true)
    if not t then
        return false
    end
    local e = t[key]
    if type(e) == "table" and e.len == p and e.id == pid then
        return false
    end
    t[key] = { len = p, id = pid }
    if F.Save then
        F.Save()
    end
    return true
end

-- Remember a plain length, and the moment a cooldown starts, without reading
-- a secret duration or start. Combat uses this plain pair.
local GCD_BACKDATE = 1.6 -- S1: a GCD seen first can delay the cooldown read by at most this

function F.NoteSpellClock(key, id, before, nowState, rawState)
    local resolved = F.flashResolved and F.flashResolved[key]
    if not resolved then
        return
    end
    -- S1 (Claude R1): remember when isActive first went true on the GCD, so a
    -- cooldown read that comes one GCD later starts from the cast.
    if rawState == "gcd" and nowState ~= "cooldown" then
        -- R2 (Claude N4): the GCD of another spell looks the same, so a value
        -- older than one backdate window (a missed ready read) is replaced,
        -- which keeps the backdate to at most GCD_BACKDATE seconds.
        local t0 = Now()
        local old = resolved.activeSince
        if type(old) ~= "number" or (type(t0) == "number" and t0 - old > GCD_BACKDATE) then
            resolved.activeSince = t0
        end
    end
    local duration, start = PlainCooldown(CooldownInfo(id))
    local plain = type(duration) == "number" and duration > GCD_MAX and type(start) == "number"
    if type(duration) == "number" and duration > GCD_MAX then
        resolved.plainDuration = duration
        resolved.plainId = id
        if F.SaveLearnedLength then
            F.SaveLearnedLength(key, id, duration)
        end
    end
    if nowState == "ready" then
        resolved.cdStart = nil
        if rawState ~= "gcd" then
            resolved.activeSince = nil
        end
    elseif nowState == "cooldown" and before ~= "cooldown" then
        local t = Now()
        local since = resolved.activeSince
        if plain then
            resolved.cdStart = start
        elseif type(since) == "number" and type(t) == "number" and t >= since and t - since <= GCD_BACKDATE then
            resolved.cdStart = since
        else
            resolved.cdStart = t
        end
        resolved.activeSince = nil
    elseif plain then
        resolved.cdStart = start
    end
end

local function ClockLength(key, resolved)
    if resolved and type(resolved.plainDuration) == "number" and resolved.plainDuration > GCD_MAX then
        -- A length learned for another rank of the same spell is not used.
        if not (resolved.plainId ~= nil and resolved.id ~= nil and resolved.plainId ~= resolved.id) then
            return resolved.plainDuration
        end
    end
    return BaseCooldown(key)
end

-- 0.6.14: the row also ends whenever the spell reads ready, even if the plain
-- clock still shows time left. Only "ready" counts: "gcd" (isActive true and
-- isOnGCD true) does not end a running row (Claude R1, M1).
local function ReadsReady(key)
    local resolved = F.flashResolved and F.flashResolved[key]
    if not resolved or not resolved.known or resolved.id == nil then
        return false
    end
    return ReadState(resolved.id) == "ready"
end

local function EnsureHolder()
    if holder then
        return holder
    end
    holder = CreateFrame("Frame", "ForeverRaidFramesCdCounts", UIParent)
    holder:SetFrameStrata("HIGH")
    holder:SetMovable(true)
    holder:SetClampedToScreen(true)
    holder:Hide()
    ArmCountdownDrag(holder)
    return holder
end
F.EnsureCountdownHolder = EnsureHolder

local function SaveCountdownPlace(frame)
    local p, rp, px, py
    if F.ReadAlertPoint then
        p, rp, px, py = F.ReadAlertPoint(frame)
    end
    if not p then
        return
    end
    local fdb = F.FlashDB()
    if not fdb then
        return
    end
    if type(fdb.look) ~= "table" then
        fdb.look = {}
    end
    fdb.look.countdownPos = { point = p, relPoint = rp, x = px, y = py }
    if F.Save then
        F.Save()
    end
end
F.SaveCountdownPlace = SaveCountdownPlace

ArmCountdownDrag = function(frame)
    if not frame then
        return
    end
    local h = EnsureHolder()
    if F.ArmAlertDrag then
        F.ArmAlertDrag(frame, function()
            SaveCountdownPlace(h)
            if h ~= frame then
                h.isDragging = false
            end
        end)
    else
        frame:SetMovable(true)
        frame:SetClampedToScreen(true)
        frame:EnableMouse(true)
        if frame.RegisterForDrag then
            frame:RegisterForDrag("LeftButton")
        end
    end
    if frame == h then
        local start = frame:GetScript("OnDragStart")
        local stop = frame:GetScript("OnDragStop")
        frame:SetScript("OnDragStart", function(self)
            h.dragSource = self
            if start then
                start(self)
            end
        end)
        frame:SetScript("OnDragStop", function(self)
            if stop then
                stop(self)
            end
            h.dragSource = nil
        end)
    else
        frame:SetScript("OnDragStart", function(self)
            h.isDragging = true
            h.dragSource = self
            if h.StartMoving then
                h:StartMoving()
            end
        end)
        frame:SetScript("OnDragStop", function()
            if h.StopMovingOrSizing then
                h:StopMovingOrSizing()
            end
            h.isDragging = false
            h.dragSource = nil
            SaveCountdownPlace(h)
        end)
        frame:SetScript("OnHide", function(self)
            -- Another icon finishing must not cut off a drag started by a
            -- still-shown icon. Finish only if this icon started the drag,
            -- or the holder itself is already hidden.
            if h.isDragging == true and F.FinishAlertDrag then
                local holderShown = h.IsShown and h:IsShown()
                if h.dragSource == self or holderShown ~= true then
                    F.FinishAlertDrag(h, SaveCountdownPlace)
                end
            end
        end)
    end
end

local function EnsureCountSlot(i)
    if slotFrames[i] then
        return slotFrames[i]
    end
    local parent = EnsureHolder()
    local f = CreateFrame("Frame", "ForeverRaidFramesCdCount" .. i, parent)
    f:SetSize(CD_ICON, CD_ICON + 4 + CD_TEXT)
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(CD_ICON, CD_ICON)
    icon:SetPoint("TOP", f, "TOP", 0, 0)
    f.icon = icon
    local cd = CreateFrame("Cooldown", "ForeverRaidFramesCdSwipe" .. i, f)
    cd:SetSize(CD_ICON, CD_ICON)
    cd:SetPoint("TOP", f, "TOP", 0, 0)
    if cd.SetDrawSwipe then
        pcall(cd.SetDrawSwipe, cd, true)
    end
    if cd.SetHideCountdownNumbers then
        pcall(cd.SetHideCountdownNumbers, cd, true)
    end
    f.cd = cd
    local text = f:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(GameFontNormalLarge or GameFontNormal)
    text:SetPoint("TOP", icon, "BOTTOM", 0, -2)
    text:SetWordWrap(false)
    f.text = text
    f:Hide()
    slotFrames[i] = f
    ArmCountdownDrag(f)
    return f
end

local function PlaceCountdownHolder()
    local h = EnsureHolder()
    local flashFrame = F.EnsureFlashFrame and F.EnsureFlashFrame()
    if flashFrame and F.ApplyAlertLook then
        F.ApplyAlertLook("flash", flashFrame)
    end
    -- 0.6.19: the On CD box has its own scale and opacity.
    local t = F.AlertLook and F.AlertLook("countdown")
    if h.SetScale and t then
        h:SetScale(t.scale or 1)
    end
    if h.isDragging ~= true then
        h:ClearAllPoints()
        local fdb = F.FlashDB and F.FlashDB()
        local pos = fdb and type(fdb.look) == "table" and fdb.look.countdownPos
        if type(pos) == "table" and type(pos.point) == "string" and type(pos.relPoint) == "string"
            and type(pos.x) == "number" and type(pos.y) == "number" then
            h:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
        elseif flashFrame then
            h:SetPoint("TOP", flashFrame, "BOTTOM", 0, -6)
        else
            h:SetPoint("CENTER", UIParent, "CENTER", 0, 62)
        end
    end
    if h.SetAlpha and t then
        h:SetAlpha(t.alpha or 1)
    end
end
F.PlaceCountdownHolder = PlaceCountdownHolder

-- ---------------------------------------------------------------- live cooldown numbers (0.6.14)
-- In combat startTime and duration are secret, so the plain clock can be off.
-- Forever 1.60.1 (Gethe/wow-ui-source, branch forever, 1.60.1.71346) has
-- C_Spell.GetSpellCooldownDuration(spellID, ignoreGCD), which returns a
-- LuaDurationObject and is not marked secret, and
-- Cooldown:SetCooldownFromDurationObject(duration, clearIfZero). The Cooldown
-- widget then draws its own countdown numbers, so the addon never reads the
-- time. ElvUI's Forever build (Interface 16001, tukui-org/ElvUI) sets action
-- button cooldowns this way (LibActionButton-1.0). The addon passes the
-- duration object straight to the widget and never compares it or does math
-- on it. Every call is in pcall. When the API is missing or a call fails, the
-- plain clock text stays.
local function LiveCooldownAPI()
    local S = _G.C_Spell
    return type(S) == "table" and type(S.GetSpellCooldownDuration) == "function"
end

local function EnsureLiveCooldown(frame)
    if not frame then
        return nil
    end
    if frame.live then
        return frame.live
    end
    local ok, live = pcall(CreateFrame, "Cooldown", nil, frame)
    if not ok or not live or type(live.SetCooldownFromDurationObject) ~= "function" then
        return nil
    end
    -- R2 (Claude N3): the game scales its number to the widget, so the widget is
    -- icon sized and centered on the old text spot. Check the size in game.
    pcall(live.SetSize, live, CD_ICON, CD_ICON)
    pcall(live.SetPoint, live, "CENTER", frame.text or frame.icon or frame, "CENTER", 0, 0)
    if live.SetDrawSwipe then
        pcall(live.SetDrawSwipe, live, false)
    end
    if live.SetDrawEdge then
        pcall(live.SetDrawEdge, live, false)
    end
    if live.SetDrawBling then
        pcall(live.SetDrawBling, live, false)
    end
    if live.SetHideCountdownNumbers then
        pcall(live.SetHideCountdownNumbers, live, false)
    end
    pcall(live.Hide, live)
    frame.live = live
    return live
end

local function StopLive(frame)
    if frame and frame.live then
        if frame.live.Clear then
            pcall(frame.live.Clear, frame.live)
        end
        pcall(frame.live.Hide, frame.live)
    end
    if frame and frame.text then
        pcall(frame.text.Show, frame.text)
    end
end

-- R2 (Claude M1): the game draws a Cooldown widget's number only when its
-- "Show numbers for cooldowns" option (countdownForCooldowns) is on.
local function CountNumbersOn()
    if type(_G.GetCVarBool) ~= "function" then
        return false
    end
    local ok, v = pcall(_G.GetCVarBool, "countdownForCooldowns")
    return ok and v == true
end

-- Put the spell's real cooldown on the row's swipe and live widget.
-- Returns liveNumbers, swipeDone. liveNumbers is true only when the game
-- draws the number; otherwise the addon's own text stays.
local function ApplyLive(frame, id)
    if not frame or id == nil or not LiveCooldownAPI() then
        StopLive(frame)
        return false, false
    end
    -- R2 (Claude N1): the type test happens inside the pcall.
    local ok, found, dur = pcall(function()
        local d = _G.C_Spell.GetSpellCooldownDuration(id, true)
        local t = type(d)
        if t == "table" or t == "userdata" then
            return true, d
        end
        return false, nil
    end)
    if not ok or found ~= true then
        StopLive(frame)
        return false, false
    end
    -- R2 (Claude S4): the same object on the icon's swipe, so swipe and number agree.
    local swipeDone = false
    local swipe = frame.cd
    if swipe and type(swipe.SetCooldownFromDurationObject) == "function" then
        swipeDone = pcall(swipe.SetCooldownFromDurationObject, swipe, dur, true) == true
    end
    if not CountNumbersOn() then
        StopLive(frame)
        return false, swipeDone
    end
    local live = EnsureLiveCooldown(frame)
    if not live then
        StopLive(frame)
        return false, swipeDone
    end
    local okSet = pcall(live.SetCooldownFromDurationObject, live, dur, true)
    if not okSet then
        StopLive(frame)
        return false, swipeDone
    end
    pcall(live.Show, live)
    if frame.text then
        pcall(frame.text.Hide, frame.text)
    end
    return true, swipeDone
end
F.ApplyLiveCountdown = ApplyLive

local function ClearSwipe(frame)
    StopLive(frame)
    local cd = frame and frame.cd
    if cd and cd.SetCooldown then
        pcall(cd.SetCooldown, cd, 0, 0)
    end
end

-- Prefer a plain API start and length. A secret value stays out of the call,
-- and the plain start and length from NoteSpellClock drive the swipe instead.
local function ApplySwipe(frame, plainStart, plainDur, info)
    local cd = frame and frame.cd
    if not cd or not cd.SetCooldown then
        return
    end
    local start, dur = plainStart, plainDur
    local apiDur, apiStart = PlainCooldown(info)
    if type(apiDur) == "number" and apiDur > GCD_MAX and type(apiStart) == "number" then
        start, dur = apiStart, apiDur
    end
    if type(start) ~= "number" or type(dur) ~= "number" then
        return
    end
    pcall(cd.SetCooldown, cd, start, dur)
end

local function SortedRowKeys()
    local keys = {}
    for key in pairs(cdRows) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

local function TickerNeeded()
    for _, row in pairs(cdRows) do
        if type(row.endAt) == "number" then
            return true
        end
    end
    return false
end

local function FreeSlot()
    local used = {}
    for _, idx in pairs(slotOf) do
        used[idx] = true
    end
    local i = 1
    while used[i] do
        i = i + 1
    end
    return i
end

local function RelayoutCountdowns()
    local keys = SortedRowKeys()
    local sig = table.concat(keys, "\n")
    local h = EnsureHolder()
    if sig == layoutSig then
        return
    end
    layoutSig = sig
    for key, idx in pairs(slotOf) do
        if not cdRows[key] then
            local old = slotFrames[idx]
            if old then
                ClearSwipe(old)
                old:Hide()
            end
            slotOf[key] = nil
        end
    end
    if #keys == 0 then
        h:SetScript("OnUpdate", nil)
        if F.FinishAlertDrag then
            F.FinishAlertDrag(h, SaveCountdownPlace)
        else
            h.isDragging = false
        end
        h:Hide()
        return
    end
    for i = 1, #keys do
        if not slotOf[keys[i]] then
            slotOf[keys[i]] = FreeSlot()
        end
    end
    local rects = F.CountdownSlotRects(#keys)
    h:SetSize(rects[#rects].x + rects[#rects].w, rects[1].h)
    PlaceCountdownHolder()
    local used = {}
    for i = 1, #keys do
        local row = cdRows[keys[i]]
        local f = EnsureCountSlot(slotOf[keys[i]])
        used[slotOf[keys[i]]] = true
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", h, "TOPLEFT", rects[i].x, -rects[i].y)
        if row.icon then
            f.icon:SetTexture(row.icon)
            f.icon:Show()
        elseif f.icon.Hide then
            f.icon:Hide()
        end
        f.text:SetText(row.text or "")
        f:Show()
        row.frame = f
        if row.live then
            local resolved = F.flashResolved and F.flashResolved[keys[i]]
            -- R3 (Claude N2): only the first return is used here. ApplyLive has
            -- already put the duration object on this slot's swipe (second
            -- return), so the plain swipe must not be applied over it.
            row.live = ApplyLive(f, resolved and resolved.id)
        else
            StopLive(f)
        end
    end
    for i = 1, #slotFrames do
        if not used[i] then
            ClearSwipe(slotFrames[i])
            slotFrames[i]:Hide()
        end
    end
    ArmCountdownDrag(h)
    h:Show()
    if TickerNeeded() then
        if not h:GetScript("OnUpdate") then
            h:SetScript("OnUpdate", function(self, dt)
                self.acc = (self.acc or 0) + (dt or 0)
                if self.acc < 0.05 then
                    return
                end
                self.acc = 0
                F.TickCountdowns()
            end)
        end
    else
        h:SetScript("OnUpdate", nil)
    end
end

local function LiveRowEnds(key, left)
    local resolved = F.flashResolved and F.flashResolved[key]
    if not resolved or not resolved.known or resolved.id == nil then
        return left <= 0
    end
    local st = ReadState(resolved.id)
    if st == "ready" then
        return true
    end
    -- R3 (Claude M1): "gcd" counts as cooldown, as the scan path settles it,
    -- so a GCD read after the plain clock ran out does not end the row.
    return left <= 0 and st ~= "cooldown" and st ~= "gcd"
end

function F.TickCountdowns()
    local now = Now()
    if not now then
        return
    end
    local drop = {}
    for key, row in pairs(cdRows) do
        if type(row.endAt) == "number" then
            local left = row.endAt - now
            local liveRow = row.live and not row.preview and not row.test
            -- A live row ends when the spell reads ready, or when the clock is past
            -- its end and the state is not cooldown (R2, Claude M2). While it still
            -- reads cooldown, the live widget draws the time.
            local ends
            if liveRow then
                ends = LiveRowEnds(key, left)
            else
                ends = left <= 0 or (not row.preview and not row.test and ReadsReady(key))
            end
            if ends then
                drop[#drop + 1] = key
            elseif not liveRow and row.frame and row.frame.text then
                row.frame.text:SetText(F.FormatCountdown(left))
            end
        end
    end
    if #drop == 0 then
        return
    end
    for i = 1, #drop do
        cdRows[drop[i]] = nil
    end
    RelayoutCountdowns()
end

function F.HideSpellCountdown(key)
    if cdRows[key] then
        cdRows[key] = nil
        RelayoutCountdowns()
    end
end

function F.HideLiveCountdowns()
    local changed = false
    for key, row in pairs(cdRows) do
        if not row.test then
            cdRows[key] = nil
            changed = true
        end
    end
    if changed then
        RelayoutCountdowns()
    end
end

function F.HideAllCountdowns()
    cdRows = {}
    slotOf = {}
    layoutSig = nil
    if holder then
        holder:SetScript("OnUpdate", nil)
        if F.FinishAlertDrag then
            F.FinishAlertDrag(holder, SaveCountdownPlace)
        else
            holder.isDragging = false
        end
        if holder.previewTag then
            holder.previewTag:Hide()
        end
        holder:Hide()
    end
    for i = 1, #slotFrames do
        ClearSwipe(slotFrames[i])
        slotFrames[i]:Hide()
    end
end

function F.PlacePreviewCountdowns()
    if holder and holder:IsShown() then
        PlaceCountdownHolder()
    end
end

function F.ShowPreviewCountdowns()
    cdRows.__preview1 = { preview = true, test = true, name = "Holy Shock", icon = 135928, text = "6" }
    cdRows.__preview2 = { preview = true, test = true, name = "Divine Favor", icon = 135915, text = "45" }
    RelayoutCountdowns()
    local h = EnsureHolder()
    if not h.previewTag then
        local fs = h:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontHighlightSmall or GameFontNormal)
        fs:SetPoint("BOTTOM", h, "TOP", 0, 4)
        h.previewTag = fs
    end
    h.previewTag:SetText("Preview: drag to move")
    h.previewTag:Show()
    ArmCountdownDrag(h)
end

-- spellState: the state ScanCooldowns just read (N3: no second GetSpellCooldown).
function F.ShowSpellCountdown(key, resolved, spellState)
    if F.alertPreview or not resolved then
        return
    end
    if not F.FlashCountdownOn() then
        F.HideSpellCountdown(key)
        return
    end
    local startAt = resolved.cdStart
    local length = ClockLength(key, resolved)
    local now = Now()
    if type(startAt) ~= "number" or type(length) ~= "number" or not now then
        F.HideSpellCountdown(key)
        return
    end
    local left = startAt + length - now
    local row = cdRows[key]
    -- R2 (Claude M2): a live row shows the game's real time, so the plain clock
    -- running out does not end it while the spell still reads cooldown. It ends
    -- when the spell reads ready, or when the clock is past its end and the
    -- state is not cooldown (for example when the state cannot be read).
    local wasLive = row ~= nil and row.live == true and not row.preview and not row.test
    if spellState == "ready" or (left <= 0 and not (wasLive and spellState == "cooldown")) then
        F.HideSpellCountdown(key)
        return
    end
    local text = F.FormatCountdown(left)
    local info = CooldownInfo(resolved.id)
    if row and row.frame and not row.preview and not row.test then
        row.endAt = startAt + length
        row.name = resolved.name
        row.icon = resolved.icon
        row.text = text
        if row.frame.text then
            row.frame.text:SetText(text)
        end
        local liveNow, swipeDone = ApplyLive(row.frame, resolved.id)
        if not swipeDone then
            ApplySwipe(row.frame, startAt, length, info)
        end
        row.live = liveNow
        if left <= 0 and not liveNow then
            F.HideSpellCountdown(key)
        end
        return
    end
    cdRows[key] = { endAt = startAt + length, name = resolved.name, icon = resolved.icon, text = text }
    RelayoutCountdowns()
    if cdRows[key] and cdRows[key].frame then
        local liveNow, swipeDone = ApplyLive(cdRows[key].frame, resolved.id)
        if not swipeDone then
            ApplySwipe(cdRows[key].frame, startAt, length, info)
        end
        cdRows[key].live = liveNow
    end
end

function F.ShowTestCountdown()
    if F.alertPreview then
        return
    end
    local now = Now() or 0
    local text = F.FormatCountdown(4)
    local row = cdRows.__test
    if row and row.frame and row.test then
        row.endAt = now + 4
        row.name = "Holy Shock"
        row.icon = 135928
        row.text = text
        if row.frame.text then
            row.frame.text:SetText(text)
        end
        if row.frame.cd and row.frame.cd.SetCooldown then
            pcall(row.frame.cd.SetCooldown, row.frame.cd, now, 4)
        end
        return
    end
    cdRows.__test = {
        test = true,
        endAt = now + 4,
        name = "Holy Shock",
        icon = 135928,
        text = text,
    }
    RelayoutCountdowns()
    local frame = cdRows.__test and cdRows.__test.frame
    if frame and frame.cd and frame.cd.SetCooldown then
        pcall(frame.cd.SetCooldown, frame.cd, now, 4)
    end
end

-- The frame showing one spell's countdown row, or nil (used by the tests).
function F.CountdownRowFrame(key)
    local row = cdRows[key]
    return row and row.frame or nil
end

function F.CountdownShown(key)
    local row = cdRows[key]
    return row and row.frame and row.frame:IsShown()
end

function F.StopCooldownFlash()
    StopPoll()
    F.ClearAllReadyPending()
    StopFade()
    F.HideAllCountdowns()
    for k in pairs(state) do
        state[k] = nil
    end
end

function F.StartCooldownFlash()
    -- R2 (Claude S3): talents are read on the talent events, not here, because
    -- this also runs on every roster update.
    F.RefreshFlashSpells()
    F.ScanCooldowns(true)
end

function F.SetFlashEnabled(on)
    local fdb = F.FlashDB()
    if not fdb then
        return
    end
    fdb.enabled = on and true or false
    F.Save()
    F.ApplyFlashEvents()
end

function F.SayFlashState(on)
    if on then
        print("Forever Raid Frames: cooldown and proc alerts on. They keep running when the frames are hidden.")
    else
        print("Forever Raid Frames: cooldown and proc alerts off.")
    end
end

-- Own event frame, same idea as the boss alerts. On only while the master
-- switch is on. The raid frames being hidden does not unregister these.
local flashEv = CreateFrame("Frame", "ForeverRaidFramesCooldownEvents")
F.cooldownEventFrame = flashEv
local flashEventsOn = false

local FLASH_EVENTS = {
    "SPELL_UPDATE_COOLDOWN",
    "SPELLS_CHANGED",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_ENTERING_WORLD",
    "GROUP_ROSTER_UPDATE",
    "RAID_ROSTER_UPDATE",
    "PLAYER_TALENT_UPDATE", -- S2: a respec can change cooldowns
}
-- Registered with pcall: a client without this event must not stop the rest.
local OPTIONAL_EVENTS = { "TRAIT_CONFIG_UPDATED" }

local function ClassHasAlerts()
    local spells = F.FlashList and F.FlashList()
    if type(spells) == "table" and spells[1] ~= nil then
        return true
    end
    local procs = F.ProcList and F.ProcList()
    if type(procs) == "table" and procs[1] ~= nil then
        return true
    end
    return false
end

function F.ApplyFlashEvents()
    local fdb = F.FlashDB()
    -- A class with no cooldown list and no proc list registers nothing, same as off.
    local on = fdb ~= nil and fdb.enabled == true and ClassHasAlerts()
    if on then
        if not flashEventsOn then
            for i = 1, #FLASH_EVENTS do
                flashEv:RegisterEvent(FLASH_EVENTS[i])
            end
            for i = 1, #OPTIONAL_EVENTS do
                pcall(flashEv.RegisterEvent, flashEv, OPTIONAL_EVENTS[i])
            end
            if flashEv.RegisterUnitEvent then
                flashEv:RegisterUnitEvent("UNIT_AURA", "player")
                flashEv:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
            else
                flashEv:RegisterEvent("UNIT_AURA")
                flashEv:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
            end
            flashEventsOn = true
        end
        if F.RefreshTalentRanks then
            F.RefreshTalentRanks()
        end
        F.StartCooldownFlash()
        if F.ScanProcs then
            F.ScanProcs()
        end
        return
    end
    flashEv:UnregisterAllEvents()
    flashEventsOn = false
    F.StopCooldownFlash()
    if F.StopProcAlerts then
        F.StopProcAlerts()
    end
end

flashEv:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4, arg5)
    local fdb = F.FlashDB()
    if not (fdb and fdb.enabled == true) then
        F.ApplyFlashEvents()
        return
    end
    if event == "UNIT_AURA" then
        local unit, tag = Plain(arg1)
        if tag == "ok" and unit ~= "player" then
            return
        end
        if F.ScanProcs then
            F.ScanProcs()
        end
        return
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        F.OnFlashSpellCast(arg1, arg2, arg3, arg4, arg5)
        F.ScanCooldowns()
        return
    end
    if event == "SPELL_UPDATE_COOLDOWN" then
        F.ScanCooldowns()
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        if F.alertPreview and F.CancelAlertPreview then
            F.CancelAlertPreview()
        end
        if F.HideOocBoxes then
            F.HideOocBoxes()
        end
        -- Quiet read at the combat edge, so a cooldown that ended out of
        -- combat does not flash as the fight starts.
        F.ClearAllReadyPending()
        F.ScanCooldowns(true)
        if F.ScanProcs then
            F.ScanProcs()
        end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        -- Frames-off never hears this on the main frame, so the proc block
        -- would otherwise stay set for the rest of the session.
        if F.ClearAuraBlock then
            F.ClearAuraBlock()
        end
        F.ClearAllReadyPending()
        F.ScanCooldowns(true)
        if F.ScanProcs then
            F.ScanProcs()
        end
        if F.RefreshOocBoxes then
            F.RefreshOocBoxes()
        end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if F.ClearAuraBlock then
            F.ClearAuraBlock()
        end
        -- Login / reload: never show a stay-until-used flash for a spell that
        -- was already ready.
        F.ClearAllReadyPending()
        local changed = F.ReadTalentsChanged()
        F.StartCooldownFlash()
        if changed and F.ClearLearnedLengths then
            F.ClearLearnedLengths()
        end
        if F.ScanProcs then
            F.ScanProcs()
        end
        if F.RefreshOocBoxes then
            F.RefreshOocBoxes()
        end
        return
    end
    -- R3 (Claude N1): SPELLS_CHANGED no longer walks the talent tree; the
    -- talent events and PLAYER_ENTERING_WORLD do.
    if event == "SPELLS_CHANGED" then
        F.StartCooldownFlash()
        if F.ScanProcs then
            F.ScanProcs()
        end
        return
    end
    if event == "PLAYER_TALENT_UPDATE" or event == "TRAIT_CONFIG_UPDATED" then
        -- R2 (Claude S1): the saved lengths are dropped only when a rank that
        -- changes a cooldown really changed. This event also fires at login
        -- and when a talent point is gained, which must not wipe them.
        local changed = F.ReadTalentsChanged()
        F.StartCooldownFlash()
        -- After the refresh, which carries in-memory lengths over.
        if changed and F.ClearLearnedLengths then
            F.ClearLearnedLengths()
        end
        if event == "SPELLS_CHANGED" and F.ScanProcs then
            F.ScanProcs()
        end
        return
    end
    if event == "GROUP_ROSTER_UPDATE" or event == "RAID_ROSTER_UPDATE" then
        F.StartCooldownFlash()
        if F.ScanProcs then
            F.ScanProcs()
        end
    end
end)

function F.SetFlashSpell(key, on)
    local fdb = F.FlashDB()
    if not fdb then
        return
    end
    WriteSpellPicks(key, on and true or false, on and true or false)
    F.Save()
    state[key] = nil
    if not on and F.ClearReadyPendingKey then
        F.ClearReadyPendingKey(key)
    end
    if not on then
        F.HideSpellCountdown(key)
    end
    F.ScanCooldowns(true)
end

-- ---------------------------------------------------------------- out of combat boxes (0.6.19)
local FLASH_HIT_LIVE = { 82, 82, 0, 40 }

local function PaintOocBorder(frame, on)
    if not frame then
        return
    end
    if on and not frame.oocBorder then
        local t = {}
        for i, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local tex = frame:CreateTexture(nil, "BORDER")
            if side == "TOP" or side == "BOTTOM" then
                tex:SetPoint(side .. "LEFT", frame, side .. "LEFT", -4, 0)
                tex:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", 4, 0)
                tex:SetHeight(2)
            else
                tex:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, 4)
                tex:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, 0, -4)
                tex:SetWidth(2)
            end
            tex:SetColorTexture(0.95, 0.82, 0.28, 0.95)
            t[i] = tex
        end
        frame.oocBorder = t
    end
    if frame.oocBorder then
        for i = 1, #frame.oocBorder do
            if on then
                frame.oocBorder[i]:Show()
            else
                frame.oocBorder[i]:Hide()
            end
        end
    end
end

local function OocTag(frame, text)
    if not frame then
        return
    end
    if not frame.oocTag then
        local fs = frame:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontHighlightSmall or GameFontNormal)
        fs:SetPoint("BOTTOM", frame, "TOP", 0, 6)
        frame.oocTag = fs
    end
    frame.oocTag:SetText(text or "")
    frame.oocTag:Show()
end

local function HideOocTag(frame)
    if frame and frame.oocTag then
        frame.oocTag:Hide()
    end
    PaintOocBorder(frame, false)
end

function F.OocBoxesWanted()
    if not F.FlashShowBoxesOoc() then
        return false
    end
    if F.alertPreview then
        return false
    end
    if InCombat() then
        return false
    end
    return true
end

function F.HideOocBoxes()
    local f = flash
    if f then
        local wasPlaceholder = f.oocTag and f.oocTag.IsShown and f.oocTag:IsShown()
        HideOocTag(f)
        if f.SetHitRectInsets then
            f:SetHitRectInsets(FLASH_HIT_LIVE[1], FLASH_HIT_LIVE[2], FLASH_HIT_LIVE[3], FLASH_HIT_LIVE[4])
        end
        if wasPlaceholder and not F.alertPreview and not flashStayKey then
            f:Hide()
        end
    end
    if holder then
        HideOocTag(holder)
    end
    if cdRows.__ooc1 or cdRows.__ooc2 then
        cdRows.__ooc1 = nil
        cdRows.__ooc2 = nil
        if not F.alertPreview then
            RelayoutCountdowns()
        end
    end
    if F.HideBossOocBoxes then
        F.HideBossOocBoxes()
    end
end

function F.ShowOocBoxes()
    if not F.OocBoxesWanted() then
        F.HideOocBoxes()
        return
    end
    local f = EnsureFlash()
    local a = F.ApplyAlertLook and F.ApplyAlertLook("flash", f) or 1
    if f.SetHitRectInsets then
        -- The OOC placeholder is easy to drag; live combat keeps the icon inset.
        f:SetHitRectInsets(0, 0, 0, 0)
    end
    if f.text then
        f.text:SetText("Holy Shock ready")
    end
    if f.icon then
        f.icon:SetTexture(135928)
        f.icon:Show()
    end
    f:SetAlpha(a)
    OocTag(f, "Available - drag to move")
    PaintOocBorder(f, true)
    f:Show()
    cdRows.__ooc1 = { preview = true, test = true, name = "Holy Shock", icon = 135928, text = "6" }
    cdRows.__ooc2 = { preview = true, test = true, name = "Divine Favor", icon = 135915, text = "45" }
    RelayoutCountdowns()
    local h = EnsureHolder()
    OocTag(h, "On CD - drag to move")
    PaintOocBorder(h, true)
    PlaceCountdownHolder()
    h:Show()
    if F.ShowBossOocBoxes then
        F.ShowBossOocBoxes()
    end
end

function F.RefreshOocBoxes()
    if F.OocBoxesWanted() then
        F.ShowOocBoxes()
    else
        F.HideOocBoxes()
    end
end

local oocWatch = CreateFrame("Frame", "ForeverRaidFramesOocBoxWatch", UIParent)
oocWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
oocWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
oocWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
oocWatch:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        F.HideOocBoxes()
        return
    end
    F.RefreshOocBoxes()
end)

-- ---------------------------------------------------------------- panel
local panel, panelRows, procRows, masterBtn, countdownBtn, stayBtn, oocBtn, lookValues, moveBtn
local function SetCheck(btn, on)
    if btn and btn.check then
        btn.check:SetText(on and "X" or "")
    end
end

local function RefreshPanel()
    if not panel then
        return
    end
    local fdb = F.FlashDB()
    SetCheck(masterBtn, fdb and fdb.enabled == true)
    SetCheck(countdownBtn, F.FlashCountdownOn())
    SetCheck(stayBtn, F.FlashStayUntilUsed())
    SetCheck(oocBtn, F.FlashShowBoxesOoc())
    local list = F.FlashList() or {}
    for i = 1, #panelRows do
        local row = panelRows[i]
        local def = list[i]
        if def then
            local r = F.flashResolved[def.key]
            if row.cdBtn then
                SetCheck(row.cdBtn, F.FlashSpellCdOn(def.key))
                row.cdBtn:Show()
            end
            if row.availBtn then
                SetCheck(row.availBtn, F.FlashSpellAvailOn(def.key))
                row.availBtn:Show()
            end
            row.label:SetText(def.name)
            if r and r.known then
                row.label:SetTextColor(0.92, 0.92, 0.88, 1)
            else
                row.label:SetTextColor(0.50, 0.50, 0.50, 1)
            end
            if row.soundBtn and row.soundBtn.label then
                row.soundBtn.label:SetText("Sound: " .. F.FlashSoundName(F.FlashSpellSound(def.key)))
                row.soundBtn:Show()
            end
            if row.soundTest then
                row.soundTest:Show()
            end
            row:Show()
        else
            if row.cdBtn then
                row.cdBtn:Hide()
            end
            if row.availBtn then
                row.availBtn:Hide()
            end
            if row.soundBtn then
                row.soundBtn:Hide()
            end
            if row.soundTest then
                row.soundTest:Hide()
            end
            row:Hide()
        end
    end
    for kind, v in pairs(lookValues or {}) do
        local scale, alpha
        if kind == "boss" then
            local b = F.BossDB and F.BossDB()
            scale = b and b.scale or 1
            alpha = b and b.opacity or 1
        else
            local t = F.AlertLook and F.AlertLook(kind)
            scale = t and t.scale
            alpha = t and t.alpha
        end
        if scale then
            v.size:SetText(tostring(math.floor(scale * 100 + 0.5)) .. "%")
        end
        if alpha then
            v.alpha:SetText(tostring(math.floor(alpha * 100 + 0.5)) .. "%")
        end
    end
    if moveBtn and moveBtn.label then
        moveBtn.label:SetText("Preview and move")
    end
    local plist = (F.ProcList and F.ProcList()) or {}
    for i = 1, #(procRows or {}) do
        local row = procRows[i]
        if plist[i] then
            SetCheck(row, F.ProcOn(plist[i].key))
            row:Show()
        else
            row:Hide()
        end
    end
end
F.RefreshFlashPanel = RefreshPanel

local function MakeCheckRow(parent, name, rect, label, onClick)
    local btn = CreateFrame("Button", name, parent)
    btn:EnableMouse(true)
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", rect.x, -rect.y)
    btn:SetSize(rect.w, rect.h)
    local box = btn:CreateTexture(nil, "ARTWORK")
    box:SetSize(16, 16)
    box:SetPoint("LEFT", btn, "LEFT", 0, 0)
    box:SetColorTexture(0.18, 0.20, 0.24, 1)
    local check = btn:CreateFontString(nil, "OVERLAY")
    check:SetFontObject(GameFontHighlight)
    check:SetPoint("CENTER", box, "CENTER", 0, 0)
    btn.check = check
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontNormal)
    fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(label or "")
    btn.label = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function BuildPanel()
    if panel then
        return
    end
    local list = F.FlashList() or {}
    local plist = (F.ProcList and F.ProcList()) or {}
    local r = L.FlashPanelRects(#list, #plist)
    panel = CreateFrame("Frame", "ForeverRaidFramesFlashPanel", UIParent)
    panel:SetFrameStrata("DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(panel)
    end
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetSize(r.window.w, r.window.h)
    panel:SetPoint("CENTER", UIParent, "CENTER", 260, 0)
    panel:Hide()
    if type(_G.UISpecialFrames) == "table" then
        local frames = _G.UISpecialFrames
        local found = false
        for i = 1, #frames do
            if frames[i] == "ForeverRaidFramesFlashPanel" then
                found = true
                break
            end
        end
        if not found then
            frames[#frames + 1] = "ForeverRaidFramesFlashPanel"
        end
    end
    local titleBar = CreateFrame("Frame", "ForeverRaidFramesFlashTitle", panel)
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
    title:SetText("Cooldown flash and procs")

    -- Same close-button rule as the options window: child of the title bar,
    -- higher frame level, so the drag bar cannot eat the click.
    local closeBtn = CreateFrame("Button", "ForeverRaidFramesFlashClose", titleBar)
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
    F.flashClose = closeBtn

    masterBtn = MakeCheckRow(panel, "ForeverRaidFramesFlashMaster", r.master, "Alerts on (cooldowns and procs)", function()
        local fdb = F.FlashDB()
        F.SetFlashEnabled(not (fdb and fdb.enabled == true))
        RefreshPanel()
    end)
    countdownBtn = MakeCheckRow(panel, "ForeverRaidFramesFlashCountdown", r.countdown, r.countdown.label, function()
        F.SetFlashCountdown(not F.FlashCountdownOn())
        RefreshPanel()
    end)
    stayBtn = MakeCheckRow(panel, "ForeverRaidFramesFlashStay", r.stayUntilUsed, r.stayUntilUsed.label, function()
        F.SetFlashStayUntilUsed(not F.FlashStayUntilUsed())
        RefreshPanel()
    end)
    oocBtn = MakeCheckRow(panel, "ForeverRaidFramesFlashOoc", r.showBoxesOoc, r.showBoxesOoc.label, function()
        F.SetFlashShowBoxesOoc(not F.FlashShowBoxesOoc())
        RefreshPanel()
    end)

    local function Header(rect, text)
        local fs = panel:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontHighlightSmall)
        fs:SetJustifyH("LEFT")
        fs:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
        fs:SetSize(rect.w, rect.h)
        fs:SetTextColor(0.93, 0.78, 0.35, 1)
        fs:SetText(text)
    end
    Header(r.cdHeader, "On CD and Available")
    Header(r.procHeader, "Show while the proc is on you")

    procRows = {}
    for i = 1, #plist do
        local key = plist[i].key
        procRows[i] = MakeCheckRow(panel, "ForeverRaidFramesProcRow" .. i, r.procRows[i], plist[i].name, function()
            F.SetProcOn(key, not F.ProcOn(key))
            RefreshPanel()
        end)
    end

    local function SoundChip(name, rect, text, onClick)
        local b = CreateFrame("Button", name, panel)
        b:EnableMouse(true)
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
        b:SetSize(rect.w, rect.h)
        local bg2 = b:CreateTexture(nil, "BACKGROUND")
        bg2:SetAllPoints()
        bg2:SetColorTexture(0.18, 0.21, 0.27, 1)
        local fs = b:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontHighlightSmall or GameFontHighlight)
        fs:SetPoint("CENTER")
        fs:SetText(text)
        b.label = fs
        b:SetScript("OnClick", onClick)
        return b
    end

    local function MakeNameRow(name, rect, label)
        local row = CreateFrame("Frame", name, panel)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
        row:SetSize(rect.w, rect.h)
        local fs = row:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontNormal)
        fs:SetPoint("LEFT", row, "LEFT", 0, 0)
        fs:SetJustifyH("LEFT")
        fs:SetText(label or "")
        row.label = fs
        return row
    end

    panelRows = {}
    for i = 1, #list do
        local key = list[i].key
        panelRows[i] = MakeNameRow("ForeverRaidFramesFlashSpell" .. i, r.rows[i], list[i].name)
        panelRows[i].cdBtn = MakeCheckRow(panel, "ForeverRaidFramesFlashSpellCd" .. i, r.cdChecks[i], r.cdChecks[i].label, function()
            F.SetFlashSpellCd(key, not F.FlashSpellCdOn(key))
            RefreshPanel()
        end)
        panelRows[i].availBtn = MakeCheckRow(panel, "ForeverRaidFramesFlashSpellAvail" .. i, r.availChecks[i], r.availChecks[i].label, function()
            F.SetFlashSpellAvail(key, not F.FlashSpellAvailOn(key))
            RefreshPanel()
        end)
        panelRows[i].soundBtn = SoundChip("ForeverRaidFramesFlashSound" .. i, r.soundBtns[i], "Sound: Off", function()
            F.CycleFlashSpellSound(key)
            RefreshPanel()
        end)
        panelRows[i].soundTest = SoundChip("ForeverRaidFramesFlashSoundTest" .. i, r.soundTests[i], "Play", function()
            F.PreviewFlashSpellSound(key)
        end)
        -- 0.6.21: subtle row shading so the two spell columns stay readable
        -- on the solid dark panel. Layout rects and window height stay put.
        local shade = panel:CreateTexture(nil, "BORDER")
        local rowTop = r.rows[i]
        local sound = r.soundBtns[i]
        local play = r.soundTests[i]
        local left = rowTop.x - 2
        local right = play.x + play.w + 2
        local shadeH = (sound.y + sound.h) - rowTop.y
        shade:SetPoint("TOPLEFT", panel, "TOPLEFT", left, -rowTop.y)
        shade:SetSize(right - left, shadeH)
        local visualRow = i - 1
        if #list > 7 then
            visualRow = (i - 1) % math.ceil(#list / 2)
        end
        if (visualRow % 2) == 0 then
            shade:SetColorTexture(0.11, 0.12, 0.16, 1)
        else
            shade:SetColorTexture(0.09, 0.10, 0.13, 1)
        end
        panelRows[i].shade = shade
        panelRows[i].shadeH = shadeH
        panelRows[i].visualRow = visualRow
    end
    if #list > 7 and r.rows[1] and r.soundTests[1] then
        local spellRows = math.ceil(#list / 2)
        local leftPlay = r.soundTests[spellRows]
        local rightName = r.rows[spellRows + 1]
        if leftPlay and rightName then
            local div = panel:CreateTexture(nil, "ARTWORK")
            local x = math.floor((leftPlay.x + leftPlay.w + rightName.x) / 2)
            local top = r.rows[1].y - 2
            local lastLeft = r.soundTests[spellRows]
            local bottom = lastLeft.y + lastLeft.h + 2
            div:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -top)
            div:SetSize(1, bottom - top)
            div:SetColorTexture(0.42, 0.45, 0.52, 1)
            panel.colDivider = div
        end
    end

    -- Look: size, opacity, place of each alert.
    Header(r.lookHeader, "Look")
    Header(r.sizeHead, "Size")
    Header(r.alphaHead, "Opacity")
    local function Small(name, rect, text, onClick)
        local b = CreateFrame("Button", name, panel)
        b:EnableMouse(true)
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
        b:SetSize(rect.w, rect.h)
        local bg2 = b:CreateTexture(nil, "BACKGROUND")
        bg2:SetAllPoints()
        bg2:SetColorTexture(0.18, 0.21, 0.27, 1)
        local fs = b:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontHighlight)
        fs:SetPoint("CENTER")
        fs:SetText(text)
        b.label = fs
        b:SetScript("OnClick", onClick)
        return b
    end
    local function Value(rect)
        local fs = panel:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontHighlightSmall)
        fs:SetJustifyH("CENTER")
        fs:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
        fs:SetSize(rect.w, rect.h)
        return fs
    end
    lookValues = {}
    local lookPlan = L.FLASH_LOOK_ROWS or {}
    for i = 1, #lookPlan do
        local kind = lookPlan[i].kind
        local lr = r.lookRows[i]
        local lab = panel:CreateFontString(nil, "OVERLAY")
        lab:SetFontObject(GameFontNormalSmall)
        lab:SetJustifyH("LEFT")
        lab:SetPoint("TOPLEFT", panel, "TOPLEFT", lr.label.x, -lr.label.y)
        lab:SetSize(lr.label.w, lr.label.h)
        lab:SetText(lookPlan[i].label)
        local sv, av = Value(lr.sizeValue), Value(lr.alphaValue)
        lookValues[kind] = { size = sv, alpha = av }
        local function step(field, dir)
            return function()
                if kind == "boss" then
                    if F.StepBossLook then
                        F.StepBossLook(field, dir)
                    end
                else
                    F.StepAlertLook(kind, field, dir)
                end
                RefreshPanel()
            end
        end
        Small("ForeverRaidFramesLook" .. i .. "SizeMinus", lr.sizeMinus, "-", step("scale", -1))
        Small("ForeverRaidFramesLook" .. i .. "SizePlus", lr.sizePlus, "+", step("scale", 1))
        Small("ForeverRaidFramesLook" .. i .. "AlphaMinus", lr.alphaMinus, "-", step("alpha", -1))
        Small("ForeverRaidFramesLook" .. i .. "AlphaPlus", lr.alphaPlus, "+", step("alpha", 1))
    end
    moveBtn = Small("ForeverRaidFramesLookMove", r.preview, "Preview and move", function()
        if F.OpenAlertPreview then
            F.OpenAlertPreview()
        end
        RefreshPanel()
    end)
    Small("ForeverRaidFramesLookSave", r.savePreview, "Save", function()
        if F.SaveAlertPreview then
            F.SaveAlertPreview()
        end
        RefreshPanel()
    end)
    Small("ForeverRaidFramesLookCancel", r.cancelPreview, "Cancel", function()
        if F.CancelAlertPreview then
            F.CancelAlertPreview()
        end
        RefreshPanel()
    end)
    Small("ForeverRaidFramesLookReset", r.resetLook, "Reset look", function()
        F.ResetAlertLook()
        RefreshPanel()
    end)
    -- Closing the panel drops an unsaved preview. A fight keeps the last save.
    panel:SetScript("OnHide", function()
        if F.alertPreview and F.CancelAlertPreview then
            F.CancelAlertPreview()
        end
    end)

    local test = CreateFrame("Button", "ForeverRaidFramesFlashTest", panel)
    test:EnableMouse(true)
    test:SetPoint("TOPLEFT", panel, "TOPLEFT", r.test.x, -r.test.y)
    test:SetSize(r.test.w, r.test.h)
    local tb = test:CreateTexture(nil, "BACKGROUND")
    tb:SetAllPoints()
    tb:SetColorTexture(0.16, 0.28, 0.19, 1)
    local tfs = test:CreateFontString(nil, "OVERLAY")
    tfs:SetFontObject(GameFontHighlightSmall)
    tfs:SetPoint("CENTER")
    tfs:SetText("Test")
    test:SetScript("OnClick", function()
        local first = list[1] and F.flashResolved[list[1].key]
        F.ShowFlash(first and first.name or "Holy Shock", first and first.icon or nil)
        F.ShowTestCountdown()
        if list[1] then
            F.PreviewFlashSpellSound(list[1].key)
        end
        if F.TestProcPopup then
            F.TestProcPopup()
        end
    end)

    local help = panel:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(GameFontDisableSmall)
    help:SetJustifyH("LEFT")
    help:SetWordWrap(true)
    help:SetPoint("TOPLEFT", panel, "TOPLEFT", r.help.x, -r.help.y)
    help:SetSize(r.help.w, r.help.h)
    help:SetText("Live alerts show in combat, in a party or raid. Show boxes out of combat to place them. "
        .. "Each spell has On CD and Avail. Gray spells are not known. Saved per character.")

    -- The slash commands that open this window and drive its buttons, always visible.
    local slash = panel:CreateFontString(nil, "OVERLAY")
    slash:SetFontObject(GameFontDisableSmall)
    slash:SetJustifyH("LEFT")
    slash:SetWordWrap(false)
    slash:SetPoint("TOPLEFT", panel, "TOPLEFT", r.slash.x, -r.slash.y)
    slash:SetSize(r.slash.w, r.slash.h)
    slash:SetText("Opens with: /frf flash   |   /frf alerts move, reset, test")
    F.flashPanel = panel
end

local function ShowFlashPanelWindow()
    if F.PlaceConfigSubWindow then
        local placed = F.PlaceConfigSubWindow(panel)
        if placed == "default" and not panel._frfUserMoved then
            panel:ClearAllPoints()
            panel:SetPoint("CENTER", UIParent, "CENTER", 260, 0)
        end
    end
    panel:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(panel)
    elseif panel.Raise then
        panel:Raise()
    end
end

function F.ToggleFlashPanel()
    if not F.FlashList() then
        print("Forever Raid Frames: cooldown flash has spells for paladins only.")
        return
    end
    F.RefreshFlashSpells()
    BuildPanel()
    if panel:IsShown() then
        panel:Hide()
    else
        RefreshPanel()
        ShowFlashPanelWindow()
    end
end

-- 0.3.0: opened from the minimap icon menu and /frf alerts. Not a toggle.
function F.OpenFlashPanel(action)
    if (action == "move" or action == "preview") and InCombat() then
        print("Forever Raid Frames: Preview and move works out of combat.")
        return false
    end
    if not F.FlashList() then
        print("Forever Raid Frames: cooldown flash has spells for paladins only.")
        return false
    end
    F.RefreshFlashSpells()
    BuildPanel()
    RefreshPanel()
    ShowFlashPanelWindow()
    if F.RefreshOocBoxes then
        F.RefreshOocBoxes()
    end
    if action == "move" or action == "preview" then
        if F.OpenAlertPreview then
            F.OpenAlertPreview()
        end
        RefreshPanel()
    end
    return true
end

-- /frf alerts move | reset | test (and the matching icon menu rows).
function F.AlertsCommand(sub)
    if sub == "move" or sub == "preview" then
        local opened = F.OpenFlashPanel and F.OpenFlashPanel("preview")
        if opened then
            print("Forever Raid Frames: preview is on. Drag to move, set size and opacity, then click Save. Cancel puts the old look back. A fight closes the preview without saving.")
        end
        return
    end
    if not F.FlashList() then
        print("Forever Raid Frames: alerts are for paladins only.")
        return
    end
    if sub == "reset" then
        F.ResetAlertLook()
        RefreshPanel()
        print("Forever Raid Frames: alert look reset.")
    elseif sub == "test" then
        F.RefreshFlashSpells()
        local list = F.FlashList()
        local first = list[1] and F.flashResolved[list[1].key]
        F.ShowFlash(first and first.name or "Holy Shock", first and first.icon or nil)
        F.ShowTestCountdown()
        if list[1] then
            F.PreviewFlashSpellSound(list[1].key)
        end
        if F.TestProcPopup then
            F.TestProcPopup()
        end
    end
end
