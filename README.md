# Forever Raid Frames 0.8.3

Compact raid and party frames for **World of Warcraft Forever** (interface 16001). The addon sits beside the default raid frames and does not replace them.

## 0.8.3 (Prot HUD holder-error log bounds)

Holder-read error text is capped at 200 characters. Those log lines are limited so a long storm of distinct errors cannot push every other diagnostic line out of the log. When logging is off, the holder-error path does no throttle work.

## 0.8.2 (Prot HUD holder-read nits)

Nameplate holder reads no longer allocate a closure on every call. A Lua error in that read still hides the holder on that plate and is written to the diagnostic log at most once per 10 seconds per message. Nothing new is printed to chat.

## 0.8.1 (Mana consumable reminders)

When your mana is at or below 80% and you have a Major Mana Potion or Dark Rune ready, a gold-glow icon appears, the same look as a spell that just came off cooldown. The icon hides after you use the item and comes back when that item's cooldown ends if mana is still low. By default this only happens in combat in a party or raid. Open the Cooldowns tab for the Mana Consumable Reminders card: turn each reminder on or off, set the mana threshold, and set each icon size. Move HUD Boxes lets you drag and resize each icon. Reset position puts them back.

## 0.8.0 (Protection Paladin tank HUD)

`/frf` has a Prot tab for Protection Paladins. The HUD shows the next tank press, missing buffs, Holy Shield, defensives, threat, mana, a pre-pull checklist, and an optional post-fight line. Off-Tank mode warns if Seal of Fury is up, because judging it taunts. Enemy nameplates can show a threat dot. Unlock the HUD to drag each piece; size sliders are on the Prot tab. `/frf prot probe` prints the Forever API readings that still need an in-game check. Other classes see nothing.

## 0.7.2 (Honor bar hide after a battleground)

With `Hide PvP Honor bar` on, leaving a battleground no longer leaves an empty segmented status bar on screen. Turning the option on also hides a leftover empty frame. Turning it off still brings back a wanted Honor, XP, or reputation bar.

## 0.7.1 (Hide PvP Honor bar everywhere)

`Hide PvP Honor bar` now hides WoW Forever's `Honor 0 / 5500` Status Bar 1 everywhere when it is on: cities, the open world, dungeons, raids, battlegrounds, and arenas. The bar comes back when you open Edit Mode or turn the option off. An XP or reputation bar on Status Bar 1 stays visible.

## 0.7.0 (tabbed options window)

`/frf` opens one opaque 760 x 620 window with six tabs: Home, Cooldowns, Boss, Debuffs, Range, and Raid Frames. Home lists each HUD tool with an on/off checkbox and a Settings button. `Show alert boxes out of combat` lives only on Home. Slash commands stay in their own window, opened from Home. The minimap right-click menu has eight rows, including Move HUD boxes and Raid / Pins buttons. `/frf move` starts or stops Move HUD boxes. `/frf flash`, `/frf boss`, `/frf debuffs`, and `/frf range options` open the matching tab. Home and the minimap menu use the `Hide PvP Honor bar` label; `/frf honorbar` is unchanged.

## 0.6.22 (Hide BG Honor bar)

`/frf` has an optional `Hide PvP Honor bar` checkbox, Off by default. 0.7.1 hides the Honor bar everywhere when the option is on. 0.7.2 keeps an empty status-bar frame hidden after a battleground. `/frf honorbar` toggles it; `/frf honorbar on` and `/frf honorbar off` set it.

## 0.6.21 (opaque config windows)

`/frf` and the other config windows now use solid backgrounds, so `/frf flash` and the other sub-windows stay readable when they open beside the options window. Click a config window to bring it to the front. Live raid frames and alert boxes still use the opacity you set.

## 0.6.20 (Raid Debuff Focus)

`/frf debuffs` opens the Raid Debuff Focus window. It starts Off. Turn on `Enable Raid Debuff Focus window` to track checked boss debuffs on your raid or party (or on you when solo). Each row shows the icon, spell name, `On: <player>`, time left, and a Magic / Curse / Poison / Disease / Boss border. Drag the window to move it. Use `-` / `+` for size (50% to 200%) and max rows (1 to 10). `Show box out of combat` is the same switch as `/frf flash` and `/frf boss`; out of combat it shows a sample box you can drag into place.

Pick a raid tab (Hyjal Summit, Barrow Deeps, Molten Core, Onyxia, BWL, ZG, AQ20, AQ40, Naxx), tick the debuffs you want, and add a custom spell ID or name with `+ Add to Raid`. If Forever hides a spell name or id in combat, the window falls back to Blizzard's raid-in-combat debuff filter and still shows the aura.

## 0.6.19 (out of combat boxes, On CD look, and spell picks)

`/frf flash` and `/frf boss` have a `Show boxes out of combat` checkbox, Off by default. Turn it on to see and drag the On CD box, the Available box, and the Boss & Dungeon Callouts box without entering combat. Combat hides those placeholders. The On CD box has its own size and opacity. Each spell has separate On CD and Avail checkboxes.

## 0.6.18 (ready flash stays until used)

When a cooldown becomes ready in combat, the ready flash stays up until you use that spell. `/frf flash` has a `Stay until used` checkbox, On by default. Turn it off to keep the 1.2 second fade. Test still fades after 1.2 seconds.

## 0.6.17 (optional cooldown ready sounds)

