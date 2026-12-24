-- ForeverRaidFrames 0.6.20 — Raid Debuff Focus: raid tabs, curated boss
-- debuffs, saved settings, and the options-window layout. Plain data only
-- (no frames, no events). The runtime is RaidDebuffFocus.lua.

local RD = {}
_G.ForeverRaidFrames_RaidDebuffData = RD

RD.SCALE_MIN, RD.SCALE_MAX, RD.SCALE_STEP = 0.5, 2.0, 0.1
RD.ROWS_MIN, RD.ROWS_MAX, RD.ROWS_DEFAULT = 1, 10, 5
RD.PAGE_SIZE = 16
RD.TICK = 0.25
RD.FILTER_HARMFUL = "HARMFUL"
RD.FILTER_RAID = "HARMFUL|RAID_IN_COMBAT"
RD.NOTE = "Forever 1.60.1 can mark spell names and ids secret in combat. "
    .. "When that happens this window falls back to Blizzard's HARMFUL|RAID_IN_COMBAT "
    .. "filter and shows those auras without comparing the secret values."

RD.RAIDS = {
    { key = "hyjal", label = "Hyjal Summit" },
    { key = "barrow", label = "Barrow Deeps" },
    { key = "mc", label = "Molten Core" },
    { key = "onyxia", label = "Onyxia" },
    { key = "bwl", label = "BWL" },
    { key = "zg", label = "ZG" },
    { key = "aq20", label = "AQ20" },
    { key = "aq40", label = "AQ40" },
    { key = "naxx", label = "Naxx" },
}

