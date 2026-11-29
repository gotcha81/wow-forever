-- Crafting Info: the lines added to an item's tooltip, TSM style: a label on the
-- left, the price (or number) on the right.
--
--   Best: Put on the AH                      1s 90c   (green)
--   Vendor                                      35c
--   AH (after 5% cut)                        1s 90c
--   Inventory                                     3
--     Gotcha (bags 1, bank 1)
--     Altname (bags 1)
--   Disenchant value                         1s 76c
--     [icon] Strange Dust x1-2 (80%)         1s 20c
--     [icon] Lesser Magic Essence (20%)        4s (v)
--   Disenchant value (Arcane Salvager)       2s 10c
--     ...the same rows, from your own disenchants with the Salvager
--   table (unverified) - logged 4 / 0 with Salvager (20 needed)
--   AH prices: own AH scan, 2 h old
--
-- Best / Vendor / AH / Inventory show on every character (setting "Recommend").
-- The disenchant rows follow the "Show the disenchant lines to" setting.
-- A material's price is its AH price (Prices.lua: Auctionator, own scan, TSM), or
-- its vendor price marked (v) when no AH price is known. The AH is compared after
-- its 5% cut. Items that can't go on the AH (soulbound etc.) get no AH row.

local _, ns = ...
local T = {}
ns.Tooltip = T

local GOLD, GREY, WHITE = "|cffffd100", "|cff999999", "|cffffffff"

