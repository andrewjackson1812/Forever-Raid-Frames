# Changelog

## 0.8.3 (Prot HUD holder-error log bounds)
- Holder-read error text is capped at 200 bytes before the throttle
  lookup and the log write. A cut that lands inside a multi-byte character
  drops the partial UTF-8 sequence.
- Holder-read errors write at most 16 log lines per minute, so a long storm
  of distinct errors cannot push every other diagnostic line out of the log.
- When logging is off, the holder-error logger returns before it builds a
  message, prunes the throttle table, or counts a write.
- Tests: tests/prot_hud_080.lua.

## 0.8.2 (Prot HUD holder-read nits)
- Nameplate holder reads reuse one file-level `ReadHolder` function, so
  `PlateHolderInfo` no longer allocates a closure on every call. The shared
  name cache, `ClearNameRead` on both outcomes, and the `UnitKey` tank match
  stay the same.
- If that holder read hits a Lua error, the plate still shows no holder, and
  the error is written to the diagnostic log at most once per 10 seconds per
  distinct message. Secret errors use a fixed plain message. The throttle
  table and the number of log writes stay bounded. Nothing is printed to chat.
- Comments record that `nameReadName` and `nameReadRealm` may hold secret
  values for one `PlateHolderInfo` call only, must never be compared, joined,
  saved, or read outside `Plain`, and are wiped by `ClearNameRead`.
- Tests: tests/prot_hud_080.lua.

## 0.8.1 (Mana consumable reminders)
- Two reminder icons, Major Mana Potion (item 13444) and Dark Rune (item 20520),
  use the same gold glow as a spell-ready cooldown icon. Textures come from the
  item at runtime.
- An icon shows only when mana is at or below the threshold (default 80%), the
  item is in your bags, and that item is off cooldown. The default also requires
  combat in a party or raid, matching the cooldown alerts. Drinking hides that
  icon until its own cooldown ends. Secret mana or cooldown values hide the icon.
- Each icon moves and resizes on its own. Move HUD Boxes and the out-of-combat
  box preview show both boxes. Reset position restores the default places.
- The Cooldowns tab has a Mana Consumable Reminders card: potion and rune
  toggles, the party/raid combat option, the mana threshold, and icon size
  sliders. Missing saved keys default to on, 80%, and size 56.
- Tests: tests/mana_remind_081.lua.

## 0.8.0 (Protection Paladin tank HUD)
- New Prot tab in the 760 x 620 `/frf` window. Paladin only. It shows
  automatically in Protection, or when Righteous Fury is up, and a manual
  toggle can keep it on. Other classes see nothing and register no events.
- Ten tank tools, all visual, never auto-cast: priority strip with ST / AoE /
  Off-Tank modes and a Seal of Fury taunt guard; missing Righteous Fury, Aura
  and Seal warnings; Holy Shield charges and the 2 Holy Strike window;
  defensive cooldowns with a Forbearance lock (Lay on Hands stays free);
  threat lead and a Mob on Healer alert that scans party1-4 or raid1-40 by
  role; mana pacing; out-of-combat pre-pull checklist; weapon skill and
  Defense warnings; target-of-target and a 6 second bubble-taunt timer;
  optional post-fight summary with no combat log.
- Idea 11: each enemy nameplate in combat with your group can show a colored
  threat dot (green safe, amber slipping or status 2, red lost) and optional
  threat % and holder name. Secret or missing threat hides the marker.
- Every HUD piece is movable while unlocked and resizable from the Prot tab,
  with an icon-size option for the spell strip. Places and sizes save per
  character. Reset Positions restores the defaults. Nothing moves or resizes
  in combat; the change waits until combat ends. `/frf prot unlock` and
  `/frf prot lock` do the same.
- `/frf prot probe` prints Holy Shield aura data, threat API returns in the
  current group, weapon skill, Defense, target-of-target plainness, and
  nameplate threat values.
- Review fixes: player-only power events, dirty-flag ticks, scale-safe places,
  equipped-weapon skill, recycled nameplates, Paladin-only unlock, and HUD
  pieces that follow the approved mockups.
- Re-review fixes: priority-strip labels sit between the title and the icons,
  a secret Righteous Fury read keeps the last known value, nameplate remove
  clears cached threat, and Unknown group names re-resolve.
- Picked tanks on the Prot tab: check group members, or use `/frf prot tank`,
  `/frf prot tanks`, and `/frf prot tanks clear`. The list overrides role and
  Main Tank for the Prot HUD loose-aggro alarm only. It lasts for the current
  group, survives `/reload` in that group, and clears when you leave.
  A party that converts to a raid keeps the picks. A picked co-tank holding
  your target shows CO-TANK — SAFE and does not count as an aggro loss.
- Tests: tests/prot_hud_080.lua.

## 0.7.2 (Honor bar hide after a battleground)
- With `Hide PvP Honor bar` on, leaving a battleground no longer leaves an empty
  segmented status-bar frame on screen. Forever 1.60.1 shows Honor while
  `C_PvP.IsActiveBattlefield()` is true. The addon holds that container at
  alpha 0. On leaving, Honor is no longer wanted, so WoW sets `shownBarIndex`
  to None. Because alpha 0 looks not visible to
  `StatusTrackingBarContainerMixin:SetShownBar`, WoW skips the fade-out that
  would hide the container. 0.7.1 then restored alpha 1 on that empty frame.
- The addon now keeps a shown container with `shownBarIndex` None at alpha 0
  until it shows XP, reputation, or Honor again, Edit Mode opens, or the
  option goes off. Turning the option on also hides a leftover empty frame.
  Turning it off does not reveal an empty frame, and still restores a wanted
  Honor, XP, or reputation bar.
- Fade-in still re-hides Honor on `OnFinished`. A one-shot `C_Timer.After(0)`
  re-applies the hide if the client writes `setToFinalAlpha` after those
  scripts. Fade-out and max-level fade-out `OnFinished` use the same pass.
- Hide still uses `SetAlpha(0)` only. The addon never calls `Hide()` or
  `Show()` on Blizzard status bars, never writes fields on them, and with the
  option off still never reads or writes those bars.
- Tests: tests/hide_bg_honor_bar_072.lua.

## 0.7.1 (Hide PvP Honor bar everywhere)
- `Hide PvP Honor bar` now hides WoW Forever 1.60.1 Status Bar 1 (`Honor 0 / 5500`)
  everywhere when the option is on: cities, the open world, dungeons, raids,
  battlegrounds, and arenas. Forever can show that bar in cities when Honor is
  watched as experience.
- The Honor bar is identified first by `shownBarIndex` / `barIndex` 2
  (`BarsEnum.Honor`), with the existing name and overlay-text checks as fallbacks.
- The unidentified Status Bar 1 fallback still hides only inside battlegrounds
  and arenas, so an XP or reputation bar outside those instances stays visible.
  Switching a container from Honor to XP or reputation restores alpha at once.
