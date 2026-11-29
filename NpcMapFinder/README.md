# NPC Map Finder

Find any NPC on the world map by name. The search bar sits in the map's top bar, right
after the zone name:

    32/40 | Eastern Kingdoms | Riverglades | [Find an NPC     ] [ ] Keep pinned

- Type two or more letters: a list of matching NPC names drops down, with the zone each
  one is in (and "(3 NPCs)" when several NPCs share the name).
- Click a name, or press Enter for the first one: **every spot** of every NPC with that
  name gets a gold pin, and NPCs that walk around get their **walking route** drawn as
  a gold line. The map moves to them. An NPC inside a dungeon is pinned at its entrance.
- Hover a pin for the name, title, zone and coordinates.
- **Keep pinned** (unticked by default): unticked, closing the map removes the pins.
  Ticked, they stay until you log out or `/reload`. Loading screens (portals, boats,
  changing continents, dungeons) never remove them. A new search replaces the pins; the
  search box's x removes them.

Works on OpenMap's stitched map (pins show at every zoom) and on Blizzard's own maps.

## Needs

- **OpenMap**
- **QuestieDB** (with Questie): the NPC names, spots and walking routes come from its
  database, read through its public API. Nothing is copied into this addon.

## Commands

| Command | |
|---|---|
| `/nmf` | open the map with the search ready to type in |
| `/nmf <name>` | open the map and search for that NPC |
| `/nmf clear` | remove the pins |
| `/nmf errors` | caught errors (`/nmf errors clear` empties the list) |
