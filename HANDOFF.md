# ForeverRaidFrames 0.8.3: handoff notes

Updated Jan 2, 2027. Times are 24-hour EST.

## Current state
- **Repo version on this branch:** ForeverRaidFrames 0.8.3. TOC `## Version: 0.8.3`, `## Interface: 16001`. Saved data version stays 9 (no migration). 0.8.1 adds `db.manaRemind` (potion/rune/groupCombat default on, threshold 80, icon size 56). 0.7.0 adds `db.optionsTab` (string, default `"home"`). 0.6.22 adds `db.hideBgHonorBar` (boolean, default false). 0.6.21 makes config windows opaque and places sub-windows beside `/frf`. 0.6.20 adds `db.raidDebuffs` (`enabled` default false, `scale` 1.0, `maxRows` 5, `raid`, `pos`, per-raid `checked` and `custom`). 0.6.19 adds `db.flash.showBoxesOoc` (default false), `db.flash.spellCd` / `db.flash.spellAvail`, and `db.flash.look.countdown`. 0.6.18 adds `db.flash.stayUntilUsed` (default true). 0.6.17 adds optional per-spell ready sounds in `db.flash.sounds` (missing or unknown keys are Off). 0.6.16 makes every alert frame movable by LeftButton drag at all times. 0.6.15 added the optional per-character table `db.range` (filled with defaults on first read); 0.6.14 added `db.flash.learned`.
- **0.8.3** (Prot HUD holder-error log bounds) is on branch `cursor/prot-hud-an1-nits-082-fc5e`, built on PR #22 head `a36c566` (0.8.2).
- **0.8.2** (Prot HUD holder-read nits) is on pull request #22. It is not installed.
- **0.8.1** (mana consumable reminders) was merged to main in pull request #21. Main `27c7041` is installed.
- **0.8.0** (Protection Paladin tank HUD) was merged to main in pull request #20. Main `27c7041` is installed.
- **0.7.2** (Honor bar hide after a battleground) was merged to main in pull request #19.
- **0.7.1** (Hide PvP Honor bar everywhere) was merged to main in pull request #18.
- **0.7.0** (tabbed options window) was merged to main in pull request #17.
- **0.6.22** (Hide BG Honor bar) was merged to main in pull request #16.
- **0.6.21** (opaque config windows) was merged to main in pull request #15.
- **0.6.20** (Raid Debuff Focus) was merged to main in pull request #14.

## 0.8.3 (Prot HUD holder-error log bounds)
- Claude's review of PR #22 at `a36c566` was Ready, 0 must-fix, 0 minor, 5 nits. This version applies N1 to N5.
- A string holder error is capped at 200 bytes before the throttle lookup and the log write. `CapHolderError` drops a trailing partial UTF-8 sequence and keeps a complete multi-byte character that ends exactly at byte 200.
- Holder-read errors write at most 16 log lines per minute, and still at most 8 per 10 second window, so a 2-minute storm of distinct errors leaves earlier non-holder log lines in place.
- When `F.logOn` is not true, `LogHolderError` returns before it builds a message, prunes the throttle table, or counts a write.
- Tests cover the 200-byte cap, UTF-8 cuts inside 2-byte, 3-byte, and 4-byte characters, complete characters that end exactly at byte 200, ASCII errors of 200 and 201 bytes, a seeded 500-case UTF-8 fuzz, the 2-minute storm, logging off, the next 10-second window writing again, and a table error using the fixed kind label.
- The no-error path and the CPU harness lines stay the same. No new globals, secure calls, or hooks.
- Saved data version stays 9. No new saved keys.
- Tests: `lua5.1 tests/prot_hud_080.lua`.
- Checks on this branch: `luac5.1 -p` on all 47 Lua files, 0 errors; kit `luacheck` 0 warnings / 0 errors in 26 addon files; `prot_hud_080` 609 checks, 0 failures; `mana_remind_081` 453 checks, 0 failures; full `tests/` suite 21 files, 0 failures. CPU harness lines match main `27c7041`.
- Addon file hashes are in `SHA256SUMS`.

## 0.8.2 (Prot HUD holder-read nits)
- Claude's A-n1 review of main `27c7041` was Ready, 0 must-fix, 0 minor, 3 nits. This version applies An1-n1, An1-n2, and An1-n3.
- `PlateHolderInfo` calls a file-level `ReadHolder(unit)` through `pcall(ReadHolder, unit)`. `ClearNameRead()` still runs on both outcomes. The batch flag is still set in one place. The tank key still comes from `UnitKey(unit)`.
- A Lua error in that holder read still returns no holder for the plate. `F.Log("prot", ...)` records the error message, at most once per 10 seconds per distinct message. Nothing is printed to chat.
- Review fixes on the same 0.8.2 branch: the pcall error is checked with `issecretvalue` before `Plain`, type, `tostring`, table lookup, concat, or logging. A secret error logs the fixed plain message `holder read failed (secret error)`. Table and userdata errors use a fixed kind label, so tostring addresses do not make every error unique. `holderErrAt` drops entries older than 10 seconds and stays at or under 16 keys. Holder-error log writes stay at or under 8 per 10 second window. Different messages still log independently.
- Comments at the `nameReadName` / `nameReadRealm` declaration and at `ReadUnitName` say those locals may hold secret values for one `PlateHolderInfo` call only, must never be compared, joined, saved, or read outside `Plain`, and are wiped by `ClearNameRead`.
- Tests: `lua5.1 tests/prot_hud_080.lua`. The 5346c66 cache regression checks stay. Checks cover the stable `ReadHolder` upvalue, a forced `PP.IsHealer` error, the throttled log, a fresh `raid1` name after that error, secret errors, two messages at once, cached names kept out of the log, and the bounded throttle table.
- Saved data version stays 9. No new saved keys.
- Checks on this branch: `luac5.1 -p` on all 47 Lua files, 0 errors; kit `luacheck` 0 warnings / 0 errors in 26 addon files; `prot_hud_080` 561 checks, 0 failures; `mana_remind_081` 453 checks, 0 failures. CPU harness lines match main `27c7041`.
- Addon file hashes are in `SHA256SUMS`.

## 0.8.1 (Mana consumable reminders)
- Two HUD icons: Major Mana Potion (13444) and Dark Rune (20520). Textures come from `C_Item.GetItemIconByID` / `GetItemIcon`. Same gold glow as the spell-ready flash.
- Show only when mana is at or below the threshold (default 80%), the item count is above 0, and that item is off cooldown. Default also requires combat in a party or raid. Secret mana, count, or cooldown values hide the icon.
- Events: player `UNIT_POWER_UPDATE` / `UNIT_POWER_FREQUENT`, `BAG_UPDATE_COOLDOWN`, `BAG_UPDATE_DELAYED`, `SPELL_UPDATE_COOLDOWN`, `PLAYER_REGEN_*`, `GROUP_ROSTER_UPDATE`. Updates are throttled; no idle OnUpdate.
- Each icon has its own saved place and size. Move HUD Boxes and Show alert boxes out of combat show the boxes. The icons are the addon's own UIParent frames, so they are anchored and sized even when first shown in combat. Reset position restores the defaults.
- Cooldowns tab card: potion reminder, Dark Rune reminder, only in combat in a party or raid, threshold slider, potion size, rune size, Move HUD Boxes, Reset position. The options window is 760 x 720 so the card fits under the paladin cooldown controls.
- Tests: `lua5.1 tests/mana_remind_081.lua`.

## 0.8.0 (Protection Paladin tank HUD)
- Tim asked for all 10 Prot ideas, then added idea 11: per-mob threat on enemy nameplates. Mockups: Prot HUD, Prot tab, nameplate threat.
- `ProtPlan.lua` is pure logic. `ProtHud.lua` owns the plain UIParent frames, party/raid/solo scans, nameplate markers, probe, and the Prot tab.
- Auto-show on a Paladin in Protection or with Righteous Fury up. Manual force toggle. Other classes register nothing.
- HUD pieces unlock with `/frf prot unlock`, drag out of combat, scale from the Prot tab, and queue move/scale until `PLAYER_REGEN_ENABLED`.
- Nameplate markers read `UnitDetailedThreatSituation` / `UnitThreatSituation` through pcall and `F.Plain`. Secret or empty readings hide the marker. No nameplate CVars.
- `/frf prot probe` prints the APIs that still need Tim's in-game check: Holy Shield charges and aura fields, threat in party and raid, weapon skill, Defense, targettarget plainness, and nameplate threat.
- Tests: `lua5.1 tests/prot_hud_080.lua`.
- Checks on this branch: `luac5.1 -p` on all Lua files, 0 errors; `luacheck` 0 warnings / 0 errors on `ProtHud.lua`, `ProtPlan.lua`, and `tests/prot_hud_080.lua` with no ignored globals; addon-wide luacheck 0 warnings with undefined WoW globals ignored; `prot_hud_080` 422 checks, 0 failures; full `tests/` suite 20 files, 0 failures. Claude PR #20 review M1-M6, N1-N14, and re-review R1-R6 are fixed on this branch. Picked tanks last for the current group only.
- Review fixes on the same 0.8.0 branch: `_G` API reads, chip font strings, dirty-flag ticks, player-only power events, no combat SetSize, queued lock, permanent-aura timers, equipped weapon skill, recycled nameplates, Paladin-only unlock, scale-safe places, AoE Consecration first, and mockup HUD pieces with real sliders.
- In-game check: Protection Paladin, `/frf prot probe` in a party and in a raid, Off-Tank mode with Seal of Fury, nameplate dots with enemy nameplates on, drag and scale out of combat, confirm a Mage sees no Prot frames.

## 0.7.2 (Honor bar hide after a battleground)
- Tim's in-game report: with `Hide PvP Honor bar` on, an empty segmented status bar appeared after leaving Darkspear Islands and returning to Stormwind. Chat showed the battleground group ending. The frame had no fill and no text.
- Cause: in the battleground, `C_PvP.IsActiveBattlefield()` makes Forever show Honor. The addon holds that container at alpha 0. On leaving, Honor is no longer wanted, so `SetShownBar(None)` runs. Forever 1.60.1 `StatusTrackingBarContainerMixin:SetShownBar` treats `GetAlpha() <= 0` as not visible, so it applies the pending None bar immediately and skips the fade-out whose `OnFinished` would call `UpdateShownState` and hide the container. The container stays shown with no child bar. 0.7.1 then saw the container was no longer Honor and restored alpha 1, which drew the empty frame. The same restore happens if `IsActiveBattlefield` turns false before or after `PLAYER_ENTERING_WORLD` / `ZONE_CHANGED_NEW_AREA`.
- Level 60 with no XP bar: Status Bar 1 is the Honor container in the battleground, and that same container is the empty frame afterward when no XP, reputation, or Honor bar remains. WoW Forever loads `Camelot/StatusTrackingBarConstants.lua`, where Honor has priority 3 and XP has priority 0, and the higher priority goes to Status Bar 1. With an XP bar, Honor sits on Status Bar 1 and XP sits on Status Bar 2 in the battleground. After leaving, XP moves to Status Bar 1. Mainline priorities are the reverse: XP on Status Bar 1, Honor on Status Bar 2, and Status Bar 2 is the empty frame after leaving if XP stays on Status Bar 1.
- When the option is on and Edit Mode is not active, `ApplyBgHonorBar` keeps a shown container with `shownBarIndex` None (`BarsEnum.None`, fallback -1) at alpha 0. Turning the option on also hides a leftover empty frame that is already at alpha 1. Turning the option off restores a wanted Honor, XP, or reputation bar and leaves an empty shown container at alpha 0.
- Switching that container to XP or reputation still restores the saved alpha. Edit Mode still restores containers so they can be moved. Leaving Edit Mode hides Honor and any empty shown container again.
- Hypothesis B stays covered: fade `OnFinished` re-applies the hide, and a one-shot `C_Timer.After(0)` re-applies it if the client writes `setToFinalAlpha` after those scripts. The attached repro model fails login on 0.7.1 only when final alpha is applied after `OnFinished`. The player's usual success with the option, and this empty-frame report, match hypothesis A rather than a constant after-scripts client order.
- With the option off, the addon still does not read or write the status bars. Hide still uses `SetAlpha(0)` only. No `Hide()` / `Show()` on Blizzard frames, no fields written on them, no replaced Blizzard functions, no permanent `OnUpdate` or repeating timer. Secret-value reads still go through `F.Plain`.
- Tests: `lua5.1 tests/hide_bg_honor_bar_072.lua`. `tests/hide_bg_honor_bar_0622.lua` stays the 0.7.1 hide-everywhere suite.
- Claude PR #19: N1 schedules the fade defer timer only while the option is on; N2 wraps `C_Timer.After` in `pcall` and clears the pending flag if that call fails; N3 notes that an empty container stays at alpha 0 while the option is off; N4 restores the Core.lua hide-everywhere comments to `0.6.22 / 0.7.1`; N5 moves the empty-frame sentence onto the level 60 note. L1 is accepted: the addon does not call `UpdateShownState`.
- Checks on this branch: `luac5.1 -p` on the changed Lua files, 0 errors; `luacheck` 0 warnings / 0 errors on `HonorBar.lua`, `Core.lua`, and `tests/hide_bg_honor_bar_072.lua` (Lua 5.1, WoW globals, `string.trim` declared); `hide_bg_honor_bar_072` 116 checks, 0 failures; `hide_bg_honor_bar_0622` 112 checks, 0 failures; `ui_efficiency_0700` 192 checks, 0 failures. The 072 suite on 0.7.1 fails 15 checks.
- In-game check: level 60, option on, not watching Honor as XP, enter a battleground, leave to Stormwind, confirm no empty bar. Repeat with an XP bar, with a watched reputation, with a second battleground, with `/reload` inside and after, and with the minimap menu toggling the option off and on after leaving.