- Hide still uses `SetAlpha(0)` and restore still uses the saved prior alpha.
  The addon never calls `Hide()` or `Show()` on Blizzard's status bar container
  and never writes fields on those frames. `FadeInAnimation` `OnFinished` re-hides
  the Honor bar if Blizzard fades it back in while the option is on.
- If the first hide lands while FadeInAnimation is playing or GetAlpha is 0,
  the saved restore alpha is 1, so turning the option off or opening Edit Mode
  brings Status Bar 1 back.
- Tooltip and `/frf honorbar` help now say the bar is hidden everywhere.
- Tests: tests/hide_bg_honor_bar_0622.lua.

## 0.7.0 (tabbed options window)
- `/frf` is one opaque 760 x 620 window with six tabs: Home, Cooldowns, Boss,
  Debuffs, Range, and Raid Frames. Each tab is built the first time it is shown.
- Home lists Cooldown & Proc alerts, Boss & Dungeon Callouts, Raid Debuff Focus,
  8-yard Range, and Hide PvP Honor bar, plus the single
  `Show alert boxes out of combat` checkbox.
- Slash commands stay in the existing 560 x 604 window, opened from Home.
- The minimap right-click menu has eight rows: Options, four HUD toggles,
  Hide PvP Honor bar, Move HUD boxes, and Raid / Pins buttons. Left-click still
  shows or hides frames.
- Move HUD boxes hides the options window, shows only tools that are on, saves
  each drag at once, and ends on Done moving or combat start. `/frf move`
  starts or stops it. The Range indicator can be placed even with no target.
- `/frf flash`, `/frf boss`, `/frf debuffs`, and `/frf range options` open the
  matching tab. Last tab is saved as `db.optionsTab`. Saved data version stays 9.
- Raid Debuff Focus no longer scans the player twice in a raid, ignores
  nameplate and target `UNIT_AURA` events, and caches the unit list.
- Range marks are cleared once when they turn off, not on every 0.5 s tick.
- `/frf off` now says alerts, callouts, and range checks keep running.
- Tests: tests/ui_efficiency_0700.lua.

## 0.6.22 (Hide BG Honor bar)
- Optional `Hide BG Honor bar` checkbox in `/frf`, off by default. It hides
  WoW Forever 1.60.1 Status Bar 1 (`Honor 0 / 5500`) inside battlegrounds and arenas
  and restores the bar when you leave, open Edit Mode, or turn the option off.
- Hide uses `SetAlpha(0)` and restore uses the saved prior alpha. The addon
  never calls `Hide()` or `Show()` on Blizzard's status bar container.
- `/frf honorbar` toggles the option; `/frf honorbar on|off` sets it.
- Tests: tests/hide_bg_honor_bar_0622.lua.

## 0.6.21 (opaque config windows)
- Every ForeverRaidFrames config window, sub-window, and dropdown menu now
  uses a fully opaque dark background (`0.07, 0.08, 0.11, 1.0`), a visible
  border, and a header divider so stacked panels stay readable.
- Live HUD frames keep the user's opacity slider: raid frames, On CD box,
  Available box, Boss & Dungeon Callouts, Raid Debuff Focus, and their
  out-of-combat preview boxes are unchanged.
- Config windows call `SetToplevel(true)`. Clicking a window brings it in
  front of the other ForeverRaidFrames config windows.
- Opening `/frf flash`, `/frf boss`, `/frf debuffs`, `/frf pins`, or the
  slash-commands window while `/frf` is open places the sub-window beside
  `/frf` when the screen is wide enough. A narrow screen stacks it on top
  with a slight offset and a higher frame level.
- `/frf flash` spell rows use subtle alternating shading and a column
  divider. Layout lint stays clean and the window stays under 820 px.
- Claude PR #15 R2: at 16:9 UI width, `/frf` slides left so a sub-window
  can sit beside it (S1); `RaidDebuffZoneKey` is read once per scan (S2);
  flash row shading no longer overlaps and stays aligned across columns
  (N1); custom name-only debuffs match outside raid zones (N2); the stack
  fallback offsets from `/frf` (N3).
- Tests: tests/opaque_options_0621.lua.

## 0.6.20 (Raid Debuff Focus)
- New optional Raid Debuff Focus window (`/frf debuffs`, Off by default).
  Each row shows the spell icon, spell name, `On: <player>`, remaining
  time, and a dispel/type color border.
- The window is movable by left-drag (`db.raidDebuffs.pos`,
  `SetDontSavePosition(true)`), scalable from 50% to 200% in 10% steps,
  and shows 1 to 10 rows (default 5). `Reset window place` restores the
  default spot.
- `/frf debuffs` lists WoW Forever raids: Hyjal Summit, Barrow Deeps,
  Molten Core, Onyxia, BWL, ZG, AQ20, AQ40, and Naxx. Each raid has a
  curated boss-debuff checklist and a custom spell ID or name add/remove.
- `Show box out of combat` is the same `showBoxesOoc` switch as
  `/frf flash` and `/frf boss`. Out of combat it shows a labeled,
  draggable placeholder with 3 sample rows. Combat start hides the
  placeholder and switches to live tracking.
- Plain aura names and ids filter against the checked list. If Forever
  1.60.1 marks those values secret, the scan falls back to
  `HARMFUL|RAID_IN_COMBAT` and displays the aura with `SetText` /
  `SetTexture`.
- Claude PR #14: unused checklist checkboxes and remove buttons hide on
  short raid tabs (M1); curated boss labels and non-debuffs cleaned up
  (S1); focus rows use a 2 px color border (S2); checked debuffs match
  across every raid tab, and the tab follows the current raid zone (S3);
  combat scans run only when the aura list is dirty (SG1).
- Claude PR #14 follow-ups: Sapphiron Life Drain ID 28542 (F1); name
  matching only inside the current raid, spell ID only outside (F2);
  dirty scans capped at about 4 per second (F3); AQ40 zone name
  `Ahn'Qiraj Temple` (N1).
- Tests: tests/raid_debuff_focus_0620.lua.

## 0.6.19 (out of combat boxes, On CD look, and spell picks)
- `/frf flash` and `/frf boss` share a `Show boxes out of combat` checkbox.
  Default is Off. Turning it on out of combat shows labeled, bordered,
  left-draggable placeholders for the On CD box, the Available box, and
  the Boss & Dungeon Callouts box (plus the debuffs strip when Debuffs on
  me is on). Dragging a box saves its real place at once.
- Combat start hides those placeholders so live alerts take over. Combat
  end restores them if the checkbox is still on. Preview and move hides
  them while the preview is open.
- The On CD box has its own size and opacity (`db.flash.look.countdown`,
  default 100% / 100%), separate from the Available box.
- `/frf flash` Look rows: On CD box, Available box, Boss & Dungeon
  Callouts, and Proc popup, each with size and opacity `-` / `+`.
