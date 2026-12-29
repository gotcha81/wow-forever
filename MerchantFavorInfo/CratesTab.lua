-- Merchant Favor Info: the "Crates" page. Which crate to buy and what to put in it.
--
--   All crates    [x] [i] Waylaid Crate: Expert Ingots           4s 10c per Favor
--   Ore (1)               20 Mithril Bar (12/20)      crate 20s + fill 1g 3s = 30 Favor
--   Ingots                    [i] 20 Mithril Bar (12/20)                     1g 3s
--   ...                       [i] 15 Steel Bar                               1g 40s
--
-- Best first. Click a crate to see everything that can fill it. Tick crates to scan just
-- those (with their materials), or scan all of them.

local _, ns = ...
local W = ns.Widgets
local T = { note = "Lowest gold per Favor first. Any one of a crate's bundles fills it. Click a crate for all of them." }
ns.CratesTab = T
ns.Window:AddPage("crates", "Crates", T)

local GREY, GREEN, RED = "|cff999999", "|cff40ff40", "|cffff6060"
local expanded = {} -- [crate item ID] = true: its bundles are shown

-- " (12/20)" after something you need 20 of; green when you have enough, nothing when you
-- have none.
local function Owned(have, need)
    if have <= 0 then return "" end
    return (" %s(%d/%d)|r"):format(have >= need and GREEN or GREY, have, need)
end

-- Why there is no price.
local function Why(why)
    return GREY .. (why == "short" and "not enough listed" or "not checked") .. "|r"
end

local function TickedCrates()
    local list = {}
    for _, crate in ipairs(ns.Data.CRATES) do
        if ns.db.ticked[crate.id] then list[#list + 1] = crate end
    end
    return list
end

-- Adds when the price was seen to an item's tooltip.
local function PriceTooltip(tip, id, count)
    tip:SetItemByID(id)
    local p = ns.Prices:Cost(id, count)
    tip:AddLine(" ")
    if not p.known then
        tip:AddLine("AH price not checked yet.", 0.6, 0.6, 0.6)
        return
    end
    local from = p.source == "scan" and ("own scan, " .. ns.Prices:Age(p.time) .. " ago") or p.source
    if p.missing < count then
        tip:AddDoubleLine(("AH, %d of them"):format(count - p.missing), ns.Money(p.cost), 1, 0.82, 0, 1, 1, 1)
    end
    if p.missing > 0 then tip:AddLine(("%d not listed on the AH"):format(p.missing), 1, 0.4, 0.4) end
    tip:AddLine("Price from: " .. from, 0.6, 0.6, 0.6)
end

-- The list rows of one worked-out crate (a Suggest:Crate result).
local function AddCrate(entries, r)
    local crate, best = r.crate, r.options[1]
    local name = ns.Data.Name(crate.id)
    if r.empty.owned > 0 then name = name .. (" %s(you have %d)|r"):format(GREEN, r.empty.owned) end
    if r.tooLow then name = name .. (" %sneeds level %d|r"):format(RED, crate.level) end
    entries[#entries + 1] = {
        checked = ns.db.ticked[crate.id] == true,
        onCheck = function(on)
            ns.db.ticked[crate.id] = on or nil
            T:Refresh()
        end,
        icon = ns.Data.Icon(crate.id),
        text = name,
        right = r.perFavor and (ns.Money(r.perFavor) .. " per Favor") or Why(r.why),
        sub = best.cost and ("%d %s%s"):format(best.count, ns.Data.Name(best.id), Owned(best.owned, best.count))
            or (#r.options .. " ways to fill it"),
        subRight = r.total and ("crate %s + fill %s = %d Favor"):format(
            ns.Money(r.empty.cost), ns.Money(best.cost), crate.favor) or (crate.favor .. " Favor"),
        onClick = function()
            expanded[crate.id] = not expanded[crate.id] or nil
            T:Refresh()
        end,
        tooltip = function(tip) PriceTooltip(tip, crate.id, 1) end,
    }
    if not expanded[crate.id] then return end
    for _, o in ipairs(r.options) do
        entries[#entries + 1] = {
            indent = 52,
            icon = ns.Data.Icon(o.id),
            text = ("%d %s%s"):format(o.count, ns.Data.Name(o.id), Owned(o.owned, o.count)),
            right = o.cost and ns.Money(o.cost) or Why(o.why),
            tooltip = function(tip) PriceTooltip(tip, o.id, o.count) end,
        }
    end
end

function T:Create(parent)
    self.nav = W.NavList(parent)
    self.nav:SetPoint("TOPLEFT")
    self.nav:SetPoint("BOTTOMLEFT", 0, 30)
    self.nav:SetWidth(110)

    -- how your own items count, see Suggest.lua
    local own = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    own:SetSize(22, 22)
    own:SetPoint("TOPLEFT", 116, 2)
    own:SetScript("OnClick", ns.Safe("own materials", function(self)
        ns.db.ownFree = self:GetChecked() and true or false
        T:Refresh()
    end))
    own:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Count what I already have as free")
        GameTooltip:AddLine("On: only what you still have to buy costs gold.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("Off: your own crates and materials count at their AH price, because you "
            .. "could sell them instead.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("Counts this character's bags and bank.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    own:SetScript("OnLeave", GameTooltip_Hide)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", own, "RIGHT", 2, 0)
    label:SetText("Count what I already have as free")
    self.own = own

    self.list = W.List(parent)
    self.list:SetPoint("TOPLEFT", 114, -22)
    self.list:SetPoint("BOTTOMRIGHT", 0, 30)

    local later = " With the Auction House closed, it runs when you next open it."
    self.scanTicked = W.Button(parent, "", 230, function()
        ns.Prices:Scan(ns.Suggest:ScanItems(TickedCrates()), "ticked crates")
    end, "Looks up the ticked crates and everything that can fill them." .. later)
    self.scanTicked:SetPoint("BOTTOMLEFT", 114, 2)
    self.scanAll = W.Button(parent, "", 230, function()
        ns.Prices:Scan(ns.Suggest:ScanItems(ns.Data.CRATES), "all crates")
    end, "Looks up all 30 crates and everything that can fill them, ticked or not." .. later)
    self.scanAll:SetPoint("BOTTOMRIGHT", 0, 2)
end

function T:Refresh(toTop)
    local ticked = TickedCrates()
    local perType = {}
    for _, crate in ipairs(ticked) do perType[crate.type] = (perType[crate.type] or 0) + 1 end
    local items = { { key = "all", text = "All crates" } }
    for _, t in ipairs(ns.Data.TYPES) do
        items[#items + 1] = { key = t, text = perType[t] and ("%s |cffffffff(%d)|r"):format(t, perType[t]) or t }
    end
    self.nav:Set(items, ns.db.crateType, function(key)
        ns.db.crateType = key
        T:Refresh(true)
    end)
    self.own:SetChecked(ns.db.ownFree)

    local entries = {}
    for _, r in ipairs(ns.Suggest:List(ns.db.crateType ~= "all" and ns.db.crateType or nil)) do
        AddCrate(entries, r)
    end
    self.list:SetEntries(entries, toTop)

    self.scanTicked:SetText(("Scan AH: ticked crates (%d)"):format(#ticked))
    self.scanTicked:SetEnabled(#ticked > 0)
    self.scanAll:SetText(("Scan AH: all crates (%d)"):format(#ns.Data.CRATES))
end