-- Curated boss debuffs. id is a Classic / Forever spell id when known.
-- Forever raids match mainly by name until a plain id is seen in game.
RD.DEBUFFS = {
    hyjal = {
        { key = "entangling", name = "Entangling Roots", boss = "Bandalar", dispel = "Magic" },
        { key = "heavenswrath", name = "Heaven's Wrath", boss = "Bandalar", dispel = "Boss" },
        { key = "mycosis", name = "Mycosis", boss = "Ancient of Decay", dispel = "Disease" },
        { key = "rottingbreath", name = "Rotting Breath", boss = "Ancient of Decay", dispel = "Boss" },
        { key = "sporescarred", name = "Spore-Scarred", boss = "Ancient of Decay", dispel = "Boss" },
        { key = "felkindling", name = "Fel Kindling", boss = "Time-Lost Battalion", dispel = "Magic" },
        { key = "curseofmountain", name = "Curse of the Mountain", boss = "Time-Lost Battalion", dispel = "Curse" },
        { key = "arcanebloom", name = "Arcane Bloom", boss = "Time-Lost Battalion", dispel = "Magic" },
        { key = "boilingscream", name = "Boiling Scream", boss = "Gharalis the Abyssal", dispel = "Boss" },
        { key = "reekingmiasma", name = "Reeking Miasma", boss = "Gharalis the Abyssal", dispel = "Boss" },
        { key = "torturedmind", name = "Tortured Mind", boss = "Kathris the Haunted", dispel = "Curse" },
        { key = "lunarmark", name = "Lunar Mark", boss = "Anara Chillwind", dispel = "Magic" },
        { key = "umbralmark", name = "Umbral Mark", boss = "Anara Chillwind", dispel = "Magic" },
        { key = "lunarfire", name = "Lunar Fire", boss = "Anara Chillwind", dispel = "Magic" },
        { key = "umbralfire", name = "Umbral Fire", boss = "Anara Chillwind", dispel = "Magic" },
        { key = "bloom", name = "Bloom", boss = "Elder Minderel", dispel = "Poison" },
        { key = "wither", name = "Wither", boss = "Elder Minderel", dispel = "Disease" },
        { key = "enfeeble", name = "Enfeeble", boss = "Elder Minderel", dispel = "Curse" },
        { key = "insectswarm", name = "Mass Insect Swarm", boss = "Council of Thorns", dispel = "Poison" },
        { key = "breathofdecay", name = "Breath of Decay", boss = "Nythus the Dreambound", dispel = "Boss" },
        { key = "dreadfulscreech", name = "Dreadful Screech", boss = "The Wild King", dispel = "Magic" },
        { key = "malignancy", name = "Malignancy", boss = "The Wild King", dispel = "Poison" },
        { key = "direlaceration", name = "Dire Laceration", boss = "The Wild King", dispel = "Boss" },
    },
    barrow = {
        { key = "bittercold", name = "Bitter Cold", boss = "Chillhowl", dispel = "Boss" },
        { key = "kindlingflame", name = "Kindling Flame", boss = "Elder Tangleclaw", dispel = "Boss" },
        { key = "ruinousblight", name = "Ruinous Blight", boss = "Khalith the Dreadspinner", dispel = "Poison" },
        { key = "fixate", name = "Fixate", boss = "Khalith the Dreadspinner", dispel = "Boss" },
        { key = "poweroverwhelming", name = "Power Overwhelming", boss = "Well of Sorrow", dispel = "Boss" },
        { key = "jaggedwounds", name = "Jagged Wounds", boss = "Amethrax", dispel = "Boss" },
        { key = "crushingwaters", name = "Crushing Waters", boss = "Del'lynar Songwood", dispel = "Boss" },
        { key = "primalattraction", name = "Primal Attraction", boss = "Ravus and Darlissa", dispel = "Magic" },
        { key = "shadowstrike", name = "Shadow Strike", boss = "Sonya Darkhallow", dispel = "Boss" },
        { key = "markofdoom", name = "Mark of Doom", boss = "Umbrinoth", dispel = "Curse" },
        { key = "markofchaos", name = "Mark of Chaos", boss = "Umbrinoth", dispel = "Magic" },
        { key = "infernalslash", name = "Infernal Slash", boss = "Umbrinoth", dispel = "Boss" },
    },
    mc = {
        { key = "lucifroncurse", name = "Lucifron's Curse", boss = "Lucifron", dispel = "Curse", id = 19703 },
        { key = "impendingdoom", name = "Impending Doom", boss = "Lucifron", dispel = "Magic", id = 19702 },
        { key = "panic", name = "Panic", boss = "Magmadar", dispel = "Boss", id = 19408 },
        { key = "gehennascurse", name = "Gehennas' Curse", boss = "Gehennas", dispel = "Curse", id = 19716 },
        { key = "magmashackles", name = "Magma Shackles", boss = "Garr", dispel = "Boss", id = 19496 },
        { key = "livingbomb", name = "Living Bomb", boss = "Baron Geddon", dispel = "Magic", id = 20475 },
        { key = "shazzrahcurse", name = "Shazzrah's Curse", boss = "Shazzrah", dispel = "Curse", id = 19713 },
        { key = "ignitemana", name = "Ignite Mana", boss = "Baron Geddon", dispel = "Magic", id = 19659 },
        { key = "magmasplash", name = "Magma Splash", boss = "Golemagg", dispel = "Boss", id = 13880 },
        { key = "elementalfire", name = "Elemental Fire", boss = "Ragnaros", dispel = "Boss", id = 20564 },
    },
    onyxia = {
        { key = "bellowingroar", name = "Bellowing Roar", boss = "Onyxia", dispel = "Boss", id = 18431 },
        { key = "fireball", name = "Fireball", boss = "Onyxia", dispel = "Magic", id = 18392 },
    },
    bwl = {
        { key = "burningadrenaline", name = "Burning Adrenaline", boss = "Vaelastrasz", dispel = "Boss", id = 18173 },
        { key = "flamebuffet", name = "Flame Buffet", boss = "Firemaw", dispel = "Boss", id = 23341 },
        { key = "shadowflame", name = "Shadow Flame", boss = "Nefarian", dispel = "Boss", id = 22539 },
        { key = "mortalstrike", name = "Mortal Strike", boss = "Broodlord Lashlayer", dispel = "Boss", id = 24573 },
        { key = "veilofshadow", name = "Veil of Shadow", boss = "Nefarian", dispel = "Boss", id = 22687 },
        { key = "shadowofebonroc", name = "Shadow of Ebonroc", boss = "Ebonroc", dispel = "Boss", id = 23340 },
        { key = "broodblue", name = "Brood Affliction: Blue", boss = "Chromaggus", dispel = "Magic", id = 23153 },
        { key = "broodblack", name = "Brood Affliction: Black", boss = "Chromaggus", dispel = "Curse", id = 23154 },
        { key = "broodred", name = "Brood Affliction: Red", boss = "Chromaggus", dispel = "Disease", id = 23155 },
        { key = "broodgreen", name = "Brood Affliction: Green", boss = "Chromaggus", dispel = "Poison", id = 23169 },
        { key = "broodbronze", name = "Brood Affliction: Bronze", boss = "Chromaggus", dispel = "Boss", id = 23170 },
        { key = "conflagration", name = "Conflagration", boss = "Razorgore", dispel = "Boss", id = 23023 },
    },
    zg = {
        { key = "corruptedblood", name = "Corrupted Blood", boss = "Hakkar", dispel = "Disease", id = 24328 },
        { key = "hex", name = "Hex", boss = "High Priestess Jeklik", dispel = "Curse", id = 17172 },
        { key = "delusions", name = "Delusions of Jin'do", boss = "Jin'do the Hexxer", dispel = "Magic", id = 24306 },
        { key = "holyfire", name = "Holy Fire", boss = "High Priest Venoxis", dispel = "Magic", id = 23860 },
        { key = "sonicburst", name = "Sonic Burst", boss = "High Priestess Jeklik", dispel = "Boss", id = 23918 },
        { key = "poisonbolt", name = "Poison Bolt Volley", boss = "Hakkar", dispel = "Poison", id = 24099 },
        { key = "psychicscream", name = "Psychic Scream", boss = "High Priestess Arlokk", dispel = "Boss", id = 22884 },
    },
    aq20 = {
        { key = "mortalwound", name = "Mortal Wound", boss = "Kurinnaxx", dispel = "Boss", id = 25646 },
        { key = "paralyze", name = "Paralyze", boss = "Ayamiss the Hunter", dispel = "Poison", id = 25725 },
        { key = "envelopingwinds", name = "Enveloping Winds", boss = "Ossirian", dispel = "Magic", id = 25189 },
        { key = "attackorder", name = "Attack Order", boss = "General Rajaxx", dispel = "Boss", id = 25471 },
        { key = "thunderclap", name = "Thunderclap", boss = "Kurinnaxx", dispel = "Boss", id = 26554 },
        { key = "dismember", name = "Dismember", boss = "Buru the Gorger", dispel = "Boss", id = 96 },
    },
    aq40 = {
        { key = "truefulfillment", name = "True Fulfillment", boss = "The Prophet Skeram", dispel = "Magic", id = 785 },
        { key = "acidspit", name = "Acid Spit", boss = "Princess Huhuran", dispel = "Boss", id = 26050 },
        { key = "noxiouspoison", name = "Noxious Poison", boss = "Princess Huhuran", dispel = "Poison", id = 26053 },
        { key = "wyvernsting", name = "Wyvern Sting", boss = "Princess Huhuran", dispel = "Poison", id = 26180 },
        { key = "fear", name = "Fear", boss = "Princess Yauj", dispel = "Magic", id = 26580 },
        { key = "digestiveacid", name = "Digestive Acid", boss = "C'Thun", dispel = "Boss", id = 26476 },
    },
    naxx = {
        { key = "webwrap", name = "Web Wrap", boss = "Maexxna", dispel = "Boss", id = 28622 },
        { key = "mutatinginjection", name = "Mutating Injection", boss = "Grobbulus", dispel = "Poison", id = 28169 },
        { key = "plaguebringer", name = "Curse of the Plaguebringer", boss = "Noth the Plaguebringer", dispel = "Curse", id = 29213 },
        { key = "decrepitfever", name = "Decrepit Fever", boss = "Heigan the Unclean", dispel = "Disease", id = 29998 },
        { key = "markofzeliek", name = "Mark of Zeliek", boss = "Four Horsemen", dispel = "Magic", id = 28835 },
        { key = "lifedrain", name = "Life Drain", boss = "Sapphiron", dispel = "Curse", id = 28542 },
        { key = "frostblast", name = "Frost Blast", boss = "Kel'Thuzad", dispel = "Magic", id = 27808 },
        { key = "chainsofkel", name = "Chains of Kel'Thuzad", boss = "Kel'Thuzad", dispel = "Boss", id = 28410 },
        { key = "detonatemana", name = "Detonate Mana", boss = "Kel'Thuzad", dispel = "Magic", id = 27819 },
        { key = "positivecharge", name = "Positive Charge", boss = "Thaddius", dispel = "Boss", id = 28062 },
        { key = "negativecharge", name = "Negative Charge", boss = "Thaddius", dispel = "Boss", id = 28085 },
        { key = "hatefulstrike", name = "Hateful Strike", boss = "Patchwerk", dispel = "Boss" },
    },
}

