# Crafting Info

Item tooltips for WoW Forever: what gear disenchants into, whether to disenchant,
vendor or AH it, and for crafters what reagents cost and what crafting earns.
(Called DisenchantInfo, `/dei`, up to 0.5.2; the command is now `/cri`.)

Laid out like TSM: a label on the left, the price on the right.

```
Best: Put on the AH                        1s 90c
Vendor                                        35c
AH (after 5% cut)                          1s 90c
Inventory                                       3
  Gotcha (bags 1, bank 1)
  Altname (bags 1)
Disenchant value                           1s 76c
  [icon] Strange Dust (80%)                1s 20c
  [icon] Lesser Magic Essence (20%)        16c (v)
Disenchant value (Arcane Salvager)         2s 20c
  [icon] Strange Dust (70%)                1s 20c
  [icon] Lesser Magic Essence (30%)        16c (v)
your log - logged 34 / 21 with Salvager (20 needed)
AH prices: own AH scan, 2 h old
```

A material row shows its **AH price**, or its **vendor price marked (v)** when no AH
price is known. The **Arcane Salvager** part shows the same rows with the Salvager.

- The **AH price** comes from the first of these that has one:
  1. **Auctionator**, if installed (run its scan at the Auction House).
  2. **Own scan**: when you open the Auction House, Crafting Info looks up only the
     enchanting materials and your own items (see below; at most once per 15 minutes,
     `/cri scan` forces it) and saves the lowest buyout. Can be switched off in the settings.
  3. **TradeSkillMaster** (DBMarket). Its market prices come from the TSM desktop app,
     which may not cover Forever realms.

  A grey line at the bottom says where the prices came from (and how old the own scan is).
- The **vendor price** is what the game says a merchant pays. For dust and essences
  that is often just a copper or two.
- **Disenchant value** is what one disenchant of this item gives on average
  (chance x amount x price).
- **Inventory**: how many of this item your characters have (bags, bank, worn), per
  character, for every character on this WoW account.
- The amount per material (x1-2) can be switched on in the settings.
- Prices are for one of the material.

Hovering a **material itself** (dust, essence, shard, Nexus Crystal) shows what one
costs on the AH (lowest buyout) and what a vendor pays for one.

## Disenchant, vendor or AH?

The green **Best:** line compares, for this item:

- **disenchant**: the average worth of one disenchant (each material at its AH price,
  or its vendor price when there is no AH price for it),
- **vendor**: what a merchant pays,
- **AH**: the lowest buyout on the AH minus the AH's 5% cut. Items that can't go on
  the AH (soulbound, bind on pickup, quest or account bound) get no AH row at all;
  "not checked yet" means no AH price is known for it yet.

It shows on **every character**, also ones that can't disenchant (then "disenchant"
means: send it to your enchanter). Switch it off in the settings.

### Your items' AH prices

Every character writes down its green, blue and purple armor and weapons: in the
bags, worn, and in the bank (the bank whenever you open it). The list is shared by
all characters on this WoW account. When you open the Auction House, the own scan
looks up the AH price of each of these items that can be traded, together with the
enchanting materials, so the prices of what you actually have stay up to date. Log in
on each character (and open its bank once) to add its items.

## Crafting

Open each of your profession windows once on every character (and again after you
learn new recipes): Crafting Info writes down the recipes you know and their reagents.
Like the item list, this is shared by all characters on this WoW account.

- **Hover a reagent** of one of your recipes: its AH price (lowest buyout, what you'd
  pay), the vendor's price if a vendor sells it, and what a vendor pays for it.
- **Hover something you can craft**: the **crafting cost** (each reagent at its vendor
  price when a vendor sells it, else its AH price), one row per reagent, and the
  **profit**: its AH price after the 5% cut minus the crafting cost (green or red).
  For a recipe that makes several, the cost is per item.
- **The AH scan** also looks up your recipes' reagents and what they make, but only
  for recipes you know, and not reagents that vendors sell (thread, vials, flux, ...).
  Vendor items are a short built-in list plus everything a merchant you visit sells
  without limit; visiting the merchant also teaches their price.
- Enchanting recipes make no item, so there's nothing to hover for them, but their
  reagents are scanned and priced.
- What a recipe makes that **binds on pickup** is never looked up on the AH.

### In the profession window

Crafting Info builds into the game's own profession window:

- **Recipe list**: each recipe shows its **profit** on the right: what the product sells
  for on the AH **after the 5% cut**, minus the crafting cost (green or red). Nothing shows
  until the product has an AH price (an AH scan, Auctionator or TSM).
