-- Merchant Favor Info: what Favor buys, with the standing and price of each item.
--
-- Three sources, put together by item ID; for each fact the first that has it wins:
--   1. The vendors themselves: opening one saves everything it sells for Merchant's Favor
--      (MerchantFavorInfoDB.vendorItems, account wide).
--   2. The handful of items in Data.REWARDS.
--   3. Atlas Loot Continued, if installed: read live from its Factions module, never
--      copied or saved. It gives the items and standings but holds NO Favor prices, so a
--      recipe shows "price?" until you have opened its vendor once.

local _, ns = ...
local R = {}
ns.Rewards = R

local ATLAS_MODULE = "AtlasLootContinued_Factions"
local ATLAS_PAGE = "DurotarSupplyAndLogistics"

---------------------------------------------------------------------------------------
-- Atlas Loot
---------------------------------------------------------------------------------------

-- Reads one standing's rows of the Atlas Loot page into out[itemID]. A row is one of
--   { slot, "f2587rep6" }                       the standing (6 = Honored)
--   { slot, "INV_Box_01", nil, "Alchemy" }      a heading: a profession's recipes follow
--   { slot, 250364 }                            an item
local function ReadAtlasRows(rows, out)
    local standing, group = nil, 1 -- group 1 = "General", see R:Group
    for _, row in ipairs(rows) do
        local value = row[2]
        if type(value) == "string" then
            local s = value:match("^f%d+rep(%d)$")
            if s then
                standing = tonumber(s)
            elseif type(row[4]) == "string" then
                group = row[4]
            end
        elseif type(value) == "number" and standing then
            out[value] = { standing = standing, group = group ~= 1 and group or "General" }
        end
    end
end

