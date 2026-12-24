-- ForeverRaidFrames 0.6.16 — Boss cast flash (boss abilities flash alert),
-- raid boss emotes and whispers, and Debuffs on me.
-- Independent of the raid frames: its own event frames and its own plain
-- (non-secure) frames on UIParent, so it shows, hides, moves and animates in
-- combat. It works when the raid frames are off or in Pinned only.
--
-- Rules (lessons 10, 19, 54, 81, 82):
--  * Off (the default) = idle: no events, no frames shown, no OnUpdate. The
--    boss flash and Debuffs on me each have their own switch and event frame.
--  * Cast values (spell name, icon, start and end time) and aura values (name,
--    icon, duration, expiration time) may be secret in combat. They are passed
--    straight to FontString:SetText, Texture:SetTexture and (under pcall)
--    StatusBar:SetMinMaxValues and never compared, joined, indexed or saved.
--    Only plain numbers (issecretvalue false) are used for timing math.
--  * 0.6.1: up to BP.SLOTS (3) casts at once, one slot each, stacked. A bossN
--    cast wins over the same cast seen on target / focus (Claude nit 1).
--  * Trash: Target / Focus casts of enemies that are not a boss flash only
--    when "Trash casts" is on (off by default).
--  * Raid announce (off by default) sends only the plain saved message, never a
--    spell or unit value, only for boss1-boss5 (Target / Focus only with
--    "Announce trash"), only in a raid, at most once per BP.ANNOUNCE_GAP s.
--    InChatMessagingLockdown / AreOutgoingAddonChatMessagesRestricted hold a
--    send without counting it (Claude SF2); only a failed pcall send (or no
--    chat API) counts, and BP.ANNOUNCE_BLOCKS in a row turn announce off.
--  * 0.6.2 (Claude review of 0.6.1): a refused or unreadable aura read holds
--    the debuff strip and retries every BP.AURA_RETRY (2) seconds (one
--    OnUpdate on the debuff event frame, only while held and Debuffs is on);
--    target / focus are dropped as "same as boss" only when that bossN is
--    watched; the debuff strip has its own scale (db.bossAlert.debuffScale).
--  * 0.6.11: boss emotes (off by default) listen only to
--    CHAT_MSG_RAID_BOSS_EMOTE and CHAT_MSG_RAID_BOSS_WHISPER, on their own
--    event frame. Off unregisters both, so nothing runs. Monster emotes are
--    not registered. Emote text and the sender may be secret: issecretvalue
--    runs before any nil, type, compare, find, gsub, or concat. A secret line
--    is passed straight to FontString:SetText (under pcall) and is never
--    stored. Raid announce still sends only the plain saved message.
--  * 0.6.15: a boss does not have to be targeted. When the boss has no
--    boss1-boss5 unit (an old raid boss such as Onyxia), its cast is also
--    seen on its enemy NAMEPLATE unit (nameplate1..N), if it is skull level
--    (-1) or a world boss (or Trash casts is on). NAME_PLATE_UNIT_ADDED and
--    NAME_PLATE_UNIT_REMOVED are registered only while the flash and the
--    "nameplates" setting are both on (off registers nothing). One cast shows
--    once: boss1-boss5 beat nameplate, nameplate beats target / focus, and
--    twins are found with UnitIsUnit plus the same-moment rule (a secret answer
--    is never compared). A boss-like nameplate cast counts as a boss for raid
--    announce (same BP.ANNOUNCE_GAP throttle and chat lockdown holds); a trash
--    nameplate, and a target / focus cast, still need Announce trash (Claude
--    SF1). Boss emotes and
--    whispers are chat events and never needed a target.
--  * Nothing is written to or anchored to Blizzard frames (UIParent only).
--  * The message box never takes focus by itself: SetAutoFocus(false), and
--    SetFocus only from a mouse click in the box.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local BP = _G.ForeverRaidFrames_BossPlan

local PREFIX = "ForeverRaidFramesBoss"
local PANEL = "ForeverRaidFramesBossPanel"
local SOUND_GAP = 2.0
local TEST_SECONDS = 4.0
local FALLBACK_ICON = 134400

local bossEv = CreateFrame("Frame", "ForeverRaidFramesBossEvents")
F.bossEventFrame = bossEv
-- 0.6.1: Debuffs on me has its own event frame (on only while it is on).
local debuffEv = CreateFrame("Frame", "ForeverRaidFramesBossDebuffEvents")
F.bossDebuffEventFrame = debuffEv
-- 0.6.11: boss emotes have their own event frame. Off registers nothing.
local emoteEv = CreateFrame("Frame", "ForeverRaidFramesBossEmoteEvents")
F.bossEmoteEventFrame = emoteEv

local CAST_EVENTS = {
    "UNIT_SPELLCAST_START",
    "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_CHANNEL_STOP",
    "PLAYER_TARGET_CHANGED",
    "PLAYER_FOCUS_CHANGED",
}
local DEBUFF_EVENTS = { "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }

-- Runtime state. Holds only plain values (never a cast or aura value).
--   slots[i]   one shown cast: unit, kind, style, startedAt, barMode, endMs,
--              test, fadeAt, glow (all plain)
--   active     the newest shown slot (kept for 0.6.0 callers and the sim)
local A = {
    eventsOn = false, unlocked = false, active = nil, slots = {},
    lastTry = nil, blocks = 0, holds = 0, sent = 0, lastResult = "none",
    soundAt = nil, frames = {}, edge = nil, shownStyle = nil,
    -- 0.6.15: nameplate fallback. Plain counters only (never a unit's name).
    plateEventsOn = false, plateAdds = 0, plateRemoves = 0,
    fired = { boss = 0, nameplate = 0, target = 0, focus = 0 }, lastFire = nil,
}
F.bossState = A

-- Debuffs on me state (plain only): rows[i] = { mode, endAt } for shown rows.
local D = {
    eventsOn = false, dirty = false, blocked = false, shown = 0, lastCount = 0,
    scans = 0, rows = {}, frame = nil, test = false, testUntil = nil,
    retryAt = nil, retries = 0, lastResult = "none",
}
F.bossDebuffState = D

-- Boss emote runtime. Plain flags only: never an emote line or a sender.
local E = { eventsOn = false }
F.bossEmoteState = E

local function Plain(v)
    return F.Plain(v)
end

local function Say(msg)
    print("Forever Raid Frames: " .. msg)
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

-- A plain boolean from a call, or nil when it errors or comes back secret.
local function PlainBool(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, v = pcall(fn, ...)
    if not ok then
        return nil
    end
    local p, tag = Plain(v)
    if tag ~= "ok" then
        return nil
    end
    return p == true
end

-- A plain value from a call (nil when it errors or comes back secret).
local function PlainCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, v = pcall(fn, ...)
    if not ok then
        return nil
    end
    local p, tag = Plain(v)
    if tag ~= "ok" then
        return nil
    end
    return p
end

-- Reads one field of a table that may be secret (an AuraData). Returns the
-- value as is (it may itself be secret; only SetText / SetTexture get it).
local function Field(t, k)
    local ok, v = pcall(function()
        return t[k]
    end)
    if not ok then
        return nil, false
    end
    return v, true
end

function F.BossDB()
    local db = F.db
    if type(db) ~= "table" then
        return BP.Defaults()
    end
    if type(db.bossAlert) ~= "table" then
        db.bossAlert = BP.NormalizeDB(db.bossAlert)
    end
    return db.bossAlert
end

function F.BossOn()
    local b = F.BossDB()
    return b.enabled == true
end

function F.BossDebuffsOn()
    local b = F.BossDB()
    return b.debuffs == true
end

function F.BossEmotesOn()
    local b = F.BossDB()
    return b.emotes == true
end

local function ParentSize()
    local W = UIParent and UIParent.GetWidth and Plain(UIParent:GetWidth())
    local H = UIParent and UIParent.GetHeight and Plain(UIParent:GetHeight())
    if type(W) ~= "number" or W <= 0 then
        W = 1920
    end
    if type(H) ~= "number" or H <= 0 then
        H = 1080
    end
    return W, H
end

-- ---------------------------------------------------------------- frames
local function NewText(parent, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(font or GameFontHighlight)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function NewBar(parent, name)
    local bar = CreateFrame("StatusBar", name, parent)
    if bar.SetStatusBarTexture then
        bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    end
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.06, 0.85)
    bar.bg = bg
    return bar
end

-- Places a child from a BP.INSIDE rect (x, y from the top left of rel).
local function Inside(obj, rel, r, dy)
    obj:SetPoint("TOPLEFT", rel, "TOPLEFT", r.x, -(r.y + (dy or 0)))
    obj:SetSize(r.w, r.h)
end

local function Border(f, px)
    local t = {}
    for i, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local tex = f:CreateTexture(nil, "BORDER")
        if side == "TOP" or side == "BOTTOM" then
            tex:SetPoint(side .. "LEFT", f, side .. "LEFT", 0, 0)
            tex:SetPoint(side .. "RIGHT", f, side .. "RIGHT", 0, 0)
            tex:SetHeight(px)
        else
            tex:SetPoint("TOP" .. side, f, "TOP" .. side, 0, 0)
            tex:SetPoint("BOTTOM" .. side, f, "BOTTOM" .. side, 0, 0)
            tex:SetWidth(px)
        end
        t[i] = tex
    end
    return t
end

-- The frame of a place key ("banner", "compact", "edge": slot i; "debuffs").
local function FrameOf(key, i)
    if key == "debuffs" then
        return D.frame
    end
    local list = A.frames[key]
    return list and list[i or 1]
end

local function SlotPosKey(key, i)
    if not i or i == 1 or key == "debuffs" then
        return key
    end
    return key .. tostring(i)
end

local function SavePos(key, i)
    i = i or 1
    local f = FrameOf(key, i)
    if not f then
        return
    end
    local b = F.BossDB()
    if type(b.pos) ~= "table" then
        b.pos = {}
    end
    local s = BP.ScaleFor(b, key)
    local W, H = ParentSize()
    local okc, cx, cy = pcall(f.GetCenter, f)
    cx, cy = okc and Plain(cx), okc and Plain(cy)
    if type(cx) ~= "number" or type(cy) ~= "number" then
        return
    end
    local w, h = BP.Size(key, s)
    local fx, fy = BP.FractionFromCenter(cx * s, cy * s, w, h, W, H)
    if fx then
        b.pos[SlotPosKey(key, i)] = { fx = fx, fy = fy }
        if F.Save then
            F.Save()
        end
    end
end

local function PlaceFrame(key, i)
    i = i or 1
    local f = FrameOf(key, i)
    if not f then
        return
    end
    -- A drag in progress owns the place until OnDragStop saves it.
    if f.isDragging == true then
        return
    end
    local b = F.BossDB()
    local s = BP.ScaleFor(b, key)
    local W, H = ParentSize()
    local extra = (i > 1 and key ~= "debuffs") and b.pos[SlotPosKey(key, i)] or nil
    local p = extra or b.pos[key] or BP.DEFAULT_POS[key]
    local cx, cy
    if key == "debuffs" or extra then
        local w, h = BP.Size(key, s)
        local fx, fy = BP.ClampFraction(p.fx, p.fy, w, h, W, H)
        cx, cy = fx * W, fy * H
    else
        local c = BP.SlotCenters(key, s, p.fx, p.fy, W, H)[i]
        cx, cy = c.x, c.y
    end
    local base = BP.BASE[key]
    f:SetScale(s)
    f:SetSize(base.w, base.h)
    f:ClearAllPoints()
    -- Offsets are in the frame's own (scaled) units.
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / s, cy / s)
end

local function PlaceAll(key)
    if key == "debuffs" then
        PlaceFrame("debuffs", 1)
        return
    end
    local list = A.frames[key]
    if list then
        for i = 1, #list do
            PlaceFrame(key, i)
        end
    end
end

-- A live emote stays gold and a live whisper stays red. Casts use the saved color.
local function KindColor(kind)
    if kind == "whisper" then
        return BP.WHISPER_COLOR
    end
    if kind == "emote" then
        return BP.EMOTE_COLOR
    end
    return nil
end

-- Screen-edge glow: red if any whisper is up, else gold if any emote is up,
-- else the saved cast color.
local function ApplyEdgeGlow()
    if not A.edge then
        return
    end
    local whisper, emote = false, false
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and s.kind == "whisper" then
            whisper = true
        elseif s and s.kind == "emote" then
            emote = true
        end
    end
    local c = F.BossDB().color
    if whisper then
        c = BP.WHISPER_COLOR
    elseif emote then
        c = BP.EMOTE_COLOR
    end
    for i = 1, #A.edge.tex do
        local e = A.edge.tex[i]
        e:SetColorTexture(c[1], c[2], c[3], e.frfAlpha or 1)
    end
end

local function PaintColor(key)
    local b = F.BossDB()
    local list = (key == "debuffs") and { D.frame } or A.frames[key] or {}
    for idx, f in ipairs(list) do
        local c = b.color
        if key ~= "debuffs" then
            local s = A.slots[f.frfSlot or idx]
            local kc = s and KindColor(s.kind)
            if kc then
                c = kc
            end
        end
        if f.border then
            for i = 1, #f.border do
                f.border[i]:SetColorTexture(c[1], c[2], c[3], 1)
            end
        end
        if f.bar and f.bar.SetStatusBarColor then
            f.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
        end
        if f.rows then
            for _, row in ipairs(f.rows) do
                if row.bar.SetStatusBarColor then
                    row.bar:SetStatusBarColor(c[1] * 0.6, c[2] * 0.6, c[3] * 0.6, 1)
                end
            end
        end
    end
    if key == "edge" then
        ApplyEdgeGlow()
    end
end

-- Resize grip: drag the corner; the new size is the dragged width.
local function GripOnUpdate(grip)
    local f = grip.frfOwner
    local key = grip.frfStyle
    local W = ParentSize()
    local okx, x = pcall(GetCursorPosition)
    x = okx and Plain(x)
    local es = UIParent.GetEffectiveScale and Plain(UIParent:GetEffectiveScale())
    if type(x) ~= "number" or type(es) ~= "number" or es <= 0 then
        return
    end
    x = x / es
    local left = grip.frfLeft
    if type(left) ~= "number" then
        return
    end
    local width = math.max(20, math.min(W, x - left))
    local s = BP.ScaleFromWidth(key, width)
    local b = F.BossDB()
    local field = (key == "debuffs") and "debuffScale" or "scale"
    if s ~= b[field] then
        b[field] = s
        -- keep the top left corner where it was
        local w, h = BP.Size(key, s)
        local W2, H2 = ParentSize()
        local fx, fy = BP.FractionFromCenter(left + w / 2, grip.frfTop - h / 2, w, h, W2, H2)
        if fx then
            b.pos[key] = { fx = fx, fy = fy }
        end
        F.BossPlaceEverything()
        if F.RefreshBossPanel then
            F.RefreshBossPanel()
        end
    end
    if f and f.sizeText then
        f.sizeText:SetText(BP.ScaleText(key, b[field]))
    end
end

local function MakeGrip(f, key)
    local grip = CreateFrame("Button", f:GetName() .. "Grip", f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    grip:EnableMouse(true)
    local t = grip:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints()
    t:SetColorTexture(0.45, 0.78, 1.0, 0.9)
    grip.frfOwner, grip.frfStyle = f, key
    grip:SetScript("OnMouseDown", function(self)
        local s = BP.ScaleFor(F.BossDB(), key)
        local l = Plain(f:GetLeft())
        local top = Plain(f:GetTop())
        if type(l) ~= "number" or type(top) ~= "number" then
            return
        end
        self.frfLeft, self.frfTop = l * s, top * s
        self:SetScript("OnUpdate", GripOnUpdate)
    end)
    grip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        SavePos(key, f.frfSlot or 1)
    end)
    grip:Hide()
    f.grip = grip
    local st = NewText(f, GameFontHighlightSmall, "LEFT")
    st:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4)
    st:SetSize(220, 14)
    st:Hide()
    f.sizeText = st
end

local function MakeUnlockBox(f)
    local frame = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    frame:SetPoint("TOPLEFT", f, "TOPLEFT", -6, 6)
    frame:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 6, -6)
    frame:SetColorTexture(0.45, 0.78, 1.0, 0.18)
    frame:Hide()
    f.unlockBox = frame
