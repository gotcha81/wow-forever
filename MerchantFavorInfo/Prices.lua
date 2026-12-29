-- Merchant Favor Info: Auction House prices for the crates and what fills them.
--
-- Sources, the first one with a price wins:
--   1. Own scan. It only runs when you press a scan button. It remembers how many are
--      listed at which price, so the price of "40 Silk Cloth" is what 40 really cost,
--      not 40 times the single cheapest one.
--   2. Auctionator, if installed (one price per item, no amounts).
--   3. TSM's DBMarket, if installed.
--
-- Saved in MerchantFavorInfoDB.ahPrices[itemID]:
--   { time = when, tiers = { price1, count1, price2, count2, ... } }  cheapest first,
--   only as many as one crate takes. Empty tiers = none were listed.

local _, ns = ...
local P = {}
ns.Prices = P

local CALLER = "MerchantFavorInfo" -- Auctionator wants to know who asks
local WAIT = 5                     -- seconds to wait for the answer to one lookup
local TRIES = 2                    -- lookups per item before giving up on it

---------------------------------------------------------------------------------------
-- Reading prices
---------------------------------------------------------------------------------------

-- One price from another addon (copper each), and that addon's name.
local function OtherAddonPrice(id)
    local api = type(Auctionator) == "table" and type(Auctionator.API) == "table" and Auctionator.API.v1
    if type(api) == "table" and type(api.GetAuctionPriceByItemID) == "function" then
        local ok, v = pcall(api.GetAuctionPriceByItemID, CALLER, id)
        if ok and type(v) == "number" and v > 0 then return v, "Auctionator" end
    end
    if type(TSM_API) == "table" and type(TSM_API.GetCustomPriceValue) == "function" then
        local ok, v = pcall(TSM_API.GetCustomPriceValue, "DBMarket", "i:" .. id)
        if ok and type(v) == "number" and v > 0 then return v, "TSM" end
    end
end

-- What buying `count` of an item costs. Returns a table:
--   known    false when there is no price information at all
--   cost     copper for the ones that can be bought
--   missing  how many of `count` are NOT listed (0 = all can be bought)
--   last     price of the dearest one counted (nil when none are listed)
--   source, time   where the price came from ("scan", "Auctionator", "TSM")
function P:Cost(id, count)
    local e = ns.db.ahPrices[id]
    if type(e) == "table" and type(e.tiers) == "table" and #e.tiers > 0 then
        local left, cost, last = count, 0, e.tiers[1]
        for i = 1, #e.tiers, 2 do
            if left <= 0 then break end
            local n = math.min(left, e.tiers[i + 1])
            cost, left, last = cost + n * e.tiers[i], left - n, e.tiers[i]
        end
        return { known = true, cost = cost, missing = left, last = last, source = "scan", time = e.time }
    end
    local price, source = OtherAddonPrice(id)
    if price then
        return { known = true, cost = price * count, missing = 0, last = price, source = source }
    end
    if type(e) == "table" then
        return { known = true, cost = 0, missing = count, source = "scan", time = e.time }
    end
    return { known = false, cost = 0, missing = count }
end

-- "5 min", "3 h", "2 d" since a time.
function P:Age(t)
    local s = math.max(0, time() - (t or 0))
    if s < 3600 then return math.max(1, math.floor(s / 60)) .. " min" end
    if s < 86400 then return math.floor(s / 3600) .. " h" end
    return math.floor(s / 86400) .. " d"
end

---------------------------------------------------------------------------------------
-- Own scan: one lookup at a time, waiting for the game's own throttle
---------------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local queue             -- item IDs still to look up; nil = no scan running
local current, deadline -- the item being looked up, and when to stop waiting for it
local tries = {}        -- [itemID] = lookups sent in this scan
local total, done, found, unanswered = 0, 0, 0, 0

function P:CanScan()
    return type(C_AuctionHouse) == "table" and type(C_AuctionHouse.SendSearchQuery) == "function"
        and type(C_AuctionHouse.MakeItemKey) == "function"
end

-- Progress of the running scan: done, total. nil when none is running.
function P:Progress()
    if queue then return done, total end
end

-- Ends the scan and says what came of it. reason = why it ended early.
local function Stop(reason)
    if not queue then return end
    frame:SetScript("OnUpdate", nil)
    queue, current = nil, nil
    local text = ("AH scan %s: %d of %d looked up, %d are listed."):format(
        reason and ("stopped (" .. reason .. ")") or "done", done, total, found)
    if unanswered > 0 then
        text = text .. (" %d got no answer and keep their old price."):format(unanswered)
    end
    ns.Print(text)
    ns.Window:Refresh()
