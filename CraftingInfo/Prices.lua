-- Crafting Info: AH prices for the enchanting materials, your own gear, and the
-- reagents and products of the recipes you know.
--
-- Sources, the first one with a price wins:
--   1. Auctionator (if installed): its own AH scans, read through its public API.
--   2. Own scan: when you open the Auction House, these are looked up, one at a time
--      (at most once per 15 minutes; /cri scan forces it):
--        - the disenchant materials,
--        - the tradeable disenchantable items your characters have (Inventory.lua),
--        - the reagents of your known recipes, except what vendors sell, and what
--          those recipes make (Professions.lua).
--      The
--      lowest buyout is saved with the time it was seen; an item with no listings is
--      saved as "none listed".
--   3. TSM's DBMarket (needs the TSM desktop app for its data).
--
-- Saved in CraftingInfoDB.ahPrices: materials, reagents, products by item ID (a number), gear by
-- "itemID:suffixID" (a string; random "of the Bear" items differ in price).

local _, ns = ...
local P = {}
ns.Prices = P

local CALLER = "CraftingInfo"  -- Auctionator wants to know who asks
local RESCAN_AFTER = 15 * 60      -- seconds between automatic scans
local WAIT = 5                    -- seconds to wait for the answer to one lookup
P.AH_CUT = 0.05                   -- the Auction House keeps 5% of a sale

-- Item ID and price key ("itemID:suffixID") of an item link.
function P.LinkKey(link)
    if type(link) ~= "string" then return nil end
    local id = tonumber(link:match("item:(%-?%d+)"))
    if not id then return nil end
    local suffix = tonumber(link:match("item:%-?%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d+)")) or 0
    return id, id .. ":" .. suffix
end

---------------------------------------------------------------------------------------
-- Reading prices
---------------------------------------------------------------------------------------

local function AuctionatorAPI()
    return type(Auctionator) == "table" and type(Auctionator.API) == "table"
        and type(Auctionator.API.v1) == "table" and Auctionator.API.v1 or nil
end

function P:HasAuctionator()
    local api = AuctionatorAPI()
    return api ~= nil and type(api.GetAuctionPriceByItemID) == "function"
end

function P:HasTSM()
    return type(TSM_API) == "table" and type(TSM_API.GetCustomPriceValue) == "function"
end

function P:CanScan()
    return type(C_AuctionHouse) == "table" and type(C_AuctionHouse.SendSearchQuery) == "function"
        and type(C_AuctionHouse.MakeItemKey) == "function"
end

local function Positive(ok, v)
    if ok and type(v) == "number" and v > 0 then return v end
end

local function TSMPrice(itemString)
    if not P:HasTSM() then return nil end
    return Positive(pcall(TSM_API.GetCustomPriceValue, "DBMarket", itemString))
end

-- A material / reagent / product: price, source ("Auctionator" / "scan" / "TSM"),
-- for "scan" when it was seen, and noneListed = true when the last scan found none.
function P:Get(id)
    if self:HasAuctionator() then
        local v = Positive(pcall(AuctionatorAPI().GetAuctionPriceByItemID, CALLER, id))
        if v then return v, "Auctionator" end
    end
    local e = ns.db.ahPrices[id]
    if type(e) == "table" and type(e.price) == "number" and e.price > 0 then return e.price, "scan", e.time end
    local v = TSMPrice("i:" .. id)
    if v then return v, "TSM" end
    if type(e) == "table" and e.none then return nil, "scan", e.time, true end
end

-- A piece of gear (from its link): price, source, time seen (scan), and
-- noneListed = true when the last own scan found none on the AH.
function P:GetItem(link)
    local api = AuctionatorAPI()
    if api and type(api.GetAuctionPriceByItemLink) == "function" then
        local v = Positive(pcall(api.GetAuctionPriceByItemLink, CALLER, link))
        if v then return v, "Auctionator" end
    end
    local _, key = P.LinkKey(link)
    local e = key and ns.db.ahPrices[key]
    if type(e) == "table" and type(e.price) == "number" and e.price > 0 then return e.price, "scan", e.time end
    local tsmString = (TSM_API and type(TSM_API.ToItemString) == "function" and select(2, pcall(TSM_API.ToItemString, link)))
    local v = type(tsmString) == "string" and TSMPrice(tsmString) or nil
    if v then return v, "TSM" end
    if type(e) == "table" and e.none then return nil, "scan", e.time, true end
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

local function Stop(reason)
    if not queue then return end
    frame:SetScript("OnUpdate", nil)
    queue, current = nil, nil
    ns.db.lastScan = time()
    ns.Print(("AH prices checked: %d of %d found on the AH%s."):format(saved, total, reason or ""))
    if ns.Panel then ns.Panel:Refresh() end
    if ns.Integrated then ns.Integrated:Refresh() end
    if ns.Reagents then ns.Reagents:Refresh() end
end

