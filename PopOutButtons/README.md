# PopOut Buttons

Turn any slot on the game's **own action bars** into a **pop-out button**. Click it (or press
the slot's keybind) and a row of buttons pops out: spells, items, toys, mounts or macros.
Example: one button that holds every mage teleport and portal you know.

Your action bars stay exactly as they are. The addon puts a button on top of the slot you
pick, and that button moves, scales and hides with its bar (Edit Mode included). It does
not need any other addon.

## Making a pop-out

1. Hold **Shift+Alt**: every action bar slot gets a gold outline.
2. **Right-click** a slot and choose **Make pop-out here**. The settings window opens.
3. Fill it:
   - **Drag and drop** a spell, item, toy, mount or macro onto the pop-out button on your
     bar, or onto the list in the settings window.
   - **Add** from lists with search: Spells, Items (usable ones in your bags), Toys, Mounts,
     Macros.
   - **Sets** are ready-made and fill themselves: *Mage teleports*, *Mage portals*, every
     group from your spellbook (for example the game's own Teleport group), or "spells named
     ..." with any text you type. Spells you learn later are added on their own.
4. Pick the **icon**: type an icon ID, name or path, or **Browse...** a grid of icons (like the
   macro window). **Auto** uses the first button's icon.
5. Choose which way it **opens**: up (default), down, left or right.

Shift+Alt right-click the slot again to **edit** or **remove** the pop-out.

## Using it

- **Click** the pop-out button to open or close the row, then click what you want. The row
  closes after you use something, or when you click anywhere else (out of combat).
- The slot's **keybind** opens and closes the row.
- Everything works **in combat**. Changes made in combat (new entries, new icon, spells
  learned) show as soon as combat ends; that is a game rule for action buttons.

## Moving things

Same as on the game's own bars: hold **Shift** (the game's "pick up action" key) and drag
with the left mouse button. If you turned off *Lock Action Bars*, no key is needed. Out of
combat only.

- **Drag the pop-out button** onto another action bar slot to move the pop-out there. If
  that slot has a pop-out too, the two swap places.
- **Open the row and drag one of its buttons**:
  - onto another button in the row: it moves to that place;
  - onto a button in another pop-out's row, or onto another pop-out button: it moves into
    that pop-out;
  - onto empty ground (the game world): it is removed.
- A button that comes from a **set** (for example *Mage teleports*) stands for the whole
  set: it moves or removes the set.

## Notes

- Pop-outs are saved **per character**: bars and spells differ per character.
- The pop-out covers whatever was in the slot. An empty slot is the best choice.
- On a bar that changes with stance or form (for example the druid's forms or the rogue's
  stealth bar), the pop-out stays the same in every form.
- The Toys list shows the toys the game's Toy Box filter shows; if a toy is missing, check
  the Toy Box filters.

## Commands

- `/pob` (or `/popout`): open the settings
- `/pob list`: your pop-outs in chat
- `/pob errors`: caught errors (`/pob errors clear` empties the list)
