-- Merchant Favor Info: the window.
--
--   Merchant Favor Info                                                    [x]
--   [Crates] [Rewards] [Reputation]          412 Favor   Friendly 1,250 / 6,000
--   +---------------------------------------------------------------------+
--   |  the chosen page (CratesTab, RewardsTab, PlannerTab)                 |
--   +---------------------------------------------------------------------+
--
-- Opens with /mfi or the addon menu (middle of the screen, can be dragged), or from the
-- "Merchant Favor" tab in the Auction House (docked to its right edge, AuctionTab.lua).
--
-- A page is a table with :Create(parent) (once) and :Refresh(toTop). Pages register
-- themselves with Window:AddPage.

local _, ns = ...
local W = ns.Widgets
local Win = { pages = {}, order = {} }
ns.Window = Win

local WIDTH, HEIGHT = 600, 500
local FRAME_NAME = "MerchantFavorInfoFrame"

function Win:AddPage(key, title, page)
    page.title = title
    self.pages[key] = page
    self.order[#self.order + 1] = key
end

-- 12345 -> "12,345"
function ns.Number(n)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

-- Copper as coins ("1g 24s" with coin icons), rounded to whole copper. Above 1 gold the
-- copper is left out, it only makes the rows longer.
function ns.Money(copper)
    copper = math.floor(copper + 0.5)
    if copper >= 10000 then copper = copper - copper % 100 end
    if copper == 0 then return "0" end
    local coins = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString or GetCoinTextureString
    if coins then return coins(copper) end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

local function CreateWindow()
    local f, tpl = W.TryCreate("Frame", FRAME_NAME, UIParent,
                               "PortraitFrameTemplate", "ButtonFrameTemplate", "BackdropTemplate")
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not self.onAH then self:StartMoving() end end)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, FRAME_NAME) -- Escape closes it
    Win.frame = f

    if tpl == "BackdropTemplate" then
        f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 24,
                        insets = { left = 6, right = 6, top = 6, bottom = 6 } })
    else
        -- the game's window frame without the round portrait, which would cover the AH's edge
        if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
        if f.PortraitContainer then f.PortraitContainer:Hide() end
        if f.Inset then f.Inset:Hide() end
    end
    if f.SetTitle then
        f:SetTitle("Merchant Favor Info")
    else
        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", 0, -8)
        title:SetText("Merchant Favor Info")
    end
    if not f.CloseButton then
        CreateFrame("Button", nil, f, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -2, -2)
    end

    -- page buttons and, right of them, what this character has
    Win.buttons = {}
    for i, key in ipairs(Win.order) do
        local b = W.NavButton(f)
        b:SetSize(90, 22)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * 93, -30)
        b.text:SetText(Win.pages[key].title)
        b.text:SetJustifyH("CENTER")
        b:SetScript("OnClick", ns.Safe("page button", function() Win:Open(key) end))
        Win.buttons[key] = b

        local page = Win.pages[key]
        page.frame = CreateFrame("Frame", nil, f)
        page.frame:SetPoint("TOPLEFT", 8, -58)
        page.frame:SetPoint("BOTTOMRIGHT", -8, 28)
        page.frame:Hide()
        page:Create(page.frame)
    end
    f.have = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.have:SetPoint("TOPRIGHT", -12, -36)
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.status:SetPoint("BOTTOMLEFT", 12, 10)
    f.status:SetPoint("BOTTOMRIGHT", -12, 10)
    f.status:SetJustifyH("LEFT")
    f.status:SetWordWrap(false)

    f:SetScript("OnShow", ns.Safe("window opened", function()
        wipe(ns.Rewards.known)
        Win:Refresh(true)
        ns.AuctionTab:Update()
    end))
    f:SetScript("OnHide", ns.Safe("window closed", function()
        ns.AuctionTab:OnWindowClosed()
        ns.AuctionTab:Update()
    end))

    -- Things that change what the window shows. Many can come at once (item names loading,
    -- looting), so the refresh waits a moment and runs once.
    for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "BAG_UPDATE_DELAYED", "CURRENCY_DISPLAY_UPDATE",
                         "UPDATE_FACTION", "PLAYER_LEVEL_UP" }) do
        pcall(f.RegisterEvent, f, e)
    end
    local waiting = false
    f:SetScript("OnEvent", function()
        if waiting or not f:IsShown() then return end
        waiting = true
        C_Timer.After(0.3, ns.Safe("window update", function() waiting = false; Win:Refresh() end))
    end)
end

-- "412 Favor   Friendly 1,250 / 6,000"
local function HaveText()
    if not ns.Player:IsHorde() then return "|cffff8040Horde rewards; this character is Alliance|r" end
    local favor = ns.Player:Favor()
    local rep, standing = ns.Player:Reputation()
    local floor, nextAt = ns.Data.STANDINGS[standing], ns.Data.STANDINGS[standing + 1]
    local text = ns.Data.StandingName(standing)
    if nextAt then text = ("%s %s / %s"):format(text, ns.Number(rep - floor), ns.Number(nextAt - floor)) end
    return ("|cffffd100%s Favor|r   %s"):format(favor and ns.Number(favor) or "?", text)
end

-- The bottom line: scan progress, else the page's own note.
function Win:ScanStatus()
    local f = self.frame
    if not (f and f:IsShown()) then return end
    local done, total = ns.Prices:Progress()
    if done then
        f.status:SetText(("|cffffd100Scanning the Auction House: %d of %d...|r"):format(done, total))
    elseif ns.db.pendingScan then
        f.status:SetText(("|cffffd100%d items will be scanned when you open the Auction House.|r"):format(
            #ns.db.pendingScan.ids))
    else
        f.status:SetText(self.pages[ns.db.page].note or "")
    end
end

-- Redraws the open page. toTop = also scroll its list to the top.
function Win:Refresh(toTop)
    local f = self.frame
    if not (f and f:IsShown()) then return end
    if not self.pages[ns.db.page] then ns.db.page = self.order[1] end
    for key, page in pairs(self.pages) do
        page.frame:SetShown(key == ns.db.page)
        self.buttons[key].sel:SetShown(key == ns.db.page)
    end
    f.have:SetText(HaveText())
    self.pages[ns.db.page]:Refresh(toTop)
    self:ScanStatus()
end

-- Opens the window. page = "crates" / "rewards" / "planner" (nil = the last one). host = the
-- Auction House frame to dock to; without it an open window stays where it is.
function Win:Open(page, host)
    if not self.frame then CreateWindow() end
    local f = self.frame
    if page then ns.db.page = page end
    if host then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", host, "TOPRIGHT", 2, 0)
        f:SetHeight(math.max(HEIGHT, host:GetHeight() or 0))
        f.onAH = true
    elseif f.onAH and not f:IsShown() then
        f:ClearAllPoints()
        f:SetPoint("CENTER")
        f:SetHeight(HEIGHT)
        f.onAH = false
    end
    if f:IsShown() then self:Refresh(true) else f:Show() end
end

function Win:Toggle()
    if self.frame and self.frame:IsShown() then self.frame:Hide() else self:Open() end
end
