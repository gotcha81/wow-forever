# Forever Quest Item Info

Hover an item in your bags and see whether it is a **quest item**, which **quest** it belongs
to, and whether you can **delete** it. For WoW Forever.

```
Quest                          The Missing Diplomat
Quest Complete - Can delete item
```

The status row under each quest is one of:

| Status | Meaning |
| --- | --- |
| **Keep item - Key quest** | The item is key related (see below). Shown instead of any other status. |
| **Keep item - Repeatable quest** | The quest can be done again. Shown instead of any other status except the key one. |
| **Quest Complete - Can delete item** | You finished the quest, and no other quest of yours still needs the item. |
| **Quest Complete** | You finished this quest, but another quest listed still needs the item (or is a "Keep item" quest). |
| **Quest Not Completed** | The quest is in your quest log. |
| **Not on Quest** | Not in your log and not done yet. |
| **Quest is Trivial** | Not done, and the last quest of its chain is grey for you. |

- Items that aren't quest items get **no lines at all**.
- Only **real quest items** count: items the game calls quest items, items that start a quest,
  and items with no other use (no vendor price, not a crafting material). Trade goods that a
  quest happens to ask for, like Linen Cloth, get nothing, so they are never called deletable.
- An item used by several quests gets a Quest + status pair for each quest of your faction and
  class (at most 3, then "+N more").
- It only advises. Deleting is always your own click.

**Key related** means any of:
- the item itself is a key;
- the quest, or a later quest in its chain, gives a key as a reward (dungeon keys);
- the quest or item is a step of a key or raid attunement in the **Attune** addon (only when
  Attune is installed; its "Dungeons" and "Misc" groups don't count).

If any quest of an item is a "Keep item" quest, no row of that item says "Can delete item".

## Needs

- **QuestieDB** (required). It knows every Forever quest. It's read at runtime; none of its
  data is copied into this addon. Questie itself is optional.
- **Attune** (optional), for attunement steps. Read at runtime only.

Right after login the addon reads every quest once, then every item once (for keys). This takes
a few seconds, spread out so the game doesn't stutter. Until the quests are read, only items
that start a quest show their lines; until the items are read, quests whose chain gives a key
aren't marked yet.

## Commands

- `/qii status`: QuestieDB connection and quest index state.
- `/qii item <item ID>` (or Shift-click an item into the command): what the tooltip decides for
  one item, and why, in a copy window.
- `/qii errors`: caught Lua errors (copy window). `/qii errors clear` empties the log.
