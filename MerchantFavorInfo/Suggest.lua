-- Merchant Favor Info: works out which crate is the cheapest way to earn Favor.
--
-- For each crate: price of the empty crate + its cheapest bundle, divided by the Favor
-- it pays. The lowest gold per Favor is the best suggestion.
--
-- What you already have counts in one of two ways (checkbox in the window, db.ownFree):
--   off  at its AH price, because you could sell it instead
--   on   as free, so only what you still have to buy costs gold
-- Estimates for many crates (planner, reward tooltips) ignore what you have: your 20 bars
-- fill one crate, not all fifty.

local _, ns = ...
local S = {}
ns.Suggest = S

-- Cost of getting `count` of an item for a crate. Returns a table:
--   owned   how many you have
--   cost    copper, or nil when it can't be worked out
--   why     when cost is nil: "unchecked" (no price known) or "short" (too few on the AH)
-- mode: "free" / "value" = your own items count as free / at their AH price;
-- "market" = as if you had none.
local function Need(id, count, mode)
    local owned = mode ~= "market" and ns.Player:Count(id) or 0
    if mode == "free" then
        local buy = math.max(0, count - owned)
        if buy == 0 then return { owned = owned, cost = 0 } end
        local p = ns.Prices:Cost(id, buy)
        if not p.known then return { owned = owned, why = "unchecked" } end
        if p.missing > 0 then return { owned = owned, why = "short" } end
        return { owned = owned, cost = p.cost }
    end
    local p = ns.Prices:Cost(id, count)
    if not p.known then return { owned = owned, why = "unchecked" } end
    if p.missing > 0 then
        -- Too few are listed, but your own can make up the rest: count those at the
        -- dearest listed price (nothing listed at all: no value known, count them as 0).
        if owned < p.missing then return { owned = owned, why = "short" } end
        return { owned = owned, cost = p.cost + p.missing * (p.last or 0) }
    end
    return { owned = owned, cost = p.cost }
end

-- One crate (an entry of Data.CRATES) worked out. market = true: ignore your own items,
-- else they count as chosen in the window. Returns a table:
--   crate      the Data entry
--   empty      Need() result for the empty crate itself
--   options    one per bundle, cheapest first: Need() result + id, count
--   total      crate + cheapest bundle in copper, nil when not known
--   perFavor   total / Favor, nil when not known
--   why        when total is nil: "unchecked" or "short"
--   tooLow     true when your level is below the crate's
function S:Crate(crate, market)
    local mode = market and "market" or (ns.db.ownFree and "free" or "value")
    local r = { crate = crate, options = {}, tooLow = ns.Player:Level() < crate.level }
    r.empty = Need(crate.id, 1, mode)
    for i, f in ipairs(crate.fill) do
        local o = Need(f[1], f[2], mode)
        o.id, o.count, o.order = f[1], f[2], i
        r.options[i] = o
    end
    table.sort(r.options, function(a, b)
        if (a.cost ~= nil) ~= (b.cost ~= nil) then return a.cost ~= nil end
        if a.cost and a.cost ~= b.cost then return a.cost < b.cost end
        return a.order < b.order
    end)
    local best = r.options[1]
    if best.cost and r.empty.cost then
        r.total = best.cost + r.empty.cost
        r.perFavor = r.total / crate.favor
    else
        r.why = (r.empty.why == "unchecked" or best.why == "unchecked") and "unchecked" or "short"
    end
    return r
end

-- All crates of a type (nil = all), best first. Crates above your level come after the
-- ones you can use, crates without a price last. market: see S:Crate.
function S:List(kind, market)
    local list = {}
    for i, crate in ipairs(ns.Data.CRATES) do
        if not kind or crate.type == kind then
            local r = self:Crate(crate, market)
            r.order = i
            list[#list + 1] = r
        end
    end
    table.sort(list, function(a, b)
        if (a.perFavor ~= nil) ~= (b.perFavor ~= nil) then return a.perFavor ~= nil end
        if a.tooLow ~= b.tooLow then return not a.tooLow end
        if a.perFavor and a.perFavor ~= b.perFavor then return a.perFavor < b.perFavor end
        return a.order < b.order
    end)
    return list
end

-- The best crate you can use at market prices, or nil when no prices are known.
function S:Best()
    local r = self:List(nil, true)[1]
    if r and r.perFavor and not r.tooLow then return r end
end

-- Cheapest empty crate you can use on the AH, in copper (a receipt uses one up). nil when
-- not known.
function S:CheapestEmpty()
    local low
    for _, crate in ipairs(ns.Data.CRATES) do
        local p = ns.Prices:Cost(crate.id, 1)
        if crate.level <= ns.Player:Level() and p.known and p.missing == 0 and (not low or p.cost < low) then
            low = p.cost
        end
    end
    return low
end

-- What it takes to earn `favor` more Favor with the best crate: number of crates, and
-- copper. nil when no prices are known. An estimate: the AH gets dearer as you buy.
function S:ForFavor(favor)
    if favor <= 0 then return 0, 0 end
    local best = self:Best()
    if not best then return nil end
    local crates = math.ceil(favor / best.crate.favor)
    return crates, crates * best.total, best
end

-- Item IDs to look up for a list of crates: the crates and every bundle.
function S:ScanItems(crates)
    local ids = {}
    for _, crate in ipairs(crates) do
        ids[#ids + 1] = crate.id
        for _, f in ipairs(crate.fill) do ids[#ids + 1] = f[1] end
    end
    return ids
end
