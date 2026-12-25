-- ForeverRaidFrames 0.6.22 — optional Hide BG Honor bar.
-- Off by default. When off, this file never reads or writes Blizzard bar alpha.
-- Hide uses SetAlpha(0) only; restore uses the saved prior alpha (default 1).
-- Never Hide() / Show() those Edit Mode frames, so combat and Edit Mode stay clean.

local F = _G.ForeverRaidFrames or {}
_G.ForeverRaidFrames = F

local function Plain(value)
    if F.Plain then
        return F.Plain(value)
    end
    if value == nil then
        return nil, "nil"
    end
    return value, "ok"
end

-- Frames we set to alpha 0, mapped to the alpha they had before. Kept here,
-- never as a field on Blizzard's frame. Weak keys so we never pin a frame.
local savedAlpha = setmetatable({}, { __mode = "k" })
local hiddenCount = 0
local bgHonorWatch
local bgHonorHooked = false
local bgHonorEditHooked = false

function F.HideBgHonorBarOn()
    return F.db and F.db.hideBgHonorBar == true
end

local function InPvpInstance()
    if type(_G.IsInInstance) ~= "function" then
        return false
    end
    local ok, _, instanceType = pcall(_G.IsInInstance)
    if not ok then
        return false
    end
    local t, tag = Plain(instanceType)
    return tag == "ok" and (t == "pvp" or t == "arena")
end

local function EditModeActive()
    local em = _G.EditModeManagerFrame
    if not em or type(em.IsEditModeActive) ~= "function" then
        return false
    end
    local ok, active = pcall(em.IsEditModeActive, em)
    if not ok then
        return false
    end
    local p, tag = Plain(active)
    return tag == "ok" and p == true
end

local function SafeFrameName(frame)
    if type(frame) ~= "table" or type(frame.GetName) ~= "function" then
        return nil
    end
    local ok, name = pcall(frame.GetName, frame)
    if not ok then
        return nil
    end
    local p, tag = Plain(name)
    if tag == "ok" and type(p) == "string" and p ~= "" then
        return p
    end
    return nil
end

local function SafeFontText(fs)
    if type(fs) ~= "table" or type(fs.GetText) ~= "function" then
        return nil
    end
    local ok, text = pcall(fs.GetText, fs)
    if not ok then
        return nil
    end
    local p, tag = Plain(text)
    if tag == "ok" and type(p) == "string" and p ~= "" then
        return p
    end
    return nil
end

local function FrameOverlayText(frame)
    if type(frame) ~= "table" then
        return nil
    end
    local overlay = frame.OverlayFrame
    if type(overlay) == "table" then
        local text = SafeFontText(overlay.Text) or SafeFontText(overlay.text)
        if text then
            return text
        end
    end
    return SafeFontText(frame.Text) or SafeFontText(frame.text)
end

local function LooksHonorName(name)
    return type(name) == "string" and string.find(string.lower(name), "honor", 1, true) ~= nil
end

-- "Honor 0 / 5500", not a reputation such as "Honor Hold 3000 / 6000".
local function LooksHonorText(text)
    return type(text) == "string" and string.find(text, "^%s*Honor%s+%d") ~= nil
end

local function BarLooksHonor(bar)
    if not bar then
        return false
    end
    if bar == _G.HonorStatusBar then
        return true
    end
    if LooksHonorName(SafeFrameName(bar)) then
        return true
    end
    return LooksHonorText(FrameOverlayText(bar))
end

local function ContainerActiveBar(container)
    if type(container) ~= "table" then
        return nil
    end
    if type(container.bars) == "table" then
        local idx = container.shownBarIndex
        if type(idx) == "number" and container.bars[idx] then
            return container.bars[idx]
        end
        if _G.HonorStatusBar then
            for _, bar in pairs(container.bars) do
                if bar == _G.HonorStatusBar or BarLooksHonor(bar) then
                    if type(idx) ~= "number" or container.bars[idx] == bar then
                        return bar
                    end
                end
            end
        end
    end
    if container.HonorStatusBar then
        return container.HonorStatusBar
    end
    return nil
end

-- "honor", "other", or "unknown" when the client gives no child-bar info.
local function ContainerHonorState(container)
    if not container then
        return "unknown"
    end
    local bar = ContainerActiveBar(container)
    if bar then
        if BarLooksHonor(bar) then
            return "honor"
        end
        if SafeFrameName(bar) or FrameOverlayText(bar) then
            return "other"
        end
    end
    local text = FrameOverlayText(container)
    if text then
        if LooksHonorText(text) then
            return "honor"
        end
        return "other"
    end
    if LooksHonorName(SafeFrameName(container)) then
        return "honor"
    end
    return "unknown"
end

local function EachStatusContainer(fn)
    local seen = {}
    local function add(container)
        if container and not seen[container] then
            seen[container] = true
            fn(container)
        end
    end
    add(_G.MainStatusTrackingBarContainer)
    local mgr = _G.StatusTrackingBarManager
    if type(mgr) == "table" then
        add(mgr.MainStatusTrackingBarContainer)
        if type(mgr.barContainers) == "table" then
            for _, container in pairs(mgr.barContainers) do
                add(container)
            end
        end
    end