## 0.7.1 (Hide PvP Honor bar everywhere)
- Tim's in-game report on Forever 1.60.1: with `Hide PvP Honor bar` on, the empty 20-segment Honor bar still showed in Stormwind. 0.7.0 hid Status Bar 1 only when `IsInInstance()` was `"pvp"` or `"arena"`. Forever can also show Honor in cities when Honor is watched as experience.
- When the toggle is on and Edit Mode is not active, `ApplyBgHonorBar` hides the Honor bar everywhere. Toggle off or Edit Mode still restores the saved alpha.
- Honor is identified first by `container.shownBarIndex == 2` or the shown bar's `barIndex == 2` (`StatusTrackingBarInfo.BarsEnum.Honor`, fallback 2). Name and OverlayFrame text remain fallbacks, because child Honor bars are unnamed `HonorStatusBarTemplate` frames and overlay text is filled only on hover or animation.
- The unidentified `MainStatusTrackingBarContainer` fallback still runs only in a PvP instance. Outside battlegrounds and arenas, an XP or reputation bar on Status Bar 1 is left visible. Switching a container from Honor to XP or reputation restores alpha at once.
- Hide still uses `SetAlpha(0)` and a local weak-keyed saved-alpha table. The addon never calls `Hide()` or `Show()` on Blizzard frames and never writes fields on them.
- `container.FadeInAnimation` is hooked with `HookScript("OnFinished")`, guarded by a local weak-keyed set, so a Blizzard fade-in cannot leave the Honor bar visible while the toggle is on. The OnFinished hook calls `ApplyBgHonorBar()`. If the first hide happens while FadeInAnimation is playing or `GetAlpha()` is 0, saved alpha is 1.
- Tooltip and `/frf honorbar` help say the bar is hidden everywhere.
- Tests: `lua5.1 tests/hide_bg_honor_bar_0622.lua`.
- Claude PR #18: S1 saves alpha 1 when the first hide happens during FadeInAnimation or `GetAlpha()` is 0; N1 makes FadeIn `OnFinished` call `ApplyBgHonorBar()`; N2 reads `StatusTrackingBarInfo.BarsEnum.Honor`.
- Checks on this branch: `luac5.1 -p` on all Lua files, 0 errors; `luacheck` 0 warnings / 0 errors on 23 addon files and `tests/hide_bg_honor_bar_0622.lua` (Lua 5.1, WoW globals, `string.trim` declared); `hide_bg_honor_bar_0622` 112 checks, 0 failures; full `tests/` suite 18 files, 0 failures.

## 0.7.0 (tabbed options window)
- `/frf` is one opaque 760 x 620 window with tabs Home, Cooldowns, Boss, Debuffs, Range, Raid Frames. `L.SETTINGS_H_MAX` is 620. Each tab is built on first view. Old standalone Flash/Boss/Debuffs/Range config panels are not created.
- Home owns the HUD on/off switches, Hide PvP Honor bar, the single `Show alert boxes out of combat` checkbox, Move HUD boxes, Test alerts, Reset alert look, and Slash commands.
- Cooldowns tab uses the full 736 px content width. `L.FlashPanelIssues` checks against 556 px. Switching away from Cooldowns cancels preview and prints a chat notice.
- Boss and Debuffs EditBoxes use `SetAutoFocus(false)` and `ClearFocus()` on tab hide and window close.
- Minimap right-click menu has 8 rows, including Raid / Pins buttons (`/frf pinned buttons`). Left-click still shows or hides frames.
- Move HUD boxes hides the options window, shows only tools that are on, saves each drag at once, refuses preview/combat, and ends on `PLAYER_REGEN_DISABLED`. `/frf move` starts or stops it. The Range indicator shows a drag placeholder during move even with no target.
- Slash shims keep `F.ToggleFlashPanel`, `F.OpenFlashPanel`, `F.ToggleBossPanel`, `F.ToggleRaidDebuffPanel`, `F.ToggleRangePanel`, `F.ToggleSlashWindow`, and `F.ToggleSettings`. A tab opener closes only when that same tab is already open.
- C1: in a raid the player is scanned only as `raidN`. C2: `UNIT_AURA` marks dirty only for player/raid/party or a secret token. C3: OOC placeholder with Raid Debuff Focus off registers only combat-state events. C4: unit list is cached until roster update. C5: range marks clear once when turned off. C9: `/frf off` message updated.
- HonorBar.lua still keeps saved alpha in a local weak-keyed table.
- Tests: `lua5.1 tests/ui_efficiency_0700.lua`.
- Checks on this branch: `luac5.1 -p` on all Lua files, 0 errors; `luacheck` 0 warnings / 0 errors in 23 addon files; `ui_efficiency_0700` 192 checks, 0 failures; full `tests/` suite 18 files, 0 failures.

## 0.6.22 (Hide BG Honor bar)
- WoW Forever 1.60.1 can pop Status Bar 1 inside battlegrounds and arenas showing `Honor 0 / 5500`, and Edit Mode has no Hide option for that bar.
- Optional `db.hideBgHonorBar` defaults false. `/frf` has a `Hide PvP Honor bar` checkbox. `/frf honorbar` toggles, and `/frf honorbar on|off` sets it.
- Runtime lives in `HonorBar.lua`. When the setting is off, the addon does not hook actions onto Blizzard status bars and does not read or write their alpha.
- When the setting is on, a PvP instance is `IsInInstance()` with `instanceType == "pvp"` or `"arena"`. The Honor container is found from `MainStatusTrackingBarContainer`, `StatusTrackingBarManager.barContainers`, `HonorStatusBar`, `shownBarIndex` / `bars`, frame name, or OverlayFrame text matching `^%s*Honor%s+%d`. A Reputation bar on Status Bar 1, including `Honor Hold`, is left alone. Empty bar text counts as unset. If the client exposes Status Bar 1 with no child-bar info, `MainStatusTrackingBarContainer` is hidden only while in a PvP instance.
- Hide uses `SetAlpha(0)`. Restore uses the saved prior alpha (default 1) from a local weak-keyed table; the addon writes no fields on Blizzard frames. Each pass restores any previously hidden frame that is no longer Honor. The addon never calls `Hide()` or `Show()` on those Edit Mode frames, including in combat.
- Edit Mode (`EditModeManagerFrame:IsEditModeActive()`) restores the bar so Status Bar 1 can still be seen and moved.
- Re-apply on `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA`, and `hooksecurefunc(StatusTrackingBarManager, "UpdateBarsShown")`. The hook is installed once when the setting is turned on, and is a no-op while the setting is off. Leaving the PvP instance, opening Edit Mode, switching Status Bar 1 off Honor, or turning the setting off restores the bar at once.
- Tests: `lua5.1 tests/hide_bg_honor_bar_0622.lua`.
- Claude PR #16 R2: S1 restores a bar that stops showing Honor inside the PvP instance; S2 keeps saved alpha in a local weak-keyed table; N1 tightens the Honor text match; N2 treats empty text as unset; N4 guards table reads in the UpdateBarsShown hook; N5 also covers arenas; N6 adds the matching regression tests.
- Checks on this branch after R2: `luac5.1 -p` on changed `.lua` files, 0 errors; `hide_bg_honor_bar_0622` 68 checks, 0 failures; `opaque_options_0621` 80; full `tests/` suite 17 files, 0 failures.

## 0.6.21 (opaque config windows)
- Tim's 0.6.20 in-game report: "The windows are transparent can we clean this up". `/frf` and `/frf flash` were semi-transparent and opened on top of each other, so both windows and the game world showed through.
- Config windows, sub-windows, and dropdown menus now use background `0.07, 0.08, 0.11, 1.0`, a slate border, and a header divider. Shared helpers live in `Core.lua`: `F.PaintOptionsChrome`, `F.ArmOptionsWindow`, `F.PlaceConfigSubWindow`, `F.RaiseOptionsWindow`.
- Live HUD frames keep the user's opacity: raid frames, On CD, Available, Boss & Dungeon Callouts, Raid Debuff Focus, and OOC preview boxes.
- Every config window calls `SetToplevel(true)`. Opening a sub-window while `/frf` is open places it beside `/frf` when the combined width fits. If `/frf` has not been dragged and there is no room beside it, `/frf` slides left so the pair sits side by side. A truly narrow screen, or a dragged `/frf`, stacks the sub-window on `/frf` with a `+28, -28` offset and a higher frame level. Closing the last sub-window restores an undragged `/frf` to center. Dropdown menus use `FULLSCREEN_DIALOG`.
- `/frf flash` spell rows have alternating shading and a column divider. Shade height matches the 34 px row pitch, and both columns share the same visual row stripe. Layout lint stays clean; height stays under 820.
- Claude PR #15 R2: S1 slides `/frf` at 1365 x 768; S2 reads `RaidDebuffZoneKey` once per scan; N1 fixes shade overlap and column alignment; N2 lets custom name-only debuffs match outside raid zones; N3 offsets the stack fallback from `/frf`; N4 covers the unit menu and the narrow-screen stack; N5 clarifies the luac file count.
- Tests: `lua5.1 tests/opaque_options_0621.lua`.
- Checks on this branch after R2: `luac5.1 -p` 22 addon files + 16 test files, 0 errors; `luacheck` 0 warnings / 0 errors in 22 addon files; `opaque_options_0621` 80 checks, 0 failures; `raid_debuff_focus_0620` 205; `cd_ooc_boxes_0619` 845; full `tests/` suite 16 files, 0 failures (`audit_0610` 22983, `cd_sound_0617` 1120, `cd_stay_ready_0618` 299, `alerts_movable_0616` 253, `range_0615` 182, `boss_emote_0611` 168, `boss_untargeted_0615` 149, `cd_fix_0614` 82, `cd_talents_0614` 82, `cd_independent_0612` 64, `cd_preview_0613` 54, `cd_countdown_0613` 50, `cd_live_0614` 44).

## 0.6.20 (Raid Debuff Focus)
- `RaidDebuffData.lua` holds raid tabs, curated boss debuffs, saved-setting normalize, and layout lint (`RD.PanelIssues`, `RD.FocusIssues`).
- `RaidDebuffFocus.lua` is the runtime: floating window, `/frf debuffs` panel, UNIT_AURA / 0.25 s scan, OOC placeholder, and secret-value fallback.
- Default `enabled` is false. `showBoxesOoc` is shared with `/frf flash` and `/frf boss`.
- Scan units: `player` plus `raid1..raid40` or `party1..party4`. Plain `spellId` / `name` match the checked list by id or case-insensitive name. Secret identity never compares; the unit is re-read with `HARMFUL|RAID_IN_COMBAT` and shown through `SetText` / `SetTexture`.
- Options: enable, Show box out of combat, 9 raid tabs, checklist pages of 16, custom add/remove, Window Size, Max rows, Reset window place, Forever 1.60.1 secret-value note.
- Tests: `lua5.1 tests/raid_debuff_focus_0620.lua`.
- Claude PR #14: M1 hides unused checklist checkboxes and `x` buttons; S1 catalog cleanup; S2 2 px row border; S3 match checked debuffs across raids and auto-select the current raid; SG1 scan only when dirty.
- Claude PR #14 follow-ups: F1 Life Drain 28542; F2 name match only inside the current raid zone, spell ID only outside; F3 dirty scans at most once per `RD.TICK`; N1 `Ahn'Qiraj Temple` plus zone-text fallback.
- **0.6.18** (ready flash stays until used) is on branch `cursor/cd-stay-until-used-975f`, built on `main` 0.6.17.
- **0.6.17** (optional cooldown ready sounds) was merged to main in pull request #11.
- **0.6.16** (alerts movable at all times) was merged to main in pull request #10.