end

-- 0.6.16: every shown alert slot can be dragged at any time. Resize grips
-- still appear only while Unlock / Resize is on.
local function MakeMovable(f, key, slot)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    -- Claude 0.6.0 nit 7: the client must not keep these in its layout cache
    -- (PlaceFrame puts them back from the saved fractions).
    if f.SetDontSavePosition then
        f:SetDontSavePosition(true)
    end
    MakeUnlockBox(f)
    f.frfPosKey = key
    f.frfSlot = slot
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        self.isDragging = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.isDragging = false
        SavePos(key, slot)
        if slot == 1 then
            PlaceAll(key)
        else
            PlaceFrame(key, slot)
        end
    end)
    f.frfSavePlace = function(self)
        SavePos(key, slot)
    end
    f:SetScript("OnHide", function(self)
        if F.FinishAlertDrag then
            F.FinishAlertDrag(self, self.frfSavePlace)
        end
    end)
    if slot == 1 then
        MakeGrip(f, key)
    end
end

local function SlotName(base, i)
    return PREFIX .. base .. (i > 1 and tostring(i) or "")
end

local function BuildBanner(i)
    local f = CreateFrame("Frame", SlotName("Banner", i), UIParent)
    local R = BP.INSIDE.banner
    f:SetFrameStrata("HIGH")
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.12, 0.06, 0.02, 0.88)
    f.border = Border(f, 3)
    f.unitText = NewText(f, GameFontNormal, "LEFT")
    Inside(f.unitText, f, R.unitText)
    f.kindText = NewText(f, GameFontNormal, "RIGHT")
    Inside(f.kindText, f, R.kindText)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    Inside(f.icon, f, R.icon)
    f.spellText = NewText(f, GameFontNormalLarge or GameFontNormal, "LEFT")
    Inside(f.spellText, f, R.spellText)
    f.bar = NewBar(f, SlotName("BannerBar", i))
    Inside(f.bar, f, R.bar)
    f.timeText = NewText(f.bar, GameFontHighlight, "RIGHT")
    Inside(f.timeText, f, R.timeText)
    MakeMovable(f, "banner", i)
    f:Hide()
    return f
end

local function BuildCompact(i)
    local f = CreateFrame("Frame", SlotName("Compact", i), UIParent)
    local R = BP.INSIDE.compact
    f:SetFrameStrata("HIGH")
    f.icon = f:CreateTexture(nil, "ARTWORK")
    Inside(f.icon, f, R.icon)
    local ib = CreateFrame("Frame", SlotName("CompactIconBorder", i), f)
    ib:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    ib:SetSize(54, 54)
    f.border = Border(ib, 3)
    f.unitText = NewText(f, GameFontNormalSmall or GameFontNormal, "LEFT")
    Inside(f.unitText, f, R.unitText)
    f.kindText = NewText(f, GameFontNormalSmall or GameFontNormal, "RIGHT")
    Inside(f.kindText, f, R.kindText)
    f.bar = NewBar(f, SlotName("CompactBar", i))
    Inside(f.bar, f, R.bar)
    f.spellText = NewText(f.bar, GameFontHighlightSmall, "LEFT")
    Inside(f.spellText, f, R.spellText)
    f.timeText = NewText(f.bar, GameFontHighlightSmall, "RIGHT")
    Inside(f.timeText, f, R.timeText)
    MakeMovable(f, "compact", i)
    f:Hide()
    return f
end

