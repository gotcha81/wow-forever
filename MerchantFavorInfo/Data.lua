-- Merchant Favor Info: fixed facts about the Horde side of Merchant's Favor.
--
-- How the system works (player guides, December 2026):
--   * Waylaid Crates drop in the world and are sold on the Auction House. Fill one with
--     ONE of the bundles below and hand it to Dokimi for Merchant's Favor (a currency).
--   * Favor buys the rewards of Durotar Supply and Logistics. Most of them also need a
--     reputation standing with that faction.
--   * Reputation comes from three starter quests, Craftsman's Writs, and (from Friendly)
--     Forged Delivery Receipts: 15 Favor + one EMPTY crate = 50 reputation.
--
-- Sources: crate contents from method.gg and rankedboost.com (they agree on all 30);
-- Favor per crate from rankedboost.com and a second guide. Blizzard doesn't publish
-- these numbers. Item IDs were checked against the open ForeverDB data.

local _, ns = ...
local D = {}
ns.Data = D

D.CURRENCY = 3402       -- Merchant's Favor
D.FACTION = 2587        -- Durotar Supply and Logistics
D.FACTION_NAME = "Durotar Supply and Logistics" -- English fallback, the game's own name is preferred
D.RECEIPT = 262902      -- Forged Delivery Receipt
D.RECEIPT_FAVOR = 15    -- its price in Favor (a price seen at the vendor wins over this)
D.RECEIPT_REP = 50      -- reputation for handing one in

-- Total reputation (counted from Neutral 0) at which each standing starts. The keys are
-- the game's standing numbers: 4 Neutral ... 8 Exalted.
D.STANDINGS = { [4] = 0, [5] = 3000, [6] = 9000, [7] = 21000, [8] = 42000 }

-- Reputation per Craftsman's Writ, by rank.
D.WRITS = { { "Journeyman", 175 }, { "Expert", 225 }, { "Artisan", 300 } }

-- Crate types in the order they are listed in the window.
D.TYPES = { "Ore", "Ingots", "Herbs", "Parts", "Textiles", "Fabrics", "Curiosities" }

