-- Crafting Info: the recipes your characters know, and which reagents vendors sell.
--
-- Recipes: the game shows a profession's recipes to addons only while its window is
-- open, so each profession is written down when you open it (once per character is
-- enough; again after learning new recipes). Saved account wide in
-- CraftingInfoDB.recipes[character][profession] = { name, time, list = { recipe, ... } }
-- where a recipe is { name, out = itemID or nil (enchants make no item), yield,
-- reagents = { { id, n }, ... } } (required reagents only).
--
-- Vendor reagents: reagents a vendor sells (thread, vials, flux, ...) are not looked
-- up on the AH. A short built-in list, plus every item a merchant you visit sells
-- without limit, with its price: CraftingInfoDB.vendorBuy[itemID] = copper each.

local _, ns = ...
local R = {}
ns.Professions = R

-- Common trade goods sold by vendors (merchant visits add the rest, with prices).
R.VENDOR_ITEMS = {
    [2320] = true, [2321] = true, [4291] = true, [8343] = true, [14341] = true, -- threads
    [3371] = true, [3372] = true, [8925] = true, [18256] = true,                -- vials
    [2880] = true, [3466] = true, [18567] = true,                               -- flux
    [2324] = true, [2325] = true, [2604] = true, [2605] = true, [4340] = true,  -- bleach, dyes
    [4341] = true, [4342] = true, [6260] = true, [6261] = true, [10290] = true,
    [4289] = true, [2678] = true, [2692] = true, [3713] = true, [2665] = true,  -- salt, spices, herbs
    [159] = true, [1179] = true, [2596] = true, [2894] = true,                  -- drinks
    [6217] = true, [3857] = true, [4399] = true, [4400] = true, [4470] = true,  -- rod, coal, stocks, wood
    [10647] = true, [10648] = true, [11291] = true,                             -- ink, parchment, star wood
}

local function CharKey()
    local name, realm = UnitFullName("player")
    realm = realm and realm ~= "" and realm or (GetRealmName and GetRealmName() or "?")
    return (name or "?") .. "-" .. realm
end

function R:IsVendorItem(id)
    return self.VENDOR_ITEMS[id] or ns.db.vendorBuy[id] ~= nil
end

-- What a vendor asks for one (nil when not seen at a merchant yet).
function R:VendorBuy(id)
    local p = ns.db.vendorBuy[id]
    if type(p) == "number" and p > 0 then return p end
end

---------------------------------------------------------------------------------------
-- Reading the open profession window
---------------------------------------------------------------------------------------

local function Yield(minQ, maxQ)
    minQ, maxQ = tonumber(minQ) or 1, tonumber(maxQ) or tonumber(minQ) or 1
    if minQ < 1 then minQ = 1 end
    if maxQ < minQ then maxQ = minQ end
    return (minQ + maxQ) / 2
end

