-- DisenchantInfo: AH prices for the enchanting materials.
--
-- Sources, the first one with a price wins:
--   1. Auctionator (if installed): its own AH scans, read through its public API.
--   2. Own scan: when you open the Auction House, only the enchanting materials are
--      looked up, one at a time (at most once per 15 minutes; /dei scan forces it).
--      The lowest buyout is saved with the time it was seen.
--   3. TSM's DBMarket (needs the TSM desktop app for its data).

local _, ns = ...
local P = {}
ns.Prices = P

local CALLER = "DisenchantInfo"  -- Auctionator wants to know who asks
local RESCAN_AFTER = 15 * 60      -- seconds between automatic scans
local WAIT = 5                    -- seconds to wait for the answer to one lookup

---------------------------------------------------------------------------------------
-- Reading prices
---------------------------------------------------------------------------------------

function P:HasAuctionator()
    return type(Auctionator) == "table" and type(Auctionator.API) == "table"
        and type(Auctionator.API.v1) == "table"
        and type(Auctionator.API.v1.GetAuctionPriceByItemID) == "function"
end

function P:HasTSM()
    return type(TSM_API) == "table" and type(TSM_API.GetCustomPriceValue) == "function"
end

function P:CanScan()
    return type(C_AuctionHouse) == "table" and type(C_AuctionHouse.SendSearchQuery) == "function"
        and type(C_AuctionHouse.MakeItemKey) == "function"
end

local function FromAuctionator(id)
    if not P:HasAuctionator() then return nil end
    local ok, v = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, CALLER, id)
    if ok and type(v) == "number" and v > 0 then return v end
end

local function FromScan(id)
    local e = ns.db.ahPrices[id]
    if type(e) == "table" and type(e.price) == "number" and e.price > 0 then return e.price, e.time end
end

local function FromTSM(id)
    if not P:HasTSM() then return nil end
    local ok, v = pcall(TSM_API.GetCustomPriceValue, "DBMarket", "i:" .. id)
    if ok and type(v) == "number" and v > 0 then return v end
end

-- price, source ("Auctionator" / "scan" / "TSM"), and for "scan" when it was seen.
function P:Get(id)
    local v = FromAuctionator(id)
    if v then return v, "Auctionator" end
    local t
    v, t = FromScan(id)
    if v then return v, "scan", t end
    v = FromTSM(id)
    if v then return v, "TSM" end
end

-- Show an AH column at all? Not before there is any source of prices; then the
-- lines end after the vendor price, as before.
function P:HasAny()
    return self:HasAuctionator() or self:HasTSM() or next(ns.db.ahPrices) ~= nil
end

-- "5 min", "3 h", "2 d"
function P:Age(t)
    local s = math.max(0, time() - (t or 0))
    if s < 3600 then return math.max(1, math.floor(s / 60)) .. " min" end
    if s < 86400 then return math.floor(s / 3600) .. " h" end
    return math.floor(s / 86400) .. " d"
end

---------------------------------------------------------------------------------------
-- Own scan
---------------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local queue, current, deadline, saved, total

local function Save(id, price)
    if type(price) ~= "number" or price <= 0 then return end
    ns.db.ahPrices[id] = { price = price, time = time() }
    saved = saved + 1
end

local function Stop(reason)
    if not queue then return end
    frame:SetScript("OnUpdate", nil)
    queue, current = nil, nil
    ns.db.lastScan = time()
    ns.Print(("AH prices saved for %d of %d materials%s."):format(saved, total, reason or ""))
end

local function Tick()
    if current then
        if GetTime() < deadline then return end
        current = nil -- no answer (or nothing listed): go on with the next one
    end
    if #queue == 0 then Stop(); return end
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
        return
    end
    local id = table.remove(queue, 1)
    local sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
    local ok, err = pcall(C_AuctionHouse.SendSearchQuery, C_AuctionHouse.MakeItemKey(id), sorts, false)
    if not ok then
        Stop(" (the game refused the lookup: " .. tostring(err) .. ")")
        return
    end
    current, deadline = id, GetTime() + WAIT
end

function P:Scan(force)
    if not self:CanScan() then
        if force then ns.Print("this client has no auction house functions addons can use, so no own scan.") end
        return
    end
    if not self.ahOpen then
        if force then ns.Print("open the Auction House first.") end
        return
    end
    if queue then return end -- already running
    if not force and ns.db.lastScan and time() - ns.db.lastScan < RESCAN_AFTER then return end
    queue = {}
    for _, id in ipairs(ns.Data.MATERIALS) do queue[#queue + 1] = id end
    total, saved, current = #queue, 0, nil
    ns.Print(("checking AH prices for %d enchanting materials..."):format(total))
    frame:SetScript("OnUpdate", ns.Safe("AH scan", Tick))
end

local function OnEvent(_, event, arg)
    if event == "AUCTION_HOUSE_SHOW" then
        P.ahOpen = true
        if ns.db.autoScan then P:Scan(false) end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        P.ahOpen = false
        Stop(" (the Auction House was closed)")
    elseif not current then
        return
    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        if arg ~= current then return end -- someone else's search
        -- commodity results always come cheapest first
        if (C_AuctionHouse.GetNumCommoditySearchResults(current) or 0) > 0 then
            local r = C_AuctionHouse.GetCommoditySearchResultInfo(current, 1)
            Save(current, r and r.unitPrice)
        end
        current = nil
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        if type(arg) ~= "table" or arg.itemID ~= current then return end
        local low
        for i = 1, C_AuctionHouse.GetNumItemSearchResults(arg) or 0 do
            local r = C_AuctionHouse.GetItemSearchResultInfo(arg, i)
            local b = r and r.buyoutAmount
            if type(b) == "number" and b > 0 and (not low or b < low) then low = b end
        end
        Save(current, low)
        current = nil
    end
end

function P:Start()
    for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
                         "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
        pcall(frame.RegisterEvent, frame, e)
    end
    frame:SetScript("OnEvent", ns.Safe("AH events", OnEvent))
end