-- One lookup is done: save what was found (price per key; the keys asked for
-- and not seen are "none listed").
local function Finish(found)
    local now = time()
    if current.kind == "mat" then
        if found[current.id] then
            ns.db.ahPrices[current.id] = { price = found[current.id], time = now }
            saved = saved + 1
        else
            ns.db.ahPrices[current.id] = { none = true, time = now } -- none on the AH right now
        end
    else
        for k, price in pairs(found) do
            ns.db.ahPrices[k] = { price = price, time = now }
        end
        local any = false
        for k in pairs(current.keys) do
            if found[k] then any = true else ns.db.ahPrices[k] = { none = true, time = now } end
        end
        if any then saved = saved + 1 end
    end
    current = nil
end

local function Tick()
    if current then
        if GetTime() < deadline then return end
        Finish({}) -- no answer in time: count as nothing listed
    end
    if #queue == 0 then Stop(); return end
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
        return
    end
    local job = table.remove(queue, 1)
    local sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
    local ok, err = pcall(C_AuctionHouse.SendSearchQuery, C_AuctionHouse.MakeItemKey(job.id), sorts, false)
    if not ok then
        Stop(" (the game refused the lookup: " .. tostring(err) .. ")")
        return
    end
    current, deadline = job, GetTime() + WAIT
end

local function BuildQueue()
    local q = {}
    local queued = {}
    for _, id in ipairs(ns.Data.MATERIALS) do q[#q + 1] = { kind = "mat", id = id }; queued[id] = true end
    -- gear: one lookup per item ID, covering every suffix of it you have
    local byID = {}
    for key, e in pairs(ns.Inventory:Tradeable()) do
        local job = byID[e.id]
        if not job then
            job = { kind = "gear", id = e.id, keys = {} }
            byID[e.id] = job
            q[#q + 1] = job
        end
        job.keys[key] = true
        queued[e.id] = true
    end
    -- crafting: reagents (not vendor items) and products of your recipes
    local crafting = {}
    for id in pairs(ns.Professions:ScanItems()) do
        if not queued[id] then crafting[#crafting + 1] = id end
    end
    table.sort(crafting)
    for _, id in ipairs(crafting) do q[#q + 1] = { kind = "mat", id = id } end
    q.crafting = #crafting
    return q
end

local function StartQueue(q, message)
    queue = q
    total, saved, current = #queue, 0, nil
    ns.Print(message)
    frame:SetScript("OnUpdate", ns.Safe("AH scan", Tick))
end

-- Looks up a list of item IDs (the panel's "Scan" button). With the AH closed it
-- is kept and runs when you next open the AH.
function P:ScanList(ids, label)
    if not self:CanScan() then
        ns.Print("this client has no auction house functions addons can use, so no own scan.")
        return
    end
    if #ids == 0 then ns.Print("nothing to look up for " .. label .. "."); return end
    if not self.ahOpen then
        ns.db.pendingScan = { ids = ids, label = label }
        ns.Print(("%d items for %s will be looked up when you open the Auction House."):format(#ids, label))
        return
    end
    if queue then ns.Print("a scan is already running; try again when it's done."); return end
    local q = {}
    for _, id in ipairs(ids) do q[#q + 1] = { kind = "mat", id = id } end
    StartQueue(q, ("checking AH prices for %d items (%s)..."):format(#q, label))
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
    local q = BuildQueue()
    StartQueue(q, ("checking AH prices: %d disenchant materials, %d of your items, %d crafting reagents and products..."):format(
        #ns.Data.MATERIALS, #q - #ns.Data.MATERIALS - q.crafting, q.crafting))
end

local function OnEvent(_, event, arg)
    if event == "AUCTION_HOUSE_SHOW" then
        P.ahOpen = true
        local pending = ns.db.pendingScan
        if type(pending) == "table" and type(pending.ids) == "table" then
            ns.db.pendingScan = nil
            P:ScanList(pending.ids, pending.label or "a saved list")
        elseif ns.db.autoScan then
            P:Scan(false)
        end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        P.ahOpen = false
        Stop(" (the Auction House was closed)")
    elseif not current then
        return
    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        if arg ~= current.id then return end -- someone else's search
        local found = {}
        -- commodity results always come cheapest first
        if (C_AuctionHouse.GetNumCommoditySearchResults(current.id) or 0) > 0 then
            local r = C_AuctionHouse.GetCommoditySearchResultInfo(current.id, 1)
            local price = r and r.unitPrice
            if type(price) == "number" and price > 0 then
                found[current.kind == "mat" and current.id or (current.id .. ":0")] = price
            end
        end
        Finish(found)
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        if type(arg) ~= "table" or arg.itemID ~= current.id then return end
        local found = {}
        for i = 1, C_AuctionHouse.GetNumItemSearchResults(arg) or 0 do
            local r = C_AuctionHouse.GetItemSearchResultInfo(arg, i)
            local b = r and r.buyoutAmount
            if type(b) == "number" and b > 0 then
                local key = current.id
                if current.kind == "gear" then
                    key = select(2, P.LinkKey(r.itemLink)) or (current.id .. ":0")
                end
                if not found[key] or b < found[key] then found[key] = b end
            end
        end
        Finish(found)
    end
end

function P:Start()
    for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
                         "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
        pcall(frame.RegisterEvent, frame, e)
    end
    frame:SetScript("OnEvent", ns.Safe("AH events", OnEvent))
end