-- Current client: C_TradeSkillUI.
local function ReadModern()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeSchematic) then return nil end
    -- someone else's profession, a guild's or an NPC's: not yours
    for _, fn in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsNPCCrafting" }) do
        if T[fn] and T[fn]() then return nil end
    end
    local profName
    if T.GetBaseProfessionInfo then
        local info = T.GetBaseProfessionInfo()
        profName = info and info.professionName
    end
    local list = {}
    for _, recipeID in ipairs(T.GetAllRecipeIDs() or {}) do
        local info = T.GetRecipeInfo and T.GetRecipeInfo(recipeID)
        if info and info.learned then
            local ok, s = pcall(T.GetRecipeSchematic, recipeID, false)
            if ok and s then
                local reagents = {}
                local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
                for _, slot in ipairs(s.reagentSlotSchematics or {}) do
                    local first = slot.reagents and slot.reagents[1]
                    if first and first.itemID and (basic == nil or slot.reagentType == basic) then
                        reagents[#reagents + 1] = { id = first.itemID, n = slot.quantityRequired or 1 }
                    end
                end
                local out = s.outputItemID
                list[#list + 1] = { name = info.name or s.name, out = out,
                                    yield = Yield(s.quantityMin, s.quantityMax), reagents = reagents }
            end
        end
    end
    return profName, list
end

local function IDFromLink(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- Older clients: the trade skill window, and the craft window (enchanting).
local function ReadClassic(kind)
    local api = kind == "craft"
        and { num = GetNumCrafts, info = GetCraftInfo, link = GetCraftItemLink, nReag = GetCraftNumReagents,
              reag = GetCraftReagentInfo, reagLink = GetCraftReagentItemLink, name = GetCraftDisplaySkillLine,
              made = nil }
        or { num = GetNumTradeSkills, info = GetTradeSkillInfo, link = GetTradeSkillItemLink,
             nReag = GetTradeSkillNumReagents, reag = GetTradeSkillReagentInfo,
             reagLink = GetTradeSkillReagentItemLink, name = GetTradeSkillLine, made = GetTradeSkillNumMade }
    if not (api.num and api.info and api.nReag) then return nil end
    local profName = api.name and api.name() or nil
    local list = {}
    for i = 1, api.num() or 0 do
        local name, second, third = api.info(i)
        local rowType = kind == "craft" and third or second -- GetCraftInfo: name, subName, type
        if name and rowType ~= "header" then
            local reagents = {}
            for r = 1, api.nReag(i) or 0 do
                local _, _, n = api.reag(i, r)
                local id = IDFromLink(api.reagLink and api.reagLink(i, r))
                if id then reagents[#reagents + 1] = { id = id, n = n or 1 } end
            end
            local minQ, maxQ = 1, 1
            if api.made then minQ, maxQ = api.made(i) end
            list[#list + 1] = { name = name, out = IDFromLink(api.link and api.link(i)),
                                yield = Yield(minQ, maxQ), reagents = reagents }
        end
    end
    return profName, list
end

local function Save(profName, list)
    if not list or #list == 0 then return end
    local key = CharKey()
    local mine = ns.db.recipes[key]
    if type(mine) ~= "table" then mine = {}; ns.db.recipes[key] = mine end
    profName = profName or "?"
    mine[profName] = { time = time(), list = list }
    R.index = nil -- rebuilt on the next lookup
end

local function ReadOpenWindow(kind)
    local profName, list
    if kind ~= "craft" then profName, list = ReadModern() end
    if not list then profName, list = ReadClassic(kind) end
    Save(profName, list)
end

---------------------------------------------------------------------------------------
-- Vendors
---------------------------------------------------------------------------------------

local function ReadMerchant()
    local n = GetMerchantNumItems and GetMerchantNumItems() or 0
    for i = 1, n do
        local id = GetMerchantItemID and GetMerchantItemID(i)
        local price, qty, available, extended
        if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
            local info = C_MerchantFrame.GetItemInfo(i)
            if info then price, qty, available, extended = info.price, info.stackCount, info.numAvailable, info.hasExtendedCost end
        elseif GetMerchantItemInfo then
            local _
            _, _, price, qty, available, _, _, extended = GetMerchantItemInfo(i)
        end
        -- unlimited supply, paid in gold only: a real vendor item
        if id and type(price) == "number" and price > 0 and available == -1 and not extended then
            ns.db.vendorBuy[id] = price / math.max(1, qty or 1)
        end
    end
end

---------------------------------------------------------------------------------------
-- Lookups
---------------------------------------------------------------------------------------

-- [itemID] = the recipe that makes it (from any character).
local function Index()
    if R.index then return R.index end
    local idx = {}
    for _, profs in pairs(ns.db.recipes) do
        if type(profs) == "table" then
            for _, p in pairs(profs) do
                for _, rec in ipairs(type(p) == "table" and type(p.list) == "table" and p.list or {}) do
                    if rec.out then idx[rec.out] = rec end
                end
            end
        end
    end
    R.index = idx
    return idx
end

function R:RecipeFor(itemID)
    return itemID and Index()[itemID]
end

-- Every item to look up on the AH for crafting: the reagents (minus vendor items)
-- and what the recipes make. { [itemID] = true }
function R:ScanItems()
    local out = {}
    for _, profs in pairs(ns.db.recipes) do
        if type(profs) == "table" then
            for _, p in pairs(profs) do
                for _, rec in ipairs(type(p) == "table" and type(p.list) == "table" and p.list or {}) do
                    for _, r in ipairs(rec.reagents or {}) do
                        if not self:IsVendorItem(r.id) then out[r.id] = true end
                    end
                    if rec.out then out[rec.out] = true end
                end
            end
        end
    end
    return out
end

-- Is this item a reagent in one of your recipes? (for the reagent tooltip)
function R:IsReagent(itemID)
    if not R.reagents then
        local set = {}
        for _, profs in pairs(ns.db.recipes) do
            if type(profs) == "table" then
                for _, p in pairs(profs) do
                    for _, rec in ipairs(type(p) == "table" and type(p.list) == "table" and p.list or {}) do
                        for _, r in ipairs(rec.reagents or {}) do set[r.id] = true end
                    end
                end
            end
        end
        R.reagents = set
    end
    return R.reagents[itemID] or false
end

function R:Start()
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE",
                         "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do
        pcall(f.RegisterEvent, f, e)
    end
    local waiting = {}
    f:SetScript("OnEvent", ns.Safe("profession events", function(_, event)
        local kind = (event == "CRAFT_SHOW" or event == "CRAFT_UPDATE") and "craft"
            or (event:sub(1, 8) == "MERCHANT" and "merchant") or "trade"
        if waiting[kind] then return end -- many updates at once: read once, a moment later
        waiting[kind] = true
        C_Timer.After(0.5, ns.Safe("read " .. kind, function()
            waiting[kind] = nil
            if kind == "merchant" then ReadMerchant() else ReadOpenWindow(kind); R.reagents = nil end
        end))
    end))
end