local function BuildGlow()
    -- The glow: plain textures on a click-through full-screen frame. 0.6.1
    -- (Claude nit 5): the side bands start below the top band and end above
    -- the bottom band, so the corners are not brighter squares.
    local g = CreateFrame("Frame", PREFIX .. "EdgeGlow", UIParent)
    g:SetFrameStrata("BACKGROUND")
    g:SetAllPoints(UIParent)
    g:EnableMouse(false)
    g.tex = {}
    local function band(horizontal, side, size, alpha)
        local t = g:CreateTexture(nil, "ARTWORK")
        if horizontal then
            t:SetPoint(side .. "LEFT", g, side .. "LEFT", 0, 0)
            t:SetPoint(side .. "RIGHT", g, side .. "RIGHT", 0, 0)
            t:SetHeight(size)
        else
            t:SetPoint("TOP" .. side, g, "TOP" .. side, 0, -size)
            t:SetPoint("BOTTOM" .. side, g, "BOTTOM" .. side, 0, size)
            t:SetWidth(size)
        end
        t.frfAlpha = alpha
        g.tex[#g.tex + 1] = t
    end
    -- a wide soft band and a thin bright line on each of the 4 edges
    band(true, "TOP", 48, 0.35)
    band(true, "BOTTOM", 48, 0.35)
    band(false, "LEFT", 48, 0.35)
    band(false, "RIGHT", 48, 0.35)
    band(true, "TOP", 6, 0.95)
    band(true, "BOTTOM", 6, 0.95)
    band(false, "LEFT", 6, 0.95)
    band(false, "RIGHT", 6, 0.95)
    g:Hide()
    A.edge = g
end

local function BuildEdge(i)
    if not A.edge then
        BuildGlow()
    end
    -- The center cast bar (slot 1 movable). 0.6.1 (Claude nit 8): the boss
    -- name line is inside the frame, so the screen clamp keeps it on screen.
    local f = CreateFrame("Frame", SlotName("EdgeBar", i), UIParent)
    local R = BP.INSIDE.edge
    f:SetFrameStrata("HIGH")
    f.unitText = NewText(f, GameFontNormalSmall or GameFontNormal, "CENTER")
    Inside(f.unitText, f, R.unitText)
    f.kindText = NewText(f, GameFontNormalSmall or GameFontNormal, "RIGHT")
    Inside(f.kindText, f, R.kindText)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    Inside(f.icon, f, R.icon)
    f.bar = NewBar(f, SlotName("EdgeCastBar", i))
    Inside(f.bar, f, R.bar)
    f.spellText = NewText(f.bar, GameFontHighlight, "LEFT")
    Inside(f.spellText, f, R.spellText)
    f.timeText = NewText(f.bar, GameFontHighlight, "RIGHT")
    Inside(f.timeText, f, R.timeText)
    MakeMovable(f, "edge", i)
    f:Hide()
    return f
end

local function Frame(style, i)
    i = i or 1
    A.frames[style] = A.frames[style] or {}
    local list = A.frames[style]
    if not list[i] then
        local f
        if style == "banner" then
            f = BuildBanner(i)
        elseif style == "compact" then
            f = BuildCompact(i)
        else
            f = BuildEdge(i)
        end
        f.frfSlot = i
        list[i] = f
        PlaceFrame(style, i)
        PaintColor(style)
    end
    return list[i]
end
F.BossFrame = function(style, i)
    return FrameOf(style, i)
end

local function ResetFrame(f)
    f:SetScript("OnUpdate", nil)
    if F.FinishAlertDrag then
        F.FinishAlertDrag(f, function(self)
            SavePos(self.frfPosKey or "banner", self.frfSlot or 1)
        end)
    end
    f:Hide()
    if f.grip then
        f.grip:SetScript("OnUpdate", nil)
        f.grip:Hide()
    end
    if f.sizeText then
        f.sizeText:Hide()
    end
    if f.unlockBox then
        f.unlockBox:Hide()
    end
    if f.oocTag then
        f.oocTag:Hide()
    end
    if f.spellText then
        f.spellText:SetText("")
    end
    if f.unitText then
        f.unitText:SetText("")
    end
    if f.kindText then
        f.kindText:SetText("")
    end
    f.isDragging = false
    f:EnableMouse(false)
end

local function NewestSlot()
    local best
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and (not best or s.startedAt >= best.startedAt) then
            best = s
        end
    end
    return best
end

local function HideSlot(i)
    for _, list in pairs(A.frames) do
        local f = list[i]
        if f then
            ResetFrame(f)
        end
    end
    A.slots[i] = nil
    A.active = NewestSlot()
    if not A.active then
        if A.edge then
            A.edge:Hide()
        end
        A.shownStyle = nil
        -- S2: a finished Test (or last live alert) can restore the OOC placeholder.
        if F.RefreshOocBoxes then
            F.RefreshOocBoxes()
        end
    else
        ApplyEdgeGlow()
    end
end

local function HideDebuffFrame()
    local f = D.frame
    if not f then
        return
    end
    ResetFrame(f)
    if f.rows then
        for _, row in ipairs(f.rows) do
            row.nameText:SetText("")
            row.timeText:SetText("")
            row:Hide()
        end
    end
    D.shown = 0
    D.rows = {}
    D.test = false
    D.testUntil = nil
end

local function HideAll()
    for _, list in pairs(A.frames) do
        for _, f in pairs(list) do
            ResetFrame(f)
        end
    end
    if A.edge then
        A.edge:Hide()
    end
    A.slots = {}
    A.active = nil
    A.shownStyle = nil
end
F.BossHideAll = HideAll

-- ---------------------------------------------------------------- the alert
local function EdgeGlowAlpha()
    local g = 0
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and s.style == "edge" and type(s.glow) == "number" and s.glow > g then
            g = s.glow
        end
    end
    return g
end

local function OnAlertUpdate(f)
    local i = f.frfSlot or 1
    local act = A.slots[i]
    if not act then
        f:SetScript("OnUpdate", nil)
        return
    end
    local b = F.BossDB()
    local now = Now()
    local t = now - act.startedAt
    local style = act.style
    local op = b.opacity
    -- fading out after a stop
    if act.fadeAt then
        local k = 1 - (now - act.fadeAt) / BP.FADE
        if k <= 0 then
            HideSlot(i)
            return
        end
        f:SetAlpha(op * k)
        act.glow = op * k
        if style == "edge" and A.edge then
            A.edge:SetAlpha(EdgeGlowAlpha())
        end
        return
    end
    -- pulse for the flash duration, then steady (the edge glow fades away)
    local a, glow = op, op
    if t < b.duration then
        if b.pulse then
            local p = 0.55 + 0.45 * math.abs(math.sin(t * math.pi * 2))
            a, glow = op * p, op * p
        end
    else
        glow = op * math.max(0, 1 - (t - b.duration) / BP.FADE)
    end
    f:SetAlpha(a)
    act.glow = glow
    if style == "edge" and A.edge then
        A.edge:SetAlpha(EdgeGlowAlpha())
    end
    -- the bar
    local nowMs = now * 1000
    if act.barMode == "plain" then
        f.bar:SetValue(nowMs)
        local left = act.endMs / 1000 - now
        if left < 0 then
            left = 0
        end
        f.timeText:SetText(string.format("%.1fs", left))
        if left <= 0 and t > 0 then
            act.fadeAt = now
        end
    elseif act.barMode == "secret" then
        -- Min and max are the secret cast times. A plain SetValue on top of
        -- that range can be refused; try once, then leave the bar alone.
        if not act.secretValueRefused then
            local ok = pcall(f.bar.SetValue, f.bar, nowMs)
            if not ok then
                act.secretValueRefused = true
            end
        end
    else
        -- unknown times: a bar sweeping back and forth
        local x = (t * 0.8) % 2
        f.bar:SetValue(x <= 1 and x or 2 - x)
    end
    if act.barMode ~= "plain" and t > BP.CAST_MAX then
        act.fadeAt = now
    end
end

local function PlayFlashSound()
    local b = F.BossDB()
    if not b.sound then
        return
    end
    local now = Now()
    if A.soundAt and now - A.soundAt < SOUND_GAP then
        return
    end
    A.soundAt = now
    local kit = (_G.SOUNDKIT and _G.SOUNDKIT.RAID_WARNING) or 8959
    if PlaySound then
        pcall(PlaySound, kit, "Master")
    end
end

-- Which slot a new cast goes to: the same unit's slot, else a free one, else
-- one already fading, else the oldest target or focus cast, else the oldest
-- boss cast, else the oldest emote or whisper. A live emote or whisper is not
-- dropped while a boss cast can take another slot.
local function PickSlot(unit)
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and s.unit == unit then
            return i
        end
    end
    for i = 1, BP.SLOTS do
        if not A.slots[i] then
            return i
        end
    end
    for i = 1, BP.SLOTS do
        if A.slots[i].fadeAt then
            return i
        end
    end
    local function Older(s, idx)
        return (not idx) or s.startedAt < A.slots[idx].startedAt
    end
    local bestTrash, bestCast, bestEmote
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s.kind == "emote" or s.kind == "whisper" then
            if Older(s, bestEmote) then
                bestEmote = i
            end
        elseif BP.IsBossUnit(s.unit) or s.bossLike == true then
            if Older(s, bestCast) then
                bestCast = i
            end
        elseif Older(s, bestTrash) then
            bestTrash = i
        end
    end
    return bestTrash or bestCast or bestEmote
end

-- issecretvalue before any nil or type check. A secret is never compared.
local function SecretFlag(v)
    local fn = _G.issecretvalue
    if type(fn) ~= "function" then
        return false
    end
    local ok, flag = pcall(fn, v)
    return ok and flag == true
end

-- A secret goes to SetText under pcall. A plain value uses SetText directly.
local function SafeSetText(fs, value)
    if not fs or not fs.SetText then
        return
    end
    if SecretFlag(value) then
        pcall(fs.SetText, fs, value)
        return
    end
    fs:SetText(value)
end

-- Emote and whisper use their own badge and color. Casts use the saved color.
-- This runs after PaintColor, so the frame just shown is correct even when it
-- replaced a different kind. Other live slots were painted from their own kind.
local function ApplyKindLook(f, kind)
    local c = KindColor(kind) or F.BossDB().color
    local kr, kg, kb = 1, 0.92, 0.70
    if kind == "whisper" or kind == "emote" then
        kr, kg, kb = c[1], c[2], c[3]
    end
    if f.kindText then
        f.kindText:SetText(BP.KindLabel(kind))
        if f.kindText.SetTextColor then
            f.kindText:SetTextColor(kr, kg, kb)
        end
    end
    if f.border then
        for i = 1, #f.border do
            f.border[i]:SetColorTexture(c[1], c[2], c[3], 1)
        end
    end
    if f.bar and f.bar.SetStatusBarColor then
        f.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
    end
end

-- Show the alert. spell, icon, startMs, endMs, who may be secret: they are only
-- handed to SetText / SetTexture / SetMinMaxValues.
local function ShowAlert(unit, kind, spell, icon, startMs, endMs, who, isTest, slot, bossLike)
    local b = F.BossDB()
    local style = b.style
    if A.shownStyle and A.shownStyle ~= style then
        HideAll()
    end
    local i = slot or PickSlot(unit)
    local f = Frame(style, i)
    PlaceFrame(style, i)
    PaintColor(style)
    SafeSetText(f.spellText, spell)
    -- Claude 0.6.0 nit 4: the fallback only when the icon is plainly nil (the
    -- Plain tag never compares a secret). A secret icon is handed through.
    if SecretFlag(icon) then
        pcall(f.icon.SetTexture, f.icon, icon)
    else
        local _, iconTag = Plain(icon)
        if iconTag == "nil" then
            f.icon:SetTexture(FALLBACK_ICON)
        else
            f.icon:SetTexture(icon)
        end
    end
    if f.unitText then
        SafeSetText(f.unitText, who)
    end
    ApplyKindLook(f, kind)
    local s, sTag = Plain(startMs)
    local e, eTag = Plain(endMs)
    local mode
    if sTag == "ok" and eTag == "ok" and type(s) == "number" and type(e) == "number" and e > s then
        mode = "plain"
        f.bar:SetMinMaxValues(s, e)
    elseif sTag == "secret" or eTag == "secret" then
        local ok = pcall(f.bar.SetMinMaxValues, f.bar, startMs, endMs)
        mode = ok and "secret" or "sweep"
        if not ok then
            f.bar:SetMinMaxValues(0, 1)
        end
    else
        mode = "sweep"
        f.bar:SetMinMaxValues(0, 1)
    end
    -- time left is shown only for plain times (set each frame in OnAlertUpdate)
    f.timeText:SetText("")
    A.slots[i] = {
        unit = unit, kind = kind, style = style, startedAt = Now(), barMode = mode,
        endMs = (mode == "plain") and e or nil, test = isTest == true, slot = i,
        bossLike = bossLike == true,
    }
    A.active = A.slots[i]
    A.shownStyle = style
    f:EnableMouse(true)
    f:Show()
    if style == "edge" and A.edge then
        A.edge:Show()
    end
    ApplyEdgeGlow()
    f:SetScript("OnUpdate", OnAlertUpdate)
    OnAlertUpdate(f)
    PlayFlashSound()
    return f
end
F.BossShowAlert = ShowAlert

local function StopAlert(unit)
    for i = 1, BP.SLOTS do
        local act = A.slots[i]
        if act and not act.test and act.unit == unit and not act.fadeAt then
            act.fadeAt = Now()
        end
    end
end

-- Shown slots (plain copies) for the sim and /frf boss.
function F.BossSlots()
    local out = {}
    for i = 1, BP.SLOTS do
        if A.slots[i] then
            out[#out + 1] = A.slots[i]
        end
    end
    return out
end

-- ---------------------------------------------------------------- debuffs on me
local function BuildDebuffs()
    local f = CreateFrame("Frame", PREFIX .. "Debuffs", UIParent)
    f:SetFrameStrata("HIGH")
    local R = BP.DEBUFF_INSIDE
    f.rows = {}
    for i = 1, BP.DEBUFF_MAX do
        local dy = (i - 1) * BP.DEBUFF_PITCH
        local row = CreateFrame("Frame", PREFIX .. "DebuffsRow" .. i, f)
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -dy)
        row:SetSize(BP.BASE.debuffs.w, BP.DEBUFF_ROW_H)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        Inside(row.icon, row, R.icon)
        row.bar = NewBar(row, PREFIX .. "DebuffsBar" .. i)
        Inside(row.bar, row, R.bar)
        row.nameText = NewText(row.bar, GameFontHighlightSmall, "LEFT")
        Inside(row.nameText, row, R.nameText)
        row.timeText = NewText(row.bar, GameFontHighlightSmall, "RIGHT")
        Inside(row.timeText, row, R.timeText)
        row:Hide()
        f.rows[i] = row
    end
    MakeMovable(f, "debuffs", 1)
    f:Hide()
    D.frame = f
    PlaceFrame("debuffs", 1)
    PaintColor("debuffs")
    return f
end

local function DebuffFrame()
    return D.frame or BuildDebuffs()
end
F.BossDebuffFrame = function()
    return D.frame
end

local function OnDebuffUpdate(f)
    local now = Now()
    if D.test and D.testUntil and now >= D.testUntil then
        HideDebuffFrame()
        if F.BossDebuffsOn() then
            D.dirty = true
            F.BossScanDebuffs()
        end
        if F.RefreshOocBoxes then
            F.RefreshOocBoxes()
        end
        return
    end
    local busy = false
    for i, st in pairs(D.rows) do
        local row = f.rows[i]
        if st.mode == "plain" then
            local left = st.endAt - now
            if left < 0 then
                left = 0
            else
                busy = true
            end
            row.bar:SetValue(left)
            row.timeText:SetText(string.format("%.0fs", left))
        elseif st.mode == "sweep" then
            busy = true
            local x = ((now - st.since) * 0.8) % 2
            row.bar:SetValue(x <= 1 and x or 2 - x)
        end
    end
    if not busy and not D.test then
        f:SetScript("OnUpdate", nil)
    end
end

-- One shown debuff. name, icon, duration and expirationTime may be secret:
-- they only go to SetText / SetTexture; timing math only on plain numbers.
local function ShowDebuffRow(i, aura)
    local f = DebuffFrame()
    local row = f.rows[i]
    local name = Field(aura, "name")
    local icon = Field(aura, "icon")
    local dur = Field(aura, "duration")
    local exp = Field(aura, "expirationTime")
    row.nameText:SetText(name)
    local _, iconTag = Plain(icon)
    if iconTag == "nil" then
        row.icon:SetTexture(FALLBACK_ICON)
    else
        row.icon:SetTexture(icon)
    end
    local d, dTag = Plain(dur)
    local x, xTag = Plain(exp)
    local now = Now()
    if dTag == "ok" and xTag == "ok" and type(d) == "number" and type(x) == "number" and d > 0 and x > 0 then
        row.bar:SetMinMaxValues(0, d)
        local left = x - now
        if left < 0 then
            left = 0
        end
        row.bar:SetValue(left)
        row.timeText:SetText(string.format("%.0fs", left))
        D.rows[i] = { mode = "plain", endAt = x }
    elseif dTag == "secret" or xTag == "secret" then
        -- secret times: a sweeping bar, no time text
        row.bar:SetMinMaxValues(0, 1)
        row.bar:SetValue(0)
        row.timeText:SetText("")
        D.rows[i] = { mode = "sweep", since = now }
    else
        -- no duration (lasts until removed): a full bar
        row.bar:SetMinMaxValues(0, 1)
        row.bar:SetValue(1)
        row.timeText:SetText("")
        D.rows[i] = { mode = "none" }
    end
    row:Show()
end

local function ShowDebuffStrip(n)
    local f = DebuffFrame()
    local b = F.BossDB()
    for i = n + 1, BP.DEBUFF_MAX do
        local row = f.rows[i]
        row.nameText:SetText("")
        row.timeText:SetText("")
        row:Hide()
        D.rows[i] = nil
    end
    D.shown = n
    if n == 0 then
        f:SetScript("OnUpdate", nil)
        f:Hide()
        return
    end
    PlaceFrame("debuffs", 1)
    PaintColor("debuffs")
    f:SetAlpha(b.opacity)
    f:EnableMouse(true)
    f:Show()
    f:SetScript("OnUpdate", OnDebuffUpdate)
    OnDebuffUpdate(f)
end

-- 0.6.2 (Claude should-fix 1): a refused / unreadable read holds the strip and
-- tries again every BP.AURA_RETRY seconds (not only when combat ends). The one
-- OnUpdate lives on the debuff event frame, only while held and Debuffs is on.
local DebuffPump
local function HoldDebuffs(reason)
    D.blocked = true
    D.lastResult = reason
    D.retryAt = Now() + BP.AURA_RETRY
    if D.frame then
        HideDebuffFrame()
    end
    if F.BossDebuffsOn() then
        debuffEv:SetScript("OnUpdate", DebuffPump)
    end
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
    return "blocked"
end

-- Reads up to BP.DEBUFF_MAX debuffs on the player with the saved filter.
function F.BossScanDebuffs()
    D.dirty = false
    if not F.BossDebuffsOn() or A.unlocked or D.test or D.blocked then
        return "skip"
    end
    local wasHeld = type(D.lastResult) == "string" and D.lastResult:find("^held") ~= nil
    local CU = _G.C_UnitAuras
    local fn = type(CU) == "table" and CU.GetUnitAuras
    if type(fn) ~= "function" then
        D.lastResult = "no aura API"
        ShowDebuffStrip(0)
        return "noapi"
    end
    local filter = BP.DebuffFilter(F.BossDB().debuffFilter)
    D.scans = D.scans + 1
    local ok, list = pcall(fn, "player", filter, BP.DEBUFF_MAX)
    if not ok then
        -- aura access refused (RequiresUnitAuraAccess): hold, retry in 2 s
        return HoldDebuffs(BP.HELD_AURA)
    end
    local n = 0
    local _, listTag = Plain(list)
    if listTag == "secret" then
        -- 0.6.2 (Claude nit): the whole list is secret; say so, retry in 2 s
        return HoldDebuffs(BP.HELD_AURA_LIST)
    end
    if listTag == "ok" and type(list) == "table" then
        for i = 1, BP.DEBUFF_MAX do
            local aura, okf = Field(list, i)
            local _, auraTag = Plain(aura)
            if not okf or auraTag == "nil" then
                break
            end
            n = n + 1
            ShowDebuffRow(n, aura)
        end
    end
    if n == 0 and not D.frame then
        D.lastCount = 0
        D.lastResult = "none"
        if wasHeld and F.RefreshBossPanel then
            F.RefreshBossPanel()
        end
        return "none"
    end
    ShowDebuffStrip(n)
    if n > D.lastCount then
        PlayFlashSound()
    end
    D.lastCount = n
    D.lastResult = n .. " shown"
    if wasHeld and F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
    return "ok"
end

-- One OnUpdate for both jobs: the one-shot read after a burst of UNIT_AURA
-- (next frame) and the throttled retry while held. It removes itself when
-- there is nothing left to do.
DebuffPump = function(self)
    if not F.BossDebuffsOn() then
        self:SetScript("OnUpdate", nil)
        return
    end
    if D.blocked then
        D.dirty = false
        if D.retryAt and Now() >= D.retryAt then
            D.retryAt = nil
            D.retries = D.retries + 1
            D.blocked = false
            F.BossScanDebuffs()
        end
    elseif D.dirty then
        F.BossScanDebuffs()
    end
    if not D.blocked and not D.dirty then
        self:SetScript("OnUpdate", nil)
    end
end

debuffEv:SetScript("OnEvent", function(self, event, arg1)
    if not F.BossDebuffsOn() then
        F.BossApply()
        return
    end
    if event == "UNIT_AURA" then
        local unit, tag = Plain(arg1)
        if tag == "ok" and unit ~= "player" then
            return
        end
    else
        -- combat ended / loading screen: aura reads may work again
        D.blocked = false
        D.retryAt = nil
    end
    -- many UNIT_AURA in one frame: read once, on the next frame. While held
    -- the pump only waits for its 2 s retry.
    if not D.blocked and not D.dirty then
        D.dirty = true
        self:SetScript("OnUpdate", DebuffPump)
    end
end)

function F.BossTestDebuffs()
    HideDebuffFrame()
    local f = DebuffFrame()
    local now = Now()
    local samples = {
        { "Test: Shadow Vulnerability", 136207, 8 },
        { "Test: Fear", 136183, 5 },
        { "Test: Flame Buffet", 135807, 3 },
    }
    for i, s in ipairs(samples) do
        local row = f.rows[i]
        row.nameText:SetText(s[1])
        row.icon:SetTexture(s[2])
        row.bar:SetMinMaxValues(0, s[3])
        D.rows[i] = { mode = "plain", endAt = now + s[3] }
        row:Show()
    end
    D.test = true
    D.testUntil = now + TEST_SECONDS
    D.shown = #samples
    PlaceFrame("debuffs", 1)
    PaintColor("debuffs")
    f:SetAlpha(F.BossDB().opacity)
    f:EnableMouse(true)
    f:Show()
    f:SetScript("OnUpdate", OnDebuffUpdate)
    OnDebuffUpdate(f)
    PlayFlashSound()
end

-- ---------------------------------------------------------------- announce
-- A real failure (no chat API, or the send itself erroring) counts toward the
-- auto-off.
local function Block(reason)
    A.blocks = A.blocks + 1
    A.lastResult = reason
    if A.blocks >= BP.ANNOUNCE_BLOCKS then
        local b = F.BossDB()
        b.announce = "off"
        A.blocks = 0
        Say("boss raid announce is now off: raid chat failed " .. BP.ANNOUNCE_BLOCKS .. " times in a row (" .. reason .. "). Turn it back on in /frf boss.")
    end
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
    return reason
end

-- 0.6.1 (Claude SF2): chat locked or addon chat restricted: skip this send
-- without counting it; announce stays on.
local function Hold(reason)
    A.holds = A.holds + 1
    A.lastResult = reason
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
    return reason
end

-- Sends the saved plain message. Never a cast, emote, or unit value.
-- needBoss: casts require boss1-boss5 (target / focus only with Announce
-- trash, Claude SF1). Boss emotes are already raid-boss lines, so they skip
-- that unit check and still send only b.announceText.
local function SendSaved(unit, needBoss, bossLike)
    local b = F.BossDB()
    local mode = b.announce
    if mode ~= "raid" and mode ~= "raid_warning" then
        A.lastResult = "off"
        return "off"
    end
    -- 0.6.15: a boss-like nameplate counts as a boss; a target or focus cast
    -- still needs Announce trash. Claude R2 M3: a nameplate that is not
    -- boss-like never announces, whatever Announce trash says.
    if needBoss and BP.IsNameplateUnit(unit) and bossLike ~= true then
        A.lastResult = "not a boss nameplate"
        return "notboss"
    end
    if needBoss and not BP.IsBossUnit(unit) and bossLike ~= true and b.announceTrash ~= true then
        A.lastResult = "not a boss unit"
        return "notboss"
    end
    if PlainBool(IsInRaid) ~= true then
        A.lastResult = "notraid"
        return "notraid"
    end
    local now = Now()
    if A.lastTry and now - A.lastTry < BP.ANNOUNCE_GAP then
        A.lastResult = "throttle"
        return "throttle"
    end
    local CI = _G.C_ChatInfo
    if type(CI) ~= "table" or type(CI.SendChatMessage) ~= "function" then
        A.lastTry = now
        return Block("no chat API")
    end
    if type(CI.InChatMessagingLockdown) == "function" and PlainBool(CI.InChatMessagingLockdown) ~= false then
        return Hold(BP.HELD_CHAT)
    end
    local restricted = CI.AreOutgoingAddonChatMessagesRestricted or _G.AreOutgoingAddonChatMessagesRestricted
    if type(restricted) == "function" and PlainBool(restricted) ~= false then
        return Hold(BP.HELD_RESTRICTED)
    end
    local chatType = "RAID"
    if mode == "raid_warning" then
        if PlainBool(_G.UnitIsGroupLeader, "player") == true or PlainBool(_G.UnitIsGroupAssistant, "player") == true then
            chatType = "RAID_WARNING"
        end
    end
    A.lastTry = now
    local text = BP.CleanText(b.announceText)
    local ok = pcall(CI.SendChatMessage, text, chatType)
    if not ok then
        return Block("send error")
    end
    A.blocks = 0
    A.sent = A.sent + 1
    A.lastResult = "sent " .. chatType
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
    return "sent"
end

function F.BossAnnounce(unit, bossLike)
    return SendSaved(unit, true, bossLike == true)
end

function F.BossAnnouncePlain()
    return SendSaved(nil, false)
end

-- Show a raid boss emote or whisper. text and sender may be secret. The line
-- is never saved. isTest skips raid announce so the preview stays quiet.
function F.BossShowEmote(event, text, sender, isTest, slot)
    if A.unlocked and isTest ~= true then
        return
    end
    local kind = "emote"
    if event == "CHAT_MSG_RAID_BOSS_WHISPER" then
        kind = "whisper"
    end
    local line, mode, who, useWho = BP.EmoteDisplay(text, sender)
    if mode ~= "plain" and mode ~= "raw" then
        return
    end
    if useWho ~= true then
        who = "Boss emote"
        if kind == "whisper" then
            who = "Boss whisper"
        end
    end
    local nowMs = Now() * 1000
    ShowAlert(kind, kind, line, nil, nowMs, nowMs + BP.EMOTE_HOLD * 1000, who, isTest == true, slot)
    -- Whispers are personal and never raid-announce. Emotes announce only when
    -- raid announce is on and Announce emotes is checked. The send is still
    -- only the saved message.
    if isTest ~= true and kind == "emote" and F.BossDB().announceEmotes == true then
        F.BossAnnouncePlain()
    end
end

emoteEv:SetScript("OnEvent", function(_, event, text, sender)
    if not F.BossEmotesOn() then
        F.BossApply()
        return
    end
    if event ~= "CHAT_MSG_RAID_BOSS_EMOTE" and event ~= "CHAT_MSG_RAID_BOSS_WHISPER" then
        return
    end
    F.BossShowEmote(event, text, sender, false)
end)

-- ---------------------------------------------------------------- events
local function Enemy(unit)
    -- only enemies (a friendly target's heals are not boss abilities).
    -- Unknown, error, or secret is not an enemy.
    return PlainBool(_G.UnitCanAttack, "player", unit) == true
end
F.BossUnitIsEnemy = Enemy

-- target / focus that is also boss1-boss5 (the bossN event owns that cast).
-- 0.6.2 (Claude Q2): only a WATCHED bossN counts; an unwatched boss1 never
-- flashes, so its target copy must not be dropped. Returns the bossN name when
-- it is plainly the same unit, and whether any answer was unknown (secret,
-- missing or erroring UnitIsUnit): then the same-moment rule decides.
local function SameAsBoss(unit)
    local watch = F.BossDB().watch
    local unknown = false
    for n = 1, 5 do
        local bu = "boss" .. n
        if watch[bu] == true then
            local same = PlainBool(_G.UnitIsUnit, unit, bu)
            if same == true then
                return bu, false
            elseif same == nil then
                unknown = true
            end
        end
    end
    return nil, unknown
end

-- target / focus that looks like a boss without a boss token: skull level
-- (-1) or a world boss. Unknown (secret) is not a boss: trash rules apply.
local function BossLike(unit)
    if PlainCall(_G.UnitLevel, unit) == -1 then
        return true
    end
    return PlainCall(_G.UnitClassification, unit) == "worldboss"
end

-- Claude R2 S4: for nameplates, skull level only means "10 or more levels
-- above you", so a plate is boss-like only when it is a world boss, or skull
-- level and elite. Target / focus keep BossLike.
local function PlateBossLike(unit)
    -- Claude R3 S1: read the classification once.
    local class = PlainCall(_G.UnitClassification, unit)
    if class == "worldboss" then
        return true
    end
    return PlainCall(_G.UnitLevel, unit) == -1 and class == "elite"
end

-- A bossN slot (and, with includePlates, a nameplate slot) that started this
-- very moment (the same cast seen first on boss1, then on target).
local function BossSlotStartedNow(now, includePlates)
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and not s.test and s.startedAt == now and not s.fadeAt
            and (BP.IsBossUnit(s.unit) or (includePlates == true and BP.IsNameplateUnit(s.unit))) then
            return true
        end
    end
    return false
end

-- 0.6.15: target / focus that is also the unit of a live nameplate slot (the
-- nameplate event owns that cast). Returns the plate token when it is plainly
-- the same unit, and whether any UnitIsUnit answer was unknown.
local function SameAsPlate(unit)
    local unknown = false
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and not s.test and not s.fadeAt and BP.IsNameplateUnit(s.unit) then
            local same = PlainBool(_G.UnitIsUnit, unit, s.unit)
            if same == true then
                return s.unit, false
            elseif same == nil then
                unknown = true
            end
        end
    end
    return nil, unknown
end

-- Drops a target / focus / nameplate slot that started this very moment (the
-- same cast seen first there, then on bossN or on a nameplate).
-- 0.6.2: not when UnitIsUnit plainly says they are different units.
-- 0.6.15: a nameplate slot is a twin of a later bossN cast, and a target /
-- focus slot is a twin of a later nameplate cast (never plate vs plate).
local function DropTwinAt(now, newUnit)
    local newIsPlate = BP.IsNameplateUnit(newUnit)
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and not s.test and s.startedAt == now then
            local cand = (s.unit == "target" or s.unit == "focus")
                or (not newIsPlate and BP.IsNameplateUnit(s.unit))
            if cand and PlainBool(_G.UnitIsUnit, s.unit, newUnit) ~= false then
                HideSlot(i)
            end
        end
    end
end

-- 0.6.15: the live (not fading) slot of this unit, if any.
local function SlotOf(unit)
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and not s.test and s.unit == unit and not s.fadeAt then
            return i
        end
    end
    return nil
end

-- Which source saw this cast: boss (boss1-boss5), nameplate, target or focus.
local function SourceOf(unit)
    if BP.IsBossUnit(unit) then
        return "boss"
    end
    if BP.IsNameplateUnit(unit) then
        return "nameplate"
    end
    return unit
end

-- 0.6.15: a nameplate unit's cast. The nameplate setting must be on, the unit
-- an enemy, not the same unit as a watched bossN (that cast is owned by the
-- bossN event) and boss-like (PlateBossLike). Claude R2 S2: plates are
-- boss-like only; trash casts come only from target and focus.
local function WantedPlate(unit, b)
    if b.nameplates == false then
        return false
    end
    if not Enemy(unit) then
        return false
    end
    local same, unknown = SameAsBoss(unit)
    if same then
        return false
    end
    if unknown and BossSlotStartedNow(Now(), false) then
        return false
    end
    if not PlateBossLike(unit) then
        return false
    end
    return true, true, true
end

-- Should this unit's cast flash? Returns whether it is wanted, whether it is a
-- boss unit for the twin rule (bossN, or a boss-like nameplate), and whether it
-- is boss-like (raid announce counts a boss-like unit as a boss).
local function Wanted(unit)
    local b = F.BossDB()
    if BP.IsBossUnit(unit) then
        return b.watch[unit] == true, true, true
    end
    if BP.IsNameplateUnit(unit) then
        return WantedPlate(unit, b)
    end
    if unit ~= "target" and unit ~= "focus" then
        return false
    end
    if b.watch[unit] ~= true or not Enemy(unit) then
        return false
    end
    local same, unknown = SameAsBoss(unit)
    if same then
        return false
    end
    local plate, plateUnknown = SameAsPlate(unit)
    if plate then
        return false
    end
    if (unknown or plateUnknown) and BossSlotStartedNow(Now(), true) then
        return false
    end
    local bossLike = BossLike(unit)
    if b.trash ~= true and not bossLike then
        return false
    end
    return true, false, bossLike
end

-- 0.6.15: what fired, so /frf boss status can say which unit a cast came from.
local function NoteFire(unit, bossLike)
    local src = SourceOf(unit)
    if A.fired[src] ~= nil then
        A.fired[src] = A.fired[src] + 1
    end
    A.lastFire = { unit = unit, source = src, bossLike = bossLike == true, at = Now() }
    if type(F.Log) == "function" then
        F.Log("boss", "cast " .. unit .. " (" .. src .. (bossLike == true and ", boss-like" or "") .. ")")
    end
end

-- quiet: no raid announce (a catch-up of a cast that began before the
-- nameplate appeared).
local function OnCastStart(unit, kind, quiet)
    -- Claude 0.6.0 nit 2: no real alerts while the drag preview is shown.
    if A.unlocked then
        return
    end
    local want, isBoss, bossLike = Wanted(unit)
    if not want then
        return
    end
    local fn = (kind == "channel") and _G.UnitChannelInfo or _G.UnitCastingInfo
    if type(fn) ~= "function" then
        return
    end
    local ok, spell, _, icon, startMs, endMs = pcall(fn, unit)
    if not ok then
        F.Log("boss", "cast info error " .. unit)
        return
    end
    -- a secret name is a cast; a plain nil is no cast (Plain never compares a secret)
    local _, nameTag = Plain(spell)
    if nameTag == "nil" then
        return
    end
    local okn, who = pcall(UnitName, unit)
    if not okn then
        who = nil
    end
    if isBoss or BP.IsNameplateUnit(unit) then
        DropTwinAt(Now(), unit)
    end
    -- only a boss-like NAMEPLATE counts as a boss for raid announce (target /
    -- focus keep Claude SF1: they need Announce trash)
    local plateBoss = bossLike == true and BP.IsNameplateUnit(unit)
    ShowAlert(unit, kind, spell, icon, startMs, endMs, who, false, nil, plateBoss)
    NoteFire(unit, bossLike)
    if quiet ~= true then
        F.BossAnnounce(unit, plateBoss)
    end
end

-- 0.6.15: a nameplate appeared. A boss-like enemy that is already casting (it
-- began before its plate showed) flashes now, without a raid announce. Trash
-- plates never catch up, even with Trash casts on.
local function OnPlateAdded(unit)
    if A.unlocked or F.BossDB().nameplates == false then
        return
    end
    A.plateAdds = A.plateAdds + 1
    if SlotOf(unit) then
        return
    end
    local want, isBoss = Wanted(unit)
    if not want or isBoss ~= true then
        return
    end
    -- Claude R2 M2: a plate that appears mid-cast while the same unit is
    -- already shown from target, focus or boss1-boss5 does not catch up, or
    -- the cast would show twice. Same when UnitIsUnit is unknown (secret).
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and not s.test and not s.fadeAt
            and (s.unit == "target" or s.unit == "focus" or BP.IsBossUnit(s.unit))
            and PlainBool(_G.UnitIsUnit, s.unit, unit) ~= false then
            return
        end
    end
    OnCastStart(unit, "cast", true)
    if not SlotOf(unit) then
        OnCastStart(unit, "channel", true)
    end
end

-- A nameplate went away: its token can be reused by another mob, so its alert
-- fades now.
local function OnPlateRemoved(unit)
    A.plateRemoves = A.plateRemoves + 1
    StopAlert(unit)
end

bossEv:SetScript("OnEvent", function(_, event, arg1)
    if not F.BossOn() then
        F.BossApply()
        return
    end
    if event == "PLAYER_TARGET_CHANGED" then
        -- only the target's own slot; a boss1 slot stays (Claude nit 1)
        StopAlert("target")
        return
    end
    if event == "PLAYER_FOCUS_CHANGED" then
        StopAlert("focus")
        return
    end
    local unit, tag = Plain(arg1)
    if tag ~= "ok" or type(unit) ~= "string" then
        return
    end
    if event == "NAME_PLATE_UNIT_ADDED" then
        if BP.IsNameplateUnit(unit) then
            OnPlateAdded(unit)
        end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        if BP.IsNameplateUnit(unit) then
            OnPlateRemoved(unit)
        end
    elseif event == "UNIT_SPELLCAST_START" then
        OnCastStart(unit, "cast")
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
        OnCastStart(unit, "channel")
    else
        StopAlert(unit)
    end
end)

local function HideLiveEmoteSlots()
    for i = 1, BP.SLOTS do
        local s = A.slots[i]
        if s and not s.test and (s.kind == "emote" or s.kind == "whisper") then
            HideSlot(i)
        end
    end
end

-- On: the events of what is on. Off: none, nothing shown, no OnUpdate.
function F.BossApply()
    if F.BossOn() then
        if not A.eventsOn then
            for i = 1, #CAST_EVENTS do
                bossEv:RegisterEvent(CAST_EVENTS[i])
            end
            A.eventsOn = true
        end
        -- 0.6.15: the nameplate fallback has its own two events, only while
        -- the flash is on and the nameplates setting is on.
        if F.BossDB().nameplates ~= false then
            if not A.plateEventsOn then
                for i = 1, #BP.NAMEPLATE_EVENTS do
                    bossEv:RegisterEvent(BP.NAMEPLATE_EVENTS[i])
                end
                A.plateEventsOn = true
            end
        elseif A.plateEventsOn then
            for i = 1, #BP.NAMEPLATE_EVENTS do
                bossEv:UnregisterEvent(BP.NAMEPLATE_EVENTS[i])
            end
            A.plateEventsOn = false
            for i = 1, BP.SLOTS do
                local sl = A.slots[i]
                if sl and not sl.test and BP.IsNameplateUnit(sl.unit) then
                    HideSlot(i)
                end
            end
        end
    else
        bossEv:UnregisterAllEvents()
        A.eventsOn = false
        A.plateEventsOn = false
        local testing = false
        for i = 1, BP.SLOTS do
            if A.slots[i] and A.slots[i].test then
                testing = true
            end
        end
        if not A.unlocked and not testing then
            -- Emote slots use the same frames. Leave them up while boss emotes
            -- are on; the cast flash being off must not wipe a breath warning.
            if F.BossEmotesOn() then
                for i = 1, BP.SLOTS do
                    local s = A.slots[i]
                    if s and s.kind ~= "emote" and s.kind ~= "whisper" then
                        HideSlot(i)
                    end
                end
            else
                HideAll()
            end
        end
    end
    if F.BossDebuffsOn() then
        if not D.eventsOn then
            if debuffEv.RegisterUnitEvent then
                debuffEv:RegisterUnitEvent("UNIT_AURA", "player")
            else
                debuffEv:RegisterEvent("UNIT_AURA")
            end
            for i = 1, #DEBUFF_EVENTS do
                debuffEv:RegisterEvent(DEBUFF_EVENTS[i])
            end
            D.eventsOn = true
            D.blocked = false
            D.dirty = true
            F.BossScanDebuffs()
        end
    else
        debuffEv:UnregisterAllEvents()
        debuffEv:SetScript("OnUpdate", nil)
        D.eventsOn = false
        D.dirty = false
        D.blocked = false
        D.retryAt = nil
        D.lastCount = 0
        if not A.unlocked and not D.test then
            HideDebuffFrame()
        end
    end
    if F.BossEmotesOn() then
        if not E.eventsOn then
            for i = 1, #BP.EMOTE_EVENTS do
                emoteEv:RegisterEvent(BP.EMOTE_EVENTS[i])
            end
            E.eventsOn = true
        end
    else
        emoteEv:UnregisterAllEvents()
        E.eventsOn = false
        HideLiveEmoteSlots()
    end
end

function F.BossStart()
    F.BossApply()
end

function F.BossPlaceEverything()
    for style in pairs(A.frames) do
        PlaceAll(style)
    end
    if D.frame then
        PlaceFrame("debuffs", 1)
    end
end

-- ---------------------------------------------------------------- commands
function F.SetBossEnabled(on)
    F.BossDB().enabled = on and true or false
    if not on then
        if A.unlocked then
            F.BossUnlock(false)
        end
        if F.BossEmotesOn() then
            for i = 1, BP.SLOTS do
                local s = A.slots[i]
                if s and s.kind ~= "emote" and s.kind ~= "whisper" then
                    HideSlot(i)
                end
            end
        else
            HideAll()
        end
    end
    F.BossApply()
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
end

function F.SetBossDebuffs(on)
    F.BossDB().debuffs = on and true or false
    F.BossApply()
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
end

function F.SetBossDebuffFilter(key)
    if not BP.IsDebuffFilter(key) then
        return false
    end
    F.BossDB().debuffFilter = key
    D.blocked = false
    -- 0.6.3 (Claude 0.6.2 nit 1): clear the retry time too, as the combat-end /
    -- loading-screen path does.
    D.retryAt = nil
    D.lastCount = 0
    if F.BossDebuffsOn() then
        F.BossScanDebuffs()
    end
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
    return true
end

function F.SetBossTrash(on)
    F.BossDB().trash = on and true or false
    if not on then
        StopAlert("target")
        StopAlert("focus")
    end
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
end

-- 0.6.15: the boss-like nameplate fallback (on by default; only matters while
-- the flash is on).
function F.SetBossNameplates(on)
    F.BossDB().nameplates = on and true or false
    F.BossApply()
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
end

function F.SetBossAnnounceTrash(on)
    F.BossDB().announceTrash = on and true or false
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
end

function F.SetBossEmotes(on)
    F.BossDB().emotes = on and true or false
    F.BossApply()
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
end

-- Test Flash: 3 stacked casts (4, 3 and 2 s), so the stack and a slot ending
-- while the others stay can be seen. With Debuffs on me on, its preview too.
function F.BossTest()
    if A.unlocked then
        F.BossUnlock(false)
    end
    HideAll()
    local now = Now() * 1000
    local tests = {
        { "Test: Shadow Cleave", 136197, TEST_SECONDS, "Test Boss 1" },
        { "Test: Fear", 136183, TEST_SECONDS - 1, "Test Boss 2" },
        { "Test: Flame Breath", 135807, TEST_SECONDS - 2, "Test Boss 3" },
    }
    for i, t in ipairs(tests) do
        ShowAlert("test" .. i, "cast", t[1], t[2], now, now + t[3] * 1000, t[4], true, i)
    end
    if F.BossDebuffsOn() then
        F.BossTestDebuffs()
    end
end

-- Preview out of combat: a breath emote and a personal whisper. No raid message.
function F.BossTestEmote()
    if A.unlocked then
        F.BossUnlock(false)
    end
    F.BossShowEmote("CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...", "Onyxia", true, 1)
    F.BossShowEmote("CHAT_MSG_RAID_BOSS_WHISPER", "Run away, little one!", "Onyxia", true, 2)
end

function F.BossUnlock(on)
    A.unlocked = on and true or false
    local b = F.BossDB()
    HideAll()
    HideDebuffFrame()
    if not A.unlocked then
        if F.BossDebuffsOn() then
            F.BossScanDebuffs()
        end
        if F.RefreshBossPanel then
            F.RefreshBossPanel()
        end
        -- S2: locking restores the out-of-combat boss placeholder at once.
        if F.RefreshOocBoxes then
            F.RefreshOocBoxes()
        end
        return
    end
    local style = b.style
    for i = 1, BP.SLOTS do
        local f = Frame(style, i)
        PlaceFrame(style, i)
        PaintColor(style)
        f.spellText:SetText(i == 1 and "Drag me: Shadow Cleave" or ("Stack slot " .. i))
        f.icon:SetTexture(136197)
        if f.unitText then
            f.unitText:SetText("Boss name")
        end
        if f.kindText then
            f.kindText:SetText("casting")
        end
        f.bar:SetMinMaxValues(0, 1)
        f.bar:SetValue(0.6)
        f.timeText:SetText("2.3s")
        f:SetAlpha(i == 1 and b.opacity or b.opacity * 0.5)
        f.unlockBox:Show()
        f:EnableMouse(true)
        if i == 1 then
            f.grip:Show()
            f.sizeText:SetText(BP.ScaleText(style, b.scale))
            f.sizeText:Show()
        end
        f:Show()
    end
    if style == "edge" and A.edge then
        A.edge:SetAlpha(b.opacity * 0.6)
        A.edge:Show()
    end
    A.shownStyle = style
    -- the debuff strip preview (its own place)
    local d = DebuffFrame()
    PlaceFrame("debuffs", 1)
    PaintColor("debuffs")
    for i = 1, BP.DEBUFF_MAX do
        local row = d.rows[i]
        row.nameText:SetText(i == 1 and "Drag me: Debuffs on me" or ("Debuff " .. i))
        row.icon:SetTexture(136207)
        row.bar:SetMinMaxValues(0, 1)
        row.bar:SetValue(0.5)
        row.timeText:SetText("6s")
        row:Show()
    end
    d:SetAlpha(b.opacity)
    d:EnableMouse(true)
    d.grip:Show()
    d.sizeText:SetText(BP.ScaleText("debuffs", b.debuffScale))
    d.sizeText:Show()
    d.unlockBox:Show()
    d:Show()
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
end

local function OocTag(frame, text)
    if not frame then
        return
    end
    if not frame.oocTag then
        local fs = frame:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontHighlightSmall or GameFontNormal)
        fs:SetPoint("BOTTOM", frame, "TOP", 0, 8)
        frame.oocTag = fs
    end
    frame.oocTag:SetText(text or "")
    frame.oocTag:Show()
end

local function HideOocTag(frame)
    if frame and frame.oocTag then
        frame.oocTag:Hide()
    end
end

-- 0.6.19: out-of-combat placeholder for the active boss style, plus the
-- debuff strip when Debuffs on me is on. Plain frames, no combat calls.
function F.ShowBossOocBoxes()
    if A.unlocked then
        return
    end
    if F.FlashInCombat and F.FlashInCombat() then
        return
    end
    A.oocBoxes = true
    local b = F.BossDB()
    local style = b.style
    local f = Frame(style, 1)
    PlaceFrame(style, 1)
    PaintColor(style)
    f.spellText:SetText("Shadow Cleave")
    f.icon:SetTexture(136197)
    if f.unitText then
        f.unitText:SetText("Boss name")
    end
    if f.kindText then
        f.kindText:SetText("casting")
    end
    f.bar:SetMinMaxValues(0, 1)
    f.bar:SetValue(0.6)
    f.timeText:SetText("2.3s")
    f:SetAlpha(b.opacity)
    if f.unlockBox then
        f.unlockBox:Show()
    end
    f:EnableMouse(true)
    if f.grip then
        f.grip:Show()
    end
    if f.sizeText then
        f.sizeText:SetText(BP.ScaleText(style, b.scale))
        f.sizeText:Show()
    end
    OocTag(f, "Boss & Dungeon Callouts - drag / resize")
    f:Show()
    if style == "edge" and A.edge then
        A.edge:SetAlpha(b.opacity * 0.6)
        A.edge:Show()
    end
    A.shownStyle = style
    if F.BossDebuffsOn() then
        local d = DebuffFrame()
        PlaceFrame("debuffs", 1)
        PaintColor("debuffs")
        for i = 1, BP.DEBUFF_MAX do
            local row = d.rows[i]
            row.nameText:SetText(i == 1 and "Debuffs on me" or ("Debuff " .. i))
            row.icon:SetTexture(136207)
            row.bar:SetMinMaxValues(0, 1)
            row.bar:SetValue(0.5)
            row.timeText:SetText("6s")
            row:Show()
        end
        d:SetAlpha(b.opacity)
        d:EnableMouse(true)
        if d.grip then
            d.grip:Show()
        end
        if d.sizeText then
            d.sizeText:SetText(BP.ScaleText("debuffs", b.debuffScale))
            d.sizeText:Show()
        end
        if d.unlockBox then
            d.unlockBox:Show()
        end
        OocTag(d, "Boss & Dungeon Callouts - drag / resize")
        d:Show()
    elseif D.frame then
        HideOocTag(D.frame)
        HideDebuffFrame()
    end
end

function F.HideBossOocBoxes()
    if not A.oocBoxes then
        return
    end
    A.oocBoxes = false
    if A.unlocked then
        return
    end
    local style = F.BossDB().style
    local f = FrameOf(style, 1)
    HideOocTag(f)
    if D.frame then
        HideOocTag(D.frame)
    end
    -- Live combat alerts own the frames once a fight starts. Out of combat,
    -- hide the placeholders unless a Test is still running.
    if not (F.FlashInCombat and F.FlashInCombat()) then
        HideAll()
        if not D.test then
            HideDebuffFrame()
        end
    else
        HideAll()
        if F.BossDebuffsOn() then
            F.BossScanDebuffs()
        else
            HideDebuffFrame()
        end
    end
end

function F.SetBossOpacity(v)
    local b = F.BossDB()
    b.opacity = BP.Clamp(v, BP.OPACITY_MIN, BP.OPACITY_MAX)
    if F.Save then
        F.Save()
    end
    F.BossPlaceEverything()
    if A.oocBoxes and F.ShowBossOocBoxes then
        F.ShowBossOocBoxes()
    end
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
    if F.RefreshFlashPanel then
        F.RefreshFlashPanel()
    end
end

function F.StepBossLook(field, dir)
    local b = F.BossDB()
    dir = dir or 0
    if field == "scale" then
        F.SetBossScale((b.scale or 1) + dir * 0.1)
        if F.Save then
            F.Save()
        end
    elseif field == "alpha" then
        F.SetBossOpacity((b.opacity or 1) + dir * 0.1)
        return
    end
    if A.oocBoxes and F.ShowBossOocBoxes then
        F.ShowBossOocBoxes()
    end
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
    if F.RefreshFlashPanel then
        F.RefreshFlashPanel()
    end
end

function F.SetBossStyle(style)
    if not BP.IsStyle(style) then
        return false
    end
    local b = F.BossDB()
    b.style = style
    local wasUnlocked = A.unlocked
    HideAll()
    if wasUnlocked then
        F.BossUnlock(true)
    end
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
    return true
end

function F.SetBossScale(v)
    local b = F.BossDB()
    b.scale = BP.RoundScale(v)
    F.BossPlaceEverything()
    for style, list in pairs(A.frames) do
        local f = list[1]
        if f and f.sizeText then
            f.sizeText:SetText(BP.ScaleText(style, b.scale))
        end
    end
    if F.Save then
        F.Save()
    end
end

function F.SetBossColor(r, g, bl)
    local b = F.BossDB()
    local c = { BP.Clamp(r, 0, 1), BP.Clamp(g, 0, 1), BP.Clamp(bl, 0, 1) }
    if not (c[1] and c[2] and c[3]) then
        return
    end
    b.color = c
    for style in pairs(A.frames) do
        PaintColor(style)
    end
    if D.frame then
        PaintColor("debuffs")
    end
end

function F.SetBossAnnounce(mode)
    if not BP.IsAnnounce(mode) then
        return false
    end
    local b = F.BossDB()
    b.announce = mode
    A.blocks = 0
    if mode ~= "off" then
        Say("boss raid announce: " .. BP.ANNOUNCE_LABELS[mode] .. ". Only your message is sent (never a spell name, emote, or boss name), for boss1-boss5 casts, in a raid, at most once every " .. BP.ANNOUNCE_GAP .. " seconds. Boss emotes use it only when Announce emotes is on. Whispers are never announced.")
    end
    return true
end

function F.SetBossAnnounceEmotes(on)
    F.BossDB().announceEmotes = on and true or false
    if F.RefreshBossPanel then
        F.RefreshBossPanel()
    end
end

function F.SetBossAnnounceText(s)
    local b = F.BossDB()
    b.announceText = BP.CleanText(s)
    return b.announceText
end

function F.ResetBossAlert()
    local b0 = F.BossDB()
    local keepOn, keepDebuffs = b0.enabled == true, b0.debuffs == true
    local keepEmotes = b0.emotes == true
    local d = BP.Defaults()
    d.enabled = keepOn
    d.debuffs = keepDebuffs
    d.emotes = keepEmotes
    F.db.bossAlert = d
    A.unlocked = false
    HideAll()
    HideDebuffFrame()
    F.BossPlaceEverything()
    for style in pairs(A.frames) do
        PaintColor(style)
    end
    if D.frame then
        PaintColor("debuffs")
    end
    F.BossApply()
    if keepDebuffs then
        F.BossScanDebuffs()
    end
end

-- 0.6.15: enemy nameplate unit tokens that exist now (plain strings), only the
-- skull level / world boss ones when bossLikeOnly. C_NamePlate.GetNamePlates
-- when it exists, else nameplate1..BP.NAMEPLATE_MAX.
function F.BossPlateUnits(bossLikeOnly)
    local tokens = {}
    local CN = _G.C_NamePlate
    local list
    if type(CN) == "table" and type(CN.GetNamePlates) == "function" then
        local ok, plates = pcall(CN.GetNamePlates)
        if ok and type(plates) == "table" then
            list = plates
        end
    end
    if list then
        for i = 1, #list do
            local tok = Field(list[i], "namePlateUnitToken")
            local p, tag = Plain(tok)
            if tag == "ok" and BP.IsNameplateUnit(p) then
                tokens[#tokens + 1] = p
            end
        end
    else
        for i = 1, BP.NAMEPLATE_MAX do
            local u = "nameplate" .. i
            if PlainBool(_G.UnitExists, u) == true then
                tokens[#tokens + 1] = u
            end
        end
    end
    local out = {}
    for i = 1, #tokens do
        local u = tokens[i]
        if Enemy(u) and (bossLikeOnly ~= true or PlateBossLike(u)) then
            out[#out + 1] = u
        end
    end
    return out
end
F.BossUnitIsBossLike = BossLike

-- The enemy nameplates setting: "on", "off" or "unknown" (no readable value).
local function EnemyPlatesSetting()
    local CV = _G.C_CVar
    local fn = (type(CV) == "table" and CV.GetCVar) or _G.GetCVar
    if type(fn) ~= "function" then
        return "unknown"
    end
    local v = PlainCall(fn, "nameplateShowEnemies")
    if v == "1" or v == 1 or v == true then
        return "on"
    end
    if v == "0" or v == 0 or v == false then
        return "off"
    end
    return "unknown"
end

-- /frf boss status: which sources are live and which unit fired last.
function F.BossStatusLines()
    local b = F.BossDB()
    local lines = {}
    lines[#lines + 1] = "boss cast flash: " .. (F.BossOn() and "on" or "off")
        .. ". Nameplate fallback: " .. (b.nameplates ~= false and "on" or "off")
        .. " (events registered: " .. (A.plateEventsOn and "yes" or "no") .. ")."
        .. " Boss emotes: " .. (F.BossEmotesOn() and "on" or "off") .. " (chat events, no target needed)."
    local have = {}
    for i = 1, 5 do
        if PlainBool(_G.UnitExists, "boss" .. i) == true then
            have[#have + 1] = "boss" .. i
        end
    end
    lines[#lines + 1] = "boss1-boss5 units now: " .. (#have > 0 and table.concat(have, ", ") or "none")
        .. ". Boss-like enemy nameplates now: " .. #F.BossPlateUnits(true)
        .. ". Enemy nameplates setting: " .. EnemyPlatesSetting() .. "."
    -- Claude R2 S3: the distance at which enemy nameplates show.
    local dist = "unknown"
    do
        local CV = _G.C_CVar
        local fn = (type(CV) == "table" and CV.GetCVar) or _G.GetCVar
        local v = PlainCall(fn, "nameplateMaxDistance")
        if type(v) == "number" or (type(v) == "string" and v ~= "") then
            dist = tostring(v) .. " yd"
        end
    end
    lines[#lines + 1] = "Nameplate max distance (nameplateMaxDistance): " .. dist
        .. ". A boss farther away than this has no plate; a higher value helps the nameplate fallback."
    lines[#lines + 1] = "casts shown by source: boss1-boss5 " .. A.fired.boss .. ", nameplate " .. A.fired.nameplate
        .. ", target " .. A.fired.target .. ", focus " .. A.fired.focus
        .. ". Plates added " .. A.plateAdds .. ", removed " .. A.plateRemoves .. "."
    local last = A.lastFire
    if last then
        local ago = Now() - last.at
        if ago < 0 then
            ago = 0
        end
        lines[#lines + 1] = string.format("last cast shown: %s (%s%s), %.0f s ago.", last.unit, last.source,
            last.bossLike and ", boss-like" or "", ago)
    else
        lines[#lines + 1] = "last cast shown: none yet."
    end
    if b.nameplates ~= false and EnemyPlatesSetting() == "off" then
        lines[#lines + 1] = "Enemy nameplates are off, so a boss that is not boss1-boss5 and not targeted cannot be seen. Turn them on in Options > Nameplates (or the Enemy Nameplates key binding)."
    end
    return lines
end

local function OnOff(word)
    if word == "on" then
        return true
    end
    if word == "off" then
        return false
    end
    return nil
end

function F.BossCommand(rest)
    rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
    if rest == "" then
        if F.ToggleBossPanel then
            F.ToggleBossPanel()
        end
        return
    end
    if rest == "on" then
        F.SetBossEnabled(true)
        Say("boss cast flash on.")
        return
    end
    if rest == "off" then
        F.SetBossEnabled(false)
        Say("boss cast flash off. Nothing runs" .. (F.BossDebuffsOn() and " (Debuffs on me is still on)." or "."))
        return
    end
    if rest == "toggle" then
        F.BossCommand(F.BossOn() and "off" or "on")
        return
    end
    if rest == "test" then
        F.BossTest()
        return
    end
    if rest == "status" then
        local lines = F.BossStatusLines()
        for i = 1, #lines do
            Say(lines[i])
        end
        return
    end
    local plateWord = rest:match("^nameplates? (%a+)$")
    if plateWord and OnOff(plateWord) ~= nil then
        F.SetBossNameplates(OnOff(plateWord))
        Say("nameplate fallback: " .. plateWord .. ". A skull-level or world boss that is not boss1-boss5 and not targeted is read from its enemy nameplate (needs enemy nameplates on). Off registers no nameplate events.")
        return
    end
    if rest == "nameplates" or rest == "nameplate" then
        Say("nameplate fallback is " .. (F.BossDB().nameplates ~= false and "on" or "off") .. ". /frf boss nameplates on, or /frf boss nameplates off. /frf boss status shows what fired.")
        return
    end
    if rest == "test debuffs" or rest == "test debuff" then
        F.BossTestDebuffs()
        return
    end
    if rest == "testemote" or rest == "test emote" then
        F.BossTestEmote()
        return
    end
    if rest == "unlock" then
        F.BossUnlock(true)
        Say("boss flash resize grips are on. Drag any alert at any time. /frf boss lock when done resizing.")
        return
    end
    if rest == "lock" then
        F.BossUnlock(false)
        Say("boss flash resize grips are off. Alerts stay movable: drag them at any time.")
        return
    end
    if rest == "reset" then
        F.ResetBossAlert()
        Say("boss flash settings reset (on/off kept).")
        return
    end
    local word = rest:match("^trash (%a+)$")
    if word and OnOff(word) ~= nil then
        F.SetBossTrash(OnOff(word))
        Say("trash casts (Target/Focus enemies that are not bosses): " .. word .. ".")
        return
    end
    word = rest:match("^announce trash (%a+)$")
    if word and OnOff(word) ~= nil then
        F.SetBossAnnounceTrash(OnOff(word))
        Say("announce trash (Target/Focus casts): " .. word .. ". boss1-boss5 casts are always announced when announce is on.")
        return
    end
    word = rest:match("^announceemotes (%a+)$")
    if not word then
        word = rest:match("^announce emotes (%a+)$")
    end
    if word and OnOff(word) ~= nil then
        F.SetBossAnnounceEmotes(OnOff(word))
        Say("announce emotes: " .. word .. ". Boss emotes send your saved message only when raid announce is also on. Whispers are never announced.")
        return
    end
    word = rest:match("^emotes? (%a+)$")
    if word and OnOff(word) ~= nil then
        F.SetBossEmotes(OnOff(word))
        Say("boss emotes: " .. word .. ". Raid boss emotes and whispers flash. Random creature emotes do not. Off registers nothing.")
        return
    end
    if rest == "emotes" or rest == "emote" then
        Say("boss emotes are " .. (F.BossEmotesOn() and "on" or "off") .. " (off by default). /frf boss emotes on, or /frf boss emotes off.")
        return
    end
    word = rest:match("^debuffs? (%a+)$")
    if word and OnOff(word) ~= nil then
        F.SetBossDebuffs(OnOff(word))
        Say("debuffs on me: " .. word .. ".")
        return
    end
    if word and BP.IsDebuffFilter(word) then
        F.SetBossDebuffFilter(word)
        Say("debuffs on me shows: " .. BP.DEBUFF_FILTER_LABELS[word] .. ".")
        return
    end
    local style = rest:match("^style (%a+)$")
    if style then
        if F.SetBossStyle(style) then
            Say("boss flash style: " .. BP.STYLE_LABELS[style] .. ".")
        else
            Say("unknown style. Try /frf boss style edge, banner or compact.")
        end
        return
    end
    Say("unknown boss command. Try /frf boss on, off, status, test, testemote, nameplates on|off, emotes on|off, announceemotes on|off, unlock, lock, reset, style edge|banner|compact, trash on|off, announce trash on|off, debuffs on|off|raid|cc|all, test debuffs.")
end

-- ---------------------------------------------------------------- panel
local panel
local ui = { units = {}, styles = {}, swatches = {}, announce = {}, filters = {} }
local refreshing = false

local function Place(obj, rect)
    obj:ClearAllPoints()
    obj:SetPoint("TOPLEFT", panel, "TOPLEFT", rect.x, -rect.y)
    obj:SetSize(rect.w, rect.h)
end

local function MakeText(rect, font, justify)
    local fs = panel:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(font or GameFontHighlightSmall)
    fs:SetJustifyH(justify or "LEFT")
    Place(fs, rect)
    if rect.label then
        fs:SetText(rect.label)
    end
    return fs
end

local function MakeButton(name, rect, onClick)
    local b = CreateFrame("Button", name, panel)
    b:EnableMouse(true)
    if b.RegisterForClicks then
        b:RegisterForClicks("LeftButtonUp")
    end
    Place(b, rect)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.10, 0.12, 0.15, 1)
    b.bg = bg
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(GameFontHighlightSmall)
    fs:SetPoint("CENTER")
    fs:SetText(rect.label or "")
    b.label = fs
    b:SetScript("OnClick", onClick)
    return b
end

local function MakeCheck(name, rect, onClick)
    local b = CreateFrame("Button", name, panel)
    b:EnableMouse(true)
    if b.RegisterForClicks then
        b:RegisterForClicks("LeftButtonUp")
    end
    Place(b, rect)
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
    fs:SetPoint("LEFT", box, "RIGHT", 6, 0)
    fs:SetWidth(rect.w - 24)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetText(rect.label or "")
    b.label = fs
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

local function Select(b, on)
    if b and b.bg then
        if on then
            b.bg:SetColorTexture(0.42, 0.30, 0.08, 1)
        else
            b.bg:SetColorTexture(0.10, 0.12, 0.15, 1)
        end
    end
end

local function MakeSlider(name, rect, lo, hi, step, onChange)
    local s = CreateFrame("Slider", name, panel)
    Place(s, rect)
    s:EnableMouse(true)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(lo, hi)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", s, "LEFT", 0, 0)
    track:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    track:SetHeight(6)
    track:SetColorTexture(0.22, 0.22, 0.26, 1)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 16)
    thumb:SetColorTexture(0.94, 0.86, 0.58, 1)
    s:SetThumbTexture(thumb)
    s:SetScript("OnValueChanged", function(_, value)
        if refreshing then
            return
        end
        local v = Plain(value)
        if type(v) == "number" then
            onChange(v)
        end
    end)
    return s
end

local function RefreshPanel()
    if not panel then
        return
    end
    refreshing = true
    local b = F.BossDB()
    SetCheck(ui.enable, b.enabled)
    for i, u in ipairs(BP.UNITS) do
        SetCheck(ui.units[i], b.watch[u])
    end
    for i, s in ipairs(BP.STYLES) do
        Select(ui.styles[i], b.style == s)
    end
    for i, a in ipairs(BP.ANNOUNCE) do
        Select(ui.announce[i], b.announce == a)
    end
    for i, k in ipairs(BP.DEBUFF_FILTERS) do
        Select(ui.filters[i], b.debuffFilter == k)
    end
    SetCheck(ui.trash, b.trash)
    SetCheck(ui.announceTrash, b.announceTrash)
    SetCheck(ui.debuffsOn, b.debuffs)
    SetCheck(ui.emotes, b.emotes)
    SetCheck(ui.announceEmotes, b.announceEmotes)
    if ui.showBoxesOoc then
        SetCheck(ui.showBoxesOoc, F.FlashShowBoxesOoc and F.FlashShowBoxesOoc())
    end
    ui.scale:SetValue(b.scale)
    ui.scaleValue:SetText(BP.ScaleText(b.style, b.scale))
    ui.opacity:SetValue(b.opacity)
    ui.opacityValue:SetText(tostring(math.floor(b.opacity * 100 + 0.5)) .. "%")
    ui.duration:SetValue(b.duration)
    ui.durationValue:SetText(string.format("%.1f s pulse", b.duration))
    SetCheck(ui.pulse, b.pulse)
    SetCheck(ui.sound, b.sound)
    ui.unlock.label:SetText(A.unlocked and "Done resizing" or "Resize")
    if ui.text and not (ui.text.HasFocus and ui.text:HasFocus()) then
        ui.text:SetText(b.announceText)
    end
    -- 0.6.2: the line comes from BP.StatusText (layout_qc measures its worst
    -- case) and wraps to 2 lines.
    local n = 0
    for _, u in ipairs(BP.UNITS) do
        if b.watch[u] then
            n = n + 1
        end
    end
    local line = BP.StatusText({
        enabled = b.enabled, units = n, trash = b.trash, announceLabel = BP.ANNOUNCE_LABELS[b.announce],
        -- 0.6.1 (Claude SF2): a held send shows here
        announceHeld = (b.announce ~= "off" and type(A.lastResult) == "string" and A.lastResult:find("^held")) and A.lastResult or nil,
        debuffs = b.debuffs,
        debuffHeld = D.blocked and (type(D.lastResult) == "string" and D.lastResult:find("^held") and D.lastResult or BP.HELD_AURA) or nil,
    })
    ui.status:SetText(line)
    ui.statusLine = line
    refreshing = false
end
F.RefreshBossPanel = function()
    if panel and panel:IsShown() then
        RefreshPanel()
    end
end

local function OpenColorPicker()
    local CPF = _G.ColorPickerFrame
    if type(CPF) ~= "table" or type(CPF.SetupColorPickerAndShow) ~= "function" then
        Say("the color picker is not available; use one of the color squares.")
        return
    end
    local c = F.BossDB().color
    local prev = { c[1], c[2], c[3] }
    local info = {
        r = c[1], g = c[2], b = c[3], hasOpacity = false,
        swatchFunc = function()
            local ok, r, g, bl = pcall(CPF.GetColorRGB, CPF)
            if ok then
                F.SetBossColor(Plain(r), Plain(g), Plain(bl))
            end
        end,
        cancelFunc = function()
            F.SetBossColor(prev[1], prev[2], prev[3])
        end,
    }
    pcall(CPF.SetupColorPickerAndShow, CPF, info)
end

local function BuildPanel()
    if panel then
        return
    end
    local r = BP.PanelRects()
    panel = CreateFrame("Frame", PANEL, UIParent)
    panel:SetFrameStrata("DIALOG")
    if F.ArmOptionsWindow then
        F.ArmOptionsWindow(panel)
    end
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetSize(r.window.w, r.window.h)
    panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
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
    Place(titleBar, r.titleBar)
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
    title:SetText("Boss alerts (casts, emotes, debuffs on me)")
    local closeBtn = MakeButton(PANEL .. "Close", { x = r.close.x, y = r.close.y, w = r.close.w, h = r.close.h, label = "X" }, function()
        panel:Hide()
    end)
    if closeBtn.SetFrameLevel and titleBar.GetFrameLevel then
        closeBtn:SetFrameLevel((titleBar:GetFrameLevel() or 1) + 5)
    end
    ui.close = closeBtn

    ui.enable = MakeCheck(PANEL .. "Enable", r.enable, function()
        F.SetBossEnabled(not F.BossOn())
        RefreshPanel()
    end)
    ui.trash = MakeCheck(PANEL .. "Trash", r.trash, function()
        F.SetBossTrash(not F.BossDB().trash)
        RefreshPanel()
    end)
    MakeText(r.watchLabel, GameFontNormal)
    for i, rect in ipairs(r.units) do
        ui.units[i] = MakeCheck(PANEL .. "Unit" .. i, rect, function()
            local b = F.BossDB()
            b.watch[rect.key] = not b.watch[rect.key]
            RefreshPanel()
        end)
    end
    MakeText(r.styleLabel, GameFontNormal)
    for i, rect in ipairs(r.styles) do
        ui.styles[i] = MakeButton(PANEL .. "Style" .. i, rect, function()
            F.SetBossStyle(rect.key)
            RefreshPanel()
        end)
    end
    MakeText(r.scaleLabel, GameFontNormal)
    ui.scale = MakeSlider(PANEL .. "Scale", r.scale, BP.SCALE_MIN, BP.SCALE_MAX, BP.SCALE_STEP, function(v)
        F.SetBossScale(v)
        RefreshPanel()
    end)
    ui.scaleValue = MakeText(r.scaleValue, GameFontHighlightSmall)
    MakeText(r.opacityLabel, GameFontNormal)
    ui.opacity = MakeSlider(PANEL .. "Opacity", r.opacity, BP.OPACITY_MIN, BP.OPACITY_MAX, 0.05, function(v)
        F.BossDB().opacity = BP.Clamp(v, BP.OPACITY_MIN, BP.OPACITY_MAX)
        RefreshPanel()
    end)
    ui.opacityValue = MakeText(r.opacityValue, GameFontHighlightSmall)
    MakeText(r.durationLabel, GameFontNormal)
    ui.duration = MakeSlider(PANEL .. "Duration", r.duration, BP.DURATION_MIN, BP.DURATION_MAX, 0.1, function(v)
        F.BossDB().duration = BP.Clamp(v, BP.DURATION_MIN, BP.DURATION_MAX)
        RefreshPanel()
    end)
    ui.durationValue = MakeText(r.durationValue, GameFontHighlightSmall)
    MakeText(r.colorLabel, GameFontNormal)
    for i, rect in ipairs(r.swatches) do
        local c = BP.COLORS[i]
        local sw = CreateFrame("Button", PANEL .. "Swatch" .. i, panel)
        sw:EnableMouse(true)
        Place(sw, rect)
        local t = sw:CreateTexture(nil, "ARTWORK")
        t:SetAllPoints()
        t:SetColorTexture(c[1], c[2], c[3], 1)
        sw:SetScript("OnClick", function()
            F.SetBossColor(c[1], c[2], c[3])
            RefreshPanel()
        end)
        ui.swatches[i] = sw
    end
    ui.custom = MakeButton(PANEL .. "Custom", r.custom, OpenColorPicker)
    ui.pulse = MakeCheck(PANEL .. "Pulse", r.pulse, function()
        local b = F.BossDB()
        b.pulse = not b.pulse
        RefreshPanel()
    end)
    ui.sound = MakeCheck(PANEL .. "Sound", r.sound, function()
        local b = F.BossDB()
        b.sound = not b.sound
        RefreshPanel()
    end)
    ui.unlock = MakeButton(PANEL .. "Unlock", r.unlock, function()
        F.BossUnlock(not A.unlocked)
        RefreshPanel()
    end)
    ui.test = MakeButton(PANEL .. "Test", r.test, function()
        F.BossTest()
    end)
    ui.reset = MakeButton(PANEL .. "Reset", r.reset, function()
        F.ResetBossAlert()
        RefreshPanel()
    end)
    local uh = MakeText(r.unlockHelp, GameFontDisableSmall)
    uh:SetWordWrap(false)
    MakeText(r.announceLabel, GameFontNormal)
    for i, rect in ipairs(r.announce) do
        ui.announce[i] = MakeButton(PANEL .. "Announce" .. i, rect, function()
            F.SetBossAnnounce(rect.key)
            RefreshPanel()
        end)
    end
    ui.announceTrash = MakeCheck(PANEL .. "AnnounceTrash", r.announceTrash, function()
        F.SetBossAnnounceTrash(not F.BossDB().announceTrash)
        RefreshPanel()
    end)
    MakeText(r.textLabel, GameFontNormal)
    local box = CreateFrame("EditBox", PANEL .. "Text", panel)
    box:SetAutoFocus(false)
    box:SetMaxLetters(BP.TEXT_MAX)
    box:SetFontObject(ChatFontNormal or GameFontHighlight)
    box:EnableMouse(true)
    Place(box, r.text)
    local boxBg = box:CreateTexture(nil, "BACKGROUND")
    boxBg:SetAllPoints()
    boxBg:SetColorTexture(0.04, 0.04, 0.05, 1)
    if box.SetTextInsets then
        box:SetTextInsets(6, 6, 0, 0)
    end
    box:SetScript("OnMouseDown", function(self)
        self:SetFocus()
    end)
    box:SetScript("OnEnterPressed", function(self)
        self:SetText(F.SetBossAnnounceText(self:GetText()))
        self:ClearFocus()
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText(F.BossDB().announceText)
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self:SetText(F.SetBossAnnounceText(self:GetText()))
    end)
    ui.text = box
    ui.debuffsOn = MakeCheck(PANEL .. "Debuffs", r.debuffsOn, function()
        F.SetBossDebuffs(not F.BossDebuffsOn())
        RefreshPanel()
    end)
    for i, rect in ipairs(r.filters) do
        ui.filters[i] = MakeButton(PANEL .. "Filter" .. i, rect, function()
            F.SetBossDebuffFilter(rect.key)
            RefreshPanel()
        end)
    end
    ui.testDebuff = MakeButton(PANEL .. "TestDebuff", r.testDebuff, function()
        F.BossTestDebuffs()
    end)
    ui.emotes = MakeCheck(PANEL .. "Emotes", r.emotes, function()
        F.SetBossEmotes(not F.BossEmotesOn())
        RefreshPanel()
    end)
    ui.announceEmotes = MakeCheck(PANEL .. "AnnounceEmotes", r.announceEmotes, function()
        F.SetBossAnnounceEmotes(F.BossDB().announceEmotes ~= true)
        RefreshPanel()
    end)
    ui.testEmote = MakeButton(PANEL .. "TestEmote", r.testEmote, function()
        F.BossTestEmote()
    end)
    ui.showBoxesOoc = MakeCheck(PANEL .. "ShowBoxesOoc", r.showBoxesOoc, function()
        if F.SetFlashShowBoxesOoc and F.FlashShowBoxesOoc then
            F.SetFlashShowBoxesOoc(not F.FlashShowBoxesOoc())
        end
        RefreshPanel()
    end)
    local note = MakeText(r.note, GameFontDisableSmall)
    note:SetWordWrap(true)
    note:SetJustifyV("TOP")
    local slash = MakeText(r.slash, GameFontDisableSmall)
    slash:SetWordWrap(false)
    ui.status = MakeText(r.status, GameFontHighlightSmall)
    ui.status:SetWordWrap(true)
    ui.status:SetJustifyV("TOP")
    F.bossPanel = panel
    F.bossUI = ui
end

function F.OpenBossPanel()
    BuildPanel()
    RefreshPanel()
    if F.PlaceConfigSubWindow then
        local placed = F.PlaceConfigSubWindow(panel)
        if placed == "default" and not panel._frfUserMoved then
            panel:ClearAllPoints()
            panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
    end
    panel:Show()
    if F.RaiseOptionsWindow then
        F.RaiseOptionsWindow(panel)
    elseif panel.Raise then
        panel:Raise()
    end
end

function F.ToggleBossPanel()
    if panel and panel:IsShown() then
        panel:Hide()
        return
    end
    F.OpenBossPanel()
end