## 0.6.19 (out of combat boxes, On CD look, and spell picks)
- `db.flash.showBoxesOoc` defaults false. The same checkbox is in `/frf flash` and `/frf boss`.
- Out of combat, with the box on and preview closed, labeled placeholders show for On CD, Available, and Boss & Dungeon Callouts. Debuffs on me adds the debuff strip. Drag saves `SaveLiveAlertPlace`, `SaveCountdownPlace`, and boss `SavePos`.
- `PLAYER_REGEN_DISABLED` hides the placeholders. `PLAYER_REGEN_ENABLED` restores them if the checkbox is still on.
- `db.flash.look.countdown` holds On CD scale and alpha, default 1.0 / 1.0. Missing look migrates cleanly.
- Each spell has `F.FlashSpellCdOn` / `F.SetFlashSpellCd` and `F.FlashSpellAvailOn` / `F.SetFlashSpellAvail`. A legacy `fdb.spells[key]` boolean fills both picks when the new tables have no entry. `F.FlashSpellOn` is true if either pick is on.
- Tests: `lua5.1 tests/cd_ooc_boxes_0619.lua`.

## 0.6.18 (ready flash stays until used)
- User request: "This is the count down we made the graphic bigger when it's ready .. can we make it so it stays up until it's used?"
- `db.flash.stayUntilUsed` defaults true in `InitDB` / `NormalizeFlashStay`. A saved false survives `/reload`.
- When `stayUntilUsed` is false, the ready flash keeps the 1.2 s fade, including the S2 pause while dragging.
- In combat, a cooldown-to-ready transition with alerts active adds the spell to `F.readyPending` (ordered by when each spell became ready, most recent last) and shows `F.ShowFlash` at full look alpha with no fade OnUpdate. The ready sound plays once on that transition.
- The spell leaves `readyPending` when `ScanCooldowns` sees it return to cooldown, on player `UNIT_SPELLCAST_SUCCEEDED` matching the resolved id or name, or when the spell is turned off. The most recent remaining pending spell is then shown without replaying its sound. An empty queue hides the flash.
- Combat end, leaving the group, alerts off, preview, and login/reload clear the queue and hide the live stay flash. Already-ready spells are not shown on login, reload, or combat start.
- The Cooldowns Test button still runs the 1.2 s fade out of combat. The staying flash remains movable with LeftButton and saves its place on drag stop.
- `/frf flash` has a `Stay until used` checkbox in both 1-column and 2-column layouts.
- Claude PR #12: S1 restores a waiting ready flash after an in-combat Test fade; S2 insets the flash hit rect to the 56 px icon (`SetHitRectInsets(82, 82, 0, 40)`); S3 puts 2 px back between Look rows, between the Preview / Save / Reset rows, and above the help text. 13 spells stay at 664 px.
- Tests: `lua5.1 tests/cd_stay_ready_0618.lua`.

## 0.6.17 (optional cooldown ready sounds)
- User request: "can we also add sounds that go off when certain spells are ready".
- Each tracked paladin cooldown can play one curated sound when it finishes cooldown and the ready flash fires. Default is `"none"` / Off.
- Saved as `db.flash.sounds[spellKey]`. `F.NormalizeFlashSounds` drops unknown keys once on `F.InitDB`. `"none"` is stored as a missing key.
- Sound list (`F.FLASH_SOUNDS`): Off; Ready Check (`SOUNDKIT.READY_CHECK` / 8960); Raid Warning (`SOUNDKIT.RAID_WARNING` / 8959); Alarm Clock (`SOUNDKIT.ALARM_CLOCK_WARNING_3` / 12889); Map Ping (`SOUNDKIT.MAP_PING` / 3175); Level Up (`SOUNDKIT.LEVELUP` / 888); Bell / Auction (`SOUNDKIT.AUCTION_WINDOW_OPEN` / 5274); Tell / Whisper (`SOUNDKIT.TELL_MESSAGE` / 3081).
- Playback: `pcall(PlaySound, kit, "Master")`. Per-spell gap `F.FLASH_SOUND_GAP` = 1.75 s. Preview / Play / cycle skip the gap. Live ready sounds stay quiet while `F.alertPreview` is open.
- No sound on silent scans (login, reload, combat start) or GCD-only reads.
- Cooldowns panel: each spell row has `Sound: …` (cycles and previews) and Play. Help box stays 36 px. Layout stays under 700 px for 0-16 spell rows.
- Tests: `lua5.1 tests/cd_sound_0617.lua`.
- Claude PR #11 R1: Alarm Clock fallback 12889 (S1); help box 36 px (S2); normalize sounds once in InitDB (N1); PlayKit returns the pcall result (N2); no live ready sound during preview (N3); per-row button labeled Play (N6). Range indicator also calls `SetDontSavePosition(true)` (PR #10 R2 N1).

## 0.6.16 (alerts movable at all times)
- User request: make the floating cooldown alert icons and all other frame alerts movable at all times.
- Every shown alert is a plain frame on UIParent: `SetMovable(true)`, `SetClampedToScreen(true)`, `EnableMouse(true)`, `RegisterForDrag("LeftButton")`, `OnDragStart` / `OnDragStop` with `StartMoving` / `StopMovingOrSizing`. The place is saved on drag stop.
- Frames: `ForeverRaidFramesCooldownFlash`, `ForeverRaidFramesCdCounts` and `ForeverRaidFramesCdCount1`..N, `ForeverRaidFramesProcAlert`, boss `ForeverRaidFramesBossBanner` / `Compact` / `EdgeBar` slots 1-3, `ForeverRaidFramesBossDebuffs`, `ForeverRaidFramesRangeIndicator`.
- Each of those frames tracks `isDragging`. Apply / place ticks skip re-anchoring while dragging.
- Reset look, `/frf alerts reset`, boss Reset, and `/frf range reset` still restore places.
- Boss Resize (`/frf boss unlock`) still shows corner grips. Drag no longer needs Unlock. The range indicator is always movable.
- Tests: `lua5.1 tests/alerts_movable_0616.lua`.
- Hide while dragging: if an alert hides mid-drag, `F.FinishAlertDrag` calls `StopMovingOrSizing()`, saves the place, and clears `isDragging`.
- Countdown icons: the holder records `dragSource`. Hiding a different icon does not stop a drag started by another still-shown icon. Hiding the drag source or the holder finishes the drag.
- Claude PR #10 review: preview Reset look clears `countdownPos` (M1); live Reset look re-places a showing countdown row (N4); flash fade pauses while dragging (S2); flash/proc are armed once (N1); drag stop saves once (N2); `SetDontSavePosition(true)` on armed alerts (N3).