local function Money(copper)
    if type(copper) ~= "number" then return "?" end
    copper = math.floor(copper + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. "|cffffd700g|r" end
    if s > 0 then parts[#parts + 1] = s .. "|cffc7c7cfs|r" end
    if c > 0 or #parts == 0 then parts[#parts + 1] = c .. "|cffeda55fc|r" end
    return table.concat(parts, " ")
end

local function VendorPrice(item)
    local sell = select(11, C_Item.GetItemInfo(item))
    if type(sell) == "number" and sell > 0 then return sell end
end

local function KnowsDisenchant()
    local id = ns.Data.DISENCHANT_SPELL
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    if IsSpellKnown and IsSpellKnown(id) then return true end
    if GetProfessions and GetProfessionInfo then
        local p1, p2 = GetProfessions()
        for _, index in ipairs({ p1 or 0, p2 or 0 }) do
            if index > 0 and select(7, GetProfessionInfo(index)) == ns.Data.ENCHANTING_SKILL_LINE then
                return true
            end
        end
    end
    return false
end

-- The table's results for an item: a list of { id, chance, min, max, avg }.
local function TableRows(info)
    local rows = {}
    if info.band then
        for i = 3, #info.band do
            local id, chance, min, max = unpack(info.band[i])
            rows[#rows + 1] = { id = id, chance = chance, min = min, max = max, avg = (min + max) / 2 }
        end
    end
    return rows
end

local function Percent(p)
    if p > 0 and p < 1 then return ("%.1f%%"):format(p) end
    return ("%d%%"):format(math.floor(p + 0.5))
end

local function Icon(itemID)
    local icon = select(5, C_Item.GetItemInfoInstant(itemID))
    return icon and ("|T" .. icon .. ":0|t ") or ""
end

local function Row(tooltip, left, right, lr, lg, lb)
    tooltip:AddDoubleLine(left, right or "", lr or 1, lg or 1, lb or 1, 1, 1, 1)
end

-- Remembers where the AH prices came from (and the oldest own-scan time).
local function NoteSource(seen, source, seenAt)
    if not source then return end
    seen[source] = true
    if seenAt and (not seen.oldest or seenAt < seen.oldest) then seen.oldest = seenAt end
end

-- A material's price: the AH price, else the vendor price (vendor = true).
local function MaterialPrice(id, seen)
    local ah, source, seenAt = ns.Prices:Get(id)
    if ah then
        NoteSource(seen, source, seenAt)
        return ah, false
    end
    local v = VendorPrice(id)
    if v then return v, true end
end

-- What one disenchant is worth on average (nil when there are no rows).
local function Worth(rows, seen)
    if #rows == 0 then return nil end
    local total = 0
    for _, r in ipairs(rows) do
        total = total + r.chance / 100 * r.avg * (MaterialPrice(r.id, seen) or 0)
    end
    return total
end

-- One disenchant section: the header row with the worth, then a row per material.
local function AddSection(tooltip, title, rows, seen)
    Row(tooltip, title, ns.db.showTotal and Money(Worth(rows, seen)) or "", 1, 0.82, 0)
    for _, r in ipairs(rows) do
        local qty = ""
        if ns.db.showQty then
            qty = r.min == r.max and (" x" .. r.min) or (" x" .. r.min .. "-" .. r.max)
        end
        local price, vendor = MaterialPrice(r.id, seen)
        local left = ("  %s%s%s (%s)"):format(Icon(r.id), ns.Data.Name(r.id), qty, Percent(r.chance))
        local right = price and (Money(price) .. (vendor and (GREY .. " (v)|r") or "")) or "?"
        Row(tooltip, left, right)
    end
end

---------------------------------------------------------------------------------------
-- Best / Vendor / AH / Inventory
---------------------------------------------------------------------------------------

local BOUND = {}
-- Lines that mean the item can't go on the AH: soulbound, bind on pickup, quest
-- item, account / warband bound.
for _, s in ipairs({ ITEM_SOULBOUND, ITEM_BIND_ON_PICKUP, ITEM_BIND_QUEST, ITEM_ACCOUNTBOUND,
                     ITEM_BNETACCOUNTBOUND, ITEM_BIND_TO_ACCOUNT, ITEM_BIND_TO_BNETACCOUNT,
                     ITEM_ACCOUNTBOUND_UNTIL_EQUIP, ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP }) do
    if type(s) == "string" then BOUND[s] = true end
end

-- Soulbound (or bind on pickup / account bound), read from the tooltip's own lines.
local function IsBound(tooltip)
    local name = tooltip.GetName and tooltip:GetName()
    if not name or not tooltip.NumLines then return false end
    for i = 2, math.min(8, tooltip:NumLines()) do
        local fs = _G[name .. "TextLeft" .. i]
        local text = fs and fs:GetText()
        if type(text) == "string" and BOUND[text] then return true end
    end
    return false
end

local function AddAdvice(tooltip, link, rows, seen)
    local de = Worth(rows, seen)
    local vendor = VendorPrice(link)
    local ah, ahNote
    local tradeable = not IsBound(tooltip)
    if tradeable then
        local price, source, seenAt, none = ns.Prices:GetItem(link)
        if price then
            ah = price * (1 - ns.Prices.AH_CUT)
            NoteSource(seen, source, seenAt)
        elseif none then
            ahNote = "none listed (" .. ns.Prices:Age(seenAt) .. " ago)"
        else
            ahNote = "not checked yet"
        end
    end

    local best, bestValue
    for _, o in ipairs({ { "Disenchant", de }, { "Sell to vendor", vendor }, { "Put on the AH", ah } }) do
        if o[2] and (not bestValue or o[2] > bestValue) then best, bestValue = o[1], o[2] end
    end
    if best then Row(tooltip, "Best: " .. best, Money(bestValue), 0.25, 1, 0.25) end
    Row(tooltip, "Vendor", vendor and Money(vendor) or (GREY .. "can't sell|r"))
    if tradeable then -- can't go on the AH: no AH row at all
        Row(tooltip, "AH (after 5% cut)", ah and Money(ah) or (GREY .. ahNote .. "|r"))
    end
    return ah
end

local function AddInventory(tooltip, link)
    local _, key = ns.Prices.LinkKey(link)
    local total, list = ns.Inventory:Counts(key)
    if total == 0 then return end
    Row(tooltip, "Inventory", tostring(total))
    for _, c in ipairs(list) do
        local parts = {}
        for _, p in ipairs({ { "bags", "bags" }, { "bank", "bank" }, { "equipped", "worn" } }) do
            if c[p[1]] > 0 then parts[#parts + 1] = p[2] .. " " .. c[p[1]] end
        end
        Row(tooltip, ("  %s%s|r (%s)"):format(GREY, c.name, table.concat(parts, ", ")), "")
    end
end

local function AddSources(tooltip, seen)
    local from = {}
    if seen.Auctionator then from[#from + 1] = "Auctionator" end
    if seen.scan then from[#from + 1] = "own AH scan, " .. ns.Prices:Age(seen.oldest) .. " old" end
    if seen.TSM then from[#from + 1] = "TSM" end
    if #from > 0 then tooltip:AddLine(GREY .. "AH prices: " .. table.concat(from, ", ") .. "|r") end
end

---------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------
-- Crafting: what a reagent costs, and what crafting an item costs vs. its AH price.
---------------------------------------------------------------------------------------

-- What one reagent costs you: the vendor price for vendor items, else the AH price
-- (the cheaper of the two when both are known). Returns cost, tag ("vendor"/"AH").
local function ReagentCost(id, seen)
    local vendor = ns.Professions:VendorBuy(id)
    local ah, source, seenAt = ns.Prices:Get(id)
    if ah and (not vendor or ah < vendor) then
        NoteSource(seen, source, seenAt)
        return ah, "AH"
    end
    if vendor then return vendor, "vendor" end
end

-- The crafting rows for a recipe; productNet = what one sells for on the AH after the cut.
local function AddCrafting(tooltip, rec, productNet, seen)
    local total, missing, rows = 0, false, {}
    for _, r in ipairs(rec.reagents or {}) do
        local cost, tag = ReagentCost(r.id, seen)
        local right
        if cost then
            total = total + cost * r.n
            right = Money(cost * r.n) .. (tag == "vendor" and (GREY .. " (vendor)|r") or "")
        else
            missing = true
            right = GREY .. (ns.Professions:IsVendorItem(r.id) and "vendor, price not seen" or "not checked yet") .. "|r"
        end
        rows[#rows + 1] = { ("  %s%s x%s"):format(Icon(r.id), ns.Data.Name(r.id), r.n), right }
    end
    local yield = rec.yield or 1
    local each = total / yield
    Row(tooltip, yield > 1 and ("Crafting cost (each, makes %s)"):format(yield) or "Crafting cost",
        Money(each) .. (missing and (GREY .. " + ?|r") or ""), 1, 0.82, 0)
    for _, row in ipairs(rows) do Row(tooltip, row[1], row[2]) end
    if productNet and not missing then
        local profit = productNet - each
        local text = (profit >= 0 and "|cff40ff40+" or "|cffff4040-") .. Money(math.abs(profit)) .. "|r"
        Row(tooltip, "Profit (AH after cut - cost)", text)
    end
end

-- Hovering a reagent or something you can craft that isn't disenchantable gear:
-- what one costs on the AH (lowest buyout, no cut: what you'd pay), what a vendor
-- sells / pays, and the crafting rows when one of your characters can make it.
local function AddMaterial(tooltip, id, rec)
    local seen = {}
    tooltip:AddLine(" ")
    local ah, source, seenAt, none = ns.Prices:Get(id)
    NoteSource(seen, source, seenAt)
    local ahText = ah and Money(ah)
        or (GREY .. (none and ("none listed (" .. ns.Prices:Age(seenAt) .. " ago)") or "not checked yet") .. "|r")
    if ns.Professions:IsVendorItem(id) and not ah then ahText = GREY .. "vendor item, not checked|r" end
    Row(tooltip, "AH (each)", ahText)
    local buy = ns.Professions:VendorBuy(id)
    if buy then Row(tooltip, "Vendor buy (each)", Money(buy)) end
    local vendor = VendorPrice(id)
    Row(tooltip, "Vendor sell (each)", vendor and Money(vendor) or (GREY .. "can't sell|r"))
    if rec then AddCrafting(tooltip, rec, ah and ah * (1 - ns.Prices.AH_CUT), seen) end
    AddSources(tooltip, seen)
end

function T:Add(tooltip, link)
    local id = ns.Prices.LinkKey(link)
    if not id then return end
    local rec = ns.Professions:RecipeFor(id)
    local info = ns.Data.Describe(link)
    if not info then
        -- not disenchantable gear: a disenchant material, a reagent, or something you craft
        if ns.Data.kinds[id] or rec or ns.Professions:IsReagent(id) then AddMaterial(tooltip, id, rec) end
        return
    end
    local showLines = ns.db.showFor == "all" or KnowsDisenchant()
    if not showLines and not ns.db.showAdvice and not rec then return end
    local seen = {}
    local needed = ns.db.minSamples
    local base = ns.Logger:Learned(info.key, "base")
    local fromLog = base ~= nil
    base = base or TableRows(info)
    local salv = ns.Logger:Learned(info.key, "salv")
    local nBase, nSalv = ns.Logger:Count(info.key, "base"), ns.Logger:Count(info.key, "salv")

    tooltip:AddLine(" ")
    local ahNet
    if ns.db.showAdvice then
        ahNet = AddAdvice(tooltip, link, base, seen)
        AddInventory(tooltip, link)
    end
    if rec then AddCrafting(tooltip, rec, ahNet, seen) end -- gear you can craft
    if showLines then
        if #base == 0 then
            Row(tooltip, "Disenchant value", "", 1, 0.82, 0)
            tooltip:AddLine(GREY .. "  No data yet for this item level. Disenchant one to learn it.|r")
        else
            AddSection(tooltip, "Disenchant value", base, seen)
        end
        if salv then
            AddSection(tooltip, "Disenchant value (Arcane Salvager)", salv, seen)
        else
            Row(tooltip, "Disenchant value (Arcane Salvager)", "", 1, 0.82, 0)
            tooltip:AddLine(("%s  Not known yet: %d of %d disenchants with the Salvager logged.|r"):format(GREY, nSalv, needed))
        end
        tooltip:AddLine(("%s%s - logged %d / %d with Salvager (%d needed)|r"):format(GREY,
            fromLog and "your log" or "table (unverified)", nBase, nSalv, needed))
    end
    AddSources(tooltip, seen)
    if showLines and ns.db.salvager == "on" then
        tooltip:AddLine("|cff40ff40Arcane Salvager is set ON by hand (/cri salvager)|r")
    end
end

local function OnItem(tooltip)
    if not tooltip or not tooltip.GetItem or not tooltip.AddLine then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    local _, link = tooltip:GetItem()
    if not link then return end
    T:Add(tooltip, link)
    tooltip:Show() -- resize for the new lines
end

function T:Hook()
    local safe = ns.Safe("tooltip", OnItem)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, safe)
    else
        for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tt and tt.HookScript then tt:HookScript("OnTooltipSetItem", safe) end
        end
    end
end
