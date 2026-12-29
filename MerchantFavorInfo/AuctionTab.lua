-- Merchant Favor Info: the "Merchant Favor" tab in the Auction House's own tab row (after
-- Buy / Sell / Auctions and any other addon's tab). It opens the window docked to the right
-- of the Auction House, and reopens it there next time if you left it open.

local _, ns = ...
local A = {}
ns.AuctionTab = A

local closingWithAH = false -- true while the AH itself closes the window

local function AHFrame()
    return _G.AuctionHouseFrame or _G.AuctionFrame
end

-- Puts our tab right after the last one in the row. Other addons don't all register their
-- tabs with the AH (our own Crafting Info doesn't), so this looks at every button hanging
-- below the AH's bottom edge instead of asking for the AH's list.
local function PlaceTab(ah, tab)
    local bottom = ah:GetBottom()
    local last, lastRight
    for _, child in ipairs({ ah:GetChildren() }) do
        if child ~= tab and child:IsShown() and child:IsObjectType("Button") then
            local top, right = child:GetTop(), child:GetRight()
            if bottom and top and right and top <= bottom + 10 and (not lastRight or right > lastRight) then
                last, lastRight = child, right
            end
        end
    end
    tab:ClearAllPoints()
    if last then
        tab:SetPoint("LEFT", last, "RIGHT", 3, 0)
    else
        tab:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 20, 2)
    end
end

-- Crafting Info's reagent panel docks to the same edge of the AH. The two take turns, like
-- normal tabs: opening one closes the other. Does nothing without that addon.
local function CloseCraftingInfo()
    local other = _G.CraftingInfoReagentFrame
    if other and other:IsShown() and other.onAH then other:Hide() end
end

local function HookCraftingInfo()
    local other = _G.CraftingInfoAHReagentTab
    if A.hooked or not other then return end
    A.hooked = true
    other:HookScript("OnClick", ns.Safe("other AH tab", function()
        local f = ns.Window.frame
        if f and f:IsShown() and f.onAH then f:Hide() end
    end))
end

local function OpenDocked(ah)
    CloseCraftingInfo()
    ns.db.onAH = true
    ns.Window:Open(nil, ah)
end

local function CreateTab(ah)
    -- Named because the game's tab functions look parts up by name on older clients.
    local tab, tpl = ns.Widgets.TryCreate("Button", "MerchantFavorInfoAHTab", ah,
        "PanelTabButtonTemplate", "CharacterFrameTabButtonTemplate", "UIPanelButtonTemplate")
    tab.themed = tpl ~= "UIPanelButtonTemplate"
    tab:SetText("Merchant Favor")
    if tab.themed then pcall(PanelTemplates_TabResize, tab, 0) else tab:SetSize(120, 22) end
    tab:SetScript("OnClick", ns.Safe("AH tab", function()
        if SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        OpenDocked(ah)
    end))
    tab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Merchant Favor Info")
        GameTooltip:AddLine("Scan for Waylaid Crates and what fills them, and see which is cheapest.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", GameTooltip_Hide)
    A.tab = tab
end

-- The tab looks selected while the docked window is open.
function A:Update()
    local tab, f = self.tab, ns.Window.frame
    if not (tab and tab.themed) then return end
    if f and f:IsShown() and f.onAH then
        pcall(PanelTemplates_SelectTab, tab)
    else
        pcall(PanelTemplates_DeselectTab, tab)
    end
end

-- Closing the docked window by hand means: don't open it with the AH next time.
function A:OnWindowClosed()
    if ns.Window.frame.onAH and not closingWithAH then ns.db.onAH = false end
end

local function OnAHShow()
    local ah = AHFrame()
    if not ah or not ah:IsShown() then return end
    if not A.tab then CreateTab(ah) end
    PlaceTab(ah, A.tab)
    HookCraftingInfo()
    if ns.db.onAH then OpenDocked(ah) end
    A:Update()
end

function A:Start()
    local f = CreateFrame("Frame")
    pcall(f.RegisterEvent, f, "AUCTION_HOUSE_SHOW")
    pcall(f.RegisterEvent, f, "AUCTION_HOUSE_CLOSED")
    f:SetScript("OnEvent", ns.Safe("AH tab events", function(_, event)
        if event == "AUCTION_HOUSE_SHOW" then
            -- a moment later, so other addons have placed their tabs first
            C_Timer.After(0.1, ns.Safe("AH tab", OnAHShow))
        elseif ns.Window.frame and ns.Window.frame.onAH then
            closingWithAH = true
            ns.Window.frame:Hide()
            closingWithAH = false
        end
    end))
end