RD.DISPEL_COLORS = {
    Magic = { 0.20, 0.60, 1.00 },
    Curse = { 0.60, 0.00, 1.00 },
    Disease = { 0.60, 0.40, 0.00 },
    Poison = { 0.00, 0.60, 0.00 },
    Boss = { 0.90, 0.20, 0.16 },
    None = { 0.80, 0.00, 0.00 },
}

RD.FOCUS_BASE = { w = 300, title = 22, row = 28, pad = 6 }

function RD.IsRaid(key)
    if type(key) ~= "string" then
        return false
    end
    for i = 1, #RD.RAIDS do
        if RD.RAIDS[i].key == key then
            return true
        end
    end
    return false
end

function RD.RaidLabel(key)
    for i = 1, #RD.RAIDS do
        if RD.RAIDS[i].key == key then
            return RD.RAIDS[i].label
        end
    end
    return RD.RAIDS[1].label
end

function RD.ClampScale(v)
    if type(v) ~= "number" then
        return 1.0
    end
    if v < RD.SCALE_MIN then
        v = RD.SCALE_MIN
    elseif v > RD.SCALE_MAX then
        v = RD.SCALE_MAX
    end
    return math.floor(v * 10 + 0.5) / 10
end

function RD.ClampRows(v)
    if type(v) ~= "number" then
        return RD.ROWS_DEFAULT
    end
    v = math.floor(v + 0.5)
    if v < RD.ROWS_MIN then
        return RD.ROWS_MIN
    end
    if v > RD.ROWS_MAX then
        return RD.ROWS_MAX
    end
    return v
