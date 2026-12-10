# ForeverRaidFrames 0.4.2: handoff notes

Written Dec 10, 2026 (EST, 24-hour) by Grok Bey. Key-free. Times are 24-hour EST.

## Current state
- **Installed on Tim's Mac:** ForeverRaidFrames 0.4.2, installed Dec 10, 2026 11:52:14 EST with `install_frf_0420.sh` (exit 0). Previous installed version: 0.3.2.
- **Where:** `/Volumes/WoW/World of Warcraft/_forever_/Interface/AddOns/ForeverRaidFrames` (the WoW Forever install on the external SSD; Battle.net DefaultInstallPath `/Volumes/WoW`).
- **Package:** `ForeverRaidFrames-0.4.2.zip`, 83,665 bytes, sha256 `e9834992b3bbbf359a463a050cc5735176ed2ccc1d7f826bba426e3fcd2f3644`, 17 files.
- **Verified after install:** installed folder identical to the zip (`diff -r`), all 17 per-file sha256 match; TOC `## Version: 0.4.2`, `## Interface: 16001`; ForeverAHPrices/Data.lua symlink unchanged and resolves; ForeverRaidFrames SavedVariables (7 files) unchanged; the other 16 addons unchanged; Raid Frames still matched the 0.4.2 zip after the Notes 0.14.2 install.
- **Backups on the Mac:** `/Users/tim/WoWAddonBackups/ForeverRaidFrames_backup_0.3.2_2026-12-09_1930` (made by Grok Bey) and `/Users/tim/WoWAddonBackups/ForeverRaidFrames_0.3.2_20261210_115214` (made by the installer). Both are 0.3.2 and identical.
- **In game:** not yet checked. Tim's in-game screenshots are still owed (list under Open items).

## What the addon does
Compact raid and party frames for WoW Forever 1.60.1 (Interface 16001). One square per member with a short name, thin health bar, health percent (or deficit) and debuff icons bordered by dispel type. Left-click targets. Paladin click-to-cast spell buttons under each square (spells line and blessings line), Cleanse-only mode, per-player button choice, spell strip on/off. Split groups, cooldown flash and proc alerts (in combat, party/raid only), minimap button, on/off switch. Since 0.4.0: a right-click menu on each square with Pin to own frame, Set focus (secure button out of combat; Ctrl + right-click in combat), spell buttons for this player, and Pinned frames (up to 10 separate pinned frames, saved as screen fractions). Slash commands `/frf` and `/raidframes`; `/frf help` lists them. Settings are saved per character (`## SavedVariablesPerCharacter: ForeverRaidFramesDB`, saved data version 5).

## File layout (17 files)
| File | What it is |
|---|---|
| ForeverRaidFrames.toc | Load list, Interface 16001, Version 0.4.2 |
| Core.lua | Events, saved data, slash commands, version string |
| Frames.lua | The member squares and grid |
| LayoutPlan.lua | Shared layout planner (live UI and layout_qc) |
| SpellBar.lua | Click-to-cast spell and blessing buttons, Cleanse glow |
| MemberPick.lua | Per-player spell button choice |
| Settings.lua | Options window and the Slash commands window |
| IconMenu.lua, MinimapButton.lua | Minimap button and its menu |
| CooldownFlash.lua, ProcAlert.lua, AlertLook.lua | Cooldown flash, proc alert, alert size/opacity/place |
| Pins.lua, PinsPanel.lua | Pinned frames and the Pinned frames window |
| UnitMenu.lua | Right-click menu on a square (pin, Set focus) |
| README.md | User-facing feature notes per version |
| Textures/RaidGroup.tga | Minimap button icon |

