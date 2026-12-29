-- Merchant Favor Info: the "Reputation" page. What it takes to reach a standing.
--
-- Pick a standing on the left. The page works out how many Forged Delivery Receipts that
-- is, the Favor they cost, the crates to earn that Favor and roughly the gold. Each
-- receipt also uses up one EMPTY crate, which is counted too.

local _, ns = ...
local W = ns.Widgets
local T = { note = "Gold is an estimate at the cheapest price now. Buying many makes the Auction House dearer." }
ns.PlannerTab = T
ns.Window:AddPage("planner", "Reputation", T)

local GREY = "|cff999999"

-- The numbers for reaching a standing (5-8). Returns a table:
--   need       reputation to go in all
--   before     part of it below Friendly, where receipts can't be bought yet
--   receipts, favor (their price), missing (Favor you still have to earn)
--   crates, best   crates to fill for that, and which one (nil without prices)
--   fillCost, emptyCost, gold   copper: filled crates, empty crates, both (nil = not known)
function T:Plan(standing)
    local D = ns.Data
    local rep = ns.Player:Reputation()
    local p = { need = math.max(0, D.STANDINGS[standing] - rep) }
    p.before = math.min(p.need, math.max(0, D.STANDINGS[5] - rep))
    p.receipts = math.ceil((p.need - p.before) / D.RECEIPT_REP)
    p.favor = p.receipts * ns.Rewards:ReceiptPrice()
    p.missing = math.max(0, p.favor - (ns.Player:Favor() or 0))
    p.crates, p.fillCost, p.best = ns.Suggest:ForFavor(p.missing)
    local empty = ns.Suggest:CheapestEmpty()
    p.emptyCost = p.receipts == 0 and 0 or (empty and empty * p.receipts)
    if p.fillCost and p.emptyCost then p.gold = p.fillCost + p.emptyCost end
    return p
end

function T:Create(parent)
    self.nav = W.NavList(parent)
    self.nav:SetPoint("TOPLEFT")
    self.nav:SetPoint("BOTTOMLEFT")
    self.nav:SetWidth(120)
    self.list = W.List(parent)
    self.list:SetPoint("TOPLEFT", 124, 0)
    self.list:SetPoint("BOTTOMRIGHT")
end

function T:Refresh(toTop)
    local D = ns.Data
    local _, standing, met = ns.Player:Reputation()
    local items = {}
    for s = 5, 8 do items[#items + 1] = { key = s, text = D.StandingName(s) } end
    -- default: your next standing, until you pick one
    local goal = self.goal or math.min(8, standing + 1)
    self.nav:Set(items, goal, function(key) T.goal = key; T:Refresh(true) end)

    local entries = {}
    local function Head(text) entries[#entries + 1] = { header = true, text = text } end
    local function Line(text, right) entries[#entries + 1] = { text = text, right = right } end
    local function Text(text) entries[#entries + 1] = { wrap = true, text = text } end
    local function Coins(copper) return copper and ns.Money(copper) or (GREY .. "scan the AH first|r") end

    local p = self:Plan(goal)
    Head("To " .. D.StandingName(goal))
    if p.need == 0 then
        Text("You are there already.")
    else
        Line("Reputation to go", ns.Number(p.need))
        if not met then Text(GREY .. "The game shows no reputation with this faction yet, so this counts from Neutral 0.|r") end
        if p.before > 0 then
            Line("Of that up to Friendly (quests and writs)", ns.Number(p.before))
        end
        if p.receipts > 0 then
            Head("With Forged Delivery Receipts")
            Line(("Receipts (%d reputation each)"):format(D.RECEIPT_REP), ns.Number(p.receipts))
            Line(("Favor for them (%d each)"):format(ns.Rewards:ReceiptPrice()), ns.Number(p.favor))
            Line("Favor you still have to earn", ns.Number(p.missing))
            if p.best then
                Line(("Crates to fill: %s (%d Favor each)"):format(D.Name(p.best.crate.id), p.best.crate.favor),
                     ns.Number(p.crates))
            end
            Line("Buying and filling those crates", Coins(p.fillCost))
            Line(("Empty crates for the receipts (%s)"):format(ns.Number(p.receipts)), Coins(p.emptyCost))
            Line("|cffffd100Together about|r", Coins(p.gold))
        end
        Head("Or with Craftsman's Writs only")
        for _, w in ipairs(D.WRITS) do
            Line(("%s's Writs (%d reputation each)"):format(w[1], w[2]), ns.Number(math.ceil(p.need / w[2])))
        end
    end

    Head("How it works")
    Text(("Start: your first filled crate gives the quest Shipping Label (2,000 reputation, 50 Favor), then "
        .. "You're Hired! (3,000) and Special Deliveries (4,000). Together 9,000, which is Neutral to Honored. "
        .. "If you haven't done them yet, take that off the numbers above."))
    Text(("Crates: fill one and hand it to %s (The Barrens %.1f, %.1f) for Favor. The guides don't agree on "
        .. "whether that also gives reputation, so none is counted here."):format(D.TURN_IN.name, D.TURN_IN.x, D.TURN_IN.y))
    Text(("Receipts: from Friendly, Kurvelk Shadowhoof (%.1f, %.1f) sells Forged Delivery Receipts. Use one on an "
        .. "empty crate and hand it in."):format(D.VENDORS[256672].x, D.VENDORS[256672].y))
    Text("Writs: sealed Craftsman's Writs drop from enemies. Each asks for one crafted item and gives reputation, "
        .. "no Favor. Each writ can be done once per character.")
    self.list:SetEntries(entries, toTop)
end
