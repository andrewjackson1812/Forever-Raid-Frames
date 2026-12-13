# ForeverRaidFrames 0.6.10: handoff notes

Updated Dec 12, 2026 (EST, 24-hour). Times are 24-hour EST. Key-free.

## Current state
- **Installed:** ForeverRaidFrames 0.6.10, installed Dec 12, 2026 12:48:26 EST after Tim's plain OK (WoW was closed). Live copy: `<WoW>/_forever_/Interface/AddOns/ForeverRaidFrames`.
- **Repo version:** TOC `## Version: 0.6.10`, `## Interface: 16001`, `Core.lua` `F.VERSION = "0.6.10"`. Saved data version stays 9 (no migration). SavedVariables (WTF) were not touched.
- **Install check:** 23 of 23 installed file sha256 values match the 0.6.10 source (GitHub PR #2, branch `cursor/frf-0610-audit-fixes-f968`, commit `58890391144f753b884c2b92a24a69def5614842`). PR #2 merged to `main` Dec 12, 2026 12:49:36 EST at merge commit `ea287eff6632fe93d15dbe42b452da44e5a4aa12` (`ea287ef`). That tree is identical to `5889039`.
- **Review:** Claude's review of PR #2 had 0 must-fix items. S1 to S4 and N1 to N5 were applied at `5889039` before the merge. KEYSCAN PASS, 0 hits.
- **0.6.9** was the minimap tooltip clamp, installed Dec 12, 2026 10:17:25 EST. **0.6.10** is the combat-safety and raid-update pass (secret health, pinned-frame click block, Ret cast check, health vs aura split, private tooltips, drag cancel, boss enemy check, cast bar, group size, key bindings, overflow log, short names).
- **Package:** `ForeverRaidFrames-0.6.10.zip`, 145,672 bytes, sha256 `9dbf830ebf2ed2c7e54ff9234caee8e8e19720f14d3271a682ee1c0b389b049c`, 23 files (`git archive` of the addon folder from `5889039`, same shape as the 0.6.9 zip). The temporary zip and staging folder used for the install were removed afterward.
- **After install:** `AddOns/ForeverAHPrices/Data.lua` is still a symlink to the AH Prices helper's live `Data.lua` and resolves (the target file exists, 1,116,487 bytes).
- **Previous version backup:** 0.6.9, 23 files, 573,479 bytes, at `<local backup dir>/ForeverRaidFrames_0.6.9_20261212_124804`.
- In-game check of 0.6.10 is still open. See Open items.

## What the addon does
Compact raid and party frames for WoW Forever 1.60.1 (Interface 16001). One square per member with a short name, thin health bar, health percent (or deficit) and debuff icons bordered by dispel type. Left-click targets. Paladin click-to-cast spell buttons under each square, Cleanse-only mode, per-player button choice, spell strip on/off. Split groups, cooldown flash and proc alerts, minimap button, on/off switch. Right-click menu on each square: Pin to own frame, Set focus, spell buttons for this player, Pinned frames (up to 10). Since 0.5.0: Ret rotation helper and Pinned only (both off by default), and secure in-combat toggles. Since 0.6.0: boss cast flash, stacked casts, Trash casts toggle, raid announce and Debuffs on me (all off by default). Since 0.6.4: a minimap left-click shows or hides the frames in combat. Since 0.6.6: the floating Raid / Pins buttons are hidden by default. Slash commands `/frf` and `/raidframes`; `/frf help` lists them. Settings are saved per character (`## SavedVariablesPerCharacter: ForeverRaidFramesDB`).

## File layout (23 files)
Load order is in `ForeverRaidFrames/ForeverRaidFrames.toc`: LayoutPlan, RetPlan, BossPlan, Core, Frames, SpellBar, MemberPick, Pins, UnitMenu, PinsPanel, CooldownFlash, ProcAlert, AlertLook, RetBar, SecureToggle, BossAlert, Settings, MinimapButton, IconMenu (all .lua), plus Bindings.xml. Also `README.md` (user-facing notes per version) and `Textures/RaidGroup.tga` (minimap icon).
- RetBar.lua, RetPlan.lua: Ret rotation helper.
- BossAlert.lua, BossPlan.lua: boss cast flash, stacked casts, Debuffs on me.
- SecureToggle.lua: secure in-combat show/hide (Raid / Pins buttons, key bindings, minimap click).
- Bindings.xml: the two key bindings under Key Bindings > Forever Raid Frames.

## Changes in 0.6.8
- With the frames on, clicking "Raid / Pins buttons" in the icon menu (or typing `/frf pinned buttons` or `/frf minimap combat`) in combat no longer restarts the cooldown flash scan at that moment (Claude's 0.6.7 nit). With the frames off it works as in 0.6.7. No saved data changes.

## 0.6.10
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

## Claude's review of 0.6.10 (PR #2)
Claude's review (Drive `WoW/Claude`, `REVIEW_RAIDFRAMES_0.6.10_PR2_FROM_CLAUDE.md`, Dec 12, 2026 12:12 EST): OK to merge and install, 0 must-fix items. Four smaller fixes (S1 to S4) and five nits (N1 to N5) were applied on PR #2 at `58890391144f753b884c2b92a24a69def5614842`: UTF-8-safe name truncation, drag-cancel saves the frame position and skips `StopMovingOrSizing` in lockdown, click-catcher strata `MEDIUM`, private tooltip border and max width, `Bindings.xml` changelog wording, and `HANDOFF.md` checks.

## Checks on 0.6.10
- `luac5.1 -p` on all 19 Lua files: 0 errors. Re-run on the release tree at install time: pass.
- `luacheck` 1.1.2, Lua 5.1: 0 errors, 0 unused, shadow, or unreachable warnings. Remaining warnings are WoW globals (`W113`).
- Bytecode `SETGLOBAL`: 0 across 19 files.
- British-spelling scan of `.lua`, `.md`, `.xml`, and `.toc`: 0 hits.
- `lua5.1 tests/audit_0610.lua`: 14779 checks, 0 failures (14705 per-line forbidden-pattern scans, 74 behavior checks). Covers secret health, percent, cast name, group size, and GetTime; the pin click-catcher; `UNIT_HEALTH` not scanning debuffs; `Enemy` false on nil or secret; empty binding elements; UTF-8 `"Ärwendolïn"`; drag-cancel saving the point and skipping `StopMovingOrSizing` in lockdown; click-catcher strata `MEDIUM`; tooltip border and wrap.
- Package safety: 23 intended files; no tests, no .git, no keys.
- `keyscan --quick` on the release tree (28 files), the zip, and its extraction: KEYSCAN PASS, 0 hits. A second pattern grep found 0 hits.
- Mac install: 23 of 23 installed file sha256 values match the staged 0.6.10 files. `ForeverAHPrices/Data.lua` symlink intact. SavedVariables untouched.

## Checks on 0.6.9 (historical)
- `luac -p ForeverRaidFrames/MinimapButton.lua`: pass.
- Placement script (not committed): 49 checks, 0 failures. Right side, left side, bottom-right, bottom-left, secret, nil, and erroring geometry, a left-half tip that would pass the right edge, minimap effective scale 1.25 against UIParent scale 1 (raw center on the left half of the window, opens left), minimap effective scale 0.8 (raw center on the right half, opens right), and a zero scale (ratio falls back to 1). `SetClampedToScreen(true)` after `BuildTip` and every `ShowTip`. Tooltip parent is `UIParent`.
- `luacheck` 1.1.2 on `ForeverRaidFrames/MinimapButton.lua`: 0 errors, 1 pre-existing warning (`OnDragUpdate` unused argument `self`, unchanged by this fix).

See `CHANGELOG.md` for 0.5.0 through 0.6.10.

## Checks on 0.6.8 (box, changed files + install safety)
raidframes_combat_controls PASS (229 assertions), raidframes_cooldown_flash PASS (45), raidframes_pinned PASS (136), raidframes_off_idle PASS, raidframes_lockdown PASS (9), layout_qc PASS (42), minimap_button PASS, package_safety PASS (23 files), taint PASS, global_taint PASS, luacheck PASS (0 warnings / 0 errors), toc_load_lines PASS (19), toc_interface PASS (16001), american_spelling PASS.

## Install, test, and storage rules
- WoW must be closed. A WoW addon Mac install needs only Tim's plain OK (no code).
- Send addon PRs to Claude for review before installing (Tim, Dec 10, 2026 19:33 EST).
- Test only the change, plus the install-safety checks (file count and hashes, `ForeverAHPrices/Data.lua` still a symlink that resolves, SavedVariables untouched, key scan).
- American spelling in code, comments, and docs.
- Never touch `AddOns/ForeverAHPrices/Data.lua`. After every install, confirm that file is still a symlink and that the link resolves.
- Never overwrite WTF (SavedVariables) files.
- Storage (Tim's standing rule, Dec 12, 2026): WoW addons live on GitHub only. Drive folder `WoW/Claude` is used for Claude review markdown files.

## Version history
Fuller notes for each version are in `CHANGELOG.md`. Install times for 0.6.0 through 0.6.7 were not recorded.

| Version | What changed | Install on Tim's Mac |
|---|---|---|
| 0.3.2 | Cyan Cleanse glow; spell buttons on/off | installed Dec 9, 15:03 EST |
| 0.4.0 | Right-click menu, pinned frames (up to 10), Set focus | skipped on the Mac |
| 0.4.1 | Options 760x560 plus Slash commands window; pin fixes | skipped on the Mac |
| 0.4.2 | Pins window top-edge test; FitToPins unit fix | installed Dec 10, 2026 11:52:14 EST |
| 0.5.0 | Ret rotation helper; Pinned only; secure in-combat toggles; review fixes | installed Dec 11, 2026 02:10:54 EST |
| 0.6.0 | Boss cast flash (off by default) | install time not recorded |
| 0.6.1 | Stacked boss casts, Trash casts toggle, Debuffs on me strip | install time not recorded |
| 0.6.2 | Fixes from Claude's 0.6.1 review | install time not recorded |
| 0.6.3 | Buttons cast on mouse release | install time not recorded |
| 0.6.4 | Minimap left-click toggles frames in combat | install time not recorded |
| 0.6.5 | Secure click button follows the icon after scale changes | install time not recorded |
| 0.6.6 | Raid / Pins buttons hidden by default | install time not recorded |
| 0.6.7 | Fixes from Claude's 0.6.6 review | install time not recorded |
| 0.6.8 | Cooldown flash scan no longer restarted by the Raid / Pins buttons change in combat with the frames on | installed; box hash list saved Dec 11, 2026 15:49 EST |
| 0.6.9 | Minimap tooltip clamped to the screen; opens left on the right half and upward near the bottom; Claude's N1 to N4 cleanup | installed Dec 12, 2026 10:17:25 EST |
| 0.6.10 | Combat safety and raid-update pass: secret health, pin click block, Ret cast check, health vs aura split, private tooltips, drag cancel; Claude's S1 to S4 and N1 to N5 | installed Dec 12, 2026 12:48:26 EST (23/23 files matched) |

## Open items
- Tim's in-game check of 0.6.10: combat health bars, a stale pinned frame after a raid swap in combat (clicks should do nothing until the right player is back), and long or accented names in compact squares.

## Version standard (Tim, Oct 29, 2026)
- Last number: fixes, wording and polish only.
- Middle number: anything new (feature, tab, setting), once per release; the last number then resets to 0.
- First number: stays 0 until Tim says the addon is finished.

## Where the copies live
- **GitHub (the addon):** https://github.com/andrewjackson1812/Forever-Raid-Frames (public). WoW addons live here only. `main` is 0.6.10 at `ea287eff6632fe93d15dbe42b452da44e5a4aa12`.
- **Claude reviews:** Google Drive folder `WoW/Claude` holds Claude review markdown files. The 0.6.10 PR #2 review is `REVIEW_RAIDFRAMES_0.6.10_PR2_FROM_CLAUDE.md`.
- **Installed copy:** `<WoW>/_forever_/Interface/AddOns/ForeverRaidFrames` (0.6.10).
- **Local backup of the previous install:** `<local backup dir>/ForeverRaidFrames_0.6.9_20261212_124804` (0.6.9, 23 files, 573,479 bytes).
