-- DisenchantInfo: which disenchantable items your characters have.
--
-- Every character writes down its green / blue / purple armor and weapons: in the
-- bags, worn, and in the bank (the bank only while it is open; the game shows it to
-- addons only then). Saved account wide in DisenchantInfoDB.chars, so every character
-- on this WoW account shares one list. The own AH scan (Prices.lua) looks up the
-- prices of these items, the tradeable ones only (soulbound items can't be sold there).

local _, ns = ...
local I = {}
ns.Inventory = I

local bankOpen = false
local pending = {}

local function CharKey()
    local name, realm = UnitFullName("player")
    realm = realm and realm ~= "" and realm or (GetRealmName and GetRealmName() or "?")
    return (name or "?") .. "-" .. realm
end

local function Record()
    local key = CharKey()
    local c = ns.db.chars[key]
    if type(c) ~= "table" then c = {}; ns.db.chars[key] = c end
    return c
end

-- An entry for the list, or nil when the item can't be disenchanted.
local function Entry(link, bound)
    if type(link) ~= "string" then return nil end
    local info, why = ns.Data.Describe(link)
    if not info and why ~= "loading" then return nil end
    local id, priceKey = ns.Prices.LinkKey(link)
    if not id then return nil end
    return priceKey, { id = id, link = link, bound = bound and true or false }
end

local function Add(list, link, bound)
    local k, e = Entry(link, bound)
    if not k then return end
    if list[k] then
        list[k].count = (list[k].count or 1) + 1
        list[k].bound = list[k].bound and e.bound -- tradeable if any copy is
    else
        e.count = 1
        list[k] = e
    end
end

local function ReadBags(bags)
    local list = {}
    if not (C_Container and C_Container.GetContainerNumSlots) then return list end
    for _, bag in ipairs(bags) do
        local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, (ok and n or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.hyperlink then Add(list, info.hyperlink, info.isBound) end
        end
    end
    return list
end

local function BagIDs()
    local ids = {}
    for bag = 0, (NUM_BAG_SLOTS or 4) + 1 do ids[#ids + 1] = bag end -- + the reagent bag
    return ids
end

-- Old bank (main bank + bank bags) and the newer bank tabs, whichever the client has.
local function BankIDs()
    local ids, seen = {}, {}
    local function add(id) if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
    add(BANK_CONTAINER or -1)
    local first = (NUM_BAG_SLOTS or 4) + 1
    for bag = first + 1, first + (NUM_BANKBAGSLOTS or 7) do add(bag) end
    if Enum and Enum.BagIndex then
        for i = 1, 8 do add(Enum.BagIndex["CharacterBankTab_" .. i]) end
    end
    return ids
end

local function ReadEquipped()
    local list = {}
    for slot = 1, 19 do
        local link = GetInventoryItemLink("player", slot)
        if link then Add(list, link, true) end -- worn gear is soulbound
    end
    return list
end

local function Update(what)
    local c = Record()
    if what.bags then c.bags = ReadBags(BagIDs()) end
    if what.equipped then c.equipped = ReadEquipped() end
    if what.bank and bankOpen then c.bank = ReadBags(BankIDs()); c.bankSeen = time() end
    c.time = time()
end

-- Many bag events come at once: read once, a moment later.
local function Soon(part)
    local first = next(pending) == nil
    pending[part] = true
    if first then
        C_Timer.After(1, ns.Safe("inventory", function()
            local what = pending
            pending = {}
            Update(what)
        end))
    end
end

-- Every tradeable item of every character, once: { [priceKey] = entry }.
function I:Tradeable()
    local out = {}
    for _, c in pairs(ns.db.chars) do
        if type(c) == "table" then
            for _, part in ipairs({ "bags", "bank", "equipped" }) do
                for k, e in pairs(type(c[part]) == "table" and c[part] or {}) do
                    if type(e) == "table" and not e.bound and ns.Data.Describe(e.link) then out[k] = e end
                end
            end
        end
    end
    return out
end

-- How many of this item (price key "itemID:suffix") your characters have:
-- total, and a list of { name, bags, bank, equipped } (this character first).
function I:Counts(priceKey)
    local total, list = 0, {}
    local me = CharKey()
    local myRealm = me:match("%-(.+)$")
    for key, c in pairs(ns.db.chars) do
        if type(c) == "table" then
            local row = { key = key, bags = 0, bank = 0, equipped = 0 }
            local here = 0
            for _, part in ipairs({ "bags", "bank", "equipped" }) do
                local e = type(c[part]) == "table" and c[part][priceKey]
                if type(e) == "table" then
                    row[part] = e.count or 1
                    here = here + row[part]
                end
            end
            if here > 0 then
                local name, realm = key:match("^(.-)%-(.+)$")
                row.name = (realm == myRealm) and name or key -- realm only when it differs
                list[#list + 1] = row
                total = total + here
            end
        end
    end
    table.sort(list, function(a, b)
        if (a.key == me) ~= (b.key == me) then return a.key == me end
        return a.name < b.name
    end)
    return total, list
end

function I:Start()
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "BANKFRAME_OPENED",
                         "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", ns.Safe("inventory events", function(_, event)
        if event == "BANKFRAME_OPENED" then
            bankOpen = true
            Soon("bank")
        elseif event == "BANKFRAME_CLOSED" then
            bankOpen = false
        elseif event == "PLAYER_EQUIPMENT_CHANGED" then
            Soon("equipped")
        elseif event == "PLAYER_ENTERING_WORLD" then
            Soon("bags"); Soon("equipped")
        else
            Soon("bags")
            if bankOpen then Soon("bank") end
        end
    end))
end
