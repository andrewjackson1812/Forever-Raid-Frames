# Forever Raid Frames 0.3.2

Compact raid and party frames for **World of Warcraft Forever** (interface 16001). The addon sits beside the default raid frames and does not replace them.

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
- Cooldown flash and proc alerts (Infusion of Light) in the middle of the screen, only in combat and only in a party or raid, with size, opacity and position settings.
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