-- Every crate: item ID, English name (shown until the game knows the item), type,
-- level it needs, Favor it pays, and the bundles that fill it. A bundle is
-- { item ID, how many, English name }; ANY ONE bundle fills the crate.
D.CRATES = {
    { id = 248683, name = "Waylaid Crate: Apprentice Ore", type = "Ore", level = 10, favor = 5, fill = {
        { 2770, 20, "Copper Ore" }, { 2771, 20, "Tin Ore" } } },
    { id = 248687, name = "Waylaid Crate: Journeyman Ore", type = "Ore", level = 10, favor = 10, fill = {
        { 2775, 10, "Silver Ore" }, { 2772, 20, "Iron Ore" } } },
    { id = 248692, name = "Waylaid Crate: Expert Ore", type = "Ore", level = 20, favor = 15, fill = {
        { 2776, 10, "Gold Ore" }, { 3858, 20, "Mithril Ore" } } },
    { id = 248697, name = "Waylaid Crate: Artisan Ore", type = "Ore", level = 35, favor = 20, fill = {
        { 7911, 10, "Truesilver Ore" }, { 10620, 20, "Thorium Ore" }, { 11370, 20, "Dark Iron Ore" } } },

    { id = 248703, name = "Waylaid Crate: Apprentice Ingots", type = "Ingots", level = 10, favor = 10, fill = {
        { 2840, 20, "Copper Bar" }, { 3576, 20, "Tin Bar" }, { 2841, 10, "Bronze Bar" } } },
    { id = 248706, name = "Waylaid Crate: Journeyman Ingots", type = "Ingots", level = 10, favor = 20, fill = {
        { 2842, 10, "Silver Bar" }, { 3575, 20, "Iron Bar" } } },
    { id = 248709, name = "Waylaid Crate: Expert Ingots", type = "Ingots", level = 20, favor = 30, fill = {
        { 3860, 20, "Mithril Bar" }, { 3859, 15, "Steel Bar" }, { 3577, 10, "Gold Bar" } } },
    { id = 248712, name = "Waylaid Crate: Artisan Ingots", type = "Ingots", level = 35, favor = 40, fill = {
        { 11371, 2, "Dark Iron Bar" }, { 6037, 10, "Truesilver Bar" }, { 12359, 20, "Thorium Bar" } } },

    { id = 248682, name = "Waylaid Crate: Apprentice Herbs", type = "Herbs", level = 10, favor = 5, fill = {
        { 2447, 20, "Peacebloom" }, { 765, 20, "Silverleaf" }, { 2449, 10, "Earthroot" },
        { 785, 10, "Mageroyal" }, { 2450, 10, "Briarthorn" } } },
    { id = 248686, name = "Waylaid Crate: Journeyman Herbs", type = "Herbs", level = 10, favor = 10, fill = {
        { 3820, 10, "Stranglekelp" }, { 2453, 10, "Bruiseweed" }, { 3355, 10, "Wild Steelbloom" },
        { 3369, 10, "Grave Moss" }, { 3356, 10, "Kingsblood" } } },
    { id = 248690, name = "Waylaid Crate: Earthly Expert Herbs", type = "Herbs", level = 20, favor = 15, fill = {
        { 3357, 20, "Liferoot" }, { 3818, 10, "Fadeleaf" }, { 3821, 10, "Goldthorn" },
        { 3358, 10, "Khadgar's Whisker" } } },
    { id = 248691, name = "Waylaid Crate: Flowering Expert Herbs", type = "Herbs", level = 20, favor = 15, fill = {
        { 3819, 10, "Wintersbite" }, { 4625, 10, "Firebloom" }, { 8831, 20, "Purple Lotus" },
        { 8836, 10, "Arthas' Tears" } } },
    { id = 248695, name = "Waylaid Crate: Earthly Artisan Herbs", type = "Herbs", level = 35, favor = 20, fill = {
        { 13464, 10, "Golden Sansam" }, { 8838, 20, "Sungrass" }, { 8839, 10, "Blindweed" },
        { 8845, 10, "Ghost Mushroom" }, { 8846, 10, "Gromsblood" } } },
    { id = 248696, name = "Waylaid Crate: Flowering Artisan Herbs", type = "Herbs", level = 35, favor = 20, fill = {
        { 13463, 20, "Dreamfoil" }, { 13465, 20, "Mountain Silversage" }, { 13466, 20, "Plaguebloom" },
        { 13467, 20, "Icecap" } } },

    { id = 248704, name = "Waylaid Crate: Apprentice Parts", type = "Parts", level = 10, favor = 10, fill = {
        { 4359, 16, "Handful of Copper Bolts" }, { 4361, 16, "Copper Tube" }, { 4363, 4, "Copper Modulator" } } },
    { id = 248707, name = "Waylaid Crate: Journeyman Parts", type = "Parts", level = 10, favor = 20, fill = {
        { 4371, 8, "Bronze Tube" }, { 4375, 7, "Whirring Bronze Gizmo" }, { 4382, 4, "Bronze Framework" },
        { 10558, 45, "Gold Power Core" } } },
    { id = 248710, name = "Waylaid Crate: Expert Parts", type = "Parts", level = 20, favor = 30, fill = {
        { 4387, 8, "Iron Strut" }, { 10559, 5, "Mithril Tube" }, { 10560, 12, "Unstable Trigger" },
        { 10561, 5, "Mithril Casing" } } },
    { id = 248713, name = "Waylaid Crate: Artisan Parts", type = "Parts", level = 35, favor = 40, fill = {
        { 15994, 5, "Thorium Widget" }, { 18631, 5, "Truesilver Transformer" }, { 16000, 2, "Thorium Tube" } } },

    { id = 248684, name = "Waylaid Crate: Apprentice Textiles", type = "Textiles", level = 10, favor = 5, fill = {
        { 2589, 40, "Linen Cloth" }, { 2318, 20, "Light Leather" } } },
    { id = 248688, name = "Waylaid Crate: Journeyman Textiles", type = "Textiles", level = 10, favor = 10, fill = {
        { 2592, 20, "Wool Cloth" }, { 4306, 40, "Silk Cloth" }, { 2319, 20, "Medium Leather" } } },
    { id = 248693, name = "Waylaid Crate: Expert Textiles", type = "Textiles", level = 20, favor = 15, fill = {
        { 4338, 40, "Mageweave Cloth" }, { 4234, 20, "Heavy Leather" } } },
    { id = 248698, name = "Waylaid Crate: Artisan Textiles", type = "Textiles", level = 35, favor = 20, fill = {
        { 14047, 40, "Runecloth" }, { 4304, 20, "Thick Leather" }, { 8170, 20, "Rugged Leather" } } },

    { id = 248702, name = "Waylaid Crate: Apprentice Fabrics", type = "Fabrics", level = 10, favor = 10, fill = {
        { 4231, 2, "Cured Light Hide" }, { 2996, 20, "Bolt of Linen Cloth" } } },
    { id = 248705, name = "Waylaid Crate: Journeyman Fabrics", type = "Fabrics", level = 10, favor = 20, fill = {
        { 2997, 6, "Bolt of Woolen Cloth" }, { 4305, 10, "Bolt of Silk Cloth" }, { 4233, 2, "Cured Medium Hide" } } },
    { id = 248708, name = "Waylaid Crate: Expert Fabrics", type = "Fabrics", level = 20, favor = 30, fill = {
        { 4339, 8, "Bolt of Mageweave" }, { 4236, 2, "Cured Heavy Hide" } } },
    { id = 248711, name = "Waylaid Crate: Artisan Fabrics", type = "Fabrics", level = 35, favor = 40, fill = {
        { 14048, 8, "Bolt of Runecloth" }, { 8172, 2, "Cured Thick Hide" } } },

    { id = 248685, name = "Waylaid Crate: Apprentice Curiosities", type = "Curiosities", level = 10, favor = 5, fill = {
        { 10940, 20, "Strange Dust" }, { 10939, 4, "Greater Magic Essence" },
        { 10978, 6, "Small Glimmering Shard" }, { 11084, 2, "Large Glimmering Shard" } } },
    { id = 248689, name = "Waylaid Crate: Journeyman Curiosities", type = "Curiosities", level = 10, favor = 10, fill = {
        { 11083, 20, "Soul Dust" }, { 11082, 4, "Greater Astral Essence" },
        { 11138, 6, "Small Glowing Shard" }, { 11139, 2, "Large Glowing Shard" } } },
    { id = 248694, name = "Waylaid Crate: Expert Curiosities", type = "Curiosities", level = 20, favor = 15, fill = {
        { 11137, 20, "Vision Dust" }, { 11135, 4, "Greater Mystic Essence" },
        { 11177, 6, "Small Radiant Shard" }, { 11178, 2, "Large Radiant Shard" } } },
    { id = 248699, name = "Waylaid Crate: Artisan Curiosities", type = "Curiosities", level = 35, favor = 20, fill = {
        { 11176, 20, "Dream Dust" }, { 11175, 4, "Greater Nether Essence" },
        { 14343, 6, "Small Brilliant Shard" }, { 14344, 2, "Large Brilliant Shard" } } },
}

