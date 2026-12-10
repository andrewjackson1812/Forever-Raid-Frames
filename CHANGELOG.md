# Changelog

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