## Build, test and install
- **Checks:** shared kit `/workspace/wow_addon_checks`, `run_all.sh <addon folder>`. Per Tim's rule (Dec 7, 2026), for an update run only the checks for the changed files plus the install-safety checks: `package_safety` (KEYSCAN), `toc_load_lines` (and TOC interface), `luacheck`, `american_spelling`, and the Data.lua link check. Named checks: `python3 /workspace/wow_addon_checks/tools/run_named.py <addon> package_safety toc_load_lines luacheck american_spelling`.
- **Install-safety results on the 0.4.2 zip (box, Dec 10, 2026 11:48 EST):** package_safety PASS (17 intended files), toc_load_lines PASS (14 load lines), luacheck PASS (0 warnings / 0 errors, 14 files), american_spelling PASS. The kit's ahprices_data_link check SKIPs (no ForeverAHPrices in this zip); the Data.lua link was checked on the Mac after install.
- **Installer:** `install_frf_0420.sh <ForeverRaidFrames-0.4.2.zip> <.../Interface/AddOns>`, with `ForeverRaidFrames-0.4.2.SHA256SUMS` next to the zip. It checks the zip sha, refuses anything outside `ForeverRaidFrames/`, makes its own copy-only backup in `~/WoWAddonBackups/`, copies files one by one (never through a symlink), then verifies hashes, TOC 0.4.2 and the Data.lua link. It does not touch WTF.
- **Install rules:** WoW must be closed. A WoW addon install needs only Tim's plain OK (no code).
- **Data.lua symlink rule:** `AddOns/ForeverAHPrices/Data.lua` is a symlink to `/Users/tim/ForeverAHPrices/live/AddOns/ForeverAHPrices/Data.lua`. Never delete or replace it; after every install check it is still that link and resolves.
- **SavedVariables:** never overwrite WTF files.

## Version history
| Version | What changed | Install on Tim's Mac |
|---|---|---|
| 0.2.0 | Paladin spell buttons, removable-debuff outline, split groups, cooldown flash, proc alerts | GitHub commit 3866da15 (Dec 9) |
| 0.3.0 | Squares about 20% bigger; Cleanse only | not installed on its own |
| 0.3.1 | Two button rows; fixes | not installed on its own |
| 0.3.2 | Cyan Cleanse glow; spell buttons on/off | installed Dec 9, 15:03 EST |
| 0.4.0 | Right-click menu, pinned frames (up to 10), Set focus; window places as screen fractions | skipped on the Mac |
| 0.4.1 | Options 760x560 plus separate Slash commands window; single name on pins; pins window fits its list; Set focus combat backstop | skipped on the Mac |
| 0.4.2 | Pins window top-edge test; FitToPins unit fix (lesson 81); installer renamed `install_frf_0420.sh` | installed Dec 10, 2026 11:52:14 EST |

Claude's review of 0.4.2 (REVIEW_RAIDFRAMES_0.4.2_FROM_CLAUDE.md, Dec 9): "ready to install after Tim's plain OK", all 3 of his 0.4.1 notes fixed, nothing new found.

## Open items
- In-game checks owed by Tim (screenshots), from Claude's 0.4.2 review: options window 560 tall; the Slash commands window; the pins window resizing while its top edge stays put; a single name on pinned frames; Ctrl + right-click focus in combat with nothing left on screen after the fight; main and split windows did not move.
- Rule-25 cleanup and historian App Notes are held until Tim's in-game check.

## Version standard (Tim, Oct 29, 2026)
- Last number: fixes, wording and polish only.
- Middle number: anything new (feature, tab, setting), once per release; the last number then resets to 0.
- First number: stays 0 until Tim says the addon is finished.

## Where the copies live
- **Drive WoW › Claude** (folder id `1wNj41pLYZ1NYNvdF13YMTtiEjEEa412K`): `ForeverRaidFrames-0.4.2.zip` id `1ss8hYPis57pNiIvT5SmBam6RLXPKhv9X` (83,665 bytes); `CHANGELOG_0.4.2.md` id `1Zb0XfLlSpW34mlfryiyVSWeINVfIvPXN`; `REVIEW_RAIDFRAMES_0.4.2_FROM_CLAUDE.md` id `1Ggn8r_ImRswDjpsZrsb3qMjqhqKJU20Q`.
- **Drive Apps › WoW Addons:** see the Drive listing recorded in Grok Bey's report for this release.
- **GitHub:** https://github.com/andrewjackson1812/Forever-Raid-Frames (public). Before this release its main branch was 0.3.2, commit `1c96c84d13ce189c71e4e0a06eefe322325f15c1`.
- **Box:** `/workspace/frf_042` (deliver/, checks/, pkg/).
