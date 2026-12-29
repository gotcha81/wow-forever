# Merchant Favor Info

A WoW Forever addon for Merchant's Favor and Durotar Supply and Logistics (**Horde** for now).
It tells you which Waylaid Crate is cheapest to fill, what Favor buys, and what it takes to
reach a reputation standing.

Open it with `/mfi`, from the addon menu by the minimap, or with the **Merchant Favor** tab
in the Auction House.

## Crates

All 30 Waylaid Crates, cheapest gold per Favor first: price of the empty crate plus its
cheapest filling. Any one of a crate's bundles fills it; click a crate to see them all.

- Tick crates and press **Scan AH: ticked crates**, or press **Scan AH: all crates**. Both look
  up the crates and everything that can fill them. Nothing is scanned until you press a button.
  With the Auction House closed, the scan runs when you next open it.
- Prices are for the whole bundle: 40 Silk Cloth is what the 40 cheapest really cost.
- **Count what I already have as free**: on, only what you still have to buy costs gold. Off,
  your own items count at their AH price, because you could sell them.
- Without an own scan, prices from Auctionator or TSM are used if installed.

## Rewards

What the Horde vendors sell for Favor, by standing and profession. Hover an item for what it
does, who sells it, the standing and price, and what earning the missing Favor would cost.

The addon ships only a handful of these. The rest comes from:

- **Atlas Loot Continued**, if installed: items and standings, read live. It has no Favor prices.
- **The vendors**: open each one in the camp west of the Crossroads once, and its items,
  standings and Favor prices are saved for all your characters.

## Reputation

Pick a standing to see the Forged Delivery Receipts, Favor, crates and rough gold it takes, or
how many Craftsman's Writs.

## Good to know

Crate contents, Favor per crate and reputation numbers come from player guides (method.gg,
rankedboost.com, warcraft.wiki.gg), not from Blizzard, and can change with a patch.

## Commands

| Command | |
|---|---|
| `/mfi` | open or close the window |
| `/mfi crates`, `/mfi rewards`, `/mfi rep` | open it on that page |
| `/mfi scan` | scan the AH for all crates and what fills them |
| `/mfi errors` | caught errors (`/mfi errors clear` empties the list) |