## Earlier 0.6.14 / 0.6.15 notes
- **0.6.15** (8-yard range checks) is on local branch `cursor/frf-0.6.15-range`, built on 0.6.14 (`e1165ff`, the same tree as PR #7 head `9dfb09f`). It is pushed to GitHub as pull request #8 (branch `cursor/frf-0.6.15-range`, stacked on PR #7). Claude's R1 review (Drive `WoW › Claude/REVIEW_FRF_0.6.15_PR8_R1_FROM_CLAUDE.md`, reviewed commit `f3e8a80`) is fixed in the R1 fix commit. It is not installed. See the 0.6.15 section below.
- **Untargeted boss alerts** (Tim, Dec 13, 2026 22:10 EST) are a second local commit on the same branch (version stays 0.6.15). See "Untargeted boss alerts" under the 0.6.15 section. It is pushed to PR #8 as its second commit (GitHub `333c0ef`, local `14f67b3`, same tree). Claude's R1 reviewed only the first commit, so this commit is not reviewed by Claude yet. Not installed.
- **main (7911b9c) is 0.6.13**, the version installed on Tim's Mac (Dec 13, 2026 16:31:04 EST).
- **0.6.14** is a bug fix for the cooldown countdown. It is on branch `cursor/frf-0.6.14-cooldown-fix`, pull request #7. Claude's R1 review asked for one must-fix (M1), fixed in the R1 fix commit. Claude's R2 review (two must-fix, four suggestions, four nits) is fixed in the R2 commit (see the R2 section). Claude's R3 review (one must-fix, two suggestions, three nits) is fixed in the R3 commit (see the R3 section). Claude's R4 review (one must-fix, one nit) is fixed in the R4 commit (see the R4 section). Claude's R5 review cleared the code (no must-fix) and listed two suggestions and one nit, fixed in the R5 commit (see the R5 section). It is not installed.
- 0.6.11, 0.6.12 and 0.6.13 were merged to main through pull requests #4, #5 and #6 (Dec 13, 2026, 16:49 to 16:50 EST).
- 0.6.15 (8-yard range checks and untargeted boss alerts) was merged to main in pull request #8.

## What the addon does
Compact raid and party frames for WoW Forever 1.60.1 (Interface 16001). `/frf` opens a 6-tab options window. One square per member with a short name, thin health bar, health percent (or deficit) and debuff icons bordered by dispel type. Left-click targets. Paladin click-to-cast spell buttons under each square, Cleanse-only mode, per-player button choice, spell strip on/off. Split groups, cooldown flash and proc alerts, minimap button, on/off switch. Right-click menu on each square: Pin to own frame, Set focus, spell buttons for this player, Pinned frames (up to 10). Since 0.5.0: Ret rotation helper and Pinned only (both off by default), and secure in-combat toggles. Since 0.6.0: boss cast flash, stacked casts, Trash casts toggle, raid announce and Debuffs on me (all off by default). Since 0.6.4: a minimap left-click shows or hides the frames in combat. Since 0.6.6: the floating Raid / Pins buttons are hidden by default. Since 0.6.11: boss emotes and boss whispers (off by default) flash warnings that are not spell casts. Since 0.6.12: cooldown flashes and proc alerts keep running when the raid frames are hidden. Since 0.6.15: 8-yard range checks for bosses (target, boss1-boss5) and players, with optional raid frame marks and the /frf range readings (all off by default). Since 0.6.16: every alert frame can be dragged at any time. Since 0.6.17: each cooldown spell can play an optional ready sound (Off by default). Since 0.6.18: the ready flash stays up until the spell is used (Stay until used, default On). Since 0.6.19: Show boxes out of combat, independent On CD size and opacity, and separate On CD / Avail spell picks. Since 0.6.20: optional Raid Debuff Focus window. Since 0.6.21: config windows are opaque and sub-windows open beside `/frf`. Slash commands `/frf` and `/raidframes`; `/frf help` lists them. Settings are saved per character (`## SavedVariablesPerCharacter: ForeverRaidFramesDB`).

## File layout (26 files)
Load order is in `ForeverRaidFrames/ForeverRaidFrames.toc`: LayoutPlan, RetPlan, BossPlan, RaidDebuffData, Core, Frames, SpellBar, MemberPick, Pins, UnitMenu, PinsPanel, CooldownFlash, ProcAlert, AlertLook, RetBar, SecureToggle, BossAlert, RaidDebuffFocus, Range, Settings, MinimapButton, IconMenu (all .lua), plus Bindings.xml. Also `README.md` (user-facing notes per version) and `Textures/RaidGroup.tga` (minimap icon).
- RetBar.lua, RetPlan.lua: Ret rotation helper.
- BossAlert.lua, BossPlan.lua: boss cast flash (boss1-boss5, target, focus and, since 0.6.15, boss-like enemy nameplates), stacked casts, boss emotes and whispers, Debuffs on me.
- Range.lua (0.6.15): boss 8-yard indicator, player 8-yard count and marks, /frf range readings, the Range checks window.
- SecureToggle.lua: secure in-combat show/hide (Raid / Pins buttons, key bindings, minimap click).
- Bindings.xml: the two key bindings under Key Bindings > Forever Raid Frames.

## Changes in 0.6.8
- With the frames on, clicking "Raid / Pins buttons" in the icon menu (or typing `/frf pinned buttons` or `/frf minimap combat`) in combat no longer restarts the cooldown flash scan at that moment (Claude's 0.6.7 nit). With the frames off it works as in 0.6.7. No saved data changes.

## 0.6.15 (this branch: 8-yard range checks)
- Tim, Dec 13, 2026 (after DBM showed boss distance at Onyxia): "can you tell if we are 8 yards from a boss", then "can you do that and for players as well?".
- **Research used** (box copies: `/workspace/dbm_range_research/`, Forever UI source build 71346 in `/workspace/range8/uisrc`):
  - DBM master `76c01c9` (first read at `1f14c90d`; the item table is the same, Claude R1 N6), `DBM-Core/DBM-RangeCheck.lua`: boss distance uses only `C_Item.IsItemInRange` (fallback global `IsItemInRange`), with the isClassic item table "passed hostile discovery and friendly-player +/-0.5-yard calibration on Era and Forever": 8 Voodoo Charm 8149, 13 Frostwolf Muzzle 17626, 18 Silk Bandage 6450 (friendly only, not calibrated; not used here), 23 Amulet of Spirits 17757, 28 Egan's Blaster 13289, 33 Snowball 17202, 38 Zorbin's Ultra-Shrinker 18904, 48 item 221316, 103 Weapon of Mass Destruction 5418. `GetUnitMinMaxRange`: "Friendly unit checks are permitted only out of combat; hostile unit checks are allowed in combat. Unavailable checks are skipped, not treated as out of range."
  - Forever API docs (`Blizzard_APIDocumentationGenerated`): `C_Item.IsItemInRange` returns a nilable bool, no secret returns; `UnitDistanceSquared` returns `distance, checkedDistance`, no secret returns; `UnitInRange` is `SecretReturns = true`; `UnitPosition` returns numbers (nil on restricted maps, DBM's restricted-map test); `UnitIsUnit` is `SecretWhenUnitComparisonRestricted` ("only applies when the player is on an addon-restricted map"); `UnitInRaid` returns the raid roster index (the N in raidN).
  - `CheckInteractDistance` can raise a blocked-action popup in combat on Forever; 0.6.15 never calls it.
- **Code:** `ForeverRaidFrames/Range.lua` (new, loaded after BossAlert.lua).
  - Settings `db.range`: `boss`, `bands`, `sound`, `players`, `marks` (all false by default), `warn` (`show` default, `inside`, `outside`), `locked` (true), `pos` (`{ point, relPoint, x, y }` or nil). `F.RangeDB()` fixes bad values.
  - Readings: `F.RangeItemCheck(id, unit)` (true / false / nil plus a tag; a nil answer asks `C_Item.RequestLoadItemDataByID` once per item per session), `F.RangeHostile` (only a plain true from `UnitCanAttack("player", unit)`), `F.RangeItemAllowed` (hostile, or not in combat), `F.RangeBand(unit, wantBands)` (`in8`, `8to13`, `out13`, `out8` or nil), `F.RangeDistanceSq` (only a plain true second return and a plain number), `F.RangeMemberState` (distance, then the 8 yd item when allowed, else nil), `F.RangeGroupUnits` (skips you by `UnitInRaid("player")`, else `UnitIsUnit`), `F.RangeBossUnits` (boss1-boss5, then a hostile target that is not one of them), `F.RangeRead`, `F.RangeTexts` (pure text for the indicator).
  - Running: `F.RangeApply` makes the event frame `ForeverRaidFramesRangeEvents` only when a check is on and registers `PLAYER_TARGET_CHANGED`, `INSTANCE_ENCOUNTER_ENGAGE_UNIT`, `GROUP_ROSTER_UPDATE`, `PLAYER_ENTERING_WORLD`, `PLAYER_REGEN_DISABLED`, `PLAYER_REGEN_ENABLED`. Each event calls `F.RangeRefresh`, which runs the throttled OnUpdate (`F.RangeOnUpdate`, one reading per `F.RANGE_TICK` = 0.5 s) only while there is something to read, and stops it otherwise. Both checks off: `UnregisterAllEvents`, no OnUpdate, indicator and marks hidden.
  - Display: indicator `ForeverRaidFramesRangeIndicator` (our own frame on UIParent, HIGH strata, click-through when locked, drag to move when unlocked). Main line for the first boss unit ("Boss 1: inside 8", "outside 8" or "?"), band in brackets and the other units on a second line when bands are on, and "Players within 8: N (M ?)". Warning: red edge, sound once per warning start when `sound` is on (`SOUNDKIT.RAID_WARNING`, as in BossAlert/RetBar).
  - Marks: `Frames.lua` `MakeButton` now makes `btn.rangeMark` (a 7x7 orange texture at the square's bottom right, OVERLAY 6, hidden). Range.lua only shows or hides it on `F.buttons` and pinned squares (`F.pinWins[*].square`).
  - `/frf range` (`F.RangeDiagLines`): in combat yes/no, map restricted (`UnitPosition("player")` nil), item API name, then for target, boss1-boss5 and the first 5 group members: hostile or not, every item (or "items skipped (friendly unit in combat)"), UnitDistanceSquared in yards or why not, UnitInRange only as secret / plain / nil / error, and the band or within-8 state. Every call is in pcall.
  - Options: "Range checks..." chip in options (`rangeChip` at 596,404) opens `ForeverRaidFramesRangePanel` (`L.RangeRects` in LayoutPlan.lua): six checks, three warning chips, Unlock/Lock, Reset place, help text. Closes on X, Escape (UISpecialFrames), `/frf range options` again, and when the options window closes.
  - Slash: `Core.lua` sends `/frf range ...` to `F.RangeCommand`. Two new rows in `L.COMMANDS`; `L.CMD_ROW_H` 19 -> 18 so 29 rows fit in a 598 px window.
- **Not checked in game** (Tim's test at Onyxia must settle these): whether `C_Item.IsItemInRange` answers on boss1/target in combat inside Onyxia's Lair; whether boss1 exists for Onyxia on Forever (the target fallback covers it if not); whether `UnitDistanceSquared` gives a checked number for raid members in a raid (expected not, then the count is "?" in combat); whether `UnitPosition("player")` is nil in Onyxia's Lair; how far from Onyxia's center "inside 8" starts; whether the item answers are nil until the item data loads.
- Tests: `lua5.1 tests/range_0615.lua` (new). The four `cd_*` tests that pinned 0.6.14 now pin 0.6.15; `tests/audit_0610.lua` also loads and scans Range.lua.

### Untargeted boss alerts (0.6.15, second commit)
- Tim, Dec 13, 2026 22:10 EST, raiding Onyxia with 0.6.13 installed: "frames doesnt announce if i dont have boss targeted, can we fix that".
- **Diagnosis (from the code and the Forever UI source, build 1.60.1.71346 in /workspace/range8/uisrc):**
  - The cast flash listened to UNIT_SPELLCAST_START / CHANNEL_START for every unit, but `Wanted()` (BossAlert.lua) accepted only boss1-boss5 (BP.UNITS), target and focus. A boss that is not targeted and has no bossN unit was rejected there. Raid announce (`SendSaved`) additionally required boss1-boss5 unless Announce trash.
  - Forever does have boss units: `Blizzard_UnitFrame/Mainline/TargetFrame.xml` builds Boss1TargetFrame..Boss5TargetFrame (MAX_BOSS_FRAMES = 5, `TargetFrame.lua` line 2) from "boss"..id, filled on INSTANCE_ENCOUNTER_ENGAGE_UNIT. Whether the client gives Onyxia (a Classic-era boss) a boss1 unit is NOT in the source and was not measured; that Tim sees nothing untargeted is consistent with it not doing so. /frf boss status now prints it.
  - Nameplates exist: `Blizzard_NamePlates` (with Camelot overrides in its TOC) handles NAME_PLATE_UNIT_ADDED / REMOVED (`NamePlateManagerDocumentation.lua`, payload unitToken); `C_NamePlate.GetNamePlates` exists; Blizzard's own plate cast bars register UNIT_SPELLCAST_* per unit token. They only exist while enemy nameplates are on (setting nameplateShowEnemies, key binding NAMEPLATES).
  - UnitCastingInfo / UnitChannelInfo and the UNIT_SPELLCAST_* events are SecretWhenUnitSpellCastRestricted (name, icon, times and the event's unit may be secret on a restricted map); the existing code already passes cast values straight to SetText / SetTexture / SetMinMaxValues and ignores a secret unit token. UnitIsUnit is SecretWhenUnitComparisonRestricted: answered with PlainBool, a secret means "unknown" and the same-moment rule decides.
  - Emotes: CHAT_MSG_RAID_BOSS_EMOTE / WHISPER are chat events on their own frame; the handler calls no unit API (tests/boss_untargeted_0615.lua proves it with call counters). They never needed a target.
- **Fix:** BossPlan.lua: `BP.IsNameplateUnit`, `BP.NAMEPLATE_EVENTS`, `BP.NAMEPLATE_MAX` (40), default `nameplates = true`. BossAlert.lua: `WantedPlate` (enemy, not the same unit as a watched bossN, skull level or world boss, or any enemy with Trash casts on), `SameAsPlate`, `DropTwinAt` also drops a nameplate twin of a later bossN and a target / focus twin of a later nameplate cast, `OnPlateAdded` (catch-up of a boss already casting, boss-like only, no announce), `OnPlateRemoved` (fade), `SendSaved(unit, needBoss, bossLike)` (a boss-like nameplate counts as a boss; target / focus keep Claude SF1), `NoteFire` (counters, `A.lastFire`, F.Log "boss" line), `F.BossPlateUnits`, `F.BossStatusLines`, `F.SetBossNameplates`, `/frf boss status`, `/frf boss nameplates on|off`. `F.BossApply` registers the two plate events only while the flash and the setting are on. Range.lua: `F.RangeBossUnits` and the /frf range readings add boss-like nameplates (max 5 units), plate events registered only while the boss indicator is on.
- **Not changed on purpose:** a skull-level target (no plate) still announces only with Announce trash (the kit's trash sim asserts this, Claude SF1). With enemy nameplates off and no boss1, an untargeted boss cannot be seen by any unit token the addon has; `/frf boss status` says so. The raidN-target tokens were not used: compound tokens are always secret to compare on restricted maps (SecretWhenUnitComparisonRestricted) and whether cast events fire for them is not documented.
- **Not checked in game:** whether UNIT_SPELLCAST_START arrives for nameplateN tokens on Forever; whether Onyxia has boss1 (status line); whether her plate shows at range (default nameplate distance); how a plate cast that is also the target looks (should be one alert from the plate); the secret-value behavior in a real raid. In game: `/frf boss on`, enemy nameplates on, `/frf boss status`, pull with nothing targeted, then `/frf boss status` again (casts shown by source, last unit).
- Tests: `lua5.1 tests/boss_untargeted_0615.lua` (new, 138 checks).

### Claude R1 fixes (0.6.15, third commit)
- Review: Drive `WoW › Claude/REVIEW_FRF_0.6.15_PR8_R1_FROM_CLAUDE.md` (Dec 13, 2026, file modified 22:14 EST). One must-fix, five suggestions, six nits; all fixed (Tim's rule: fix every review item).
- **M1** `EnsureIndicator` (Range.lua): the indicator is created with `EnableMouse(F.RangeDB().locked ~= true)`, so a saved "unlocked" can be dragged right after a /reload or login, and when a check is first turned on after a reload.
- **S1** `F.RangeRead` stores `res.inCombat`; `F.RangeTexts` shows "Players within 8: ? (in combat)" when nothing is known in combat.
- **S2** `F.RangeMemberLeftOut(unit)`: a member is left out (neither near nor unknown, no mark) when `UnitIsDeadOrGhost` is a plain true or `UnitIsConnected` is a plain false. nil, secret or error keeps the member. A group of only left-out members shows no player line.
- **S3** warning sound: no second sound within `F.RANGE_SOUND_GAP` = 3 s of the last one.
- **S4** `F.RangeBossUnits`: if your target is one of the listed boss units (boss2-boss5 or a boss nameplate), that entry moves to the front. A hostile target that is not a boss unit stays after the boss units, as before.
- **S5** the indicator's three text lines get `SetWidth(F.RANGE_LINE_W)` = 210 inside the 220 px box, no wrap, so a long second line is cut at the box edge.
- **N1** this file: 0.6.15 is on PR #8, R1 received and fixed.
- **N2** CHANGELOG: readings also run while the indicator is unlocked with nothing to read.
- **N3** `F.RangeRefresh`: an event does not read again within `F.RANGE_EVENT_GAP` = 0.1 s of the last reading; starting the ticker always reads.
- **N4** `F.RangeSet("locked", false)` creates the indicator only when a check is on.
- **N5** marks label: "Mark players within 8 (needs the player count)" (LayoutPlan.lua). "on the raid frames" was dropped from the old label to keep it short; the READMEs use the new label.
- **N6** DBM master commit above.

## Checks on 0.6.15 (box, changed files + install safety)
- `lua5.1 tests/range_0615.lua`: 140 checks, 0 failed. Red proofs: 9 seeded mutants of Range.lua (friendly item check in combat, no throttle, secret distance used, unchecked distance used, wrong 8-13 band, nil read as out, unknown hostility treated as hostile, events left registered when off, sound on every tick) each fail it (1 to 16 failures).
- `tests/audit_0610.lua` (now also loads and scans Range.lua): 18366 checks, 0 failures. Other repo tests: boss_emote_0611 168, cd_countdown_0613 50, cd_fix_0614 82, cd_independent_0612 64, cd_live_0614 44, cd_preview_0613 54, cd_talents_0614 80; 0 failures each.
- Install safety (kit `/workspace/wow_addon_checks`): luacheck 0 warnings / 0 errors in 20 files; package_safety PASS (24 intended files); toc_load_lines PASS (20 load lines); toc_interface PASS (16001); american_spelling PASS (0 British spellings).
- **Untargeted boss alerts commit:** boss_untargeted_0615 138 checks, 0 failures; audit_0610 18715 checks, 0 failures (18640 lines scanned); range_0615 140, boss_emote_0611 168, cd_countdown_0613 50, cd_fix_0614 82, cd_independent_0612 64, cd_live_0614 44, cd_preview_0613 54, cd_talents_0614 80, all 0 failures. Mutation proof: 10 seeded mutants of BossAlert.lua / Range.lua each fail the new test (one needed an extra trash-twin test, added); the 0.6.15 base code fails it too. Kit: luacheck 0 warnings / 0 errors in 20 files, package_safety PASS (24 files), toc_load_lines PASS (20), toc_interface PASS (16001), american_spelling PASS, taint PASS, global_taint PASS, raidframes_off_idle / secrets / lockdown / pins PASS; raidframes_boss_alert has the same 25 findings as the 0.6.15 base commit and no new one (that sim predates the emote frame and the 0.6.15 code); raidframes_dispel_pick 6 findings, same as base; KEYSCAN PASS.
- Kit sims touched by the change, same as on 0.6.14 (`e1165ff`) except where noted: raidframes_off_idle PASS, raidframes_secrets PASS, raidframes_lockdown PASS, raidframes_pins PASS (258), taint_scan PASS, global_taint PASS. Already failing on 0.6.14 and unchanged: raidframes_pinned (2 combat chat-line findings), layout_qc (Boss alerts window 632 tall). raidframes_dispel_pick: 4 findings on 0.6.14, 6 on 0.6.15; the 2 new ones are "no test run list" for the two new /frf range rows (that sim keeps a hard-coded list of commands; it already lacks one for the /frf log row).

- **Claude R1 fixes commit (6707103 on PR #8; the next commit is the Claude R2 fixes):** range_0615 173 checks, 0 failed (was 140; adds M1 unlocked after login, S1, S2 dead/disconnected, S3 sound gap, S4 targeted boss, S5 line width, N3, N4, N5); boss_untargeted_0615 138, 0 failures; audit_0610 18850, 0 failures (18775 source lines scanned); boss_emote_0611 168, cd_countdown_0613 50, cd_fix_0614 82, cd_independent_0612 64, cd_live_0614 44, cd_preview_0613 54, cd_talents_0614 80, all 0 failures. Red proof: the new range_0615 test on the 14f67b3 code fails 22 checks (M1, S1, S2, S3, S4, S5, N3, N4, N5). Kit: luacheck 0 warnings / 0 errors in 20 files, package_safety PASS (24 files), toc_load_lines PASS (20), toc_interface PASS (16001), american_spelling PASS, taint PASS, global_taint PASS, raidframes_off_idle / secrets / lockdown / pins PASS; raidframes_dispel_pick 6 findings and raidframes_boss_alert 25 findings, the same as before this commit; KEYSCAN PASS.
- **Claude R2 fixes commit (1512558 on PR #8; the next commit is the Claude R3 fixes):** range_0615 179 checks, 0 failed (was 173; adds R2 S1 label, M1 order, N3 member events and restart); boss_untargeted_0615 149, 0 failures (was 138; flips the trash-plate and M1 order tests, adds M2 target/focus/boss1, S4 plate boss-like, S3 status distance); audit_0610 18911, 0 failures (18836 source lines scanned); boss_emote_0611 168, cd_countdown_0613 50, cd_fix_0614 82, cd_independent_0612 64, cd_live_0614 44, cd_preview_0613 54, cd_talents_0614 80, all 0 failures. Red proof: the new tests on b8bfb09 fail 3 range_0615 checks (S1, M1, N3) and 12 boss_untargeted_0615 checks (S2, M3, M1, M2 target/focus/boss1, S4, S3). Kit: luacheck 0 warnings / 0 errors in 20 files, package_safety PASS (24 files), toc_load_lines PASS (20), toc_interface PASS (16001), american_spelling PASS, taint_scan PASS, global_taint PASS, raidframes_off_idle / secrets / lockdown / pins PASS; raidframes_boss_alert 25 findings and raidframes_dispel_pick 6 findings, identical to b8bfb09; KEYSCAN PASS.
- **Claude R3 fixes commit (51d93e8 on PR #8; the R4 fixes are in the next commit):** range_0615 181 checks, 0 failed (was 179; adds R3 M1 stream and restart tests; the R2 N3 "dead again" check now lets the next ticker tick stop it, because member events no longer read while the ticker runs); boss_untargeted_0615 149, 0 failures; audit_0610 18934, 0 failures (18859 source lines scanned); boss_emote_0611 168, cd_countdown_0613 50, cd_fix_0614 82, cd_independent_0612 64, cd_live_0614 44, cd_preview_0613 54, cd_talents_0614 80, all 0 failures. Red proof: the new range_0615 test on dbc67f4 fails 3 checks (60 UNIT_HEALTH events add 9 readings there, as in Claude's probe; member events read while running; a nameplate or nil unit restarts a stopped ticker). Kit: luacheck 0 warnings / 0 errors in 20 files, package_safety PASS (24 files), toc_load_lines PASS (20), toc_interface PASS (16001), american_spelling PASS, taint_scan PASS, global_taint PASS, raidframes_off_idle / secrets / lockdown / pins PASS; raidframes_boss_alert 25 findings and raidframes_dispel_pick 6 findings, identical to dbc67f4; KEYSCAN PASS.
- **Claude R4 fixes commit (the commit after 51d93e8 on PR #8):** Claude R4 cleared 0.6.15 with no must-fix items; this commit does its suggestions and nits. The range member-event filter lets only party1-4 / raid1-40 tokens restart a stopped ticker (not the player, not partypetN / raidpetN), with no per-event pcall closure. range_0615 182 checks, 0 failed (was 181; adds the member filter and secret unit token test). Red proof: without the issecretvalue check the new test fails (1 check); on the R3 filter it fails for player, partypet1, raidpet7, raid, party, raid7target and the secret token. boss_untargeted_0615 149, 0 failures. Kit: luacheck, package_safety, toc_load_lines, toc_interface 16001, american_spelling, KEYSCAN: see the R4 report.
- **Two boss rules on purpose (Claude R3 N2):** target and focus use BossLike (BossAlert.lua) and TargetBossLike (Range.lua): any skull-level mob (level -1) or world boss counts as a boss. Nameplates use the stricter PlateBossLike: worldboss, or skull level and elite, because every high-level trash mob nearby shows a skull plate. Do not "fix" target / focus to match the plate rule, or the reverse, without Tim asking.
- **Claude R3 N4, no change:** with a secret UnitIsUnit, any live target, focus or boss slot blocks every plate's catch-up. That is the safe choice (a missed catch-up beats a double alert).

## 0.6.14 (pull request #7)
- Tim, Dec 13, 2026 18:13 EST: "holy shock is a 10s cd but the pop up says different". In combat the duration is secret, so the countdown used the length learned out of combat this session, else the base `cd`. The base for Holy Shock was the Classic 30.
- Base cooldowns checked against WoW Forever data (Wowhead Forever spell tooltips from `https://nether.wowhead.com/tooltip/spell/<id>?dataEnv=16&locale=0`, and `https://theforeverera.com/en/spells/paladin/<spell>/`):
  - Holy Shock: 30 -> 10. https://theforeverera.com/en/spells/paladin/holy-shock/ and https://www.wowhead.com/forever/spell=1311606/holy-shock
  - Lay on Hands: 3600 -> 1200 (20 min). https://theforeverera.com/en/spells/paladin/lay-on-hands/
  - Blessing of Freedom: 25 -> 20. https://theforeverera.com/en/spells/paladin/blessing-of-freedom/
    - N5: Blessing of Freedom was also 20 s in Classic (classicdb spell 1044, cited by Claude R1); 25 s is the later TBC value, so the old 25 was wrong for Classic too.
  - Unchanged, matching Forever: Divine Favor 120, Blessing of Protection 300, Divine Shield 300, Divine Protection 300, Hammer of Justice 60, Hammer of Wrath 6, Consecration 8, Exorcism 15, Holy Wrath 60, Divine Intervention 3600.
- Holy Shock ids: added Forever rank 1 `1311606` (level 30) after the Classic `20930, 20929, 20473`, in `F.FLASH_SPELLS` and in the SpellBar Holy Shock button. A paladin who knows only rank 1 is now found by id.
- Learned length saved per character: `F.SaveLearnedLength(key, id, len)` stores `db.flash.learned[key] = { len = <seconds>, id = <spell id> }` when a plain duration above 1.51 s is read (only plain numbers; the saver runs the value through `F.Plain` and refuses anything else, and ignores values over 4 hours). `F.LoadLearnedLength(key, id)` seeds `plainDuration` in `F.RefreshFlashSpells` when nothing was learned this session, and only if the saved id matches the resolved rank. `ClockLength` also skips a learned length whose id is a different rank. SavedVariables are per character (`SavedVariablesPerCharacter`).
- Clear on ready: `ReadsReady(key)` re-reads the spell with `ReadState` (plain duration out of combat, else the NeverSecret `isActive` / `isOnGCD`). `F.TickCountdowns` drops a live row whose spell reads ready, even if the clock still has time left. `F.ShowSpellCountdown` uses the state the scan already read (N3). Preview and Test samples are not checked.
- Tests: `lua5.1 tests/cd_fix_0614.lua` (new). `tests/cd_countdown_0613.lua` now expects version 0.6.14 and the Holy Shock base of 10; `tests/cd_preview_0613.lua` expects 0.6.14.

### 0.6.14 review fixes (Claude R1, PR #7, REVIEW_FRF_0.6.14_PR7_R1_FROM_CLAUDE.md)
- **M1:** in combat `ReadState` returns `"gcd"` when `isActive == true and isOnGCD == true`, and `"ready"` only for `isActive == false` (or a plain duration at or under 1.51 s). `SettleState(raw, before)` turns `"gcd"` into `"cooldown"` when the spell was already on cooldown, else `"ready"`, so the GCD never starts a countdown. `ReadsReady` counts only `"ready"`. Trade-off named by Claude: if a spell's own cooldown ends inside a GCD, its ready flash can come up to 1.5 s later; the row still ends when its clock runs out.
- **S1:** `NoteSpellClock` keeps `activeSince`, the time a `"gcd"` read first saw `isActive` true while the spell was not on cooldown. When the spell then reads cooldown within 1.6 s, `cdStart` is that time (unless a plain start is available).
- **S2:** `PLAYER_TALENT_UPDATE` is registered with the other cooldown events (only while alerts are on). It calls `F.ClearLearnedLengths()`, which clears `db.flash.learned` and the in-memory learned lengths, after the refresh.
- **S3:** `tests/cd_independent_0612.lua`, `tests/boss_emote_0611.lua` and `tests/audit_0610.lua` no longer pin 0.6.13; they check that `F.VERSION` is a three-part version and that the TOC `## Version:` matches `F.VERSION`.
- **S4:** README (both), CHANGELOG, this file and the `ReadsReady` comment no longer say Light's Vigil makes Holy Shock ready while its clock runs. They say the row also ends whenever the spell reads ready, and that a Light's Vigil Holy Shock cast triggers no cooldown, so no countdown starts.
- **N1:** Open items and the version table now say 0.6.11 and 0.6.12 were merged.
- **N2:** `row.plainFromSave` removed.
- **N3:** `F.ShowSpellCountdown(key, resolved, state)` uses the scan's state instead of calling `GetSpellCooldown` again.
- **N4:** `F.RefreshFlashSpells` drops the in-memory learned length when the resolved id changed, then loads the saved length for the new rank.
- **N5:** see the research note below.

### 0.6.14 live cooldown numbers (Tim, 18:42 EST: "there is no way you can read in game the cd remaining?")
- Sources checked Dec 13, 2026:
  - Gethe/wow-ui-source, branch `forever`, commit 733304d (version.txt 1.60.1.71346): `Blizzard_APIDocumentationGenerated/SpellDocumentation.lua` `C_Spell.GetSpellCooldownDuration(spellIdentifier, ignoreGCD=false)` returns a `LuaDurationObject`, `SecretArguments = "AllowedWhenTainted"`, and is not marked `SecretWhenCooldownsRestricted` (unlike `C_Spell.GetSpellCooldown`). `FrameAPICooldownDocumentation.lua`: `SetCooldownFromDurationObject(duration, clearIfZero=true)`, `SecretArguments = "AllowedWhenUntainted"`; `SetCooldown` is `AllowedWhenUntainted` and adds the Cooldown secret aspect.
  - warcraft.wiki.gg/wiki/Secret_Values: "AllowedWhenUntainted" means a function accepts secret values only when execution is not tainted. Duration objects "allow addons to perform calculations natively on potentially secret data". https://warcraft.wiki.gg/wiki/API:Cooldown_SetCooldownFromDurationObject lists game types "standard forever mists tbc vanilla".
  - Nakuromi/WoWAddonDevGuide `12a_Secret_Safe_APIs.md` and `13_Cooldown_Viewer_Guide.md`: "SetCooldownFromDurationObject ... is the only method usable from tainted code"; pattern `local duration = C_Spell.GetSpellCooldownDuration(spellID); cooldown:SetCooldownFromDurationObject(duration)`; `isActive` and `isOnGCD` are NeverSecret and are for logic, duration objects for display.
  - tukui-org/ElvUI commit 25db548 (Dec 13, 2026), TOC Interface includes 16001 with a Forever (camelot) title: `LibActionButton-1.0.lua` line 33 `Feat_CooldownDurationObject = WoWModern`, line 27 `WoWModern = WoWMainline or WoWForever`, and line 2556 `cooldown:SetCooldownFromDurationObject(durationObject)`.
  - tullamods/OmniCC `core/cooldown.lua`: for Midnight, "Cooldowns are secret in combat, but cooldown text is not", and it reads a proxy Cooldown widget's countdown text. Not used here, because reading the widget text is not needed when the widget draws the numbers itself.
  - Blizzard's own action buttons (`Blizzard_ActionBar/Shared/ActionButton.lua` line 910) call `SetCooldown(startTime, duration)` from untainted code, so that path is not open to addons.
- Code: `ApplyLive(frame, id)` in `CooldownFlash.lua` creates `frame.live`, a Cooldown frame under the icon with swipe, edge and bling off and countdown numbers on. It calls `GetSpellCooldownDuration(id, true)` and passes the result to `SetCooldownFromDurationObject(dur, true)`, hides `frame.text`, and shows the widget. Any missing API, nil result or error falls back to the plain clock text. `F.ShowSpellCountdown` calls it; `RelayoutCountdowns` reapplies it when a slot is assigned; `ClearSwipe` stops it. In `F.TickCountdowns` a live row ends through `LiveRowEnds` (R2 M2, below). The widget is icon sized and centered on the text spot (R2 N3), and the addon text is hidden only when `countdownForCooldowns` is on (R2 M1).
- Not checked in game. The sources show the APIs exist in Forever and that ElvUI uses them on Forever, but only a game test shows the numbers on this row.
- Tests: `lua5.1 tests/cd_live_0614.lua` (new).

### 0.6.14 talent cooldowns (Tim, 18:39 EST: "divine sheild is off by a min as well")
- Cause: Divine Shield and Divine Protection are 300 s in Forever, but Sacred Duty (Protection row 2, 2 ranks) cuts them by 30 s / 60 s. With Sacred Duty 2 Divine Shield is 240 s, one minute less.
- `TALENT_CD` in `CooldownFlash.lua` lists the changes. `BaseCooldown(key)` returns `F.TalentCooldown(key, base)`. `ClockLength` still prefers a learned plain length over this value.
- Talent ranks are read out of combat only (`F.RefreshTalentRanks`, called at the start of `F.StartCooldownFlash`, which runs on PLAYER_ENTERING_WORLD, SPELLS_CHANGED, PLAYER_TALENT_UPDATE and the roster events). In combat the last read stays. Every API call is in pcall and every value goes through `Plain`, so a secret is never compared.
- How ranks are read: Forever (camelot) uses trait trees. Config id = `C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup())`, the call Blizzard's Camelot talent frame uses (`Blizzard_PlayerSpells/Camelot/ClassTalents/Blizzard_ClassTalentsFrame.lua`). Then `C_Traits.GetConfigInfo(configID).treeIDs`, `C_Traits.GetTreeNodes(treeID)`, `C_Traits.GetNodeInfo(configID, nodeID)` (`currentRank`, `entryIDs`, `activeEntry`), `C_Traits.GetEntryInfo(configID, entryID).definitionID`, `C_Traits.GetDefinitionInfo(definitionID)` (`overrideName`, else the name of `spellID` from `C_Spell.GetSpellName` or `GetSpellInfo`). Talents are matched by spell id first (`TALENT_CD[...].ids`, Guardian's Favor 20174, Improved Hammer of Justice 20487), then by normalized name (R2 S2). Fallback when the trait API is missing: `GetTalentInfo(tab, index)` (name, rank), or `C_SpecializationInfo.GetTalentInfo({specializationIndex, talentIndex})`.
- Not checked in game yet: that the Forever client returns these talent names through the trait definitions. If it does not, the ranks stay 0 and the base cooldowns are used, the same as before this change.

| Talent | Ranks | Effect on the flash list | Source |
| --- | --- | --- | --- |
| Sacred Duty | 2 | Divine Shield, Divine Protection -30 / -60 s (300 -> 270 / 240) | https://theforeverera.com/en/talents/paladin/sacred-duty/ |
| Guardian's Favor | 2 | Blessing of Protection -60 / -120 s (300 -> 240 / 180); Blessing of Freedom duration only | https://theforeverera.com/en/talents/paladin/guardians-favor/ |
| Improved Hammer of Justice | 3 | Hammer of Justice -5 / -10 / -15 s (60 -> 55 / 50 / 45) | https://theforeverera.com/en/talents/paladin/improved-hammer-of-justice/ |
| Purifying Power | 2 | Exorcism and Holy Wrath -17% / -33% (15 -> 12.45 / 10.05; 60 -> 49.8 / 40.2) | https://theforeverera.com/en/talents/paladin/purifying-power/ |
| Improved Lay on Hands | - | Not in the Forever trees | https://theforeverera.com/en/talents/paladin/improved-lay-on-hands/ |
| Light's Vigil | 1 | Next Holy Shock has no cooldown; handled by the clear-on-ready rule | https://theforeverera.com/en/talents/paladin/lights-vigil/ |
| Improved Judgement, Turn Evil, Shieldsworn | - | Judgement, Turn Undead and Holy Strike are not on the flash list | theforeverera.com talent pages |

- Tests: `lua5.1 tests/cd_talents_0614.lua` (new).

### 0.6.14 review fixes (Claude R2, PR #7)
Review text: the R2 review file from Claude for PR #7. Every item is fixed; nothing is installed.
- **M1 (hide our number only when the game draws one):** `CountNumbersOn()` reads `GetCVarBool("countdownForCooldowns")` in a pcall. `ApplyLive` returns `(liveNumbers, swipeDone)`. With the option off, missing or erroring, the live widget stays hidden, `frame.text` stays shown and the row ends on the plain clock like a non-live row.
- **M2 (live row must not end on `left <= 0` while on cooldown):** `ShowSpellCountdown` no longer hides a live row on the clock. `LiveRowEnds(key, left)` in `TickCountdowns`: ends when `ReadState` is `"ready"`, or when `left <= 0` and the state is not `"cooldown"`. Tests in `cd_live_0614.lua` call `ScanCooldowns` and `TickCountdowns` after the clock runs out (both review probes).
- **S1 (clear learned lengths only on a real change):** `F.ReadTalentsChanged()` snapshots the tracked ranks, reads, and returns true only when a tracked rank changed and an earlier read existed. PLAYER_ENTERING_WORLD, PLAYER_TALENT_UPDATE, TRAIT_CONFIG_UPDATED and SPELLS_CHANGED call `F.ClearLearnedLengths()` only then. If the talent API cannot be read, lengths are not cleared and are relearned from plain reads out of combat.
- **S2 (`/frf talents`, id match, apostrophes):** `/frf talents` calls `F.PrintTalents()` (talents read yes or no, source, and each tracked talent's rank). `TALENT_CD` entries carry `ids` where known; `F.TalentRank(name, ids)` matches id first, then `NormName` (lowercase, curly and accent apostrophes and backtick turned into '). Sacred Duty and Purifying Power: no spell id found, name only. The help list line is `/frf log, log on, off, help, talents` (a separate line made the slash window taller than the 600 limit in boss_emote_0611).
- **S3 (read talents on four events only):** `StartCooldownFlash` and roster events no longer read talents. `TRAIT_CONFIG_UPDATED` is registered through pcall (`OPTIONAL_EVENTS`).
- **S4 (swipe and number agree):** the same duration object goes to `frame.cd:SetCooldownFromDurationObject(dur, true)` in a pcall; failure keeps the plain `ApplySwipe`.
- **N1:** `type(dur)` is checked inside the pcall.
- **N2:** `F.TalentCooldown` rounds a talent-adjusted result to whole seconds.
- **N3:** `EnsureLiveCooldown` makes a `CD_ICON` (48) square widget centered on `frame.text`. The game scales its number to the widget, so check in game that the number reads well; adjust `CD_ICON` or the anchor if not.
- **N4:** `NoteSpellClock` replaces `activeSince` when it is older than `GCD_BACKDATE` (1.6 s), so another spell's GCD cannot backdate a later cooldown.
- **Not checked in game (needs Tim):** that `GetCVarBool("countdownForCooldowns")` is the option the Forever Cooldown widget follows; the widget number size and look (N3); that the Forever client returns talent names or spell ids through the trait definitions (`/frf talents` shows it); that `TRAIT_CONFIG_UPDATED` exists in Forever (guarded by pcall).
- Tests changed or new: `cd_live_0614`, `cd_talents_0614`, `cd_fix_0614`.

### 0.6.14 review fixes (Claude R3, PR #7)
Review text: the R3 review file from Claude for PR #7 (GitHub head 8249fc4 = local be81e91). Every item is fixed; nothing is installed.
- **M1 (tick ended a live row on a GCD read):** LiveRowEnds now returns left <= 0 and st ~= "cooldown" and st ~= "gcd", so a "gcd" read counts as cooldown, as the scan path settles it. A ready state, or a nil state past the clock end, still ends the row. Test in cd_live_0614.lua: live row past its clock end, GCD read, TickCountdowns, row kept; then a ready read ends it. This test fails on be81e91 (4 of its checks fail there).
- **S1 (login read empty, then full):** F.ReadTalentsChanged() returns false unless at least one tracked rank in the previous read was above 0. Trade-off: a paladin with none of the four tracked talents who later takes one does not get the saved lengths cleared by that change; a saved length is stored per spell id and is replaced by the next plain read out of combat. Test in cd_talents_0614.lua.
- **S2 (rank ids):** TALENT_CD ids are Guardian's Favor { 20174, 20175 } and Improved Hammer of Justice { 20487, 20488, 20489 }. An id that does not match falls back to the name.
- **N1:** SPELLS_CHANGED calls F.StartCooldownFlash() and the proc scan but no longer F.ReadTalentsChanged(). Talents are read on PLAYER_ENTERING_WORLD, PLAYER_TALENT_UPDATE and TRAIT_CONFIG_UPDATED.
- **N2:** comment above row.live = ApplyLive(...) in RelayoutCountdowns.
- **N3:** F.TalentReport() calls TrackedRanks() once.
- Tests changed: cd_live_0614, cd_talents_0614, cd_fix_0614 (its respec test now starts from Sacred Duty 1 instead of 0, because of R3 S1).

### 0.6.14 review fixes (Claude R4, PR #7)
Review text: Drive WoW > Claude, REVIEW_FRF_0.6.14_PR7_R4_FROM_CLAUDE.md (GitHub head 9053cc1 = local 6a578fa). Both items are fixed; nothing is installed.
- **M1 (first pick of a tracked talent no longer cleared the lengths):** ReadTraitRanks and ReadClassicTalentRanks return a second value, true when any talent anywhere had a rank above 0. RefreshTalentRanks keeps it in talentAnySpent. ReadTalentsChanged skips the change check only when the previous read had talentAnySpent false (no points spent anywhere, tree not loaded). A previous read with points spent but every tracked rank 0 now counts a first pick as a change. The trait reader counts a spent point even when the talent name cannot be read.
- **N1:** tests/cd_talents_0614.lua adds a check that Guardian's Favor 0 to 2 with Holy Shock spent clears the lengths, plus the same case through the classic GetTalentInfo fallback and a classic empty-login read that keeps them.
- **Test fix:** tests/cd_fix_0614.lua starts the respec test at Sacred Duty 0 again (R3 had moved it to 1), with Holy Shock rank 1 so the tree is loaded.
- **Checked:** with the old CooldownFlash.lua from 6a578fa, the changed cd_fix_0614 fails 2 checks and cd_talents_0614 fails 2 checks.
- **Trade-off:** a character with no talent points spent at all (below the level where talents start) that then spends its first point in a tracked talent does not get the lengths cleared by that change.

### 0.6.14 review fixes (Claude R5, PR #7)
Review text: Drive REVIEW_FRF_0.6.14_PR7_R5_FROM_CLAUDE.md (id 1ei9q3-xnZDtQNutWGsU9UhCijwEAXQpF; GitHub head d1b5b3f = local c9b8bb3). Claude found no must-fix and cleared the code, but said it is ready for Tim's in-game screenshot checks, not ready to install, until those look right. Both suggestions and the nit are fixed; nothing is installed.
- **S1 (free talent nodes):** in ReadTraitRanks, spent uses PlainField(node, "ranksPurchased") when it is a number, else currentRank. The tracked rank itself still comes from currentRank. ranksPurchased appears in the Forever UI source (Blizzard_SharedTalentUI, Blizzard_TieredEntranceTraits). Not checked in game whether Forever's class talent nodes return it or have free nodes.
- **S2:** F.TalentReport() first line ends with ", points spent: yes" or ", points spent: no" from talentAnySpent.
- **N1:** README wording changed in ForeverRaidFrames/README.md and the top-level README.md.
- **Tests:** cd_talents_0614 adds a free node to the mock tree (only while a flag is set): a login read with only that node reports points spent: no, and the real ranks arriving later keep the lengths. With CooldownFlash.lua from c9b8bb3, 4 checks fail there.

### 0.6.14 spell audit (Tim: "review all my spells make sure this is the only one")
Checked Dec 13, 2026 against the Wowhead Forever spell tooltips (`https://nether.wowhead.com/tooltip/spell/<id>?dataEnv=16&locale=0`) and `https://theforeverera.com/en/spells/paladin/<spell>/`. The wowhead.com/forever pages themselves returned 403 to the box.
- Cooldown list (`F.FLASH_SPELLS.PALADIN`, 13 spells): Holy Shock 30 -> 10 and id 1311606 added; Lay on Hands 3600 -> 1200; Blessing of Freedom 25 -> 20. Divine Favor 120, Blessing of Protection 300, Divine Shield 300, Divine Protection 300, Hammer of Justice 60, Hammer of Wrath 6, Consecration 8, Exorcism 15, Holy Wrath 60, Divine Intervention 3600: unchanged, all match.
- Spell buttons (`F.SPELL_SLOTS.PALADIN`): Cleanse 4987, Blessing of Protection, Holy Light (9 ranks), Flash of Light (6), Holy Shock (id 1311606 added), Lay on Hands (3), Divine Intervention, Blessing of Might (7) and Greater (2), Blessing of Kings and Greater, Blessing of Wisdom (6) and Greater (2). Every listed id exists in Forever under that name; rank counts match the Forever rank tables. No cooldown is stored for these.
- Ret helper (`RP.SPELLS`): Seal of the Crusader (6), Hammer of Wrath (3), Exorcism (6), Seal of Righteousness (8), Holy Strike (8), Judgement 20271, Hammer of Justice (4), Seal of Command (5). All ids exist in Forever under that name; rank counts match.
- Ret helper data: Unsealed Wrath 1310735 (stores the Seal for 15 sec, up to 3 stacks) and Echo of Command 1311703 (15 sec buff): both match. `RP.ECHO_DURATION = 15` matches.
- Proc list (`F.PROC_WATCH`): Infusion of Light, matched by buff name, no id or duration stored. Forever's Infusion of Light (53672) is a 15 sec buff. OK.
- Cleanse-only rule: uses Cleanse 4987 and the debuff types Magic, Disease, Poison. Cleanse exists in Forever, unchanged from Classic. OK.
- Preview and Test samples (Holy Shock 6, Divine Favor 45, Test 4) are mock numbers, not spell data.

## 0.6.13

- A ticked spell on cooldown, in a group and in combat, shows `ForeverRaidFramesCdCounts` with the icon and the seconds left. Duration at or under 1.51 seconds, or `isOnGCD`, does not. A missing `isOnGCD` uses that same short-duration check. The ready flash still runs when the cooldown ends.
- In combat, `duration` and `startTime` are secret. The countdown records `GetTime` when the spell leaves ready, and uses the last plain duration cached on `F.flashResolved[key]` out of combat. If none was seen, it uses the base cooldown on `F.FLASH_SPELLS` (Holy Shock 30, Divine Favor 120, and the other Classic bases). The slot ends when the spell reads ready. The swipe uses that same plain pair, and hides the widget's own numbers.
- The countdown holder is anchored to the top of the ready-flash frame, 6 px under its bottom. A spell keeps its slot until it ends, and that slot's swipe is cleared so the next spell does not inherit it.
- `db.flash.countdown == false` turns the countdown off. A missing key stays on. The master switch and the frames' shown flag are unchanged.
- "Preview and move" (`/frf flash preview`, `/frf alerts move`, and the minimap row) opens the flash panel, then shows a sample countdown (Holy Shock 6, Divine Favor 45), a sample ready flash, and a sample proc. Each says "Preview: drag to move". Size and opacity edits stay in a draft until Save. Cancel, closing the panel, or combat starting drops the draft. Fights use the saved look only. In combat the preview is refused with "Forever Raid Frames: Preview and move works out of combat."
- The flash list is two columns once there are more than 7 spells. With 13 spells the panel is 420 by 586.

## Checks on 0.6.13
- `luac5.1 -p` on all 24 Lua files: 0 errors.
- `luacheck` 1.1.2, Lua 5.1 plus the WoW globals, line length off, unused arguments off, `string.trim` declared: 0 warnings / 0 errors in 24 files.
- `lua5.1 tests/cd_countdown_0613.lua`: 50 checks, 0 failures. Covers the countdown rules, a secret duration and start in combat (cached length, then the Holy Shock base of 30), the swipe staying on the spell that is still counting, a second Test press one second later, and the flash panel under 700 px.
- `lua5.1 tests/cd_preview_0613.lua`: 54 checks, 0 failures. Preview works solo, out of combat, and with the master switch off. Drag, size, and opacity stay in the draft until Save. Cancel and combat start put the saved look back. Slash, `/frf alerts move`, and the minimap row open the panel, and all three are refused in combat. The countdown hangs under the ready flash. The preview does not run the ticker. A flash or proc during the preview leaves the samples up.
- `lua5.1 tests/cd_independent_0612.lua`: 64 checks, 0 failures.
- `lua5.1 tests/boss_emote_0611.lua`: 168 checks, 0 failures.
- `lua5.1 tests/audit_0610.lua`: 16363 checks, 0 failures (16289 source lines scanned).
- `BP.LayoutIssues()`: 0. `L.FlashPanelIssues(13, 1)`: 0. Panel height 586.
- Bytecode `SETGLOBAL`: 0 across the addon Lua files.
- British-spelling scan of `.lua`, `.md`, `.xml`, and `.toc`: 0 hits.

## 0.6.12 (previous branch, pull request #5)
- `F.FlashActive` no longer checks `F.IsOn`. The raid frames' `db.shown` flag and the alert master `db.flash.enabled` do not change each other.
- Cooldown and proc events live on `ForeverRaidFramesCooldownEvents`. They register only while Alerts on is checked, including `SPELL_UPDATE_COOLDOWN` and player `UNIT_AURA`. Alerts off unregisters them and clears the poll. Hiding the frames does not.
- The frame event list no longer owns `SPELL_UPDATE_COOLDOWN`. With the frames off, health and raid aura events stay unregistered.
- Still only in combat, and only in a party or raid. Turning the alert switch on in combat uses the plain alert frames and does not restart a scan just because the frames were shown or hidden.
- Options has "Cooldown alerts (also with frames hidden)", to the right of "Show only dispellable debuffs". The minimap menu has "Cooldown alerts: on/off". `/frf flash` still opens the panel when the frames are hidden.
- `PLAYER_REGEN_ENABLED` and `PLAYER_ENTERING_WORLD` on the alert frame call `F.ClearAuraBlock` before the scans, so a refused buff read does not stick while the frames are hidden.
- Events register only when `F.FlashList` or `F.ProcList` has an entry for this class.
- Saved data version stays 9. `db.flash.enabled` was already the master switch (on unless saved as false).

## 0.6.11 (previous branch, pull request #4)
- Boss emotes default off. `F.SetBossEmotes` / `/frf boss emotes on|off`. Off calls `UnregisterAllEvents` on `ForeverRaidFramesBossEmoteEvents`, so the two chat events do no work.
- Plain `"%s takes in a deep breath..."` plus sender `Onyxia` displays `Onyxia takes in a deep breath...`. `%` in the sender is escaped before `gsub`. A line with no `%s` displays `sender .. ": " .. text`. An empty sender with `%s` displays `The boss takes in a deep breath...` (no leading space).
- `issecretvalue` runs before any nil, type, compare, find, gsub, or concat. A secret text is passed to `FontString:SetText` under `pcall` and is not stored on the slot table or in saved variables. The sender, plain or secret, is passed to the header the same way when one is present. A plain line with a secret sender replaces `%s` with `The boss` and puts the secret sender in the header. The slot still shows and the sound still respects the 2 second gap.
- Whisper alerts use the label `WHISPER` and the red `BP.WHISPER_COLOR`. Emotes use `EMOTE` and `BP.EMOTE_COLOR`. A later alert does not paint those slots back to the saved cast color. The Edge screen-edge glow is red while a whisper is up, gold while an emote is up and no whisper is, and the saved color for casts. Hold time is `BP.EMOTE_HOLD` (4.5 seconds) plus the existing fade.
- `PickSlot` treats emote and whisper slots as higher priority than a boss cast, so a third boss cast replaces the oldest boss cast and leaves a live emote up.
- Whispers never raid-announce. Emotes raid-announce only when `announce` is `raid` or `raid_warning` and `announceEmotes` is true (off by default, `/frf boss announceemotes on|off`, checkbox Announce emotes). The payload is only `BP.CleanText(announceText)`. Raid, lockdown hold, addon-chat hold, 5 second gap, and 3 real send errors are unchanged. `/frf boss testemote` does not send.
- The Boss alerts window is 600 x 632. Boss emotes, Announce emotes, and Test Emote sit under Debuffs on me. Reset keeps the emotes switch and turns Announce emotes off.
- Saved data version stays 9.

## 0.6.10 (previous)
- Secret `UnitHealth`, `UnitHealthMax`, `UnitHealthPercent`, `GetNumGroupMembers`, and `GetTime` results go through `Plain` before any fallback. Tag `"nil"` uses 0 or 1. Tag `"secret"` is passed through to the bar or skipped for math.
- Pinned frames store a plain GUID at layout. A plain name or GUID mismatch shows `ForeverRaidFramesPinCatchN`, an insecure mouse-enabled frame over the square and the spell strip. It hides when the identity matches again. No `SetAttribute` in that path.
- Ret `QueryCast` uses the `Plain` tag. `"nil"` is not casting. `"secret"` is casting.
- `UNIT_HEALTH` / `UNIT_MAXHEALTH` call `F.UpdateUnit(unit, "health")`. Debuff scans stay on `UNIT_AURA` and on full refresh.
- `F.Log` dedupes against the last entry before allocating.
- Button mouseovers use `F.ShowOwnTip` (frame `ForeverRaidFramesOwnTip`). The minimap keeps its own tip.
- `F.StopFrameDrags` runs on `PLAYER_REGEN_DISABLED`, same rule as pin drags.
- Boss `Enemy` requires `UnitCanAttack == true`. Secret cast bars `pcall` `SetValue` and stop after a refusal.
- `Bindings.xml` binding elements are empty. Descriptions are XML comments.
- A sixth player in a raid group is logged as `layout` / `not shown`.
- Compact names use `L.NameBudget` / `L.FitName`. The cut is on a UTF-8 character, so an accented letter is not split.
- The click catcher needs a plain name or a plain GUID in combat. If both are secret, it cannot tell the occupant changed and leaves the square clickable, the same as 0.6.9.
- `UnitCanAttack == true` is required before a target or focus cast counts as an enemy. If that check is secret in combat, Trash cast flashes for target and focus are skipped. `boss1` through `boss5` do not use that check.

## Checks on 0.6.12
- `luac5.1 -p` on all 22 Lua files: 0 errors.
- `lua5.1 tests/cd_independent_0612.lua`: 64 checks, 0 failures. Frames off with alerts on is active in a group and in combat. Frames on with alerts off is idle. Toggling one switch does not change the other. Alerts off registers nothing. Proc alerts follow the same rule. The panel and the minimap menu open with the frames hidden. A refused buff read clears on combat end and on a loading screen, then Infusion of Light shows in the next combat. A mage registers no alert events. Slash and the Options checkbox toggle the master.
- `lua5.1 tests/boss_emote_0611.lua`: 168 checks, 0 failures.
- `lua5.1 tests/audit_0610.lua`: 15484 checks, 0 failures (15410 per-line forbidden-pattern scans plus the behavior checks).
- `BP.LayoutIssues()`: 0 issues. The new Options checkbox does not overlap another control.
- Bytecode `SETGLOBAL`: 0 across the addon Lua files.
- `luacheck` 1.1.2, Lua 5.1, line length off, unused arguments off: 0 errors. The unused `local line = text` in `BossPlan.lua` is gone. Remaining warnings are WoW globals (`W113`) and the pre-existing `string.trim` field notes (`W143`).
- British-spelling scan of `.lua`, `.md`, `.xml`, and `.toc`: 0 hits.

## Checks on 0.6.11
- `luac5.1 -p` on all 21 Lua files (19 addon files plus `tests/audit_0610.lua` and `tests/boss_emote_0611.lua`): 0 errors.
- `lua5.1 tests/boss_emote_0611.lua`: 168 checks, 0 failures. Covers plain `%s` and no `%s`, a `%` in the sender, empty sender `%s` becoming "The boss", plain and secret whispers, secret text with a plain or secret sender in the header, secret sender with `%s`, a SetText refusal that still shows the frame, sound gap, hold and fade, announce only when Announce emotes is on, whispers never announcing, lockdown hold, restricted hold, not-in-raid, rate limit, three send errors, test emote with no announce, off means unregistered, monster emote ignored, gold and red slots surviving a later cast, Edge glow tint, emote priority in `PickSlot`, compact and edge badges, layout issues, saved data version 9.
- `lua5.1 tests/audit_0610.lua`: 15347 checks, 0 failures (15273 per-line forbidden-pattern scans plus the 0.6.10 behavior checks).
- `BP.LayoutIssues()`: 0 issues (panel overlap and clip, alert insides, stacked slots on eight screen sizes).
- British-spelling scan of `.lua`, `.md`, `.xml`, and `.toc`: 0 hits.

## Known limits
- While the boss flash is unlocked for moving, live emotes and whispers are dropped. The drag preview replaces them. The next boss emote or whisper shows again after Lock.

## Checks on 0.6.10
- `luac5.1 -p` on all 19 Lua files: 0 errors.
- `luacheck` 1.1.2, Lua 5.1: 0 errors, 0 unused, shadow, or unreachable warnings. Remaining warnings are WoW globals (`W113`).
- Bytecode `SETGLOBAL`: 0 across 19 files.
- British-spelling scan of `.lua`, `.md`, `.xml`, and `.toc`: 0 hits.
- `lua5.1 tests/audit_0610.lua`: 14779 checks, 0 failures (14705 per-line forbidden-pattern scans, 74 behavior checks). Covers secret health, percent, cast name, group size, and GetTime; the pin click-catcher; `UNIT_HEALTH` not scanning debuffs; `Enemy` false on nil or secret; empty binding elements; UTF-8 `"Ärwendolïn"`; drag-cancel saving the point and skipping `StopMovingOrSizing` in lockdown; click-catcher strata `MEDIUM`; tooltip border and wrap.
- `luac5.1 -p` was run again on the release tree at install time: pass.
- Package safety: 23 intended files; no tests, no .git, no keys.
- `keyscan --quick` on the release tree (28 files), the zip, and its extraction: KEYSCAN PASS, 0 hits. A second pattern grep found 0 hits.
- Mac install: 23 of 23 installed file sha256 values match the staged 0.6.10 files. `ForeverAHPrices/Data.lua` symlink intact. SavedVariables untouched.

## 0.6.10 install record
- Installed Dec 12, 2026 12:48:26 EST after Tim's plain OK (WoW was closed). Live copy: `<WoW>/_forever_/Interface/AddOns/ForeverRaidFrames`. SavedVariables (WTF) were not touched.
- Install check: 23 of 23 installed file sha256 values match the 0.6.10 source (GitHub PR #2, branch `cursor/frf-0610-audit-fixes-f968`, commit `58890391144f753b884c2b92a24a69def5614842`). PR #2 merged to `main` Dec 12, 2026 12:49:36 EST at merge commit `ea287eff6632fe93d15dbe42b452da44e5a4aa12` (`ea287ef`). That tree is identical to `5889039`.
- Claude's review of PR #2 had 0 must-fix items. S1 to S4 and N1 to N5 were applied at `5889039` before the merge. KEYSCAN PASS, 0 hits. The review file is `REVIEW_RAIDFRAMES_0.6.10_PR2_FROM_CLAUDE.md` in Drive folder `WoW/Claude` (Dec 12, 2026 12:12 EST): UTF-8-safe name truncation, drag-cancel saves the frame position and skips `StopMovingOrSizing` in lockdown, click-catcher strata `MEDIUM`, private tooltip border and max width, `Bindings.xml` changelog wording, and `HANDOFF.md` checks.
- 0.6.9 (minimap tooltip clamp) was installed Dec 12, 2026 10:17:25 EST.
- Package: `ForeverRaidFrames-0.6.10.zip`, 145,672 bytes, sha256 `9dbf830ebf2ed2c7e54ff9234caee8e8e19720f14d3271a682ee1c0b389b049c`, 23 files (`git archive` of the addon folder from `5889039`, same shape as the 0.6.9 zip). The temporary zip and staging folder used for the install were removed afterward.
- After install, `AddOns/ForeverAHPrices/Data.lua` was still a symlink to the AH Prices helper's live `Data.lua` and resolved (the target file exists, 1,116,487 bytes).
- Previous version backup: 0.6.9, 23 files, 573,479 bytes, at `<local backup dir>/ForeverRaidFrames_0.6.9_20261212_124804`.

## Checks on 0.6.9 (historical)
- `luac -p ForeverRaidFrames/MinimapButton.lua`: pass.
- Placement script (not committed): 49 checks, 0 failures. Right side, left side, bottom-right, bottom-left, secret, nil, and erroring geometry, a left-half tip that would pass the right edge, minimap effective scale 1.25 against UIParent scale 1 (raw center on the left half of the window, opens left), minimap effective scale 0.8 (raw center on the right half, opens right), and a zero scale (ratio falls back to 1). `SetClampedToScreen(true)` after `BuildTip` and every `ShowTip`. Tooltip parent is `UIParent`.
- `luacheck` 1.1.2 on `ForeverRaidFrames/MinimapButton.lua`: 0 errors, 1 pre-existing warning (`OnDragUpdate` unused argument `self`, unchanged by this fix).

See `CHANGELOG.md` for 0.5.0 through 0.6.8.

## Checks on 0.6.8 (box, changed files + install safety)
raidframes_combat_controls PASS (229 assertions), raidframes_cooldown_flash PASS (45), raidframes_pinned PASS (136), raidframes_off_idle PASS, raidframes_lockdown PASS (9), layout_qc PASS (42), minimap_button PASS, package_safety PASS (23 files), taint PASS, global_taint PASS, luacheck PASS (0 warnings / 0 errors), toc_load_lines PASS (19), toc_interface PASS (16001), american_spelling PASS.

## Install rules
- WoW must be closed. A WoW addon install needs only Tim's plain OK (no code).
- Do not delete or replace `AddOns/ForeverAHPrices/Data.lua`. After every install, confirm that file is still a symlink and that the link resolves.
- Never overwrite WTF (SavedVariables) files.
- Storage (standing rule): WoW addons live on GitHub only. Google Drive keeps only `WoW › Claude` for review files.
- Review order (Tim, Dec 10, 2026 19:33 EST): send a WoW addon version to Claude for review before installing it.

## Version history
| Version | What changed | Install on Tim's Mac |
|---|---|---|
| 0.3.2 | Cyan Cleanse glow; spell buttons on/off | installed Dec 9, 15:03 EST |
| 0.4.0 | Right-click menu, pinned frames (up to 10), Set focus | skipped on the Mac |
| 0.4.1 | Options 760x560 plus Slash commands window; pin fixes | skipped on the Mac |
| 0.4.2 | Pins window top-edge test; FitToPins unit fix | installed Dec 10, 2026 11:52:14 EST |
| 0.5.0 | Ret rotation helper; Pinned only; secure in-combat toggles | installed Dec 11, 2026 02:10:54 EST |
| 0.6.0 to 0.6.7 | Boss cast flash and later fixes (see CHANGELOG.md) | install times not recorded here |
| 0.6.8 | Cooldown flash scan no longer restarted by the Raid / Pins buttons change in combat with the frames on | installed; box hash list saved Dec 11, 2026 15:49 EST |
| 0.6.9 | Minimap tooltip clamped to the screen; opens left on the right half and upward near the bottom | installed Dec 12, 2026 10:17:25 EST |
| 0.6.10 | Secret health, pin click block, Ret cast check, health vs aura split, private tooltips, drag cancel; Claude's S1 to S4 and N1 to N5 | installed Dec 12, 2026 12:48:26 EST (23/23 files matched) |
| 0.6.11 | Raid boss emotes and whispers (off by default); Announce emotes off by default; whispers never announce | merged to main in PR #4 (Dec 13, 2026) |
| 0.6.12 | Cooldown and proc alerts keep running when the raid frames are hidden | merged to main in PR #5 (Dec 13, 2026) |
| 0.6.13 | Countdown after you cast a ticked spell; preview to move and resize before save | installed Dec 13, 2026 16:31:04 EST |
| 0.6.14 | Holy Shock and other base cooldowns fixed to Forever values; learned length saved per character; countdown clears when ready | not installed |
| 0.6.15 | Boss 8-yard indicator, player 8-yard count and marks, /frf range readings (all off by default); boss alerts also read boss nameplates, so they fire without a target (second commit) | merged to main in PR #8 |
| 0.6.16 | Every alert frame is movable by LeftButton drag at all times; places save at once | not installed |
| 0.6.17 | Optional per-spell cooldown ready sounds (default Off) | merged to main in PR #11 |
| 0.6.18 | Ready flash stays up until the spell is used (Stay until used, default On) | not installed |
| 0.6.19 | Out of combat boxes, independent On CD look, separate On CD / Avail picks | not installed |
| 0.6.20 | Raid Debuff Focus window, per-raid debuff checklist, secret-value fallback | merged to main in PR #14 |
| 0.6.21 | Opaque config windows, click-to-front, sub-windows beside `/frf` | merged to main in PR #15 |
| 0.6.22 | Optional Hide BG Honor bar for Forever 1.60.1 Status Bar 1 in battlegrounds | merged to main in PR #16 |
| 0.7.0 | Tabbed 760 x 620 options window, Move HUD boxes, Raid Debuff Focus and Range efficiency fixes | merged to main in PR #17 |
| 0.7.1 | Hide PvP Honor bar everywhere when the toggle is on | merged to main in PR #18 |
| 0.7.2 | Keep the empty status-bar container hidden after a battleground | merged to main in PR #19 |
| 0.8.0 | Protection Paladin tank HUD, nameplate threat dots, Prot tab | installed with main 27c7041 |
| 0.8.1 | Mana consumable reminders for Major Mana Potion and Dark Rune | installed with main 27c7041 |
| 0.8.2 | Prot HUD holder-read nits: stable ReadHolder, throttled error log, secret-name comments | not installed |
| 0.8.3 | Prot HUD holder-error log bounds: 200-character cap, per-minute write cap, logging-off early return | not installed |

## Open items
- 0.6.15 (range checks and untargeted boss alerts) is on GitHub pull request #8. Claude's R1 review covered the range checks commit and is fixed (see "Claude R1 fixes" below). The untargeted boss alerts commit still needs Claude's review. Not installed. In-game check for Tim: `/frf range` at Onyxia out of combat and in combat (target and boss1), the indicator with bands on, and the player count in the raid in and out of combat.
- 0.6.11, 0.6.12 and 0.6.13 are merged to main (PRs #4, #5 and #6); main is the installed 0.6.13.
- 0.6.14 is in pull request #7, with Claude's R1 to R5 fixes applied. It is not installed. Tim's in-game check of 0.6.14: live cooldown numbers with the game's cooldown-number option on and off, the number size, and `/frf talents`.
- Tim's in-game check of 0.6.11 (a raid boss emote such as a deep breath, a boss whisper, Test Emote, and Announce emotes).
- Tim's in-game check of 0.6.12: cooldown flashes and the proc alert with the raid frames hidden, in a party or raid, in combat.
- Tim's in-game check of 0.6.13: cast a ticked spell in a fight and watch the countdown, then use Preview and move, Save, and Cancel.

## Version standard (Tim, Oct 29, 2026)
- Last number: fixes, wording and polish only.
- Middle number: anything new (feature, tab, setting), once per release; the last number then resets to 0.
- First number: stays 0 until Tim says the addon is finished.

## Where the copies live
- **GitHub:** https://github.com/andrewjackson1812/Forever-Raid-Frames (public). WoW addons live here only.
- **Installed 0.6.10 copy:** `<WoW>/_forever_/Interface/AddOns/ForeverRaidFrames`. That install matches `5889039`, which is the same tree as `main` at `ea287ef`.
- **Claude reviews:** Drive folder `WoW/Claude`. The 0.6.10 PR #2 review is `REVIEW_RAIDFRAMES_0.6.10_PR2_FROM_CLAUDE.md`.
- **Local backup of the previous install:** `<local backup dir>/ForeverRaidFrames_0.6.9_20261212_124804` (0.6.9, 23 files, 573,479 bytes).
