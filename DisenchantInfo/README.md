# DisenchantInfo

For enchanters in WoW Forever: hover over an item and its tooltip shows what it
disenchants into.

```
Best: Put on the AH (1s 90c)
  disenchant 1s 76c - vendor 35c - AH 1s 90c after 5% cut
Disenchant
  [icon] Strange Dust - 80% - 3c - 1s 20c
  [icon] Lesser Magic Essence - 20% - 16c - 4s
  Average worth - 7c - 1s 76c
Disenchant (Arcane Salvager)
  [icon] Strange Dust - 70% - 3c - 1s 20c
  [icon] Lesser Magic Essence - 30% - 16c - 4s
  Average worth - 7c - 2s 20c
your log - logged 34 / 21 with Salvager (20 needed)
```

Each line is: **icon, material, chance, vendor price, AH price**. The **Arcane Salvager**
part shows the same lines with the Salvager.

- The **AH price** comes from the first of these that has one:
  1. **Auctionator**, if installed (run its scan at the Auction House).
  2. **Own scan**: when you open the Auction House, DisenchantInfo looks up only the
     enchanting materials and your own items (see below; at most once per 15 minutes,
     `/dei scan` forces it) and saves the lowest buyout. Can be switched off in the settings.
  3. **TradeSkillMaster** (DBMarket). Its market prices come from the TSM desktop app,
     which may not cover Forever realms.

  A grey line under the lines says where the prices came from (and how old the own
  scan is). With no source yet there is no AH column: the lines end after the vendor price.
- The **vendor price** is what the game says a merchant pays. For dust and essences
  that is often just a copper or two.
- **Average worth** is what one disenchant of this item gives on average
  (chance x amount x price), at vendor and on the AH.
- The amount per material (x1-2) can be switched on in the settings.
- Prices are for one of the material.

## Disenchant, vendor or AH?

The green **Best:** line compares, for this item:

- **disenchant**: the average worth of one disenchant (each material at its AH price,
  or its vendor price when there is no AH price for it),
- **vendor**: what a merchant pays,
- **AH**: the lowest buyout on the AH minus the AH's 5% cut. Soulbound items can't go
  on the AH; "not checked yet" means no AH price is known for it yet.

It shows on **every character**, also ones that can't disenchant (then "disenchant"
means: send it to your enchanter). Switch it off in the settings.

### Your items' AH prices

Every character writes down its green, blue and purple armor and weapons: in the
bags, worn, and in the bank (the bank whenever you open it). The list is shared by
all characters on this WoW account. When you open the Auction House, the own scan
looks up the AH price of each of these items that can be traded, together with the
enchanting materials, so the prices of what you actually have stay up to date. Log in
on each character (and open its bank once) to add its items.

## Learning from your disenchants

Every disenchant you do is logged: the item, what came out, and whether the Arcane
Salvager was active. Items are grouped like the game does (armor or weapon, quality,
item level band). Once a group has enough disenchants (20 by default, see the settings),
the tooltip shows **your own numbers** instead of the standard table.

- Until then the chance comes from the standard Classic disenchant table. Those
  chances are not confirmed for WoW Forever, since the game client doesn't contain them.
- **Arcane Salvager**: nobody has published how much it helps. Its part says "Not known
  yet" until enough disenchants with the Salvager are logged for that group.
- `/dei stats` compares everything logged without and with the Salvager (dust,
  essence, shard and crystal: how often and how many). This is where its effect shows first.

### Is the Salvager active?

The setting has three choices: **Auto** (default), **On**, **Off**.
Auto looks for a buff with "Salvager" in its name. If the Salvager gives no buff
of its own, set it **On** by hand while you disenchant at one, and back to Auto or Off
afterwards. Use `/dei salvager` or right-click DisenchantInfo in the game's addon menu
to switch. Every tooltip reminds you while it's On by hand.

## Commands

| Command | |
|---|---|
| `/dei` | settings (also: Options > AddOns > DisenchantInfo, or click it in the addon menu) |
| `/dei salvager` | Salvager auto > on > off (or `/dei salvager on`) |
| `/dei scan` | look up AH prices now: materials + your items on all characters (Auction House open) |
| `/dei stats` | what's logged, without vs with the Salvager |
| `/dei buffs` | your buffs right now (to find the Salvager's buff) |
| `/dei errors` | caught errors |

## Settings

Who sees the lines (enchanters only, or every character), amount on/off, the average
worth line on/off, a chat line per logged disenchant, how many disenchants are needed
before your own numbers are used, the Salvager mode, and a button that forgets everything logged.
