# CleanFrame

Clean, simple frames for **you, your target, your target's target, your focus and your pet**
in WoW Forever. Each frame shows only:

- a small **name bar**: "level name" on the left (with the unit's **faction crest** in front
  while it is PvP flagged: player, target, target of target and focus; on/off per frame) (?? as the level when it is hidden, e.g. bosses), **Elite** or **Boss** on the right
- the **health bar**
- the **power bar** (mana, rage, energy, ... in its own colour)
- **buffs** and **debuffs**, each in its own box outside the frame (under it by default;
  on by default for target and target of target). Hover one for its tooltip.

The **border** shows the target's level colour, like the game does: grey, green,
yellow, orange or red. Your own frame uses your class colour. Each frame can use a
custom colour instead.

Left-click a frame to target the unit, right-click it for the unit's menu (also in
combat). The game's own player, target, target-of-target, focus and pet frames are hidden.

**Mind control**: the game has no separate frame for it; the unit you control becomes
your pet. The Pet frame shows it and marks it **Mind controlled**.

## Settings

CleanFrame has its **own settings window** (Dungeon Journal look: dark brown and gold), with
the tabs in a list on the left. Open it with the **minimap button**, `/cfr`, the game's addon
menu, or the button on Options > AddOns > CleanFrame. Drag it to move it (the place is
remembered); Esc or the X closes it. Right-click the minimap button to unlock or lock the frames.

**Test mode** (General tab, `/cfr test`, or Shift-click the minimap button) shows every
frame with sample data: a different level colour, Elite/Boss/Mind controlled tag and power
type on each, moving health and sample buffs and debuffs. Change settings while it runs to see them
at once. It ends when you close the settings or combat starts. The Pet frame only
ever shows while you have a pet (also in test mode and when unlocked).

**Import / export** (General tab, `/cfr export`, `/cfr import`): all settings as one line
of text, to keep or share. Importing only takes known settings; nothing in the text is run as code.

(Up to 0.6.0 this addon was called ClearTargetFrame, with `/ctf`.)

The settings have tabs: **General** (unlock, hide the game's frames, minimap button,
reset positions), **Global**, and one tab per frame: Player, Target, Target of target, Focus, Pet.

**Global** sets everything for all frames at once (all settings below except the position).
A frame whose value is the same as Global follows it; a frame with its own, different value
keeps it: it overrides Global. On a frame tab a **gold dot** marks each setting that overrides
Global. Each frame tab has three buttons:

- **Reset to default values**: back to how CleanFrame first came (its position too).
- **Copy from global**: every Global setting copied to the frame, so it follows Global again (the position stays).
- **Undo**: takes back the last change on that tab, one step (also a reset or copy). The Global tab has Undo too.

Every frame tab and the Global tab have the same settings, so each frame can be set up on its own:

- **Show** the frame or not
- **Health / power text**: a text on the left and one on the right of each bar, each
  none, remaining (`1234`), value (`1234 / 2000`), percent (`62%`) or both. Default: percent left, value right.
- **Raid target icon**: the unit's raid target icon (skull, cross, star, ...) on the health bar,
  right after the left text (`85% [skull]        4200/5000`). On by default; turn it off per frame.
  **Raid target icon offset** (slider or type the number, -20 to 100, default 4) is the gap in pixels
  between the text and the icon; **Raid target icon size** (8 to 40, default 16) sets how big it is.
  Test mode and unlocked frames show a sample icon so you can set it.
  **Outline**: a coloured edge around the icon's own shape (white by default), so e.g. a green
  triangle still shows on a green bar. On/off, colour and thickness (1 to 8 pixels, default 2) per frame.
  It only shows when the unit has an icon.
- **Health colour**: green, or the class colour for players
- **Bar style**: Solid (one flat colour, the default), Gradient, Glossy, Striped or Classic (the game's own bar look). Class and power colours work with every style. The textures are drawn by `tools/make_bar_textures.py`.
- **Incoming heals**: heals on the way show as an extra piece after the health, in the health colour, 50% see-through (adjustable, on/off per frame).
- **Spell cost**: while you cast, the part of your mana (rage, energy) the spell will use turns 50% see-through on the player power bar (adjustable, on/off). Instant spells have no cast, so nothing shows for them.
- **In combat / resting** (player frame): crossed swords on the name bar in combat, a Zzz icon while resting, and the border turns red (combat) or yellow (resting). Both on/off, colours adjustable, in the Player tab.
- **Combo points** (Target tab only): your combo points as a row of circles on the target
  frame's edge, red when you have the point, dark when you don't, each with a white edge.
  By default along the bottom edge from left to right, with each circle's centre on the middle
  of the border line. Settings: edge and direction (bottom, top, left or right edge, either
  way), circle size, gap, edge thickness, X / Y offset (slider or type the number) and the
  three colours. On by default for rogues and druids; other classes can turn it on (the circles
  stay empty without combo points). Druids only see them in **cat form**. On/off is remembered per class. Test mode and the unlocked
  frame show sample points.
- **Size**: width, name bar, health bar and power bar heights, border size and scale
- **Position**: X and Y offset from the screen centre, with a slider or by typing the
  number (dragging the unlocked frame updates them too)
- **Border**: level colour (your class colour on the Player frame) or a custom colour
- **Spiky border on elites**: while the unit is elite (or rare elite), small spikes stick out
  all around the frame in the border colour; on a boss they are bigger. On by default for the
  Target frame only; on/off and **Spike size** (2 to 12 pixels, default 4) per frame. Test mode
  shows an elite (Target) and a boss (Target of target). The spike art is drawn by
  `tools/make_bar_textures.py`.
- **Debuffs** and **Buffs**, each in its own box: on or off, position (under, above, left
  or right of the frame; under by default), how many (16 by default), icon size, icons per row.
  On by default for Target and Target of target. When both boxes are on the same side, the
  debuffs sit next to the frame and the buffs beyond them.
  - Debuffs on a **friendly** unit: dispellable only (the ones you can remove, default) or all.
  - Debuffs on an **enemy** unit: all (default) or only mine (the ones you cast).
  - Buffs: always all of them, on friendly and enemy units.
  - The icons are drawn by the game's own aura frame, so they keep working in combat
    (WoW Forever hides aura data from addons in combat). Aura settings changed during
    a fight are applied when it ends.

Sizes and positions can't change in combat (a game rule); they apply when combat ends.

## Commands

| Command | What it does |
|---|---|
| `/cfr` | open the settings |
| `/cfr unlock` / `/cfr lock` | drag the frames / fix them in place |
| `/cfr test` | test mode on / off |
| `/cfr reset` | default positions |
| `/cfr export` / `/cfr import` | copy all settings as text / paste settings |
| `/cfr minimap on\|off` | show or hide the minimap button |
| `/cfr raidicon` | details on each frame's raid target icon, for troubleshooting |
| `/cfr auras` | what the game gives for the target's buffs and debuffs right now (troubleshooting) |
| `/cfr errors` | caught errors (`/cfr errors clear` empties the list) |

`/cleanframe` works the same as `/cfr`.

## Licence

MIT (see the repository).