- Each spell has separate `On CD` and `Avail` checkboxes. A legacy
  `db.flash.spells[key]` boolean still fills both picks. On CD controls
  the countdown. Avail controls the ready flash and ready sound.
- Tests: tests/cd_ooc_boxes_0619.lua.
- Claude PR #13: style changes hide leftover boss `oocTag` (M1); hiding
  OOC boxes leaves an out-of-combat Test flash alone (S1); locking Resize
  and ending a Test restore the placeholders (S2); spell rows and the help
  box keep their breathing room (S3); OOC labels use a plain hyphen (SG4).

## 0.6.18 (ready flash stays until used)
- When a tracked cooldown becomes ready in combat, the bigger ready flash
  stays on screen at full opacity until that spell is used. Default is On.
- `/frf flash` has a `Stay until used` checkbox. Turning it off restores
  the 1.2 s fade, including the fade pause while the flash is dragged.
- Casting the spell, `UNIT_SPELLCAST_SUCCEEDED`, disabling the spell,
  leaving combat, leaving the group, turning alerts off, opening preview,
  or login/reload clears the staying flash. If another ready spell is
  still waiting, that spell is shown without replaying its sound.
- The Cooldowns `Test` button still uses the timed 1.2 s fade out of combat.
- The staying flash remains movable with LeftButton and saves its place
  on drag stop.
- Claude PR #12: an in-combat Test fade restores a waiting ready flash
  (S1); the flash hit rect is inset to the 56 px icon (S2); the Cooldowns
  window keeps 2 px between Look rows and breathing room above the help
  text (S3).
- Tests: tests/cd_stay_ready_0618.lua.

## 0.6.17 (optional cooldown ready sounds)
- Each tracked spell in Cooldown Alerts can play an optional sound when it
  finishes cooldown and becomes ready. Default is Off for every spell.
- Choices: Off, Ready Check, Raid Warning, Alarm Clock, Map Ping, Level Up,
  Bell / Auction, Tell / Whisper. Playback uses `PlaySound(kit, "Master")`
  in `pcall`, with Classic / Forever 1.60.1 numeric fallbacks.
- Per-spell sound keys persist in SavedVariables (`db.flash.sounds`) and
  unknown keys normalize to Off on `/reload` and `InitDB`.
- The Cooldowns panel shows a `Sound: …` cycle button and a Play button on
  each spell row. Cycling previews the new sound. Play plays the current
  sound, or nothing when Off.
- Ready sounds fire only on a real cooldown-to-ready alert: not on login
  or reload when the spell is already ready, and not on GCD-only reads.
  A 1.75 s per-spell gap stops double playback. Live ready sounds stay
  quiet while alert preview is open.
- Alarm Clock fallback is `12889`. Sound keys normalize once on `InitDB`.
- Tests: tests/cd_sound_0617.lua.

## 0.6.16 (alerts movable at all times)
- Every alert frame can be dragged with LeftButton whenever it is shown: live
  play, combat, test, and preview. No Unlock step.
- Places save to SavedVariables on drag stop and survive /reload and logout.
- Update ticks skip re-anchoring while a frame is being dragged.
- Reset look, boss Reset, and range Reset place still restore defaults.
- The raid frames lock does not lock alerts. Boss Resize still shows grips.
- Claude PR #10 R2: preview Reset look clears `countdownPos`; live Reset look
  re-places a showing countdown row; flash fade pauses while dragging;
  flash/proc are armed once; drag stop saves once; `SetDontSavePosition(true)`
  on armed alerts, including the range indicator.
- Tests: tests/alerts_movable_0616.lua.

## 0.6.15 (8-yard range checks for bosses and players)
- Claude R6 test-runner nit N2: tests/range_0615.lua finds lua5.1, else
  lua when it reports 5.1; with no Lua 5.1 command it skips the 8 child
  checks and prints a message instead of failing them.

- New Range.lua (loaded after BossAlert.lua). Off by default; off creates no
  frames, registers no events and runs no OnUpdate.
- Boss 8-yard indicator (db.range.boss): for a hostile target and
  boss1-boss5, C_Item.IsItemInRange (fallback IsItemInRange) with DBM's Era /
  Forever calibrated items: 8 yd Voodoo Charm 8149, 13 yd Frostwolf Muzzle
  17626 (also 23 / 28 / 33 / 38 / 48 / 103 yd for /frf range). Optional bands
  0-8 / 8-13 / 13+ (bands), "?" when the answer is nil or secret. Warning
  mode (warn) show (default) / inside / outside, optional sound (sound)
  once per warning start. Movable indicator (locked, pos); readings every
  0.5 s only while there is a boss unit or hostile target (or group members
  for the player count), and also while the indicator is unlocked with
  nothing to read, to show the "Range indicator" placeholder (N2).
- Player 8-yard count (players): UnitDistanceSquared when its second return
  is a plain true and the first a plain number (<= 64 = within 8), else the
  8 yd item when allowed, else unknown. Optional orange marks on the raid
  squares and pinned frames (marks).
- Item checks on a unit not known to be hostile are skipped in combat (DBM:
  friendly unit checks only out of combat). CheckInteractDistance is never
  called. UnitInRange is only reported as secret / plain by /frf range.
- /frf range prints every raw reading (all in pcall, safe in combat);
  /frf range options opens the new Range checks window; also boss, players,
  marks, bands, sound on|off, warn show|inside|outside, lock, unlock, reset.
- Options window: "Range checks..." chip. Slash commands window: two range
  rows; row pitch 19 -> 18 so 29 rows fit in 598 px.
- Tests: tests/range_0615.lua (new); version pins bumped to 0.6.15;
  tests/audit_0610.lua also loads and scans Range.lua.
