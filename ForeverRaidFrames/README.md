# Forever Raid Frames 0.8.3

Compact raid and party frames for World of Warcraft Forever 1.60.1. Each square shows a short name, a thin health bar, a health percent (or deficit), and debuff icons with a border colored by dispel type. Left-click a square to target that player. The window sits beside the default raid frames and does not replace them.

Compact size is the default. Compact or Normal is saved on this character. The grid default is raid or party order. A By class option groups squares into class blocks with class-colored headers and a thin class bar; that choice is also saved on this character. Layout changes, including By class, apply when you are out of combat. There is no health sort.

Slash commands: `/frf`, `/raidframes`. Open options with `/frf options`. Turn the frames on with `/frf on` (or `/frf show`) and off with `/frf off` (or `/frf hide`); `/frf toggle` switches. Switch size with `/frf compact` or `/frf normal`. Switch order with `/frf order` (raid order) or `/frf class`. A short diagnostic log is on until the frames are proven in game (`/frf log`).

A click on the X in the options window closes it; the title bar can still be dragged. A minimap button (0.1.3) opens or hides the frames on left-click and opens a menu on right-click (see 0.3.0 below). Drag it around the ring; the place is saved. The button uses a bundled gold 2x2 raid-frame icon; if that texture fails to load, a drawn 2x2 grid is used instead.

On and off (0.1.6): the Hide button, a minimap left-click, and `/frf off` turn the raid frames off. Off means the frames do nothing: no frame events are registered, nothing updates the squares, and no health or aura data is read for raid members. The minimap button stays so you can turn the frames back on. Cooldown and proc alerts (0.6.12) keep their own on/off switch and still run while the frames are hidden. If you turn the frames off during combat with the Hide button or `/frf off`, the window hides when combat ends (the only frame event kept until then); a minimap left-click (0.6.4) hides or shows it at once, in combat too.

Debuffs (0.1.6): auras the game marks secret (in combat, and some spells always) are skipped, never read. Plain debuffs still show. If the game still refuses an aura read, debuff reads stop until combat ends or the next loading screen.

Spell buttons (0.2.0, paladin): a strip of small buttons sits under each square (0.3.0: the size follows how many show). Left to right: Cleanse, Blessing of Protection, Holy Light, Flash of Light, Holy Shock, Lay on Hands, Divine Intervention. Click a button to cast that spell on that square's player. Heals cast the highest rank you know. Divine Intervention has a gold edge and needs Shift + click; a plain click on it does nothing. A spell you do not know is grayed out and does nothing. The buttons are standard Blizzard click-to-cast buttons: the cast happens only because you clicked, and the addon never presses keys. A second line holds Blessing of Might, Blessing of Kings and Blessing of Wisdom (blue edge): a click blesses that player; Shift + click casts the Greater Blessing on that player's whole class (until you know the Greater one, Shift + click casts the regular blessing). Turn the rows off or on in options or with `/frf spells off` and `/frf spells on`. Like the rest of the layout, the row is built and moved only out of combat.

Removable debuffs (0.2.0): a colored outline around a square means that player has a debuff you can remove (for a paladin with Cleanse: Magic, Disease, Poison). The outline color is the debuff type. Debuffs the game hides in combat cannot be read, so they do not light the outline; the Cleanse button still works on them.

Split groups (0.2.0): turn on "Split groups" in options (or `/frf split on`) and each raid group becomes its own small window with a name bar (in By class, each class block). Drag a group by its name bar and put it anywhere on screen; each place is saved on this character. The main bar (title, Options, Hide) stays and still turns everything on and off. "Reset places" (or `/frf split reset`) puts the groups back next to the main bar. `/frf split off` joins them again. Like every layout change, moving or splitting works only out of combat.