end

function RD.NormName(s)
    if type(s) ~= "string" then
        return nil
    end
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    if s == "" then
        return nil
    end
    return string.lower(s)
end

function RD.DebuffKey(entry)
    if type(entry) ~= "table" then
        return nil
    end
    if type(entry.key) == "string" and entry.key ~= "" then
        return entry.key
    end
    if type(entry.id) == "number" then
        return "id:" .. tostring(entry.id)
    end
    local n = RD.NormName(entry.name)
    if n then
        return "name:" .. n
    end
    return nil
end

function RD.Defaults()
    local checked = {}
    for i = 1, #RD.RAIDS do
        local raid = RD.RAIDS[i].key
        checked[raid] = {}
        local list = RD.DEBUFFS[raid] or {}
        for j = 1, #list do
            local k = RD.DebuffKey(list[j])
            if k then
                checked[raid][k] = true
            end
        end
    end
    return {
        enabled = false,
        scale = 1.0,
        maxRows = RD.ROWS_DEFAULT,
        raid = "hyjal",
        pos = nil,
        checked = checked,
        custom = {},
    }
end

local function CopyChecked(src, raid)
    local out = {}
    local list = RD.DEBUFFS[raid] or {}
    local saved = type(src) == "table" and src[raid] or nil
    for i = 1, #list do
        local k = RD.DebuffKey(list[i])
        if k then
            if type(saved) == "table" and saved[k] == false then
                out[k] = false
            else
                out[k] = true
            end
        end
    end
    if type(saved) == "table" then
        for k, v in pairs(saved) do
            if type(k) == "string" and out[k] == nil then
                out[k] = v ~= false
            end
        end
    end
    return out
end

local function CopyCustom(src, raid)
    local out = {}
    local saved = type(src) == "table" and src[raid] or nil
    if type(saved) ~= "table" then
        return out
    end
    for i = 1, #saved do
        local e = saved[i]
        if type(e) == "table" then
            local id = type(e.id) == "number" and e.id or nil
            local name = type(e.name) == "string" and e.name ~= "" and e.name or nil
            if id or name then
                out[#out + 1] = {
                    key = RD.DebuffKey({ id = id, name = name, key = e.key }),
                    id = id,
                    name = name or (id and ("Spell " .. tostring(id))) or "Custom",
                    boss = "Custom",
                    dispel = type(e.dispel) == "string" and e.dispel or "Boss",
                    custom = true,
                }
            end
        end
    end
    return out
end