- Boss alerts without a target (Tim, Dec 13, 2026 22:10 EST: "frames doesnt
  announce if i dont have boss targeted"). The cast flash only watched boss1-
  boss5, target and focus, so a boss with no boss unit (old raid bosses such as
  Onyxia) showed nothing unless targeted. BossAlert.lua now also reads enemy
  nameplate units (nameplate1..N): a skull level (-1) or world boss casting on
  a nameplate flashes (any enemy plate with Trash casts on). New setting
  db.bossAlert.nameplates (default true; a 0.6.14 save without it gets true;
  saved data version stays 9). NAME_PLATE_UNIT_ADDED / NAME_PLATE_UNIT_REMOVED
  are registered only while the flash and the setting are both on (off
  registers nothing). ADDED catches a boss already casting (no raid announce);
  REMOVED fades its alert because plate tokens are reused. Dedupe: boss1-boss5
  beat nameplate, nameplate beats target / focus (UnitIsUnit plus the
  same-moment rule; a secret or erroring answer is never compared). A boss-like
  nameplate cast counts as a boss for raid announce (same 5 s throttle and
  chat holds); trash nameplate, target and focus casts still need Announce
  trash (Claude SF1 kept). New: /frf boss status (boss1 exists, boss-like
  plates in range, enemy nameplates setting, casts shown per source, last unit
  that fired), /frf boss nameplates on|off, F.Log "boss" lines naming the unit
  that fired, F.BossPlateUnits. Range.lua: the boss indicator and /frf range
  also read boss-like nameplates (plate events only while the boss indicator
  is on). Boss emotes and whispers are chat events and never needed a target.
- Tests: tests/boss_untargeted_0615.lua (new).
- Claude R4 review fixes (PR #8; Claude reviewed commit 51d93e8, no must-fix):
  - S1: the member-event filter no longer passes "player" (the count never
    includes you) and has no per-event pcall closure; after the type and
    issecretvalue checks it uses plain pattern checks.
  - N2: partypetN and raidpetN no longer pass; only party1-4 / raid1-40.
  - S2: tests/range_0615.lua runs the issecretvalue(unit) branch.
  - N1: HANDOFF names the pushed R3 commit 51d93e8; the R4 line names no
    local hash.
  - R5 N1: tests/range_0615.lua stops the readings again after each
    excluded token, so each token is tested on its own stopped ticker.
- Claude R3 review fixes (PR #8; Claude reviewed commit 1512558):
  - M1: UNIT_HEALTH / UNIT_CONNECTION while the range ticker runs read
    nothing (they only restart a stopped ticker), and units other than the
    player, party or raid are ignored. Before, a stream of health events
    added readings on top of the 0.5 s ticker.
  - S1: PlateBossLike reads UnitClassification once.
  - N1: see the R2 M1 note above.
  - N2: HANDOFF explains why target / focus keep the looser skull-level rule.
  - N3: the R2 commit is named by its pushed hash 1512558.
- Claude R2 review fixes (PR #8; Claude reviewed commit 6707103):
  - M1: a hostile target that is not boss-like (an Onyxia whelp) is listed
    after the boss nameplates, so the range box main line stays on the boss.
    A guard also folds its own plate into the target entry; that case
    should not come up in game, because a plate only lists when it is
    boss-like (Claude R3 N1).
  - M2: a nameplate added mid-cast while the same unit is already shown from
    target, focus or boss1-boss5 does not catch up, so the cast shows once.
    An unknown (secret) UnitIsUnit answer also skips the catch-up.
  - M3: a nameplate that is not boss-like never raid-announces, even with
    Trash casts and Announce trash both on.
  - S1: the nameplate entry label is "Boss plate" (fits the 210 px line).
  - S2: nameplates flash only when boss-like; trash casts come only from
    target and focus.
  - S3: /frf boss status shows nameplateMaxDistance; README says raising it
    helps the nameplate fallback.
  - S4: a nameplate is boss-like only when worldboss, or skull level and
    elite. Target and focus keep the old rule.
  - N1: HANDOFF.md names the R1 commit 6707103 on PR #8.
  - N2: README limits note: on a restricted map a targeted boss and its own
    plate can both be listed.
  - N3: UNIT_HEALTH and UNIT_CONNECTION (only while the player count is on)
    restart the range readings when a member is resurrected or reconnects.
- Claude R1 review fixes (PR #8; Claude reviewed commit f3e8a80):
  - M1: the indicator takes its mouse state from the saved lock setting when
    it is created, so an indicator left unlocked can be dragged right after
    a /reload or login.
  - S1: "Players within 8: ? (in combat)" when nothing is known in combat.
  - S2: dead, ghost and disconnected members are left out of the player
    count (UnitIsDeadOrGhost plain true, UnitIsConnected plain false).
  - S3: no second warning sound within 3 s (RANGE_SOUND_GAP).
  - S4: when your target is one of the boss units (boss2-5 or a boss
    nameplate), that unit is first, so the main line follows it.
  - S5: the indicator's text lines have a width of 210 px inside the 220 px
    box, so a long second line is cut at the box edge.
  - N3: events read at most once per 0.1 s (starting the ticker always
    reads).
  - N4: unlocking while both checks are off creates no indicator frame.
  - N5: the marks label reads "Mark players within 8 (needs the player
    count)".
  - N1, N2, N6: HANDOFF and CHANGELOG updated.

## 0.6.14 (cooldown countdown fixes)
- Claude R6 test nit N1: tests/cd_talents_0614.lua gives ordinary mock
  nodes ranksPurchased equal to their rank (the real-game path), keeps the
  free-node and no-ranksPurchased fallback cases, and checks the fallback.

- Holy Shock base cooldown 30 -> 10 (WoW Forever: every rank is 10 sec).
- Lay on Hands base cooldown 3600 -> 1200 (Forever: 20 min). Blessing of
  Freedom base cooldown 25 -> 20 (Forever: 20 sec). The other ten base
  cooldowns matched Forever and are unchanged.
- Holy Shock lists the Forever rank 1 spell id 1311606, in the cooldown list
  and on the Holy Shock spell button. The Classic ids stay.
- Live cooldown numbers in combat: the countdown row passes
  C_Spell.GetSpellCooldownDuration(spellID, true) straight to a Cooldown
  widget with SetCooldownFromDurationObject, which draws the real time left.
  The addon never reads, compares or does math on the secret time. Every call
  is in pcall. Without the API, or if a call fails, the plain clock is used.
  A live row ends when the spell reads ready, or when the plain clock is past
  its end and the spell no longer reads cooldown. It stays while the spell
  still reads cooldown. The addon's own number is hidden only when the game's
  "Show numbers for cooldowns" option (countdownForCooldowns) is on, because
  the game draws the number only then; with it off, the addon text and the
  plain clock stay.
- Talent cooldowns: talent ranks are read out of combat (trait API, with the
  classic GetTalentInfo as fallback) on login, SPELLS_CHANGED,
  PLAYER_TALENT_UPDATE and TRAIT_CONFIG_UPDATED, and the base cooldown is adjusted: Sacred Duty 1/2
  Divine Shield and Divine Protection -30/-60 sec; Guardian's Favor 1/2
  Blessing of Protection -60/-120 sec; Improved Hammer of Justice 1/2/3
  Hammer of Justice -5/-10/-15 sec; Purifying Power 1/2 Exorcism and Holy
  Wrath -17%/-33%. A learned plain length still wins over the
  talent-adjusted base.
- A plain cooldown length seen out of combat is saved per character
  (db.flash.learned, with the spell id it was learned for) and loaded after a
  /reload. Secret values are never saved.
- The countdown row also ends whenever the spell reads ready, even if the
  clock still shows time left. A Holy Shock cast on a Light's Vigil target
  triggers no cooldown, so no countdown starts.
- Review fixes (Claude R1, PR #7):
  - In combat, isActive true with isOnGCD true ("gcd") no longer counts as
    ready for a spell already on cooldown, so another cast's global cooldown
    does not clear a running countdown or fire a false ready flash. The GCD
    alone still never starts a countdown.
  - If the first read after a cast is the GCD, the countdown starts from the
    time isActive first went true, when the cooldown read follows within
    1.6 s.
  - A talent change clears the saved learned lengths (a respec can change
    cooldowns), only when a tracked talent rank actually changed (R2 S1).
  - A rank change mid-session drops the old in-memory length and loads the
    saved length for the new rank.
- Review fixes (Claude R2, PR #7):
  - M1: the addon's own number is hidden only when the game's "Show numbers for
    cooldowns" option is on (GetCVarBool("countdownForCooldowns") inside a
    pcall). If it is off, missing or errors, the addon text stays, driven by
    the plain clock, and the row ends on the clock as before.
  - M2: a live row no longer ends just because the plain clock ran out. It
    ends when the spell reads ready, or when the clock is past its end and the
    state is not cooldown. Tests call ScanCooldowns and TickCountdowns after the
    clock runs out.
  - S1: on PLAYER_TALENT_UPDATE the ranks are compared with the last read, and
    the saved learned lengths are cleared only when a tracked rank changed. A
    first read, a login or a point in another talent keeps them.
  - S2: new `/frf talents` prints the ranks found. Talents match by spell id
    first (Guardian's Favor 20174, Improved Hammer of Justice 20487), then by
    name; apostrophe variants (', the curly quotes, the accent and the
    backtick) and letter case match. Sacred Duty and Purifying Power have no
    id yet, so they match by name.
  - S3: talents are read only on PLAYER_ENTERING_WORLD, SPELLS_CHANGED,
    PLAYER_TALENT_UPDATE and TRAIT_CONFIG_UPDATED, not on roster updates.
    TRAIT_CONFIG_UPDATED is registered through pcall, so a client without it
    still loads.
  - S4: the duration object also goes on the icon's own swipe (pcall; the plain
    start and length stay as the fallback).
  - N1: the type check on the duration object happens inside the pcall.
  - N2: a talent-adjusted base is rounded to whole seconds (Exorcism 12 and
    10, Holy Wrath 50 and 40).
  - N3: the live widget is the icon size (48) and centered on the old text
    spot, so the game's number is readable. Check its size in game.
  - N4: a GCD start time older than the 1.6 s backdate window is replaced, so
    another spell's GCD cannot backdate a later cooldown.
- Review fixes (Claude R3, PR #7):
  - M1: a live row past the end of the plain clock is no longer ended by a
    global cooldown read on the per-second tick. A "gcd" read counts as
    cooldown there, the same as the scan path. A ready or unreadable state
    still ends it.
  - S1: a talent change is counted only after at least one tracked rank was
    read above 0. If the login read finds the tree with every tracked rank
    still at 0, the real ranks arriving later do not wipe the saved lengths.
  - S2: the rank 2 and 3 talent spell ids are added (Guardian's Favor 20175;
    Improved Hammer of Justice 20488 and 20489).
  - N1: SPELLS_CHANGED no longer reads the talent tree. Talents are read on
    login (PLAYER_ENTERING_WORLD), PLAYER_TALENT_UPDATE and
    TRAIT_CONFIG_UPDATED.
  - N2: a comment in RelayoutCountdowns says why only the first return of
    ApplyLive is used.
  - N3: the /frf talents report reads the tracked ranks once.
- Review fixes (Claude R4, PR #7):
  - M1: taking a cooldown talent you did not have (for example Guardian's
    Favor 0 to 2) clears the saved cooldown lengths again. The login guard
    now skips the change check only when the previous read had no points
    spent anywhere in the tree (tree not loaded yet), not whenever the
    tracked talents were all 0. An empty login read followed by the real
    ranks still keeps the saved lengths.
  - N1: a test checks that first pick.
- Review fixes (Claude R5, PR #7):
  - S1: the login guard counts a talent node as spent by ranksPurchased where
    the game gives that field, and by currentRank otherwise. A free or granted
    node (rank 1, nothing bought) no longer makes the tree count as loaded, so
    the real ranks arriving after such a login read do not clear the saved
    lengths.
  - S2: the first line of /frf talents also says "points spent: yes" or
    "points spent: no".
  - N1: README wording: "When the "Show numbers for cooldowns" game option is
    on, the live numbers show".

## 0.6.13 (cooldown countdown after you cast)

- A spell you ticked in `/frf flash` shows its icon and the seconds left as
  soon as you cast it. Several sit side by side. Each one goes away when its
  cooldown ends, and the usual "ready" flash still plays. The global cooldown
  does not count.
- It follows the same rules as the other cooldown alerts: only in a party or
  raid, only in combat, and it keeps running when the raid frames are hidden.
  Leaving combat hides the countdown. If the cooldown is still running when
  the next fight starts, the time left comes back.
- "Show countdown after cast" is on until you turn it off. That choice is
  saved on this character. With it off, the ready flash still works.
- "Preview and move" (`/frf flash preview`, `/frf alerts move`, and the
  minimap row) opens the flash panel and puts a sample countdown, a sample
  ready flash, and a sample proc on screen. Drag them, and change Size and
  Opacity, before you click Save. Cancel, or closing the panel, puts the old
  look back. Starting a fight also closes the preview and keeps the last save,
  so an unsaved look never goes live in combat. Preview and move works out
  of combat.
- In a fight the cooldown's duration and start are secret, so the countdown
  uses the time you cast it and the last plain length it saw out of combat,
  or that spell's base cooldown. It ends when the spell reads ready. The
  countdown row hangs under the ready flash.

## 0.6.12 (cooldown alerts work with the frames hidden)

- Cooldown flashes and proc alerts no longer stop when the raid frames are
  hidden or turned off. They use their own events. Turning the frames on or
  off does not change the alert switch, and turning the alerts on or off does
  not change whether the frames are shown.
- The switch is the existing Alerts on control, `/frf flash on` and
  `/frf flash off`, a checkbox in Options ("Cooldown and proc alerts (work
  with frames hidden)"), and a minimap menu row "Cooldown alerts: on/off".
- They still flash only in combat, and only in a party or raid. With the
  alerts off, nothing is registered and no timer runs. With the frames off,
  the squares still do not update and raid auras are not read.
- No saved data version change. Saved data version stays 9.
- With the frames hidden, a refused buff read still clears when combat ends
  or on a loading screen, so a proc can show in the next fight.
- Those events register only for a class that has cooldown or proc alerts.
  Other classes register nothing while the frames are hidden.
- The Options checkbox reads "Cooldown alerts (also with frames hidden)" and
  sits beside "Show only dispellable debuffs". Turning the alerts off says
  only that they are off.

## 0.6.11 (raid boss emotes and whispers)

- Boss emotes, off by default. When on, `CHAT_MSG_RAID_BOSS_EMOTE` and
  `CHAT_MSG_RAID_BOSS_WHISPER` flash in the boss alert slots and play the alert
  sound (same 2 second gap as a cast). When off, those two events are not
  registered.
- Random creature emotes are not watched. `CHAT_MSG_MONSTER_EMOTE` is not
  registered.
- A plain emote such as `"%s takes in a deep breath..."` from Onyxia is shown
  as "Onyxia takes in a deep breath...". A line with no `%s` is shown as the
  boss name, a colon, and the text. A whisper uses the same line and an urgent
  red badge. Each one stays up for 4.5 seconds, then fades.
- If the emote text is a secret value, it is passed straight to the alert and
  is not formatted, compared, or saved. The sender, plain or secret, is shown
  in the header when there is one. If the text is plain and the sender is
  secret, a `%s` in the text becomes "The boss" and the secret sender is shown
  in the header. An empty sender with `%s` also becomes "The boss", so the
  line does not start with a space. The alert still flashes.
- Whispers never raid-announce. Emotes raid-announce only when raid announce
  is on and Announce emotes is checked (off by default). The message is still
  only the saved text, never the emote or the boss name. It still requires a
  raid, still waits 5 seconds between sends, and still holds the send while
  chat is locked. Three real send errors turn announce off. Holds do not count.
- Compact and Edge styles now show a "casting" / "channeling" badge on casts.
  The caster name line is a little narrower so the badge fits (Compact 190 to
  116 px, Edge 260 to 176 px).
- `/frf boss emotes on` and `/frf boss emotes off`. `/frf boss testemote`, and
  Test Emote in the Boss alerts window, preview a breath emote and a whisper
  without sending a raid message. The preview works while boss emotes are off.
- Reset keeps Boss emotes on or off, the same as Debuffs on me.
- No saved data version change. Saved data version stays 9. A save without the
  new key stays off.

## 0.6.10 (combat safety and raid-update cost)

- Health and health percent in combat no longer truth-test values the game
  marks secret. A secret value is handed to the health bar as-is. A missing
  value becomes 0 or 1. The same rule covers group size and GetTime.
- A pinned frame whose unit token changes person during combat covers the
  health square and the spell buttons with a click blocker, so a click cannot
  target or heal the new occupant. The blocker goes away when the pinned
  player is back on that unit. The secure unit attribute is not changed in
  combat.
- The Ret helper treats a secret cast name as "casting" and does not compare
  the raw name to nil.
- Health events update the bars only. Debuff icons are read on aura events,
  and still on a full refresh (roster, layout, opening the frames).
- Button mouseover text uses the addon's own tooltip, not the game's tooltip,
  including in combat.
- Dragging the main window or a split group stops when combat starts.
- A target whose enemy check is secret is not treated as an enemy by the boss
  cast flash. A secret cast bar does not call SetValue again after the client
  refuses it.
- Key binding descriptions moved to XML comments.
- A raid group with a sixth player is reported in `/frf log` instead of
  disappearing quietly. Long names in the compact squares are shortened so
  they stay clear of the percent.
- No saved data changes. Saved data version stays 9.

## 0.6.9 (minimap tooltip stays on screen)

- The minimap button tooltip is clamped to the screen. When the button is on
  the right half of the window, or opening to the right would run past the
  window edge, the tooltip opens to the left. Near the bottom of the screen
  it opens upward. The button's position is converted into the window's scale
  first, so a scaled minimap still picks the side that stays on screen. If
  the button position cannot be read, it opens to the left, which fits the
  default minimap in the top-right corner. No saved data changes.

## 0.6.8 (cooldown flash while the frames are on)

- With the frames on, clicking "Raid / Pins buttons" in the icon menu (or
  typing `/frf pinned buttons` or `/frf minimap combat`) in combat no longer
  restarts the cooldown flash scan at that moment (Claude's 0.6.7 nit). With
  the frames off it works as in 0.6.7. No saved data changes.

## 0.6.7 (fixes from Claude's 0.6.6 review)

- With the frames turned off, clicking "Raid / Pins buttons" in the icon menu
  (or typing `/frf pinned buttons` or `/frf minimap combat`) in combat now
  applies as soon as combat ends, not only after a later `/reload`.
- Drag (reverts the 0.6.6 change): if you are still holding the minimap icon
  in a drag when combat starts, the drag mark is cleared as before, so the
  first real in-combat left-click on the icon toggles the frames.
- In combat, the chat lines for `/frf off` and `/frf pinned` now say to
  left-click the minimap icon, use the key bindings (Key Bindings > Forever
  Raid Frames), or show the Raid / Pins buttons from the icon menu. No saved
  data changes.

## 0.6.6 (Raid / Pins buttons hidden by default, icon menu row)

- The two floating "Raid" and "Pins" buttons (top left of the screen) are now
  hidden by default. Right-click the minimap icon and click the new row
  "Raid / Pins buttons: off" to show them; it then reads
  "Raid / Pins buttons: on". `/frf pinned buttons` still does the same. A save
  where the buttons were shown only because that was the default hides them; a
  save where you hid them with `/frf pinned buttons` stays hidden. In combat the
  change is saved and applied when combat ends.
- Minimap left-click in combat, the "Toggle raid frames" and "Toggle pinned
  only" key bindings (Key Bindings > Forever Raid Frames) and the minimap icon
  work as before, so the frames can still be turned on and off in combat with
  the buttons hidden.
- Drag (Claude's 0.6.5 nit N3): if you are still holding the minimap icon in a
  drag when combat starts, letting go no longer toggles the frames.

## 0.6.5 (minimap click in combat follows the icon)

- Fix (Claude's 0.6.4 review): the invisible secure button that makes the
  minimap left-click work in combat now moves with the icon when the UI scale or
  the game window size changes, and is placed again as each fight starts, so
  the in-combat click keeps working without a `/reload`. A drag you let go of
  just before combat can no longer swallow the first in-combat left-click.
  This uses three game events on a tiny frame of its own (UI scale, window size,
  combat start); it reads no unit data, and it is removed with
  `/frf minimap combat off`. No saved data changes.

## 0.6.4 (on and off in combat from the minimap icon; Set focus fix)

- On and off in combat, on by default: a left-click on the minimap icon now
  shows or hides the frames in combat too, not only after combat. It uses the
  game's secure click, the same as the "Raid" toggle button and its key
  binding, which still work. The icon's tooltip says "(works in combat)". A
  right-click still opens the icon menu and changes nothing else; dragging the
  icon still moves it (out of combat only). `/frf minimap combat off` puts the
  old left-click back (in combat it is saved and applied when combat ends);
  `/frf minimap combat on` turns it on again. Older saves get it on with no
  saved data change.
- Set focus (Claude's 0.6.3 review): the right-click menu and its "Set focus"
  button are now made once at login, out of combat. Before, if the first
  right-click of a session was in combat, the game could refuse the button
  ("blocked from an action") and leave "Set focus" not working. In combat the
  row still says "Set focus: Ctrl + right-click (in combat)"; if you log in or
  reload in combat, the button is made when combat ends.

## 0.6.3 (spell buttons did not cast)

- Fix: clicking a spell button under a square (Cleanse, the heals, the
  blessings), a Ret bar button, or "Set focus" in the right-click menu did
  nothing when the game option "Cast action keybinds on key down" is on. The
  buttons now cast when the mouse button is released, whatever that option
  says, the same as a mouse click on the default action bars. Clicking a
  square still targets on release, as before.
- Debuffs on me: changing the debuff filter also clears the pending retry
  time (Claude's 0.6.2 nit 1). Nothing else changes; no saved data changes.

## 0.6.2 (fixes from Claude's 0.6.1 review)

- Debuffs on me retries: if the game refuses an aura read in combat (or hands
  back a hidden list), the strip hides, the Boss alerts window status says
  "held: aura access blocked, retrying" (or "held: aura list unreadable,
  retrying"), and the strip tries again every 2 seconds, so it comes back
  during the fight as soon as the game allows reads. It also still resets after
  combat or a loading screen. With Debuffs on me off, nothing runs.
- Target and focus casts are dropped as "same as the boss" only when that boss
  unit is one you watch. If boss1 is not watched and you target boss1, your
  target cast still flashes (it needs Trash on, or a skull-level or world-boss
  target, like any target cast). Two different mobs that start casting in the
  same moment now both show when the game says they are different units.
- Dungeon bosses with Trash off: in WoW Forever a dungeon boss that has no boss1
  to boss5 unit and is not skull level does not flash unless "Trash casts
  (Target/Focus)" is on. If a boss in a dungeon does not flash, turn Trash on
  (`/frf boss trash on`) and target or focus the boss. The Boss alerts window
  note says the same.
- The debuff strip has its own size now. Pulling its corner grip (Unlock) no
  longer resizes the cast flash, and the Size slider no longer resizes the
  strip. A saved strip starts at the size it had before (no jump).
- The status line at the bottom of the Boss alerts window wraps to 2 lines, so
  the longest message ("held" send plus "held" debuffs) is never cut off, and the
  note text above it is a little shorter so it fits its box with room to spare.
- Saved settings move to version 9 (adds the strip size); every 0.5.0, 0.6.0 and
  0.6.1 setting is kept.

## 0.6.1 (stacked boss casts, trash toggle, debuffs on me)

- Stacked casts: up to 3 casts show at once, one under the other, in every
  style (Center Banner, Compact Bar, Edge Glow). The newest cast takes a free
  slot; when all 3 are busy, the oldest target or focus cast is replaced first,
  then the oldest boss cast. Each cast clears on its own
  when it ends or is interrupted. Boss units (boss1 to boss5) come first: when
  your target or focus is the same mob as a boss, its cast shows once, not
  twice, and changing your target never clears a boss cast.
- Trash casts (off by default): "Trash casts (Target/Focus)" in the Boss alerts window, or
  `/frf boss trash on` / `/frf boss trash off`. Off: only boss1 to boss5 and
  skull-level or world-boss targets flash. On: your enemy target (and focus, if
  watched) flash too, so you can watch trash when you need to.
- Raid announce now covers boss1 to boss5 only. "Announce trash"
  (off by default; `/frf boss announce trash on`) lets target and focus casts post
  too. When the game locks chat or restricts addon chat, the post is held, not
  counted as a failure: the window shows "held: chat locked" or "held: addon chat
  restricted" and announce stays on. Only real send failures count toward the
  3-in-a-row shutoff.
- Debuffs on me (off by default): "Debuffs on me" in the Boss alerts window, or
  `/frf boss debuffs on` / `/frf boss debuffs off`. When a debuff lands on you, a
  strip shows up to 3 of them with icon, name and time left (a sweep bar
  when the game hides the time), with a sound when a new one lands (if Sound
  is on). Filter:
  Raid/boss (the default; the game's own raid-in-combat list), Crowd control, or
  All debuffs (`/frf boss debuffs raid|cc|all`). "Test Debuff" (or
  `/frf boss test debuffs`) shows a sample. Move and resize the strip with Unlock,
  like the cast flash. Off means nothing runs. It works with the raid frames off
  and in Pinned only too, and only listens for your own aura changes.
- Private Auras: some boss debuffs are private; the game shows them only in its
  own frames and never tells addons about them, so this strip cannot show them.
  Keep the game's private aura display on.
- If the game refuses an aura read in combat, the strip hides and the Boss alerts
  window status says it is held (0.6.1 waited for the end of combat; 0.6.2 tries
  again every 2 seconds, see above).
- Fixes from Claude's 0.6.0 review: casts do not pop while you drag or resize
  (unlocked), the Edge Glow name line sits inside its frame, the icon fallback
  never tests a hidden value, spell text never runs under the timer, the game no
  longer saves frame places on its own (the addon's saved share of the screen is
  the only place), and the Edge Glow corners no longer double up.
- Saved settings moved to version 8; every 0.5.0 and 0.6.0 setting was kept.

## 0.6.0 (boss cast flash)

- New, off by default: a boss cast flash. When a boss (boss1 to boss5) or your
  enemy target starts casting or channeling, a flash shows on screen with the
  spell's icon, name, who is casting and a cast bar. Focus can be watched too
  (off to start). Turn it on in the options window ("Boss cast flash"), with
  `/frf boss on`, or in the Boss alerts window (`/frf boss`). Off means nothing
  runs: no events, no frames, no updates.
- It works on its own: with the raid frames off and in Pinned only, too. It uses
  plain (non-secure) frames on the screen only, so it shows and moves in combat,
  and never touches the game's own frames.
- Three styles: Edge Glow (the screen edges glow in the flash color, with a small
  cast bar in the middle), Center Banner (the default), Compact Bar (a small icon
  and bar). Size 50% to 200% with a live readout, Opacity, Flash (how long it
  pulses, 0.5 to 5 seconds), Pulse on or off, Sound on or off, five color squares
  and "Custom color..." (the game's color picker).
- "Unlock / Drag & Resize" (or `/frf boss unlock`): drag the flash anywhere and pull
  its corner grip to resize; the place is saved as a share of the screen, so it
  stays put when the UI scale changes. "Lock" (or `/frf boss lock`) when done.
  "Test Flash" (or `/frf boss test`) shows a sample, also out of combat; it never
  posts to chat. "Reset" (or `/frf boss reset`) puts the look and places back.
- In combat the game hides boss spell names, icons and cast times from addons
  (secret values). The flash passes them straight to the screen, so you still see
  them, but the addon never reads, compares or saves them. When the cast times are
  hidden, the bar still fills (the game draws it); the time left shows only when
  the game allows it.
- Raid announce (off by default): Off, Raid or Raid Warning. It posts only your own
  message (default "Boss is casting - get ready!"), never the spell name, only in a
  raid, at most once every 5 seconds. Raid Warning needs raid lead or assist; if
  you are neither, it posts to Raid. If the game blocks raid chat (chat lockdown or
  restricted addon chat) or the post fails 3 times in a row, announce turns itself
  off and says so once in chat. Whether raid chat can be posted mid-fight on
  Forever is not confirmed yet; it needs an in-game check.

## 0.5.0 (Ret rotation helper)

- New, off by default: a Retribution Paladin rotation grid. Turn it on from the
  minimap icon menu ("Ret rotation bar"), the options window, or `/frf ret on`.
  `/frf ret` opens its own window (on/off, lock, sound, size, reset place).
- A 3 x 3 grid of click-to-cast buttons, one fixed spell each, highest rank you
  know (unknown spells are hidden):

      SotC | HoW | Exo
      SoR  | HS  | J
      HoJ  | SoC | (empty)

  Holy Strike sits in the center; Judgement, Seal of Command, Seal of
  Righteousness and Hammer of Wrath touch it; the situational spells take the
  corners. 2 px gaps, drag by the top strip, lockable, size 32-64 px.
- In combat the next spell (Wowhead Forever Ret priority) gets a gold glow and a
  slightly bigger copy; spells on cooldown turn gray. The addon never casts on
  its own: you click.
- Notices (with an optional sound): "3 Echoes: switch to Righteousness",
  "Swing to spend the Echoes", "Echoes spent: back to Command" (Unsealed Wrath's
  Echo of Command stacks), "Stun! Hammer of Justice" when your target starts an
  interruptible cast or channel, and "Undead: Exorcism" / "Demon: Exorcism".
- Off means off: no events, no frames, no OnUpdate. Button changes asked for in
  combat wait until combat ends.
- Settings: saved data moves to version 6; every older setting is kept and the
  new `ret` table starts off.
- Pinned only (off by default): hides the full raid window, including the split
  group windows, and keeps the pinned frames shown and working (health,
  debuffs, spell buttons, Set focus, dragging). Turn it on or off with
  `/frf pinned` (or `/frf pinned on|off`), the options checkbox "Pinned only
  (hide full raid)", or the icon menu row "Pinned only: on/off". With no pins
  it says "No pinned frames; pin a player with right-click > Pin to own frame"
  and stays on. Hidden main squares do no updates or aura reads. `/frf off`
  still hides everything. The Ret bar is not affected.
- Showing and hiding in combat: two small secure buttons ("Raid" and "Pins",
  top left of the screen, right-drag to move) and two key bindings under
  Key Bindings > Forever Raid Frames ("Toggle raid frames", "Toggle pinned
  only"). They use the game's secure click path, so they work in combat.
  After combat the addon reads what is really shown back into its saved
  settings and starts or stops updates to match. Slash commands, the options
  window and the minimap icon still apply after combat and say to use the
  buttons or key bindings instead. `/frf pinned buttons` shows or hides the
  two buttons (the key bindings keep working).
- After Claude's review of 0.5.0 (fixed in the same version): only a left click
  toggles (a right-click no longer does anything; right-drag still moves the
  buttons). A click out of combat is read back at once, so a second click brings
  the frames back. The buttons also work from the off state in combat: the
  pinned frames and the split groups show, and the squares repaint right away.
  If you type a slash command in combat after a click, the slash command wins
  when combat ends; a click after a slash command wins over it. The two buttons
  always agree on the state. If a key binding does nothing in game, tell me: it
  may need key-down handling.
- Off at login (also from Claude's review): when the addon is off as the game
  starts, it now builds the main window, the split groups and the pinned frames
  once, hidden, out of combat. Nothing shows, nothing is registered and nothing
  polls, so it stays idle. If you enter combat before ever turning the frames
  on, a Raid or Pins click now shows live frames at once. The layout is the group
  as it was at login; it is laid out again after combat.

- `/frf ret log` prints what the helper can read (seal, echoes, target type,
  casts) for checking in game.

## 0.4.2

- Pinned frames window: when the pin count changes while the window is open, its top edge is put back from its own GetLeft()/GetTop() (own units), without the 0.4.1 scale factor. A check proves the top edge stays put.
- Saved data stays version 5.

## 0.4.1

- Options window 760x560; the 19 slash commands moved to a separate Slash commands window opened by a "Slash commands..." chip.
- Pinned frames show the name once (name bar only). The Pinned frames window is as tall as the pins it lists.
- Set focus: secure state driver backstop hides the secure Set focus button when combat starts.
- Saved data stays version 5.

## 0.4.0

- Right-click menu on each square: Pin to own frame / Unpin, Set focus, Spell buttons for this player, Pinned frames. Ctrl + right-click sets focus in combat.
- Pinned frames: up to 10 separate pinned frames, each moved by itself, places saved as screen fractions; lock, re-place, size 50-200%, per-pin spell buttons.
- Main and split group windows keep their place as screen fractions across UI scale changes.

## 0.3.2

- Cleanse glow: cyan (0.30, 0.90, 1.00) and 3 px, instead of gold and 2 px, so it no longer looks like Divine Intervention's gold Shift-only edge. DI's edge is unchanged.
- Spell buttons on/off for the whole strip (for Ret or Prot): `/frf spells on`, `/frf spells off`, `/frf spells toggle` (bare `/frf spells` toggles too), the options checkbox "Spell buttons under each square (paladin)", and a "Spell buttons: on/off" row in the icon right-click menu. Off leaves only the health squares; the squares keep click-to-target. Saved. In combat the change is saved and applied when combat ends.
- The command is listed in the settings slash-command list and in `/frf help`.

## 0.3.1

- Two rows again: line 1 is the spells, line 2 is the blessings (Might, Kings, Wisdom). Per-player hiding is applied first, then the buttons are sized by the longer line. A full set is 15 px compact, 20 px normal. Smallest allowed button: 14 px compact, 18 px normal.
- Cleanse hidden for a player: if a removable debuff appears in combat on a player whose Cleanse button you hid, that frame keeps its normal look (no dimming). It switches to Cleanse only when combat ends.
- "Reset all" in the per-player window now needs a second click ("Click again to reset all").
- The icon menu's separate "Alert look" row is gone; the flash row reads "Cooldown flash, procs and alert look...". The menu's gold outline now draws under the dark fill, so it shows as a thin rim.
- The menu's `GLOBAL_MOUSE_DOWN` register and unregister go through `pcall`.

## 0.3.0

- Squares about 20% bigger: compact 100x32 to 120x38, normal 140x52 to 164x61.
- Cleanse only: a player with a Magic, Poison or Disease debuff that your Cleanse can remove shows only a large Cleanse button. In combat Cleanse glows and the others dim. Checkbox in options, `/frf cleanse on|off`.
- Per-player spell buttons: Shift + right-click a square (or `/frf buttons [name]`, or the icon menu). Saved by character name.
- Buttons resize with how many show. Out of combat only.
- Minimap icon: right-click opens a menu. Each window shows its slash command, the options window lists every `/frf` command, and `/frf help` prints them.
- Settings window is 700x640 to hold the command list.

## 0.2.0

- Previous release on GitHub. See `ForeverRaidFrames/README.md` for the 0.2.0 features.