end

-- Saves the listings of the current item. listings = { { price, count }, ... }.
local function Save(listings)
    table.sort(listings, function(a, b) return a[1] < b[1] end)
    local left, tiers = ns.Data.want[current] or 1, {}
    for _, l in ipairs(listings) do
        if left <= 0 then break end
        local n = math.min(left, l[2])
        left = left - n
        if tiers[#tiers - 1] == l[1] then
            tiers[#tiers] = tiers[#tiers] + n -- same price as the one before
        else
            tiers[#tiers + 1] = l[1]
            tiers[#tiers + 1] = n
        end
    end
    ns.db.ahPrices[current] = { time = time(), tiers = tiers }
    if #tiers > 0 then found = found + 1 end
    done = done + 1
    current = nil
    ns.Window:ScanStatus()
end

local function Tick()
    if current then
        if GetTime() < deadline then return end
        -- No answer: try once more later. "No answer" is never saved as "none listed".
        if tries[current] < TRIES then
            queue[#queue + 1] = current
        else
            unanswered = unanswered + 1
            done = done + 1
        end
        current = nil
    end
    if #queue == 0 then Stop(); return end
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
        return
    end
    local id = table.remove(queue, 1)
    local sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
    -- Set before asking, in case the answer arrives at once.
    current, deadline = id, GetTime() + WAIT
    tries[id] = (tries[id] or 0) + 1
    local ok, err = pcall(C_AuctionHouse.SendSearchQuery, C_AuctionHouse.MakeItemKey(id), sorts, false)
    if not ok then Stop("the game refused the lookup: " .. tostring(err)) end
end

-- Looks up a list of item IDs. With the Auction House closed the list is saved and runs
-- the next time you open it. label = what it is, for the chat message.
function P:Scan(ids, label)
    if not self:CanScan() then
        ns.Print("this client has no Auction House functions addons can use, so it can't scan.")
        return
    end
    if #ids == 0 then ns.Print("nothing to look up."); return end
    if queue then ns.Print("a scan is already running."); return end
    if not self.ahOpen then
        ns.db.pendingScan = { ids = ids, label = label }
        ns.Print(("%d items (%s) will be looked up when you open the Auction House."):format(#ids, label))
        ns.Window:ScanStatus()
        return
    end
    queue, current = {}, nil
    for i, id in ipairs(ids) do queue[i] = id end
    wipe(tries)
    total, done, found, unanswered = #queue, 0, 0, 0
    ns.Print(("checking AH prices for %d items (%s)..."):format(total, label))
    frame:SetScript("OnUpdate", ns.Safe("AH scan", Tick))
    ns.Window:ScanStatus()
end

-- Runs the list saved while the AH was closed. Waits a moment so the AH is ready.
local function RunPending()
    local pending = ns.db.pendingScan
    if type(pending) ~= "table" or type(pending.ids) ~= "table" then return end
    C_Timer.After(2, ns.Safe("saved AH scan", function()
        if not P.ahOpen or not ns.db.pendingScan then return end
        ns.db.pendingScan = nil
        P:Scan(pending.ids, pending.label or "saved list")
    end))
end

local function OnEvent(_, event, arg)
    if event == "AUCTION_HOUSE_SHOW" then
        P.ahOpen = true
        RunPending()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        P.ahOpen = false
        Stop("the Auction House was closed")
    elseif not current then
        return -- a search by you or another addon
    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        if arg ~= current then return end
        local list = {}
        for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(current) or 0 do
            local r = C_AuctionHouse.GetCommoditySearchResultInfo(current, i)
            if r and (r.unitPrice or 0) > 0 then list[#list + 1] = { r.unitPrice, r.quantity or 1 } end
        end
        Save(list)
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        if type(arg) ~= "table" or arg.itemID ~= current then return end
        local list = {}
        for i = 1, C_AuctionHouse.GetNumItemSearchResults(arg) or 0 do
            local r = C_AuctionHouse.GetItemSearchResultInfo(arg, i)
            -- auctions with only a bid have no buyout
            if r and (r.buyoutAmount or 0) > 0 then list[#list + 1] = { r.buyoutAmount, r.quantity or 1 } end
        end
        Save(list)
    end
end

function P:Start()
    for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
                         "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
        pcall(frame.RegisterEvent, frame, e) -- an event this client doesn't have would throw
    end
    frame:SetScript("OnEvent", ns.Safe("AH events", OnEvent))
end