function RD.NormalizeDB(t)
    local d = RD.Defaults()
    if type(t) ~= "table" then
        return d
    end
    local out = {
        enabled = t.enabled == true,
        scale = RD.ClampScale(t.scale),
        maxRows = RD.ClampRows(t.maxRows),
        raid = RD.IsRaid(t.raid) and t.raid or d.raid,
        pos = nil,
        checked = {},
        custom = {},
    }
    if type(t.pos) == "table" and type(t.pos.point) == "string" and type(t.pos.x) == "number" and type(t.pos.y) == "number" then
        out.pos = {
            point = t.pos.point,
            relPoint = type(t.pos.relPoint) == "string" and t.pos.relPoint or t.pos.point,
            x = t.pos.x,
            y = t.pos.y,
        }
    end
    for i = 1, #RD.RAIDS do
        local raid = RD.RAIDS[i].key
        out.custom[raid] = CopyCustom(t.custom, raid)
        out.checked[raid] = CopyChecked(t.checked, raid)
        local custom = out.custom[raid]
        for j = 1, #custom do
            local k = custom[j].key
            if k and out.checked[raid][k] == nil then
                out.checked[raid][k] = true
            end
        end
    end
    return out
end

function RD.RaidEntries(db, raid)
    raid = RD.IsRaid(raid) and raid or "hyjal"
    local list = {}
    local curated = RD.DEBUFFS[raid] or {}
    for i = 1, #curated do
        list[#list + 1] = curated[i]
    end
    local custom = db and db.custom and db.custom[raid] or {}
    for i = 1, #custom do
        list[#list + 1] = custom[i]
    end
    return list
end

function RD.IsChecked(db, raid, entry)
    local k = RD.DebuffKey(entry)
    if not k or type(db) ~= "table" or type(db.checked) ~= "table" then
        return true
    end
    local bag = db.checked[raid]
    if type(bag) ~= "table" then
        return true
    end
    return bag[k] ~= false
end

-- Match only plain spellId / name. Callers must not pass secret values.
function RD.MatchPlain(db, raid, spellId, name)
    local entries = RD.RaidEntries(db, raid)
    local wantName = RD.NormName(name)
    for i = 1, #entries do
        local e = entries[i]
        if RD.IsChecked(db, raid, e) then
            if type(spellId) == "number" and type(e.id) == "number" and spellId == e.id then
                return true, e
            end
            if wantName and RD.NormName(e.name) == wantName then
                return true, e
            end
        end
    end
    return false, nil
end

local function EntryMatches(entry, spellId, name, allowName)
    if type(spellId) == "number" and type(entry.id) == "number" and spellId == entry.id then
        return true
    end
    if allowName then
        local wantName = RD.NormName(name)
        if wantName and RD.NormName(entry.name) == wantName then
            return true
        end
    end
    return false
end

local function MatchRaidList(db, raid, spellId, name, allowName, customOnly)
    local entries = RD.RaidEntries(db, raid)
    for i = 1, #entries do
        local e = entries[i]
        if (not customOnly or e.custom == true) and RD.IsChecked(db, raid, e) then
            if EntryMatches(e, spellId, name, allowName) then
                return true, e
            end
        end
    end
    return false, nil
end

-- S3 / F2: inside a known raid, match that raid's ticked list by id or name,
-- plus custom entries. Outside a raid, built-in entries match by spell id
-- only so generic names such as Fear or Fireball do not fire. Custom
-- name-only entries still match by name outside known raid zones (N2).
function RD.MatchAnyChecked(db, spellId, name, zoneRaid)
    if RD.IsRaid(zoneRaid) then
        local ok, entry = MatchRaidList(db, zoneRaid, spellId, name, true, false)
        if ok then
            return true, entry
        end
        for i = 1, #RD.RAIDS do
            local raid = RD.RAIDS[i].key
            if raid ~= zoneRaid then
                ok, entry = MatchRaidList(db, raid, spellId, name, true, true)
                if ok then
                    return true, entry
                end
            end
        end
        return false, nil
    end
    for i = 1, #RD.RAIDS do
        local raid = RD.RAIDS[i].key
        local ok, entry = MatchRaidList(db, raid, spellId, name, false, false)
        if ok then
            return true, entry
        end
        ok, entry = MatchRaidList(db, raid, spellId, name, true, true)
        if ok then
            return true, entry
        end
    end
    return false, nil
end

RD.ZONE_RAID = {
    ["Hyjal Summit"] = "hyjal",
    ["The Barrow Deeps"] = "barrow",
    ["Barrow Deeps"] = "barrow",
    ["Molten Core"] = "mc",
    ["Onyxia's Lair"] = "onyxia",
    ["Blackwing Lair"] = "bwl",
    ["Zul'Gurub"] = "zg",
    ["Ruins of Ahn'Qiraj"] = "aq20",
    ["Ahn'Qiraj"] = "aq40",
    ["Temple of Ahn'Qiraj"] = "aq40",
    ["Ahn'Qiraj Temple"] = "aq40",
    ["Naxxramas"] = "naxx",
}

function RD.RaidFromZone(name)
    if type(name) ~= "string" then
        return nil
    end
    return RD.ZONE_RAID[name]
end

function RD.FocusSize(maxRows)
    maxRows = RD.ClampRows(maxRows)
    local b = RD.FOCUS_BASE
    return b.w, b.title + b.pad + maxRows * b.row + b.pad
end

function RD.FocusRowRect(i)
    local b = RD.FOCUS_BASE
    return {
        name = "focusRow-" .. i,
        x = b.pad,
        y = b.title + b.pad + (i - 1) * b.row,
        w = b.w - b.pad * 2,
        h = b.row - 2,
    }
end

-- Options window. 16 checklist slots (2 x 8) stay in place on every raid tab.
function RD.PanelRects()
    local w = 640
    local t = {}
    t.window = { name = "window", x = 0, y = 0, w = w, h = 0 }
    t.titleBar = { name = "titleBar", x = 0, y = 0, w = w, h = 28 }
    t.title = { name = "title", x = 12, y = 4, w = 360, h = 20, label = "Raid Debuff Focus" }
    t.close = { name = "close", x = w - 28, y = 2, w = 24, h = 24 }
    t.enable = { name = "enable", x = 16, y = 36, w = 300, h = 24, label = "Enable Raid Debuff Focus window" }
    t.showOoc = { name = "showOoc", x = 328, y = 36, w = 296, h = 24, label = "Show box out of combat" }
    t.tabs = {}
    local tabW, tabH, gap = 118, 24, 6
    for i = 1, #RD.RAIDS do
        local col = (i - 1) % 5
        local row = math.floor((i - 1) / 5)
        t.tabs[i] = {
            name = "tab-" .. RD.RAIDS[i].key,
            key = RD.RAIDS[i].key,
            x = 16 + col * (tabW + gap),
            y = 68 + row * (tabH + 4),
            w = tabW,
            h = tabH,
            label = RD.RAIDS[i].label,
        }
    end
    t.prev = { name = "prev", x = 16, y = 128, w = 28, h = 22, label = "<" }
    t.nextBtn = { name = "nextBtn", x = 48, y = 128, w = 28, h = 22, label = ">" }
    t.page = { name = "page", x = 82, y = 128, w = 160, h = 22, label = "Page 1" }
    t.rows = {}
    local rowH, rowPitch = 22, 24
    for i = 1, RD.PAGE_SIZE do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        t.rows[i] = {
            name = "debuff-" .. i,
            x = 16 + col * 312,
            y = 156 + row * rowPitch,
            w = 300,
            h = rowH,
        }
    end
    local afterList = 156 + 8 * rowPitch + 8
    t.customLabel = { name = "customLabel", x = 16, y = afterList, w = 280, h = 18, label = "Add custom spell ID or name" }
    t.customEdit = { name = "customEdit", x = 16, y = afterList + 20, w = 280, h = 24 }
    t.customAdd = { name = "customAdd", x = 304, y = afterList + 20, w = 140, h = 24, label = "+ Add to Raid" }
    local sizeY = afterList + 54
    t.scaleLabel = { name = "scaleLabel", x = 16, y = sizeY, w = 90, h = 22, label = "Window Size" }
    t.scaleMinus = { name = "scaleMinus", x = 110, y = sizeY, w = 28, h = 22, label = "-" }
    t.scaleValue = { name = "scaleValue", x = 142, y = sizeY, w = 48, h = 22, label = "100%" }
    t.scalePlus = { name = "scalePlus", x = 194, y = sizeY, w = 28, h = 22, label = "+" }
    t.rowsLabel = { name = "rowsLabel", x = 250, y = sizeY, w = 80, h = 22, label = "Max rows" }
    t.rowsMinus = { name = "rowsMinus", x = 334, y = sizeY, w = 28, h = 22, label = "-" }
    t.rowsValue = { name = "rowsValue", x = 366, y = sizeY, w = 36, h = 22, label = "5" }
    t.rowsPlus = { name = "rowsPlus", x = 406, y = sizeY, w = 28, h = 22, label = "+" }
    t.reset = { name = "reset", x = 450, y = sizeY, w = 174, h = 22, label = "Reset window place" }
    t.note = { name = "note", x = 16, y = sizeY + 32, w = w - 32, h = 52, label = RD.NOTE }
    t.window.h = sizeY + 32 + 52 + 12
    return t
end

function RD.PanelRectList()
    local t = RD.PanelRects()
    local list = {
        t.titleBar, t.title, t.close, t.enable, t.showOoc,
        t.prev, t.nextBtn, t.page, t.customLabel, t.customEdit, t.customAdd,
        t.scaleLabel, t.scaleMinus, t.scaleValue, t.scalePlus,
        t.rowsLabel, t.rowsMinus, t.rowsValue, t.rowsPlus, t.reset, t.note,
    }
    for i = 1, #t.tabs do
        list[#list + 1] = t.tabs[i]
    end
    for i = 1, #t.rows do
        list[#list + 1] = t.rows[i]
    end
    return list, t.window.w, t.window.h, t
end

local function RectOutside(a, w, h)
    return a.x < -0.5 or a.y < -0.5 or (a.x + a.w) > w + 0.5 or (a.y + a.h) > h + 0.5
end

local function RectsOverlap(a, b)
    return not (a.x + a.w <= b.x + 0.5 or b.x + b.w <= a.x + 0.5
        or a.y + a.h <= b.y + 0.5 or b.y + b.h <= a.y + 0.5)
end

-- Title text sits on the title bar on purpose.
local ON_TITLE = { title = true, close = true }

function RD.PanelIssues()
    local list, w, h = RD.PanelRectList()
    local issues = {}
    for i = 1, #list do
        local a = list[i]
        if RectOutside(a, w, h) then
            issues[#issues + 1] = "outside " .. tostring(a.name)
        end
        if type(a.label) == "string" and a.name ~= "note" and a.name ~= "title" then
            local budget = a.w - 8
            if a.name == "enable" or a.name == "showOoc" then
                budget = a.w - 28
            end
            if #a.label * 7 > budget + 0.5 then
                issues[#issues + 1] = "clip " .. tostring(a.name)
            end
        end
        for j = i + 1, #list do
            local b = list[j]
            local skip = (a.name == "titleBar" and ON_TITLE[b.name]) or (b.name == "titleBar" and ON_TITLE[a.name])
            if not skip and RectsOverlap(a, b) then
                issues[#issues + 1] = "overlap " .. tostring(a.name) .. " " .. tostring(b.name)
            end
        end
    end
    -- Every raid tab uses the same chrome; extra curated rows only change paging.
    for i = 1, #RD.RAIDS do
        local raid = RD.RAIDS[i].key
        if type(RD.DEBUFFS[raid]) ~= "table" or #RD.DEBUFFS[raid] < 1 then
            issues[#issues + 1] = "empty raid " .. raid
        end
    end
    return issues
end

function RD.FocusIssues(maxRows)
    maxRows = RD.ClampRows(maxRows or RD.ROWS_DEFAULT)
    local w, h = RD.FocusSize(maxRows)
    local issues = {}
    local title = { name = "focusTitle", x = 0, y = 0, w = w, h = RD.FOCUS_BASE.title }
    if RectOutside(title, w, h) then
        issues[#issues + 1] = "outside focusTitle"
    end
    local rows = {}
    for i = 1, maxRows do
        rows[i] = RD.FocusRowRect(i)
        if RectOutside(rows[i], w, h) then
            issues[#issues + 1] = "outside " .. rows[i].name
        end
        if RectsOverlap(title, rows[i]) then
            issues[#issues + 1] = "overlap focusTitle " .. rows[i].name
        end
        for j = 1, i - 1 do
            if RectsOverlap(rows[i], rows[j]) then
                issues[#issues + 1] = "overlap " .. rows[i].name .. " " .. rows[j].name
            end
        end
    end
    return issues
end

return RD