Each spell in `/frf flash` can play a sound when it becomes ready. Every spell starts with Sound: Off. Click the sound button on that spell's row to cycle Off, Ready Check, Raid Warning, Alarm Clock, Map Ping, Level Up, Bell / Auction, and Tell / Whisper. Play plays the current sound. The choice is saved on this character. A sound plays only when the ready flash would fire, not on login or reload if the spell is already ready.

## 0.6.16 (alerts movable at all times)

Every alert can be dragged with the left mouse button whenever it is shown, in combat and in preview, without unlocking frames first. The place is saved at once. Reset look, boss Reset, and `/frf range reset` still put the places back.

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

After you cast a spell you ticked in `/frf flash`, its icon stays on screen with the seconds left. It is only in combat, in a party or raid, and it still works when the raid frames are hidden. "Preview and move" lets you drag that countdown, the ready flash, and the proc, and set their size and opacity, before you click Save. Cancel, or a fight starting, puts the old look back.

## 0.6.12 (cooldown alerts work with the frames hidden)

Cooldown flashes and the Infusion of Light proc keep running when the raid frames are hidden. Turn them on or off on their own with `/frf flash on` and `/frf flash off`, or the minimap menu row "Cooldown alerts". They still only show in combat, in a party or raid. A refused buff read clears when combat ends, or on a loading screen, even with the frames hidden. A class with no cooldown or proc list registers nothing.

## 0.6.11

Boss emotes (off by default) flash raid boss emotes and boss whispers that never start a spell cast, such as Onyxia's deep breath. A personal whisper is marked in red. Turn them on with `/frf boss emotes on`. `/frf boss testemote` previews one without announcing. Whispers are never sent to raid chat. Emotes are sent only when Announce emotes is also on, and then only as the text you saved.

## 0.6.10

Combat health updates no longer trip on secret values. A pinned frame blocks clicks when that unit is no longer the pinned player. Health ticks do not rescan debuffs. Button tooltips are the addon's own, and a drag of the main window or a split group stops as combat starts.

## 0.6.9

The minimap button tooltip is clamped to the screen. It opens to the left when the button is on the right side of the window, and upward when it is near the bottom.

## Features

- One compact square per raid or party member showing a short name, a thin health bar, a health percent (or deficit) and debuff icons with a border colored by dispel type.
- Left-click a square to target that player.
- Layout: raid or party order (default) or grouped by class, with class-colored headers. Layout changes apply out of combat.
- Compact or Normal size. The squares are about 20% bigger than in 0.2.0.
- Paladin click-to-cast spell buttons under each square: Cleanse, Blessing of Protection, Holy Light, Flash of Light, Holy Shock, Lay on Hands and Divine Intervention (Shift + click), plus a blessings row (Might, Kings, Wisdom; Shift + click for the Greater Blessing). The buttons are standard Blizzard click-to-cast buttons; the addon never presses keys. Spells are on the first line, blessings on the second.
- Cleanse only: a player with a debuff your Cleanse can remove shows only a large Cleanse button. In combat the Cleanse button glows cyan and the others dim; the real change happens when combat ends.
- Per-player spell buttons: Shift + right-click a square (or `/frf buttons [name]`) to choose which buttons each player gets. Saved by character name.
- Spell buttons on/off for the whole strip, for Ret or Prot: `/frf spells on`, `/frf spells off`, `/frf spells toggle`, the options checkbox, or the icon menu row. Off leaves only the health squares, and the squares keep click-to-target. In combat the change is saved and applied when combat ends.
- A colored outline on a square when that player has a debuff you can remove.
- Split groups: each raid group (or class block) can be its own small window that you drag anywhere.
- Main and split group windows keep their place as screen fractions across UI scale changes.
- Cooldown flash and proc alerts (Infusion of Light) in the middle of the screen, only in combat and only in a party or raid, with size, opacity and position settings.
- Right-click menu on each square: Pin to own frame / Unpin, Set focus, Spell buttons for this player, Pinned frames. Ctrl + right-click sets focus in combat.
- Pinned frames: up to 10 separate pinned frames, each moved by itself, places saved as screen fractions; lock, re-place, size 50-200%, per-pin spell buttons. Pinned only hides the full raid window and keeps the pinned frames.
- Ret rotation helper (off by default, Retribution Paladin): a 3 x 3 grid of click-to-cast buttons with a gold glow on the next spell in combat and notices for Echoes of Command, stuns and Exorcism on undead or demons. The addon never casts by itself.
- Boss cast flash (off by default): shows boss casts with icon, name, caster and cast bar, up to 3 stacked, with styles, size, colors and sound; optional Trash casts, raid announce, boss emotes and whispers, and a Debuffs on me strip. Boss emotes are off until turned on.
- Showing and hiding in combat: a left-click on the minimap icon shows or hides the frames in combat too, and two key bindings (Key Bindings > Forever Raid Frames) do the same. The floating "Raid" and "Pins" buttons are hidden by default and can be shown from the icon menu row "Raid / Pins buttons".
- Minimap button: left-click shows or hides the frames, right-click opens a menu with every window and its slash command.
- On/off switch: when off, the addon does nothing.
- Slash commands: `/frf` and `/raidframes`. `/frf help` lists them all.

Settings are saved per character.

## Install

1. Download this repository (Code > Download ZIP) and unzip it.
2. Copy the `ForeverRaidFrames` folder into the `Interface/AddOns` folder of your WoW Forever installation.
3. Make sure the result is `.../Interface/AddOns/ForeverRaidFrames/ForeverRaidFrames.toc`.
4. Restart the game (or type `/reload`) and enable **Forever Raid Frames** in the AddOns list on the character screen.

## License

No license has been chosen yet. All rights reserved by the author.
