-- PopOutButtons: icon browser for a pop-out's main button (like the macro window's).
--
-- A grid of icons with page buttons and mouse-wheel paging. Clicking an icon calls the
-- callback given to IconPicker:Open with the icon (a file ID or a texture path).
-- The icon list is the same one the game's macro window uses: the game's icon data
-- provider when it exists, else the older GetMacroIcons / GetMacroItemIcons lists.
-- It is loaded the first time the browser opens (it is long: tens of thousands).

local _, ns = ...
local P = {}
ns.IconPicker = P

local COLS, ROWS, SIZE, GAP = 10, 8, 36, 4

local icons -- the full list, loaded on first open

local function LoadIcons()
    if icons then return icons end
    icons = {}
    if IconDataProviderMixin and CreateAndInitFromMixin then
        local ok, provider = pcall(CreateAndInitFromMixin, IconDataProviderMixin,
            IconDataProviderExtraType and IconDataProviderExtraType.None)
        if ok and provider and provider.GetNumIcons then
            for i = 1, provider:GetNumIcons() do
                local icon = provider:GetIconByIndex(i)
                if icon then icons[#icons + 1] = icon end
            end
            if provider.Release then pcall(provider.Release, provider) end
        end
    end
    if #icons == 0 then
        if GetLooseMacroIcons then GetLooseMacroIcons(icons) end
        if GetMacroIcons then GetMacroIcons(icons) end
        if GetMacroItemIcons then GetMacroItemIcons(icons) end
    end
    if #icons == 0 then icons[1] = ns.Entries.QUESTION_ICON end
    return icons
end

local frame
local page = 1

local function PageCount()
    return math.max(1, math.ceil(#LoadIcons() / (COLS * ROWS)))
end

-- Show the icons of the current page in the grid.
local function Render()
    local list = LoadIcons()
    local pages = PageCount()
    if page > pages then page = pages end
    if page < 1 then page = 1 end
    local first = (page - 1) * COLS * ROWS
    for i, cell in ipairs(frame.cells) do
        local icon = list[first + i]
        cell.icon = icon
        if icon then
            cell.tex:SetTexture(icon)
            cell:Show()
        else
            cell:Hide()
        end
    end
    frame.pageText:SetText(("Page %d / %d"):format(page, pages))
end

local function Create()
    frame = CreateFrame("Frame", "PopOutButtonsIconPicker", UIParent, "BackdropTemplate")
    frame:SetSize(COLS * (SIZE + GAP) + 24, ROWS * (SIZE + GAP) + 76)
    frame:SetFrameStrata("DIALOG")
    frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
                        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    frame:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
    frame:SetBackdropBorderColor(0.7, 0.6, 0.3, 1)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        page = page - delta
        Render()
    end)
    tinsert(UISpecialFrames, "PopOutButtonsIconPicker")

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("Choose an icon")
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)

    frame.cells = {}
    for r = 1, ROWS do
        for c = 1, COLS do
            local cell = CreateFrame("Button", nil, frame)
            cell:SetSize(SIZE, SIZE)
            cell:SetPoint("TOPLEFT", 12 + (c - 1) * (SIZE + GAP), -32 - (r - 1) * (SIZE + GAP))
            cell.tex = cell:CreateTexture(nil, "ARTWORK")
            cell.tex:SetAllPoints()
            local hl = cell:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.3)
            cell:SetScript("OnClick", function(self)
                if self.icon and frame.callback then frame.callback(self.icon) end
                frame:Hide()
            end)
            cell:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText("Icon " .. tostring(self.icon), 1, 1, 1)
                GameTooltip:Show()
            end)
            cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
            frame.cells[#frame.cells + 1] = cell
        end
    end

    local prev = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    prev:SetSize(80, 22)
    prev:SetPoint("BOTTOMLEFT", 12, 12)
    prev:SetText("< Prev")
    prev:SetScript("OnClick", function() page = page - 1; Render() end)
    local nextB = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    nextB:SetSize(80, 22)
    nextB:SetPoint("BOTTOMRIGHT", -12, 12)
    nextB:SetText("Next >")
    nextB:SetScript("OnClick", function() page = page + 1; Render() end)
    frame.pageText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.pageText:SetPoint("BOTTOM", 0, 17)
end

-- Open the browser next to `anchor`; callback(icon) runs when an icon is clicked.
function P:Open(anchor, callback)
    if not frame then Create() end
    frame.callback = callback
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
    Render()
    frame:Show()
end

function P:Hide()
    if frame then frame:Hide() end
end