end

local function HideHonorFrame(frame)
    if not frame or type(frame.SetAlpha) ~= "function" then
        return
    end
    if savedAlpha[frame] == nil then
        local saved = 1
        if type(frame.GetAlpha) == "function" then
            local ok, alpha = pcall(frame.GetAlpha, frame)
            local p, tag = Plain(ok and alpha or nil)
            if ok and tag == "ok" and type(p) == "number" then
                saved = p
            end
        end
        savedAlpha[frame] = saved
        hiddenCount = hiddenCount + 1
    end
    pcall(frame.SetAlpha, frame, 0)
end

-- Restore every hidden frame, or only those not in keep.
local function RestoreHonorFrames(keep)
    if hiddenCount == 0 then
        return
    end
    for frame, alpha in pairs(savedAlpha) do
        if not (keep and keep[frame]) then
            if type(frame.SetAlpha) == "function" then
                if type(alpha) ~= "number" then
                    alpha = 1
                end
                pcall(frame.SetAlpha, frame, alpha)
            end
            savedAlpha[frame] = nil
            hiddenCount = hiddenCount - 1
        end
    end
end

local function HideHonorContainers()
    local want = {}
    local hidHonor = false
    EachStatusContainer(function(container)
        if ContainerHonorState(container) == "honor" then
            want[container] = true
            hidHonor = true
        end
    end)
    -- Forever 1.60.1 may expose MainStatusTrackingBarContainer with no child
    -- bar names. In a PvP instance, hide that Status Bar 1 container only when
    -- we could not tell that it is tracking something other than Honor.
    if not hidHonor then
        local main = _G.MainStatusTrackingBarContainer
        if main and ContainerHonorState(main) == "unknown" then
            want[main] = true
        end
    end
    -- A bar that stopped being Honor (Reputation, XP) comes back at once.
    RestoreHonorFrames(want)
    for frame in pairs(want) do
        HideHonorFrame(frame)
    end
end

function F.ApplyBgHonorBar()
    -- Default off: do not inspect or touch Blizzard status bars at all.
    if not F.HideBgHonorBarOn() then
        RestoreHonorFrames()
        return
    end
    if InPvpInstance() and not EditModeActive() then
        HideHonorContainers()
        return
    end
    RestoreHonorFrames()
end

local function HookBgHonorUpdates()
    if type(_G.hooksecurefunc) ~= "function" then
        return
    end
    local mgr = _G.StatusTrackingBarManager
    if not bgHonorHooked and type(mgr) == "table" and type(mgr.UpdateBarsShown) == "function" then
        _G.hooksecurefunc(mgr, "UpdateBarsShown", function()
            if not F.HideBgHonorBarOn() then
                return
            end
            F.ApplyBgHonorBar()
        end)
        bgHonorHooked = true
    end
    local em = _G.EditModeManagerFrame
    if not bgHonorEditHooked and type(em) == "table" then
        if type(em.EnterEditMode) == "function" then
            _G.hooksecurefunc(em, "EnterEditMode", function()
                RestoreHonorFrames()
            end)
        end
        if type(em.ExitEditMode) == "function" then
            _G.hooksecurefunc(em, "ExitEditMode", function()
                if F.HideBgHonorBarOn() then
                    F.ApplyBgHonorBar()
                end
            end)
        end
        if type(em.EnterEditMode) == "function" or type(em.ExitEditMode) == "function" then
            bgHonorEditHooked = true
        end
    end
end

function F.BgHonorStart()
    if not F.HideBgHonorBarOn() then
        if bgHonorWatch then
            bgHonorWatch:UnregisterAllEvents()
        end
        RestoreHonorFrames()
        return
    end
    HookBgHonorUpdates()
    if not bgHonorWatch and type(CreateFrame) == "function" then
        bgHonorWatch = CreateFrame("Frame", "ForeverRaidFramesBgHonorEvents")
        bgHonorWatch:SetScript("OnEvent", function()
            if F.HideBgHonorBarOn() then
                HookBgHonorUpdates()
                F.ApplyBgHonorBar()
            end
        end)
        F.bgHonorEventFrame = bgHonorWatch
    end
    if bgHonorWatch then
        bgHonorWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
        bgHonorWatch:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    end
    F.ApplyBgHonorBar()
end

function F.SetHideBgHonorBar(on)
    if not F.db then
        F.InitDB()
    end
    local nextOn = on and true or false
    if F.db.hideBgHonorBar == nextOn then
        if nextOn then
            F.BgHonorStart()
        end
        return
    end
    F.db.hideBgHonorBar = nextOn
    F.Save()
    F.Log("honorbar", nextOn and "on" or "off")
    F.BgHonorStart()
    if F.RefreshSettings then
        F.RefreshSettings()
    end
end
