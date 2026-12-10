# Forever Raid Frames 0.4.2

Compact raid and party frames for World of Warcraft Forever 1.60.1. Each square shows a short name, a thin health bar, a health percent (or deficit), and debuff icons with a border colored by dispel type. Left-click a square to target that player. The window sits beside the default raid frames and does not replace them.

Compact size is the default. Compact or Normal is saved on this character. The grid default is raid or party order. A By class option groups squares into class blocks with class-colored headers and a thin class bar; that choice is also saved on this character. Layout changes, including By class, apply when you are out of combat. There is no health sort.

Slash commands: `/frf`, `/raidframes`. Open options with `/frf options`. Turn the frames on with `/frf on` (or `/frf show`) and off with `/frf off` (or `/frf hide`); `/frf toggle` switches. Switch size with `/frf compact` or `/frf normal`. Switch order with `/frf order` (raid order) or `/frf class`. A short diagnostic log is on until the frames are proven in game (`/frf log`).

A click on the X in the options window closes it; the title bar can still be dragged. A minimap button (0.1.3) opens or hides the frames on left-click and opens a menu on right-click (see 0.3.0 below). Drag it around the ring; the place is saved. The button uses a bundled gold 2x2 raid-frame icon; if that texture fails to load, a drawn 2x2 grid is used instead.

On and off (0.1.6): the Hide button, a minimap left-click, and `/frf off` turn the addon off. Off means it does nothing: no game events are registered, nothing updates the squares, no health or aura data is read, and the Minimap hook does nothing. The minimap button stays so you can turn it back on. If you turn it off during combat, the window hides when combat ends (the only event kept until then).

Debuffs (0.1.6): auras the game marks secret (in combat, and some spells always) are skipped, never read. Plain debuffs still show. If the game still refuses an aura read, debuff reads stop until combat ends or the next loading screen.

Spell buttons (0.2.0, paladin): a strip of small buttons sits under each square (0.3.0: the size follows how many show). Left to right: Cleanse, Blessing of Protection, Holy Light, Flash of Light, Holy Shock, Lay on Hands, Divine Intervention. Click a button to cast that spell on that square's player. Heals cast the highest rank you know. Divine Intervention has a gold edge and needs Shift + click; a plain click on it does nothing. A spell you do not know is grayed out and does nothing. The buttons are standard Blizzard click-to-cast buttons: the cast happens only because you clicked, and the addon never presses keys. A second line holds Blessing of Might, Blessing of Kings and Blessing of Wisdom (blue edge): a click blesses that player; Shift + click casts the Greater Blessing on that player's whole class (until you know the Greater one, Shift + click casts the regular blessing). Turn the rows off or on in options or with `/frf spells off` and `/frf spells on`. Like the rest of the layout, the row is built and moved only out of combat.

Removable debuffs (0.2.0): a colored outline around a square means that player has a debuff you can remove (for a paladin with Cleanse: Magic, Disease, Poison). The outline color is the debuff type. Debuffs the game hides in combat cannot be read, so they do not light the outline; the Cleanse button still works on them.

Split groups (0.2.0): turn on "Split groups" in options (or `/frf split on`) and each raid group becomes its own small window with a name bar (in By class, each class block). Drag a group by its name bar and put it anywhere on screen; each place is saved on this character. The main bar (title, Options, Hide) stays and still turns everything on and off. "Reset places" (or `/frf split reset`) puts the groups back next to the main bar. `/frf split off` joins them again. Like every layout change, moving or splitting works only out of combat.

Cooldown flash (0.2.0, paladin): when a cooldown you picked becomes ready during combat, its icon and name flash in the middle of the screen. Nothing pops out of combat, and it works only while you are in a party or raid, like the frames; never solo. Open the list with "Cooldown flash..." in options or `/frf flash`, and tick the spells you want (Holy Shock and Divine Favor are on to start; Lay on Hands, Blessing of Protection, Blessing of Freedom, Divine Shield, Divine Protection, Hammer of Justice, Hammer of Wrath, Consecration, Exorcism, Holy Wrath and Divine Intervention are there to turn on). "Test" shows what a flash and a proc alert look like. `/frf flash off` turns all flashes off; `/frf flash on` back on. The global cooldown never flashes.

Proc alerts (0.2.0, paladin): while Infusion of Light is on you (a Holy Shock or Flash of Light crit cut your next Holy Light's cast time), its own icon and name stay on screen, gently pulsing, until you use it. Same rules as the cooldown flash: only in combat, only in a party or raid. Turn it off or on under "Show while the proc is on you" in the cooldown list (`/frf flash`). The cooldown flash shows each spell's own icon too.

Alert look (0.2.0): in `/frf flash`, under "Look", set the Size (50% to 200%) and Opacity (20% to 100%) of the cooldown flash and of the proc popup separately. "Move alerts" shows both as previews you can drag anywhere on screen; click "Lock alerts" (or close the list) when done. Places, sizes and opacity are saved on this character. "Reset look" puts everything back.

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

Icon menu: right-click the minimap icon. Rows: Show or hide frames, Options, Per-player spell buttons, Cooldown flash, procs and alert look, Move alerts, Reset alert look, Test alerts (0.3.1: one row for the flash panel). The slash command for each is shown on its row and in the matching window. `/frf help` lists them all.

## 0.3.2 (fix-only, after Claude's review of 0.3.1)

Cleanse glow: cyan (0.30, 0.90, 1.00) and 3 px instead of gold and 2 px, so it no longer looks like Divine Intervention's gold Shift-only edge. DI's edge is unchanged.

Spell buttons on/off for the whole strip (for Ret or Prot, when you don't want the Holy click buttons): `/frf spells on`, `/frf spells off`, `/frf spells toggle` (bare `/frf spells` also toggles). The same switch is the "Spell buttons under each square (paladin)" checkbox in the options panel and a new "Spell buttons: on/off" row in the icon right-click menu (the label shows the current state). Off leaves only the health squares, and the squares keep click-to-target. The setting is saved. In combat the change is saved and applied when combat ends.

## 0.3.1 (fix-only, after Claude's review of 0.3.0)

Rows: the two lines of 0.2.0 are back. Line 1 holds the spells, line 2 the blessings (Might, Kings, Wisdom). Per-player hiding is applied first, then the buttons are sized by the longer line: a full line of 7 spells is 15 px compact (20 px normal), the smallest allowed button is 14 px compact (18 px normal). When every blessing is hidden, the spells use both rows or one bigger row, whichever gives the bigger button. Cleanse only is still one big button.

Cleanse hidden for a player: if a removable debuff appears in combat on a player whose Cleanse button you hid, there is no Cleanse button to light, so that frame keeps its normal look (nothing dims). When combat ends the frame switches to Cleanse only.

In combat, a debuff the game hides from addons (secret or blocked auras) will not light Cleanse and will not switch the frame to Cleanse only; the frame keeps its normal buttons.

"Reset all" in the per-player window now needs a second click ("Click again to reset all"; it disarms after about four seconds or when you do anything else).

The icon menu has one row for "Cooldown flash, procs and alert look..." (the look controls are inside that panel); the separate Alert look row is gone. The menu's gold outline now draws under the dark fill, so it shows as a thin rim instead of covering the whole menu.