-- The Horde vendors in the camp west of the Crossroads (The Barrens), by NPC ID:
-- name, the reward group their goods are listed under, and map position.
D.VENDORS = {
    [256384] = { name = "Gishah", group = "General", x = 49.4, y = 29.4 },
    [256400] = { name = "Okamache", group = "General", x = 49.6, y = 28.8 },
    [256672] = { name = "Kurvelk Shadowhoof", group = "General", x = 49.8, y = 30.0 },
    [248196] = { name = "Apothecary Durelle", group = "Alchemy", x = 49.8, y = 29.6 },
    [248197] = { name = "Gor'mak", group = "Blacksmithing", x = 49.8, y = 29.6 },
    [248198] = { name = "Aza'bek", group = "Cooking", x = 49.6, y = 29.4 },
    [248199] = { name = "Beneris", group = "Enchanting", x = 49.6, y = 29.8 },
    [248200] = { name = "Fizzlefuse", group = "Engineering", x = 49.8, y = 29.6 },
    [248201] = { name = "Pawani", group = "Leatherworking", x = 49.6, y = 29.6 },
    [248202] = { name = "Jim'bek", group = "Tailoring", x = 49.6, y = 29.6 },
}
D.TURN_IN = { name = "Dokimi", x = 50.0, y = 29.2 }

-- Reward groups in the order they are listed in the window.
D.GROUPS = { "General", "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering",
             "Leatherworking", "Tailoring" }

-- The few rewards whose price and standing the public guides state. Everything else comes
-- from Atlas Loot and from the vendors themselves (Rewards.lua).
D.REWARDS = {
    [262902] = { standing = 5, favor = 15, npc = 256672, name = "Forged Delivery Receipt" },
    [270887] = { standing = 6, favor = 1200, npc = 256384, name = "Advertising License Application" },
    [284664] = { standing = 7, favor = 1500, npc = 256384, name = "Packmule Treat" },
    [262764] = { standing = 8, favor = 200, npc = 256384, name = "Durotar Supply and Logistics Tabard" },
    [262766] = { standing = 8, favor = 6000, npc = 256400, name = "Reins of the Pack Kodo" },
}

-- Lookups made once from the tables above: names[itemID] = English name, and
-- want[itemID] = how many of it one crate takes (how deep the AH scan has to look).
D.names, D.want = {}, {}
for _, crate in ipairs(D.CRATES) do
    D.names[crate.id] = crate.name
    D.want[crate.id] = 1
    for _, f in ipairs(crate.fill) do
        D.names[f[1]] = f[3]
        D.want[f[1]] = f[2]
    end
end
for id, r in pairs(D.REWARDS) do D.names[id] = r.name end

-- An item's name: the game's own (localized) one, else our English one while the game
-- is still fetching the item. Asks the game to fetch it.
function D.Name(id)
    local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    if name and name ~= "" then return name end
    if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return D.names[id] or ("item " .. id)
end

function D.Icon(id)
    return C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or 134400 -- 134400 = question mark
end

-- "Honored" in the player's language.
function D.StandingName(standing)
    return _G["FACTION_STANDING_LABEL" .. standing]
        or ({ [4] = "Neutral", [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" })[standing]
        or "?"
end
