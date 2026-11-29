-- Crafting Info: built-in list of crafting reagents per profession, for the
-- "Scan AH: crafting reagents" panel (Reagents.lua). It works for professions none of
-- your characters have.
--
-- Classic base materials and common reagents (cloth, leather, ore, bars, stones,
-- gems, herbs, elementals, enchanting materials, cooking meat and fish). Each item ID
-- is checked against WoW Forever recipe data. Vendor items you can always buy are
-- not on the list, and Reagents.lua also drops any item the addon knows a merchant
-- sells without limit. The reagents of recipes your characters have opened, learned
-- or not, are added at runtime, so Forever-only reagents show up once seen.

local _, ns = ...

ns.REAGENT_DATA = {
    ["Alchemy"] = { -- 51
        2447, -- Peacebloom
        765, -- Silverleaf
        2449, -- Earthroot
        785, -- Mageroyal
        2450, -- Briarthorn
        2452, -- Swiftthistle
        2453, -- Bruiseweed
        3820, -- Stranglekelp
        3355, -- Wild Steelbloom
        3369, -- Grave Moss
        3356, -- Kingsblood
        3357, -- Liferoot
        3818, -- Fadeleaf
        3821, -- Goldthorn
        3358, -- Khadgar's Whisker
        3819, -- Wintersbite
        4625, -- Firebloom
        8831, -- Purple Lotus
        8836, -- Arthas' Tears
        8838, -- Sungrass
        8839, -- Blindweed
        8845, -- Ghost Mushroom
        8846, -- Gromsblood
        13464, -- Golden Sansam
        13463, -- Dreamfoil
        13465, -- Mountain Silversage
        13466, -- Plaguebloom
        13467, -- Icecap
        13468, -- Black Lotus
        7067, -- Elemental Earth
        7068, -- Elemental Fire
        7070, -- Elemental Water
        7077, -- Heart of Fire
        7078, -- Essence of Fire
        7076, -- Essence of Earth
        7080, -- Essence of Water
        7082, -- Essence of Air
        12808, -- Essence of Undeath
        12803, -- Living Essence
        7972, -- Ichor of Undeath
        10286, -- Heart of the Wild
        6358, -- Oily Blackmouth
        6359, -- Firefin Snapper
        13422, -- Stonescale Eel
        6370, -- Blackmouth Oil
        6371, -- Fire Oil
        13423, -- Stonescale Oil
        3575, -- Iron Bar
        3860, -- Mithril Bar
        12359, -- Thorium Bar
        12363, -- Arcane Crystal
    },
    ["Blacksmithing"] = { -- 65
        2840, -- Copper Bar
        2841, -- Bronze Bar
        2842, -- Silver Bar
        3575, -- Iron Bar
        3577, -- Gold Bar
        3859, -- Steel Bar
        3860, -- Mithril Bar
        6037, -- Truesilver Bar
        12359, -- Thorium Bar
        11371, -- Dark Iron Bar
        12360, -- Arcanite Bar
        12655, -- Enchanted Thorium Bar
        2835, -- Rough Stone
        2836, -- Coarse Stone
        2838, -- Heavy Stone
        7912, -- Solid Stone
        12365, -- Dense Stone
        774, -- Malachite
        818, -- Tigerseye
        1210, -- Shadowgem
        1206, -- Moss Agate
        1705, -- Lesser Moonstone
        1529, -- Jade
        3864, -- Citrine
        7909, -- Aquamarine
        7910, -- Star Ruby
        12361, -- Blue Sapphire
        12799, -- Large Opal
        12364, -- Huge Emerald
        12800, -- Azerothian Diamond
        11754, -- Black Diamond
        5498, -- Small Lustrous Pearl
        5500, -- Iridescent Pearl
        7971, -- Black Pearl
        13926, -- Golden Pearl
        7067, -- Elemental Earth
        7068, -- Elemental Fire
        7070, -- Elemental Water
        7069, -- Elemental Air
        7077, -- Heart of Fire
        7075, -- Core of Earth
        7079, -- Globe of Water
        7078, -- Essence of Fire
        7076, -- Essence of Earth
        7080, -- Essence of Water
        7082, -- Essence of Air
        12808, -- Essence of Undeath
        12803, -- Living Essence
        12811, -- Righteous Orb
        12662, -- Demonic Rune
        12809, -- Guardian Stone
        17010, -- Fiery Core
        17011, -- Lava Core
        11382, -- Blood of the Mountain
        2318, -- Light Leather
        2319, -- Medium Leather
        4234, -- Heavy Leather
        4304, -- Thick Leather
        8170, -- Rugged Leather
        12810, -- Enchanted Leather
        2589, -- Linen Cloth
        4338, -- Mageweave Cloth
        17203, -- Sulfuron Ingot
        7911, -- Truesilver Ore
        11370, -- Dark Iron Ore
    },
    ["Cooking"] = { -- 86
        3173, -- Bear Meat
        3730, -- Big Bear Meat
        3172, -- Boar Intestines
        2677, -- Boar Ribs
        3404, -- Buzzard Wing
        21024, -- Chimaerok Tenderloin
        769, -- Chunk of Boar Meat
        5503, -- Clam Meat
        2673, -- Coyote Meat
        2886, -- Crag Boar Rib
        2675, -- Crawler Claw
        2674, -- Crawler Meat
        1081, -- Crisp Spider Meat
        2924, -- Crocolisk Meat
        13888, -- Darkclaw Lobster
        6522, -- Deviate Fish
        5051, -- Dig Rat
        3818, -- Fadeleaf
        4655, -- Giant Clam Meat
        12207, -- Giant Egg
        2251, -- Gooey Spider Leg
        723, -- Goretusk Liver
        731, -- Goretusk Snout
        12204, -- Heavy Kodo Meat
        249796, -- Hyjal Berries
        5467, -- Kodo Meat
        5637, -- Large Fang
        13893, -- Large Raw Mightfish
        1015, -- Lean Wolf Flank
        3357, -- Liferoot
        3731, -- Lion Meat
        785, -- Mageroyal
        12223, -- Meaty Bat Wing
        13465, -- Mountain Silversage
        730, -- Murloc Eye
        1468, -- Murloc Fin
        12037, -- Mystery Meat
        2447, -- Peacebloom
        3685, -- Raptor Egg
        12184, -- Raptor Flesh
        6291, -- Raw Brilliant Smallfish
        6308, -- Raw Bristle Whisker Catfish
        13754, -- Raw Glossy Mightfish
        21153, -- Raw Greater Sagefish
        6317, -- Raw Loch Frenzy
        6289, -- Raw Longjaw Mud Snapper
        8365, -- Raw Mithril Head Trout
        13759, -- Raw Nightfin Snapper
        13890, -- Raw Plated Armorfish
        6361, -- Raw Rainbow Fin Albacore
        13758, -- Raw Redgill
        6362, -- Raw Rockscale Cod
        21071, -- Raw Sagefish
        6303, -- Raw Slitherskin Mackerel
        4603, -- Raw Spotted Yellowtail
        13756, -- Raw Summer Bass
        13760, -- Raw Sunscale Salmon
        13889, -- Raw Whitescale Salmon
        13755, -- Raw Winter Squid
        12203, -- Red Wolf Meat
        18255, -- Runn Tum Tuber
        5466, -- Scorpid Stinger
        6889, -- Small Egg
        4402, -- Small Flame Sac
        5465, -- Small Spider Leg
        1475, -- Small Venom Sac
        5468, -- Soft Frenzy Flesh
        3174, -- Spider Ichor
        5471, -- Stag Meat
        5469, -- Strider Meat
        729, -- Stringy Vulture Meat
        2672, -- Stringy Wolf Meat
        8838, -- Sungrass
        2452, -- Swiftthistle
        5504, -- Tangy Clam Meat
        12206, -- Tender Crab Meat
        3667, -- Tender Crocolisk Meat
        12208, -- Tender Wolf Meat
        5470, -- Thunder Lizard Tail
        12202, -- Tiger Meat
        1080, -- Tough Condor Meat
        3712, -- Turtle Meat
        251524, -- Whimsyfin
        12205, -- White Spider Meat
        8146, -- Wicked Claw
        7974, -- Zesty Clam Meat
    },
    ["Enchanting"] = { -- 61
        10940, -- Strange Dust
        11083, -- Soul Dust
        11137, -- Vision Dust
        11176, -- Dream Dust
        16204, -- Illusion Dust
        10938, -- Lesser Magic Essence
        10939, -- Greater Magic Essence
        10998, -- Lesser Astral Essence
        11082, -- Greater Astral Essence
        11134, -- Lesser Mystic Essence
        11135, -- Greater Mystic Essence
        11174, -- Lesser Nether Essence
        11175, -- Greater Nether Essence
        16202, -- Lesser Eternal Essence
        16203, -- Greater Eternal Essence
        10978, -- Small Glimmering Shard
        11084, -- Large Glimmering Shard
        11138, -- Small Glowing Shard
        11139, -- Large Glowing Shard
        11177, -- Small Radiant Shard
        11178, -- Large Radiant Shard
        14343, -- Small Brilliant Shard
        14344, -- Large Brilliant Shard
        20725, -- Nexus Crystal
        6338, -- Silver Rod
        11128, -- Golden Rod
        11144, -- Truesilver Rod
        16206, -- Arcanite Rod
        6037, -- Truesilver Bar
        12359, -- Thorium Bar
        1210, -- Shadowgem
        7909, -- Aquamarine
        11754, -- Black Diamond
        12363, -- Arcane Crystal
        5500, -- Iridescent Pearl
        7971, -- Black Pearl
        13926, -- Golden Pearl
        7067, -- Elemental Earth
        7068, -- Elemental Fire
        7077, -- Heart of Fire
        7075, -- Core of Earth
        7079, -- Globe of Water
        7081, -- Breath of Wind
        7078, -- Essence of Fire
        7076, -- Essence of Earth
        7080, -- Essence of Water
        7082, -- Essence of Air
        12808, -- Essence of Undeath
        12803, -- Living Essence
        7972, -- Ichor of Undeath
        12811, -- Righteous Orb
        12809, -- Guardian Stone
        11382, -- Blood of the Mountain
        3356, -- Kingsblood
        3819, -- Wintersbite
        4625, -- Firebloom
        8831, -- Purple Lotus
        8838, -- Sungrass
        13467, -- Icecap
        13468, -- Black Lotus
        8170, -- Rugged Leather
    },
    ["Engineering"] = { -- 63
        2840, -- Copper Bar
        2841, -- Bronze Bar
        2842, -- Silver Bar
        3575, -- Iron Bar
        3577, -- Gold Bar
        3859, -- Steel Bar
        3860, -- Mithril Bar
        6037, -- Truesilver Bar
        12359, -- Thorium Bar
        11371, -- Dark Iron Bar
        12360, -- Arcanite Bar
        12655, -- Enchanted Thorium Bar
        2835, -- Rough Stone
        2836, -- Coarse Stone
        2838, -- Heavy Stone
        7912, -- Solid Stone
        12365, -- Dense Stone
        774, -- Malachite
        818, -- Tigerseye
        1210, -- Shadowgem
        1206, -- Moss Agate
        1705, -- Lesser Moonstone
        1529, -- Jade
        3864, -- Citrine
        7909, -- Aquamarine
        7910, -- Star Ruby
        12361, -- Blue Sapphire
        12799, -- Large Opal
        12364, -- Huge Emerald
        12800, -- Azerothian Diamond
        7067, -- Elemental Earth
        7068, -- Elemental Fire
        7069, -- Elemental Air
        7077, -- Heart of Fire
        7075, -- Core of Earth
        7079, -- Globe of Water
        7078, -- Essence of Fire
        7076, -- Essence of Earth
        7080, -- Essence of Water
        7082, -- Essence of Air
        12808, -- Essence of Undeath
        12803, -- Living Essence
        7972, -- Ichor of Undeath
        10286, -- Heart of the Wild
        17010, -- Fiery Core
        17011, -- Lava Core
        2589, -- Linen Cloth
        2592, -- Wool Cloth
        4306, -- Silk Cloth
        4338, -- Mageweave Cloth
        14047, -- Runecloth
        2996, -- Bolt of Linen Cloth
        4305, -- Bolt of Silk Cloth
        4339, -- Bolt of Mageweave
        2318, -- Light Leather
        2319, -- Medium Leather
        4234, -- Heavy Leather
        4304, -- Thick Leather
        8170, -- Rugged Leather
        12810, -- Enchanted Leather
        4337, -- Thick Spider's Silk
        10285, -- Shadow Silk
        14227, -- Ironweb Spider Silk
    },
    ["First Aid"] = { -- 8
        2589, -- Linen Cloth
        2592, -- Wool Cloth
        4306, -- Silk Cloth
        4338, -- Mageweave Cloth
        14047, -- Runecloth
        1475, -- Small Venom Sac
        1288, -- Large Venom Sac
        19441, -- Huge Venom Sac
    },
    ["Leatherworking"] = { -- 71
        2934, -- Ruined Leather Scraps
        2318, -- Light Leather
        2319, -- Medium Leather
        4234, -- Heavy Leather
        4304, -- Thick Leather
        8170, -- Rugged Leather
        12810, -- Enchanted Leather
        783, -- Light Hide
        4232, -- Medium Hide
        4235, -- Heavy Hide
        8171, -- Rugged Hide
        4231, -- Cured Light Hide
        4233, -- Cured Medium Hide
        4236, -- Cured Heavy Hide
        8172, -- Cured Thick Hide
        15407, -- Cured Rugged Hide
        5784, -- Slimy Murloc Scale
        5785, -- Thick Murloc Scale
        8154, -- Scorpid Scale
        8167, -- Turtle Scale
        7286, -- Black Whelp Scale
        7287, -- Red Whelp Scale
        7392, -- Green Whelp Scale
        15412, -- Green Dragonscale
        15415, -- Blue Dragonscale
        15416, -- Black Dragonscale
        15414, -- Red Dragonscale
        15417, -- Devilsaur Leather
        15422, -- Frostsaber Leather
        15419, -- Warbear Leather
        15423, -- Chimera Leather
        17012, -- Core Leather
        15420, -- Ironfeather
        4461, -- Raptor Hide
        15409, -- Refined Deeprock Salt
        19767, -- Primal Bat Leather
        19768, -- Primal Tiger Leather
        4338, -- Mageweave Cloth
        14047, -- Runecloth
        14256, -- Felcloth
        14342, -- Mooncloth
        2997, -- Bolt of Woolen Cloth
        4305, -- Bolt of Silk Cloth
        3182, -- Spider's Silk
        4337, -- Thick Spider's Silk
        14227, -- Ironweb Spider Silk
        1210, -- Shadowgem
        1206, -- Moss Agate
        1529, -- Jade
        3864, -- Citrine
        12361, -- Blue Sapphire
        12799, -- Large Opal
        12364, -- Huge Emerald
        12800, -- Azerothian Diamond
        11754, -- Black Diamond
        5498, -- Small Lustrous Pearl
        5500, -- Iridescent Pearl
        7971, -- Black Pearl
        7067, -- Elemental Earth
        7070, -- Elemental Water
        7069, -- Elemental Air
        7075, -- Core of Earth
        7078, -- Essence of Fire
        7076, -- Essence of Earth
        7080, -- Essence of Water
        7082, -- Essence of Air
        12803, -- Living Essence
        12809, -- Guardian Stone
        17010, -- Fiery Core
        17011, -- Lava Core
        8169, -- Thick Hide
    },
    ["Mining"] = { -- 10
        2770, -- Copper Ore
        2771, -- Tin Ore
        2772, -- Iron Ore
        2775, -- Silver Ore
        2776, -- Gold Ore
        3858, -- Mithril Ore
        7911, -- Truesilver Ore
        10620, -- Thorium Ore
        11370, -- Dark Iron Ore
        248815, -- Heavy Thorium Ore
    },
    ["Tailoring"] = { -- 54
        2589, -- Linen Cloth
        2592, -- Wool Cloth
        4306, -- Silk Cloth
        4338, -- Mageweave Cloth
        14047, -- Runecloth
        14256, -- Felcloth
        14342, -- Mooncloth
        2996, -- Bolt of Linen Cloth
        2997, -- Bolt of Woolen Cloth
        4305, -- Bolt of Silk Cloth
        4339, -- Bolt of Mageweave
        14048, -- Bolt of Runecloth
        3182, -- Spider's Silk
        4337, -- Thick Spider's Silk
        10285, -- Shadow Silk
        14227, -- Ironweb Spider Silk
        2318, -- Light Leather
        2319, -- Medium Leather
        4234, -- Heavy Leather
        4304, -- Thick Leather
        8170, -- Rugged Leather
        12810, -- Enchanted Leather
        1210, -- Shadowgem
        1529, -- Jade
        3864, -- Citrine
        7910, -- Star Ruby
        12364, -- Huge Emerald
        12800, -- Azerothian Diamond
        5498, -- Small Lustrous Pearl
        5500, -- Iridescent Pearl
        7971, -- Black Pearl
        13926, -- Golden Pearl
        7067, -- Elemental Earth
        7068, -- Elemental Fire
        7070, -- Elemental Water
        7069, -- Elemental Air
        7077, -- Heart of Fire
        7079, -- Globe of Water
        7078, -- Essence of Fire
        7076, -- Essence of Earth
        7080, -- Essence of Water
        7082, -- Essence of Air
        12808, -- Essence of Undeath
        12803, -- Living Essence
        7972, -- Ichor of Undeath
        10286, -- Heart of the Wild
        12811, -- Righteous Orb
        12662, -- Demonic Rune
        12809, -- Guardian Stone
        17010, -- Fiery Core
        17011, -- Lava Core
        4625, -- Firebloom
        8831, -- Purple Lotus
        13468, -- Black Lotus
    },
}
