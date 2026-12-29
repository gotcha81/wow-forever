-- Merchant Favor Info: the "Rewards" page, laid out like an Atlas Loot page.
--
--   All            Friendly (you have it)
--   General        [i] Plans: Officer's Gauntlet                       60 Favor
--   Alchemy        Honored (4,750 reputation to go)
--   ...            [i] Plans: Thorium Greatmace                        90 Favor
--
-- Hovering a row shows the game's own item tooltip (what it does or makes) plus where it
-- is sold, the standing, the price and what earning the missing Favor would cost.
-- Shift-click links the item in chat, Ctrl-click opens the dressing room.

local _, ns = ...
local W = ns.Widgets
local T = {}
ns.RewardsTab = T
ns.Window:AddPage("rewards", "Rewards", T)

local GREY, GREEN, RED = "|cff999999", "|cff40ff40", "|cffff6060"

-- Our lines under the game's item tooltip.
local function RewardTooltip(tip, r)
    tip:SetItemByID(r.id)
    local rep, standing = ns.Player:Reputation()
    local ok = standing >= r.standing
    tip:AddLine(" ")
    tip:AddLine("Merchant Favor Info", 1, 0.82, 0)
    tip:AddDoubleLine("Standing needed", ns.Data.StandingName(r.standing), 1, 1, 1, ok and 0.25 or 1, ok and 1 or 0.4, ok and 0.25 or 0.4)
    if not ok then
        tip:AddDoubleLine("Reputation to go", ns.Number(ns.Data.STANDINGS[r.standing] - rep), 1, 1, 1, 1, 1, 1)
    end
    local seller = ns.Rewards:Seller(r)
    if seller then tip:AddDoubleLine("Sold by", seller, 1, 1, 1, 1, 1, 1) end
    if not r.favor then
        tip:AddLine("Favor price not known yet: open the vendor once and it is saved.", 0.6, 0.6, 0.6, true)
        return
    end
    tip:AddDoubleLine("Price", ns.Number(r.favor) .. " Favor", 1, 1, 1, 1, 1, 1)
    local have = ns.Player:Favor()
    local missing = r.favor - (have or 0)
    if missing <= 0 then
        tip:AddLine("You have enough Favor.", 0.25, 1, 0.25)
        return
    end
    tip:AddDoubleLine("Favor to go", ns.Number(missing), 1, 1, 1, 1, 1, 1)
    local crates, copper, best = ns.Suggest:ForFavor(missing)
    if crates then
        tip:AddDoubleLine(("%d x %s"):format(crates, ns.Data.Name(best.crate.id)), "about " .. ns.Money(copper), 1, 1, 1, 1, 1, 1)
    end
end

-- Shift- and Ctrl-click, as on any item in the game.
local function ClickItem(id)
    local link = select(2, C_Item.GetItemInfo(id))
    if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
end

function T:Create(parent)
    self.nav = W.NavList(parent)
    self.nav:SetPoint("TOPLEFT")
    self.nav:SetPoint("BOTTOMLEFT")
    self.nav:SetWidth(120)

    local hide = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    hide:SetSize(22, 22)
    hide:SetPoint("TOPLEFT", 126, 2)
    hide:SetScript("OnClick", ns.Safe("hide known", function(self)
        ns.db.hideKnown = self:GetChecked() and true or false
        T:Refresh(true)
    end))
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", hide, "RIGHT", 2, 0)
    label:SetText("Hide what this character already knows")
    self.hide = hide

    self.list = W.List(parent)
    self.list:SetPoint("TOPLEFT", 124, -22)
    self.list:SetPoint("BOTTOMRIGHT")
end

-- The bottom line: where the list comes from and what is still missing in it.
local function Note(unknown)
    if unknown > 0 then
        return ("%d prices not known yet: open the vendors in the Barrens camp once to save them."):format(unknown)
    end
    local state = ns.Rewards.atlasState
    if state == "ok" then return "Items from Atlas Loot and the vendors you have opened." end
    if state == "combat" then return "Atlas Loot's list is read after combat." end
    if state == "changed" then return "Atlas Loot's page has changed and can't be read; showing the vendors you have opened." end
    return "Without Atlas Loot Continued, this fills up as you open the vendors in the Barrens camp."
end

function T:Refresh(toTop)
    local items = { { key = "all", text = "All" } }
    for _, g in ipairs(ns.Rewards:Groups()) do items[#items + 1] = { key = g, text = g } end
    self.nav:Set(items, ns.db.rewardGroup, function(key)
        ns.db.rewardGroup = key
        T:Refresh(true)
        ns.Window:ScanStatus()
    end)
    self.hide:SetChecked(ns.db.hideKnown)

    local rep, standing = ns.Player:Reputation()
    local favor = ns.Player:Favor() or 0
    local rewards, unknown = ns.Rewards:Group(ns.db.rewardGroup ~= "all" and ns.db.rewardGroup or nil)
    local entries, lastStanding = {}, nil
    for _, r in ipairs(rewards) do
        local known = ns.Rewards:IsKnown(r.id)
        if not (known and ns.db.hideKnown) then
            if r.standing ~= lastStanding then
                lastStanding = r.standing
                local state = standing >= r.standing and (GREEN .. "(you have it)|r")
                    or ("%s(%s reputation to go)|r"):format(RED, ns.Number(ns.Data.STANDINGS[r.standing] - rep))
                entries[#entries + 1] = { header = true, text = ns.Data.StandingName(r.standing) .. " " .. state }
            end
            local price = GREY .. "price?|r"
            if known then
                price = GREY .. "known|r"
            elseif r.favor then
                -- green = you can buy it now
                local can = standing >= r.standing and favor >= r.favor
                price = ("%s%s Favor|r"):format(can and GREEN or "|cffffffff", ns.Number(r.favor))
            end
            local quality = C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(r.id)
            local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            entries[#entries + 1] = {
                icon = ns.Data.Icon(r.id),
                text = (color and color.hex or "|cffffffff") .. ns.Data.Name(r.id) .. "|r",
                right = price,
                tooltip = function(tip) RewardTooltip(tip, r) end,
                onClick = function() ClickItem(r.id) end,
            }
        end
    end
    if #entries == 0 then entries[1] = { wrap = true, text = "Nothing to show here." } end
    self.list:SetEntries(entries, toTop)
    self.note = Note(unknown)
end