- **Selected recipe**: a Crafting Info block in the details with the crafting **cost**,
  **AH (after 5% cut)**, **profit** and each reagent with its price ("(v)" = vendor price).
- **Filter** (the game's Filter menu): **Show (Crafting Info)**: All / Learned / **Not learned**.
  If the game's list comes up empty with Not learned (WoW Forever's window may not list
  them), Crafting Info draws its own not-learned list there: greyed recipes, profit on the
  right when known (highest first), click a recipe for its reagents, hover for cost / AH / profit.
- **Scan AH: not learned** (under the recipe list) looks up the reagents and products of
  this profession's not-learned recipes (not vendor items, not BoP products), so their
  profit can show. The normal AH scan stays short (learned recipes only). With the AH
  closed, the list is kept and looked up when you next open the AH.
- `/cri ui` shows which parts of the game's window were found (for troubleshooting).

If the game's window can't be built into, the separate **Crafting Info panel** opens next
to it instead (Show: All / Learned / Not learned, Sort: profit / name / cost, click a
recipe for its reagents). `/cri panel` opens or closes it by hand.

## Scan AH: crafting reagents

Look up the AH prices of a profession's reagents, whether or not you have that
profession. Nothing is scanned until you press the button (the automatic scan when the
AH opens doesn't include these).

- Open it from the **Crafting reagents** tab in the Auction House window's tab row
  (after Buy / Sell / Auctions; the panel opens docked to the AH's right edge), the **Scan AH: reagents** button under the profession window's recipe list,
  or `/cri reagents` anywhere.
- Pick a profession on the left, tick the reagents to look up, then press
  **Scan AH Enchanting**, **Scan AH Tailoring** and so on. With the AH closed, the list
  runs when you next open it.
- **Scan AH: all professions** looks up every listed reagent of every profession,
  ticked or not, each item once (several hundred lookups, several minutes).
- The list per profession: a built-in list of base reagents (cloth, leather, ore, bars,
  stones, gems, herbs, elementals, enchanting materials, cooking meat and fish), plus
  the reagents of every recipe your characters have opened (learned or not), plus
  [CraftLib](https://www.curseforge.com/wow/addons/craftlib)'s recipes if you have that
  addon installed (optional).
- Items a vendor always sells (no limit) are never listed or scanned.
- Ticks are saved for all your characters, by item: Linen Cloth ticked in Tailoring is
  ticked in First Aid too.

## Learning from your disenchants

Every disenchant you do is logged: the item, what came out, and whether the Arcane
Salvager was active. Items are grouped like the game does (armor or weapon, quality,
item level band). Once a group has enough disenchants (20 by default, see the settings),
the tooltip shows **your own numbers** instead of the standard table.

- Until then the chance comes from the standard Classic disenchant table. Those
  chances are not confirmed for WoW Forever, since the game client doesn't contain them.
- **Arcane Salvager**: nobody has published how much it helps. Its part says "Not known
  yet" until enough disenchants with the Salvager are logged for that group.
- `/cri stats` compares everything logged without and with the Salvager (dust,
  essence, shard and crystal: how often and how many). This is where its effect shows first.

### Is the Salvager active?

The setting has three choices: **Auto** (default), **On**, **Off**.
Auto looks for a buff with "Salvager" in its name. If the Salvager gives no buff
of its own, set it **On** by hand while you disenchant at one, and back to Auto or Off
afterwards. Use `/cri salvager` or right-click Crafting Info in the game's addon menu
to switch. Every tooltip reminds you while it's On by hand.

## Commands

| Command | |
|---|---|
| `/cri` | settings (also: Options > AddOns > Crafting Info, or click it in the addon menu) |
| `/cri salvager` | Salvager auto > on > off (or `/cri salvager on`) |
| `/cri scan` | look up AH prices now: materials + your items on all characters (Auction House open) |
| `/cri reagents` | pick reagents per profession and scan the AH for them |
| `/cri panel` | show / hide the separate crafting panel |
| `/cri ui` | what was found in the game's profession window |
| `/cri stats` | what's logged, without vs with the Salvager |
| `/cri buffs` | your buffs right now (to find the Salvager's buff) |
| `/cri errors` | caught errors |

## Settings

Who sees the lines (enchanters only, or every character), amount on/off, the average
worth line on/off, a chat line per logged disenchant, how many disenchants are needed
before your own numbers are used, the Salvager mode, and a button that forgets everything logged.