-- Loads Atlas Loot's Factions module (it is load-on-demand) and reads the page.
-- Sets R.atlasState to "ok", "missing", "combat" (try again later) or "changed" (the page
-- isn't laid out as expected any more).
local function ReadAtlas()
    local loaded = C_AddOns.IsAddOnLoaded(ATLAS_MODULE)
    if type(AtlasLoot) ~= "table" then R.atlasState = "missing"; return end
    if not loaded then
        if InCombatLockdown() then R.atlasState = "combat"; return end
        loaded = C_AddOns.LoadAddOn(ATLAS_MODULE)
        if not loaded then R.atlasState = "missing"; return end
    end
    local out = {}
    local ok = pcall(function()
        local page = AtlasLoot.ItemDB.Storage[ATLAS_MODULE][ATLAS_PAGE]
        for _, tier in ipairs(page.items) do
            for key, rows in pairs(tier) do
                -- number keys are Atlas Loot's Alliance / Horde views; this page has only Horde
                if type(key) == "number" and type(rows) == "table" then ReadAtlasRows(rows, out) end
            end
        end
    end)
    if ok and next(out) then
        R.atlas, R.atlasState = out, "ok"
    else
        R.atlasState = "changed"
    end
end

---------------------------------------------------------------------------------------
-- Learning from the vendors
---------------------------------------------------------------------------------------

-- The NPC ID of the vendor you're talking to.
local function VendorID()
    local guid = UnitGUID("npc")
    if not guid or (issecretvalue and issecretvalue(guid)) then return nil end
    return tonumber((select(6, strsplit("-", guid))))
end

-- The Merchant's Favor price of vendor slot i, or nil when it doesn't cost Favor.
local function FavorPrice(i)
    for c = 1, GetMerchantItemCostInfo(i) or 0 do
        local _, amount, link = GetMerchantItemCostItem(i, c)
        local currency = type(link) == "string" and tonumber(link:match("currency:(%d+)"))
        if currency == ns.Data.CURRENCY and type(amount) == "number" and amount > 0 then return amount end
    end
end

-- The standing vendor slot i needs, read from its tooltip line ("Requires Durotar Supply
-- and Logistics - Honored"). Works in any language: looks for the faction's name and then
-- a standing's name in the same line. nil when there is no such line.
local function RequiredStanding(i)
    local tip = C_TooltipInfo and C_TooltipInfo.GetMerchantItem and C_TooltipInfo.GetMerchantItem(i)
    local faction = ns.Player:FactionName()
    for _, line in ipairs(tip and tip.lines or {}) do
        local text = line.leftText
        if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
            local _, stop = text:find(faction, 1, true)
            if stop then
                local rest = text:sub(1, stop - #faction) .. text:sub(stop + 1)
                for s = 8, 4, -1 do
                    if rest:find(ns.Data.StandingName(s), 1, true) then return s end
                end
            end
        end
    end
end

-- Saves everything the open vendor sells for Favor. Horde characters only: the Alliance
-- vendors sell the same recipes for another faction's standing.
local function ReadVendor()
    if not (MerchantFrame and MerchantFrame:IsShown()) or not ns.Player:IsHorde() then return end
    local npc, new = VendorID(), 0
    for i = 1, GetMerchantNumItems() or 0 do
        local id = GetMerchantItemID(i)
        local favor = id and FavorPrice(i)
        if favor then
            local old = ns.db.vendorItems[id]
            if not old then new = new + 1 end
            ns.db.vendorItems[id] = {
                favor = favor,
                standing = RequiredStanding(i) or (old and old.standing),
                npc = npc or (old and old.npc),
                seller = UnitName("npc") or (old and old.seller),
            }
        end
    end
    if new > 0 then
        ns.Print(("saved the Favor prices of %d new items from this vendor."):format(new))
    end
    R.list = nil
    ns.Window:Refresh()
end

---------------------------------------------------------------------------------------
-- The combined list
---------------------------------------------------------------------------------------

-- Every known reward: { id, standing, favor (nil = not known), group, npc, seller }.
-- Built once and kept until something new is learned.
function R:All()
    if self.atlasState ~= "ok" and self.atlasState ~= "missing" and self.atlasState ~= "changed" then
        ReadAtlas()
        self.list = nil
    end
    if self.list then return self.list end
    local atlas, ids, list = self.atlas or {}, {}, {}
    for _, source in ipairs({ ns.db.vendorItems, ns.Data.REWARDS, atlas }) do
        for id in pairs(source) do ids[id] = true end
    end
    for id in pairs(ids) do
        local v, d, a = ns.db.vendorItems[id] or {}, ns.Data.REWARDS[id] or {}, atlas[id] or {}
        local npc = v.npc or d.npc
        local vendor = ns.Data.VENDORS[npc]
        local group = vendor and vendor.group or a.group or "General"
        if not npc then
            -- known from Atlas Loot only: the seller follows from the profession
            for vid, info in pairs(ns.Data.VENDORS) do
                if group ~= "General" and info.group == group then npc = vid end
            end
        end
        list[#list + 1] = { id = id, standing = v.standing or d.standing or a.standing or 4,
                            favor = v.favor or d.favor, group = group, npc = npc, seller = v.seller }
    end
    self.list = list
    return list
end

-- The rewards of a group (nil = all), lowest standing first, then by name. Also returns
-- how many of them have no known price.
function R:Group(group)
    local out, names, unknown = {}, {}, 0
    for _, r in ipairs(self:All()) do
        if not group or r.group == group then
            out[#out + 1] = r
            names[r.id] = ns.Data.Name(r.id)
            if not r.favor then unknown = unknown + 1 end
        end
    end
    table.sort(out, function(a, b)
        if a.standing ~= b.standing then return a.standing < b.standing end
        if names[a.id] ~= names[b.id] then return names[a.id] < names[b.id] end
        return a.id < b.id
    end)
    return out, unknown
end

-- Reward groups that have items: the known ones in order, then any other heading Atlas
-- Loot uses (its headings are in the player's language).
function R:Groups()
    local has, out = {}, {}
    for _, r in ipairs(self:All()) do has[r.group] = true end
    for _, g in ipairs(ns.Data.GROUPS) do
        if has[g] then out[#out + 1] = g; has[g] = nil end
    end
    local extra = {}
    for g in pairs(has) do extra[#extra + 1] = g end
    table.sort(extra)
    for _, g in ipairs(extra) do out[#out + 1] = g end
    return out
end

-- "Gor'mak (49.8, 29.6)", or nil when the seller isn't known.
function R:Seller(reward)
    local v = ns.Data.VENDORS[reward.npc]
    if v then return ("%s (The Barrens %.1f, %.1f)"):format(v.name, v.x, v.y) end
    return reward.seller
end

-- Does this character already know the recipe (or own the unlock)? The game writes
-- "Already known" in the item's tooltip. Cached until the window is opened again.
R.known = {}
function R:IsKnown(id)
    if self.known[id] == nil then
        local tip = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(id)
        if not (tip and tip.lines and #tip.lines > 1) then return false end -- not loaded yet
        self.known[id] = false
        for _, line in ipairs(tip.lines) do
            if ITEM_SPELL_KNOWN and line.leftText == ITEM_SPELL_KNOWN then self.known[id] = true end
        end
    end
    return self.known[id]
end

-- The receipt's price in Favor: as seen at the vendor, else the guides' number.
function R:ReceiptPrice()
    local seen = ns.db.vendorItems[ns.Data.RECEIPT]
    return seen and seen.favor or ns.Data.RECEIPT_FAVOR
end

function R:Start()
    local f = CreateFrame("Frame")
    pcall(f.RegisterEvent, f, "MERCHANT_SHOW")
    f:SetScript("OnEvent", ns.Safe("vendor opened", function()
        -- Twice: item tooltips (the standing) may still be loading the first time.
        C_Timer.After(0.5, ns.Safe("read vendor", ReadVendor))
        C_Timer.After(2.5, ns.Safe("read vendor", ReadVendor))
    end))
end
