-- DisenchantInfo: the lines added to an item's tooltip.
--
--   Disenchant
--     [icon] Strange Dust - 80% - 3c - 1s 20c
--     [icon] Lesser Magic Essence - 20% - 16c - 4s
--     Average worth - 7c - 1s 76c
--   Disenchant (Arcane Salvager)
--     [icon] Strange Dust - 85% - 3c - 1s 20c
--     ...the same lines, from your own disenchants with the Salvager
--   table (unverified) - logged 4 / 0 with Salvager (20 needed)
--
-- Line: icon, material, chance, vendor price, AH price (Prices.lua: Auctionator, then
-- our own AH scan, then TSM). Without any AH price source a line ends after the
-- vendor price. A grey line at the end says where the AH prices came from. The Arcane Salvager part shows what you got with
-- it, once enough disenchants with it are logged for this kind of item.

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
    return sell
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

-- One section: a line per material, then the average worth. `seen` collects where
-- the AH prices came from (and the oldest own-scan time) for the line at the end.
local function AddRows(tooltip, rows, ahOn, seen)
    local worth = { vendor = 0, ah = 0, vendorOk = true, ahOk = ahOn }
    for _, r in ipairs(rows) do
        local qty = ""
        if ns.db.showQty then
            qty = r.min == r.max and (" x" .. r.min) or (" x" .. r.min .. "-" .. r.max)
        end
        local vendor = VendorPrice(r.id)
        local ah, source, seenAt
        if ahOn then ah, source, seenAt = ns.Prices:Get(r.id) end
        if source then
            seen[source] = true
            if seenAt and (not seen.oldest or seenAt < seen.oldest) then seen.oldest = seenAt end
        end
        local line = ("  %s%s%s%s|r - %s%s|r - %s"):format(Icon(r.id), WHITE, ns.Data.Name(r.id), qty,
            GOLD, Percent(r.chance), Money(vendor))
        if ahOn then line = line .. " - " .. (ah and Money(ah) or "no AH data") end
        tooltip:AddLine(line)
        if vendor then worth.vendor = worth.vendor + r.chance / 100 * r.avg * vendor else worth.vendorOk = false end
        if ah then worth.ah = worth.ah + r.chance / 100 * r.avg * ah else worth.ahOk = false end
    end
    if ns.db.showTotal and #rows > 0 then
        local line = "  Average worth - " .. (worth.vendorOk and Money(worth.vendor) or "?")
        if ahOn then line = line .. " - " .. (worth.ahOk and Money(worth.ah) or "?") end
        tooltip:AddLine(GOLD .. line .. "|r")
    end
end

---------------------------------------------------------------------------------------
-- Recommendation: disenchant, sell to a vendor or put on the AH, whichever gives
-- the most. Shown on every character (disenchant then means: send it to your
-- enchanter). The AH is compared after its 5% cut; soulbound items can't go there.
---------------------------------------------------------------------------------------

local BOUND = {}
for _, s in ipairs({ ITEM_SOULBOUND, ITEM_BIND_ON_PICKUP, ITEM_ACCOUNTBOUND, ITEM_BNETACCOUNTBOUND }) do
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

local function NoteSource(seen, source, seenAt)
    if not source then return end
    seen[source] = true
    if seenAt and (not seen.oldest or seenAt < seen.oldest) then seen.oldest = seenAt end
end

-- What one disenchant is worth: each material at its AH price, or at the vendor
-- price when there is no AH price for it.
local function DisenchantWorth(rows, seen)
    if #rows == 0 then return nil end
    local total = 0
    for _, r in ipairs(rows) do
        local ah, source, seenAt = ns.Prices:Get(r.id)
        NoteSource(seen, source, seenAt)
        total = total + r.chance / 100 * r.avg * (ah or VendorPrice(r.id) or 0)
    end
    return total
end

local function AddAdvice(tooltip, link, rows, seen)
    local de = DisenchantWorth(rows, seen)
    local vendor = VendorPrice(link)
    if type(vendor) ~= "number" or vendor <= 0 then vendor = nil end
    local ah, ahNote
    if IsBound(tooltip) then
        ahNote = "soulbound"
    else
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
    if not best then return end
    tooltip:AddLine(("Best: %s (%s)"):format(best, Money(bestValue)), 0.25, 1, 0.25)
    local parts = {
        "disenchant " .. (de and Money(de) or "?"),
        "vendor " .. (vendor and Money(vendor) or "can't sell"),
        "AH " .. (ah and (Money(ah) .. " after 5% cut") or ahNote),
    }
    tooltip:AddLine(GREY .. "  " .. table.concat(parts, " - ") .. "|r")
end

local function AddSources(tooltip, seen)
    local from = {}
    if seen.Auctionator then from[#from + 1] = "Auctionator" end
    if seen.scan then from[#from + 1] = "own AH scan, " .. ns.Prices:Age(seen.oldest) .. " old" end
    if seen.TSM then from[#from + 1] = "TSM" end
    if #from > 0 then tooltip:AddLine(GREY .. "AH prices: " .. table.concat(from, ", ") .. "|r") end
end

function T:Add(tooltip, link)
    local info = ns.Data.Describe(link)
    if not info then return end
    local showLines = ns.db.showFor == "all" or KnowsDisenchant()
    if not showLines and not ns.db.showAdvice then return end
    local ahOn = ns.Prices:HasAny()
    local seen = {}
    local needed = ns.db.minSamples
    local base = ns.Logger:Learned(info.key, "base")
    local fromLog = base ~= nil
    base = base or TableRows(info)
    local salv = ns.Logger:Learned(info.key, "salv")
    local nBase, nSalv = ns.Logger:Count(info.key, "base"), ns.Logger:Count(info.key, "salv")

    tooltip:AddLine(" ")
    if ns.db.showAdvice then AddAdvice(tooltip, link, base, seen) end
    if not showLines then -- not an enchanter: only the recommendation
        AddSources(tooltip, seen)
        return
    end
    tooltip:AddLine("Disenchant", 1, 0.82, 0)
    if #base == 0 then
        tooltip:AddLine(GREY .. "  No data yet for this item level. Disenchant one to learn it.|r")
    else
        AddRows(tooltip, base, ahOn, seen)
    end

    tooltip:AddLine("Disenchant (Arcane Salvager)", 1, 0.82, 0)
    if salv then
        AddRows(tooltip, salv, ahOn, seen)
    else
        tooltip:AddLine(("%s  Not known yet: %d of %d disenchants with the Salvager logged.|r"):format(GREY, nSalv, needed))
    end

    tooltip:AddLine(("%s%s - logged %d / %d with Salvager (%d needed)|r"):format(GREY,
        fromLog and "your log" or "table (unverified)", nBase, nSalv, needed))
    AddSources(tooltip, seen)
    if ns.db.salvager == "on" then
        tooltip:AddLine("|cff40ff40Arcane Salvager is set ON by hand (/dei salvager)|r")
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
