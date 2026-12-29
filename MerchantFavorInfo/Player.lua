-- Merchant Favor Info: what the current character has (Favor, reputation, items, level).
-- Always read live from the game, nothing is saved.

local _, ns = ...
local Pl = {}
ns.Player = Pl

-- Some numbers on WoW Forever are "secret": addons may show them but any maths or
-- comparison on them is an error. Returns the value only if it is a normal number.
local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return type(v) == "number" and v or nil
end

function Pl:IsHorde()
    return UnitFactionGroup("player") == "Horde"
end

function Pl:Level()
    return Plain(UnitLevel("player")) or 1
end

-- Merchant's Favor in your purse; nil when the game doesn't say.
function Pl:Favor()
    local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(ns.Data.CURRENCY)
    return info and Plain(info.quantity)
end

-- Reputation with Durotar Supply and Logistics, counted from Neutral 0 (Friendly starts
-- at 3000), and the standing number (4 Neutral ... 8 Exalted). Third value: false when
-- the game has no data yet (faction not met), then it counts as Neutral 0.
function Pl:Reputation()
    local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(ns.Data.FACTION)
    local rep = data and Plain(data.currentStanding)
    if not rep then return 0, 4, false end
    local standing = 4
    for s = 5, 8 do
        if rep >= ns.Data.STANDINGS[s] then standing = s end
    end
    return rep, standing, true
end

-- The faction's name in the player's language.
function Pl:FactionName()
    local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(ns.Data.FACTION)
    return data and type(data.name) == "string" and data.name ~= "" and data.name or ns.Data.FACTION_NAME
end

-- How many of an item this character has in bags and bank.
function Pl:Count(id)
    local count = C_Item.GetItemCount and C_Item.GetItemCount(id, true) or 0
    return Plain(count) or 0
end