Cooldown flash (0.2.0, paladin): when a cooldown you picked becomes ready during combat, its icon and name flash in the middle of the screen. Nothing pops out of combat, and it works only while you are in a party or raid, like the frames; never solo. Open the list with "Cooldown flash..." in options or `/frf flash`. Each spell has On CD (countdown while the spell is cooling down) and Avail (ready flash and ready sound). Holy Shock and Divine Favor start with both on. Lay on Hands, Blessing of Protection, Blessing of Freedom, Divine Shield, Divine Protection, Hammer of Justice, Hammer of Wrath, Consecration, Exorcism, Holy Wrath and Divine Intervention are there to turn on. Each spell can also play a ready sound (0.6.17); the default is Off. Stay until used (0.6.18) keeps that ready flash on screen until you cast the spell; it starts On, and you can turn it off in `/frf flash` to keep the 1.2 second fade. Show boxes out of combat (0.6.19) draws labeled placeholders you can drag into place. "Test" shows what a flash and a proc alert look like, and still fades after 1.2 seconds. `/frf flash off` turns all flashes off; `/frf flash on` back on. The global cooldown never flashes.

Proc alerts (0.2.0, paladin): while Infusion of Light is on you (a Holy Shock or Flash of Light crit cut your next Holy Light's cast time), its own icon and name stay on screen, gently pulsing, until you use it. Same rules as the cooldown flash: only in combat, only in a party or raid. Turn it off or on under "Show while the proc is on you" in the cooldown list (`/frf flash`). The cooldown flash shows each spell's own icon too.

Alert look (0.2.0): in `/frf flash`, under "Look", set the Size (50% to 200%) and Opacity (20% to 100%) of the On CD box, the Available box, Boss & Dungeon Callouts, and the proc popup separately. "Preview and move" shows a sample you can drag, resize, and fade; Save keeps it and Cancel puts the old look back. Places, sizes and opacity are saved on this character. "Reset look" puts everything back.

## 0.8.3 (Prot HUD holder-error log bounds)

Holder-read error text is capped at 200 characters. Those log lines are limited so a long storm of distinct errors cannot push every other diagnostic line out of the log. When logging is off, the holder-error path does no throttle work.

## 0.8.2 (Prot HUD holder-read nits)

Nameplate holder reads no longer allocate a closure on every call. A Lua error in that read still hides the holder on that plate and is written to the diagnostic log at most once per 10 seconds per message. Nothing new is printed to chat.

## 0.8.1 (Mana consumable reminders)

A Major Mana Potion icon and a Dark Rune icon use the same gold glow as a spell-ready cooldown. Each icon shows when mana is at or below 80%, that item is in your bags, and it is off cooldown. The default also requires combat in a party or raid. The Cooldowns tab has the Mana Consumable Reminders card. Move HUD Boxes lets you drag and resize each icon. Reset position puts them back.

## 0.8.0 (Protection Paladin tank HUD)

`/frf` has a Prot tab for Protection Paladins. The HUD shows the next tank press, missing buffs, Holy Shield, defensives, threat, mana, a pre-pull checklist, and an optional post-fight line. Off-Tank mode warns if Seal of Fury is up, because judging it taunts. Enemy nameplates can show a threat dot. Unlock the HUD to drag each piece; size sliders are on the Prot tab. `/frf prot probe` prints the Forever API readings that still need an in-game check. Other classes see nothing.

## 0.7.2 (Honor bar hide after a battleground)

With `Hide PvP Honor bar` on, leaving a battleground no longer leaves an empty segmented status bar on screen. Turning the option on also hides a leftover empty frame. Turning it off still brings back a wanted Honor, XP, or reputation bar.

## 0.7.1 (Hide PvP Honor bar everywhere)

`Hide PvP Honor bar` hides WoW Forever's `Honor 0 / 5500` Status Bar 1 everywhere when it is on: cities, the open world, dungeons, raids, battlegrounds, and arenas. The bar comes back when you open Edit Mode or turn the option off. An XP or reputation bar on Status Bar 1 stays visible.

## 0.7.0 (tabbed options window)

`/frf options` opens one opaque 760 x 620 window. Tabs: Home, Cooldowns, Boss, Debuffs, Range, Raid Frames. Home has the HUD on/off rows, the shared out-of-combat box, Move HUD boxes, Test alerts, Reset alert look, and Slash commands. `/frf move` starts or stops Move HUD boxes. `/frf flash`, `/frf boss`, `/frf debuffs`, and `/frf range options` open their tabs. The minimap right-click menu has eight rows, including Raid / Pins buttons. Home and the minimap menu use the `Hide PvP Honor bar` label. Raid Debuff Focus no longer scans you twice in a raid, and range marks are not cleared on every tick while they are off.

## 0.6.22 (Hide BG Honor bar)

`/frf` has an optional `Hide PvP Honor bar` checkbox, Off by default. 0.7.1 hides the Honor bar everywhere when the option is on. 0.7.2 keeps an empty status-bar frame hidden after a battleground. `/frf honorbar` toggles it.

## 0.6.21 (opaque config windows)

`/frf`, `/frf flash`, `/frf boss`, `/frf debuffs`, `/frf pins`, and the slash-commands window use solid backgrounds and a visible border. Opening a sub-window while `/frf` is open places it beside the options window when there is room. Click a config window to bring it to the front. Live frames and alert boxes still follow the opacity sliders.

## 0.6.20 (Raid Debuff Focus)

`/frf debuffs` (also "Raid debuffs..." in options) opens Raid Debuff Focus. It starts Off so a reload does not surprise you. Enable the window to see checked raid debuffs across the group. Drag it, scale it 50% to 200%, and set max rows from 1 to 10. Raid tabs cover Hyjal Summit, Barrow Deeps, Molten Core, Onyxia, BWL, ZG, AQ20, AQ40, and Naxx, with a per-debuff checklist and custom spell ID or name add/remove. `Show box out of combat` matches `/frf flash` and `/frf boss`. Secret combat values fall back to `HARMFUL|RAID_IN_COMBAT`.

## 0.6.19 (out of combat boxes, On CD look, and spell picks)

Turn on `Show boxes out of combat` in `/frf flash` or `/frf boss` to see labeled placeholders for the On CD box, the Available box, and Boss & Dungeon Callouts. Drag a box to save its place. Combat hides the placeholders. Each spell has On CD and Avail. The On CD box has its own size and opacity.

## 0.6.18 (ready flash stays until used)

When a ticked cooldown becomes ready in combat, the ready flash stays on screen until you cast that spell. The `Stay until used` checkbox in `/frf flash` starts On. Turn it off to keep the old 1.2 second fade. The flash hides as soon as you use the spell, and also when combat ends, you leave the group, you untick the spell, or you open Preview and move. If two spells are ready, using one shows the other without playing its sound again. The Test button still fades after 1.2 seconds. You can drag the staying flash at any time.

## 0.6.17 (optional cooldown ready sounds)

Each spell in the cooldown list (`/frf flash`) can play a sound when that spell becomes ready. Every spell starts with Sound: Off, so nothing plays until you pick a sound for that spell. Click `Sound: Off` on the spell row to cycle Ready Check, Raid Warning, Alarm Clock, Map Ping, Level Up, Bell / Auction, and Tell / Whisper. The Play button beside it plays the current sound, or nothing when the sound is Off. Cycling also plays a preview. The choice is saved on this character.

The sound plays at the same moment as the ready flash: only in combat, only in a party or raid, and only when the spell finishes its own cooldown. Login or `/reload` with a spell already ready does not play a sound. The global cooldown does not play a sound.

## 0.6.16 (alerts movable at all times)

Every Forever Raid Frames alert can be dragged with the left mouse button whenever it is shown. You do not need to unlock frames first. This works in normal play, in combat, and in test or preview. The new place is saved on this character at once, so it stays after `/reload` or logout.

This covers the cooldown ready flash, the cooldown countdown icons, Infusion of Light and other proc popups, boss cast flashes, boss emotes and whispers, Debuffs on me, and the range indicator. "Reset look", `/frf alerts reset`, boss Reset, and `/frf range reset` still put those places back. The raid frames Lock / Unlock control does not lock alerts. Boss "Resize" still shows the corner grips.

## 0.6.15 (8-yard range checks for bosses and players)

Two new range checks, both off by default. Open them with "Range checks..." in options or `/frf range options`.

- **Boss 8-yard indicator.** For your target (if it is an enemy) and the boss units boss1 to boss5, a small movable box says "inside 8" or "outside 8". With "Show bands" on it also says 0-8, 8-13 or 13+. "?" means the game gave no answer. You can have it just show the state, warn (red) when you are inside 8 yards, or warn when you are outside 8 yards, with an optional sound when a warning starts (no second sound within 3 seconds, so standing at the 8-yard edge does not repeat it). If you target one of several boss units, the main line follows the boss you target. It works in combat.
- **Boss alerts without a target.** The boss cast flash used to see a boss only as boss1 to boss5, your target or your focus. If Forever gives a boss no boss unit (an old raid boss such as Onyxia may not have one) and you were not targeting it, nothing showed. It now also reads enemy nameplates: a world boss, or a skull-level elite, that is casting flashes even when you do not target it. Nameplates are boss-only: trash nameplates never flash or announce, even with Trash casts or Announce trash on; trash casts come only from your target and focus. A hostile target that is not a boss is listed after the boss nameplates in the range box, so targeting an Onyxia whelp keeps the main line on Onyxia. This needs enemy nameplates on (Options > Nameplates, or the Enemy Nameplates key binding) and the boss inside nameplate range. If the boss is too far for its plate to show, raising the nameplate distance (the `nameplateMaxDistance` setting, shown by `/frf boss status`) helps the nameplate fallback. One cast shows once, even when the same boss is also your target or boss1. Raid announce (if on) also goes out for a boss nameplate cast: the same saved message, once per 5 seconds, in a raid. A target or focus cast still needs Announce trash. Boss emotes (Onyxia's deep breath) never needed a target. `/frf boss status` says whether boss1 exists, how many boss nameplates are in range, the enemy nameplates setting, the nameplate max distance and which unit each shown cast came from. `/frf boss nameplates on|off` turns this off (on by default; it only does anything while the boss cast flash is on, and off registers no nameplate events). The boss 8-yard indicator and `/frf range` read a boss nameplate too when it is not boss1 to boss5 and not your target.
- **Player 8-yard count (spread check).** For your party or raid, the box says how many players are within 8 yards of you, and "Mark players within 8 (needs the player count)" puts a small orange dot on their squares (and on pinned frames).
- **`/frf range`** prints every raw reading for your target, boss1 to boss5 and up to 5 group members, so you can run it at Onyxia in and out of combat and see what works. It is safe to run in combat.

How it works: like DBM's boss distance, the addon asks the game whether certain items would be in range of the unit. Each item reaches a known distance (8 yards: Voodoo Charm; 13 yards: Frostwolf Muzzle), calibrated by DBM on Era and Forever to within half a yard. For players it uses the game's distance to group members when the game gives a plain, checked number, and the 8-yard item otherwise.

Limits, plainly:
- These are bands, not exact yards. The addon never knows "7.4 yards".
- Item ranges count the boss's size. A boss with a huge hitbox like Onyxia counts as "inside 8" while you are much farther than 8 yards from her center.
- The game blocks item range checks on friendly players in combat, so the addon skips them then. Inside raids the game usually hides player distances too, so in combat in a raid the player count can show "? (in combat)". Out of combat it works. Dead, ghost and disconnected members are left out of the count.
- On a restricted map the game can hide whether two units are the same. Then a boss you target and its own nameplate can both be listed in the range box.
- None of this is tested in game yet. `/frf range` at Onyxia, in and out of combat, will show which readings Forever really gives.

Slash commands: `/frf range` (readings), `/frf range options` (window), `/frf range boss on|off`, `/frf range players on|off`, `/frf range marks on|off`, `/frf range bands on|off`, `/frf range sound on|off`, `/frf range warn show|inside|outside`, `/frf range reset`. The indicator is always movable: drag it at any time.

## 0.6.14 (cooldown countdown fixes)

Holy Shock's countdown now starts from 10 seconds, the WoW Forever cooldown, instead of the Classic 30. Lay on Hands starts from 20 minutes (was 60) and Blessing of Freedom from 20 seconds (was 25). The Forever Holy Shock rank 1 (spell 1311606) is now recognized. The real cooldown length the addon sees out of combat is saved on your character, so after a /reload the countdown still uses it. The countdown row also ends whenever the spell reads ready, even if the clock still shows time left. A Holy Shock cast on a Light's Vigil target triggers no cooldown, so no countdown starts. In combat, the global cooldown from another cast does not end a running countdown. After you change talents, the saved cooldown lengths are cleared and learned again. The addon also reads your paladin talents out of combat and uses the cooldown they give: Sacred Duty 2 makes Divine Shield and Divine Protection 4 minutes (240 seconds) instead of 5, Guardian's Favor shortens Blessing of Protection, Improved Hammer of Justice shortens Hammer of Justice, and Purifying Power shortens Exorcism and Holy Wrath. A cooldown length the addon saw out of combat still wins over these. In combat, when the game offers it, the countdown shows the game's own cooldown numbers for the spell, so it shows the real time left. If that is not available, it uses the addon's own clock as before. When the "Show numbers for cooldowns" game option is on, the live numbers show; with it off, the addon keeps its own clock. A live countdown stays while the game still shows the spell on cooldown. Talents are reread only on login and a talent change, and the saved lengths are cleared only when a talent rank really changed (not when the talents load at login). `/frf talents` prints the talent ranks the addon found.

## 0.6.13 (cooldown countdown after you cast)

- A ticked spell shows its icon and a countdown right after you cast it. The ready flash still plays when the cooldown ends. The global cooldown does not start a countdown.
- Only in combat, and only in a party or raid. It keeps running when the raid frames are hidden. Out of combat the countdown hides, and the time left comes back if the cooldown is still going when the next fight starts.
- If a spell was already cooling down the first time the countdown saw it, because you ticked it mid-fight, turned alerts on mid-fight, or reloaded in combat, the number starts from the full length. It still disappears when the spell is ready.
- "Show countdown after cast" is on until you turn it off.
- "Preview and move" (`/frf flash preview`) shows a sample countdown, a sample ready flash, and a sample proc. Drag them and set Size and Opacity, then click Save. Cancel puts the old look back. Starting a fight closes the preview and keeps the last save.

## 0.6.12 (cooldown alerts work with the frames hidden)

- Cooldown flashes and proc alerts keep running when the raid frames are hidden or turned off. Their on/off switch is their own: Alerts on, `/frf flash on` and `/frf flash off`, the Options checkbox, or the minimap menu row "Cooldown alerts: on/off".
- Hiding the frames does not change that switch, and turning the alerts off does not hide or show the frames.
- They still only appear in combat, and only in a party or raid.
- With the alerts off, they register no events and run no timer. With the frames off, the squares still do not update.
- A refused buff read while the frames are hidden still clears when combat ends, or on a loading screen, so the proc can show in the next fight. A class with no cooldown or proc list registers nothing. The Options checkbox reads "Cooldown alerts (also with frames hidden)".

## 0.6.11 (raid boss emotes and whispers)

- Boss emotes are off until you turn them on (`/frf boss emotes on`, or the Boss emotes box in `/frf boss`).
- A raid boss emote or a raid boss whisper flashes for 4.5 seconds, with a sound, in the same slots as a boss cast. A whisper is marked WHISPER in red. A breath emote such as Onyxia's is shown with the boss name filled in.
- Creature emotes (a wolf fleeing, a random NPC) do not flash.
- If the game hides the emote text in combat, the alert still flashes. The text is never written to chat by the addon.
- Raid announce, if you turned it on, still sends only the message you typed. It does not send the emote or the boss name.
- Test Emote (or `/frf boss testemote`) shows a preview and does not announce.
- Whispers are never sent to raid chat. Emotes are sent only when Announce emotes is checked (`/frf boss announceemotes on`), and then only as the message you saved.

## 0.6.10 (combat safety and raid-update cost)

- Secret health and percent values go straight to the health bar. They are not compared or used as yes/no.
- If a pinned frame's unit changes person in combat, clicks on that square and its spell buttons are blocked until the pinned player is back.
- Debuff icons update on aura changes. A health change updates the bar and the percent only.
- Mouseover text on the squares, spell buttons, pins, Ret bar, and Raid / Pins buttons uses this addon's tooltip.
- Dragging the main window or a split group stops when combat starts.
- Long names in the compact squares are shortened so they stay clear of the percent.

## 0.6.9 (minimap tooltip stays on screen)

- The minimap button tooltip is clamped to the screen. It opens to the left
  when the button is on the right side of the window, and upward when it is
  near the bottom. The button's position is converted into the window's scale
  first, so a scaled minimap still picks the side that stays on screen.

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
  `/frf boss test debuffs`) shows a sample. Drag the strip at any time. Resize
  shows the corner grip, like the cast flash. Off means nothing runs. It works with the raid frames off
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
- Drag any boss alert at any time. "Resize" (or `/frf boss unlock`) shows the
  corner grips so you can pull to resize; the place is saved as a share of the
  screen, so it stays put when the UI scale changes. "Done resizing" (or
  `/frf boss lock`) hides the grips. Alerts stay movable after that.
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

## 0.4.2 (after Claude's review of 0.4.1)

- Pinned frames window: when the pin count changes while the window is open, its top edge is put back from its own GetLeft()/GetTop(), which are already in the window's own units. 0.4.1 multiplied them by the window's scale over UIParent's scale, which would move the window if it ever had a scale of its own. A check now proves the top edge stays put, with and without a scale of its own.
- Saved data stays version 5; nothing new is saved.

## 0.4.1 (after Claude's review of 0.4.0)

- Options window: 760x560 instead of 760x740, so it fits on a 768-tall screen with room to spare. The 19 slash commands are no longer listed in the window; a "Slash commands..." chip on the pinned frames row opens a small Slash commands window with the command and what it does on one line each, with a gap between rows. `/frf help` still lists them in chat. The click help under the settings uses the full width and the empty space under it is gone. Escape, the X, the chip, or closing the options window closes the Slash commands window.
- Pinned frames: the square no longer repeats the player's name; the name bar is the only label. The health percent, bar and debuffs are unchanged.
- Pinned frames window: as tall as the pins it lists (at least one row, for the "No pinned frames" line) instead of always 10 rows. Its top edge stays where it is when pins are added or removed.
- Set focus: a secure state driver backstop hides the secure Set focus button when combat starts (`RegisterStateDriver` with `[combat] 1; 0` and an `_onstate-incombat` snippet), in case the combat-start path ever missed it.
- Saved data stays version 5; nothing new is saved.

## 0.4.0 (pinned frames and Set focus)

Right-click menu: a plain right-click on a square opens a small menu for that player: "Pin to own frame" (or "Unpin" when already pinned), "Set focus", "Spell buttons for this player..." and "Pinned frames...". Shift + right-click still opens the spell button window directly. Escape, a click outside, or using a row closes the menu. If combat starts while it is open, the menu stays and its Set focus row switches to the in-combat hint.

Set focus: the addon cannot set focus itself; only the game's secure buttons can. The "Set focus" row is a separate secure button laid over the menu row, so the click is yours. Secure buttons cannot be shown in combat, so in combat that row reads "Set focus: Ctrl + right-click (in combat)". Ctrl + right-click on any square (main or pinned) sets focus at any time, including in combat. The name bar of the focused player's pinned frame says "Focus".

Pinned frames: pin a player (for example a tank) to their own small frame. Pin from the right-click menu, `/frf pin [name]` (no name: your target), the icon menu, or the "Pinned frames..." window (`/frf pins`, also in options). Up to 10 players. Each pinned frame has a name bar: drag it to move that frame by itself; right-click it for the menu. Places are saved on this character as a share of the screen, so they survive /reload and UI scale changes. "Lock frames" (`/frf pins lock`, `/frf pins unlock`, or the "Lock pinned frames" checkbox in options) stops dragging. "Re-place" puts one frame back at its first spot; "Move all back to first spots" (`/frf pins reset`) does all of them. Pinned frame size is 50% to 200% (`/frf pins size 120`). `/frf unpin [name]` removes one.

Spell buttons on a pinned frame: each pinned frame has its own button choice ("Buttons" in the pinned frames window, Shift + right-click on the pinned square, or `/frf pins buttons [name]`). It starts as a copy of that player's main choice; after that the two are separate, so changing one never changes the other. Fewer buttons means bigger ones, Cleanse only applies, and the spell buttons on/off switch (`/frf spells`) covers pinned frames too.

Leaving or offline: a pinned player who goes offline is grayed with "Offline"; one who leaves the group is grayed with "Not in group". The frame stays pinned until you unpin it. Pinned frames work in party and raid and hide with the main frames.

In combat: the game does not let an addon create, move, resize or hide click-to-cast buttons in combat. Pinning, unpinning, moving back, resizing and button changes are saved at once, a chat line says they apply when you leave combat, and the latest request is what applies. Dragging is refused in combat. A frame you unpin in combat shows "Removed after combat" until then. If the group changes in combat, a pinned frame whose player moved shows "After combat" until combat ends.

Settings from 0.3.2 are all kept; the saved data gets a version bump (5) with empty pins.

Fixes in 0.4.0:
- The main window and the split group windows keep their place as a share of the screen, like pinned frames, so they stay in the same spot after a UI scale or screen size change. Old places from 0.3.2 are converted when you log in, at your current UI scale, so nothing moves.
- The stray "or true" in the party check is gone. It never changed anything (the check is the "else" of the raid check), and solo still shows your own square.

## 0.3.0

Bigger squares: compact squares went from 100x32 to 120x38 (+20% wide, +18.8% tall); normal from 140x52 to 164x61 (+17.1%, +17.3%). `/frf compact` and `/frf normal` still switch between the two sizes.

Cleanse only: when a player has a debuff your Cleanse can remove (Magic, Poison or Disease, only if you know Cleanse), that player's frame shows only the Cleanse button, large. When the debuff is gone the other buttons come back. Turn the rule off or on with the checkbox in options or `/frf cleanse off` / `/frf cleanse on`.
In combat the game does not let an addon hide or move click-to-cast buttons, and it hides debuff details from addons. So in combat the buttons stay where they are: Cleanse glows with a gold border and the others dim. The real hide, show and resize happen when combat ends. A debuff that clears in combat: the buttons are dimmed back to normal at once, but ones already hidden out of combat return when combat ends.

Per-player buttons: Shift + right-click a square (or `/frf buttons [name]`, or the icon menu) opens a small window for that player. Tick the buttons that player should have; "Hide all", "Reset player" and "Reset all" are there too. The choice is saved by character name and the default is every button. In combat a change is saved and applied when combat ends (the window says so). Cleanse-only overrides the choice while a removable debuff is on that player.

Button size: fewer buttons means bigger ones (one button fills the strip). The hard minimum is 14 px compact / 18 px normal; a full set (7 spells over 3 blessings) is 15 px compact / 20 px normal. Sizes change out of combat only.

Icon menu: right-click the minimap icon. Rows: Show or hide frames, Options, Per-player spell buttons, Cooldown flash, procs and alert look, Preview and move, Reset alert look, Test alerts (0.3.1: one row for the flash panel). The slash command for each is shown on its row and in the matching window. `/frf help` lists them all.

## 0.3.2 (fix-only, after Claude's review of 0.3.1)

Cleanse glow: cyan (0.30, 0.90, 1.00) and 3 px instead of gold and 2 px, so it no longer looks like Divine Intervention's gold Shift-only edge. DI's edge is unchanged.

Spell buttons on/off for the whole strip (for Ret or Prot, when you don't want the Holy click buttons): `/frf spells on`, `/frf spells off`, `/frf spells toggle` (bare `/frf spells` also toggles). The same switch is the "Spell buttons under each square (paladin)" checkbox in the options panel and a new "Spell buttons: on/off" row in the icon right-click menu (the label shows the current state). Off leaves only the health squares, and the squares keep click-to-target. The setting is saved. In combat the change is saved and applied when combat ends.

## 0.3.1 (fix-only, after Claude's review of 0.3.0)

Rows: the two lines of 0.2.0 are back. Line 1 holds the spells, line 2 the blessings (Might, Kings, Wisdom). Per-player hiding is applied first, then the buttons are sized by the longer line: a full line of 7 spells is 15 px compact (20 px normal), the smallest allowed button is 14 px compact (18 px normal). When every blessing is hidden, the spells use both rows or one bigger row, whichever gives the bigger button. Cleanse only is still one big button.

Cleanse hidden for a player: if a removable debuff appears in combat on a player whose Cleanse button you hid, there is no Cleanse button to light, so that frame keeps its normal look (nothing dims). When combat ends the frame switches to Cleanse only.

In combat, a debuff the game hides from addons (secret or blocked auras) will not light Cleanse and will not switch the frame to Cleanse only; the frame keeps its normal buttons.

"Reset all" in the per-player window now needs a second click ("Click again to reset all"; it disarms after about four seconds or when you do anything else).

The icon menu has one row for "Cooldown flash, procs and alert look..." (the look controls are inside that panel); the separate Alert look row is gone. The menu's gold outline now draws under the dark fill, so it shows as a thin rim instead of covering the whole menu.
