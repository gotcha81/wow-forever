-- Crafting Info: the settings panel (game menu > Options > AddOns > Crafting Info).
-- Built from plain widgets (no drop-down menus), so it works whatever templates
-- the client has.

local _, ns = ...
local O = {}
ns.Options = O

local widgets = {} -- each has :Load() to show the current value

local function Label(parent, text, x, y, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function Check(parent, text, x, y, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x, y)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    label:SetText(text)
    cb:SetScript("OnClick", ns.Safe("option", function(self) set(self:GetChecked() and true or false) end))
    function cb:Load() self:SetChecked(get()) end
    widgets[#widgets + 1] = cb
    return cb
end

-- A button that steps through a list of choices.
local function Cycle(parent, text, x, y, width, choices, get, set)
    Label(parent, text, x, y - 4)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint("TOPLEFT", x + 210, y)
    local function Index()
        for i, c in ipairs(choices) do if c[1] == get() then return i end end
        return 1
    end
    function b:Load() self:SetText(choices[Index()][2]) end
    b:SetScript("OnClick", ns.Safe("option", function(self)
        set(choices[Index() % #choices + 1][1])
        self:Load()
    end))
    widgets[#widgets + 1] = b
    return b
end

-- A number box (Enter saves, clamped to min..max).
local function Number(parent, text, x, y, min, max, get, set)
    Label(parent, text, x, y - 4)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(60, 20)
    box:SetPoint("TOPLEFT", x + 216, y)
    box:SetAutoFocus(false)
    box:SetJustifyH("CENTER")
    box:SetNumeric(true)
    function box:Load() self:SetText(tostring(get())) end
    box:SetScript("OnEnterPressed", ns.Safe("option", function(self)
        local n = tonumber(self:GetText())
        if n then set(math.max(min, math.min(max, math.floor(n)))) end
        self:ClearFocus()
        self:Load()
    end))
    box:SetScript("OnEditFocusLost", function(self) self:Load() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    widgets[#widgets + 1] = box
    return box
end

local function Button(parent, text, x, y, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(text)
    b:SetScript("OnClick", ns.Safe("option", onClick))
    return b
end

function O:Create()
    local panel = CreateFrame("Frame")
    panel.name = "Crafting Info"
    self.panel = panel
    local db = ns.db

    Label(panel, "Crafting Info", 16, -16, "GameFontNormalLarge")
    Label(panel, "v" .. ns.Version(), 190, -20, "GameFontDisableSmall")
    Label(panel, "Disenchant results, vendor and AH prices, and crafting cost + profit for your recipes.",
        16, -42, "GameFontHighlightSmall")

    local y = -72
    Label(panel, "Tooltip", 16, y, "GameFontNormal")
    y = y - 24
    Cycle(panel, "Show the disenchant lines to", 20, y, 200,
        { { "enchanters", "Enchanters only" }, { "all", "Every character" } },
        function() return db.showFor end, function(v) db.showFor = v end)
    y = y - 30
    Check(panel, "Show the amount (x1-2) after each material", 20, y,
        function() return db.showQty end, function(v) db.showQty = v end)
    y = y - 26
    Check(panel, "Show the disenchant value (on the right of each section)", 20, y,
        function() return db.showTotal end, function(v) db.showTotal = v end)
    y = y - 26
    Check(panel, "Recommend: disenchant, sell to vendor or put on the AH (on every character)", 20, y,
        function() return db.showAdvice end, function(v) db.showAdvice = v end)
    y = y - 26

    y = y - 10
    Label(panel, "AH prices", 16, y, "GameFontNormal")
    y = y - 24
    Check(panel, "Look up AH prices when the AH opens: materials, your items, your recipes (max every 15 min)", 20, y,
        function() return db.autoScan end, function(v) db.autoScan = v end)
    y = y - 22
    local P = ns.Prices
    local function Found(yes, name) return (yes and "|cff40ff40" or "|cff999999") .. name .. (yes and " found|r" or " not found|r") end
    Label(panel, "Used in this order: " .. Found(P:HasAuctionator(), "Auctionator") .. ", own scan ("
        .. (P:CanScan() and "/cri scan at the AH" or "|cffff8040not possible on this client|r") .. "), "
        .. Found(P:HasTSM(), "TSM") .. ".", 24, y - 4, "GameFontHighlightSmall")

    y = y - 30
    Label(panel, "Crafting: open each profession window once per character (again after learning recipes).
"
        .. "Reagents that vendors sell aren't looked up on the AH; visit a vendor to learn their prices.",
        24, y - 4, "GameFontHighlightSmall")

    y = y - 42
    Label(panel, "Learning", 16, y, "GameFontNormal")
    y = y - 24
    Check(panel, "Chat line after each logged disenchant", 20, y,
        function() return db.chatLog end, function(v) db.chatLog = v end)
    y = y - 30
    Number(panel, "Logged disenchants needed (per kind)", 20, y, 1, 1000,
        function() return db.minSamples end, function(v) db.minSamples = v end)
    y = y - 22
    Label(panel, "Until then the tooltip uses the standard table (the Salvager part: \"Not known yet\").",
        24, y - 4, "GameFontHighlightSmall")

    y = y - 32
    Label(panel, "Arcane Salvager", 16, y, "GameFontNormal")
    y = y - 24
    self.salvagerButton = Cycle(panel, "Count disenchants as with Salvager", 20, y, 200,
        { { "auto", "Auto (detect)" }, { "on", "On (by hand)" }, { "off", "Off (by hand)" } },
        function() return db.salvager end, function(v) db.salvager = v end)
    y = y - 22
    Label(panel, "Auto looks for a Salvager buff. If none is found, set it On by hand while you use one\n"
        .. "(/cri salvager or right-click Crafting Info in the addon menu), and Off again after.",
        24, y - 4, "GameFontHighlightSmall")

    y = y - 48
    Button(panel, "Show what's logged", 20, y, 170, function() ns.ShowCopy("Crafting Info stats", ns.Logger:StatsReport()) end)
    Button(panel, "Forget all logged disenchants", 200, y, 220, function() StaticPopup_Show("CRAFTINGINFO_RESET") end)

    StaticPopupDialogs["CRAFTINGINFO_RESET"] = {
        text = "Crafting Info: forget every logged disenchant? This can't be undone.",
        button1 = YES or "Yes", button2 = NO or "No",
        OnAccept = ns.Safe("reset", function()
            ns.Logger:Reset()
            ns.Print("all logged disenchants forgotten.")
        end),
        timeout = 0, whileDead = true, hideOnEscape = true,
    }

    panel:SetScript("OnShow", ns.Safe("options", function() O:Refresh() end))

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "Crafting Info")
        Settings.RegisterAddOnCategory(category)
        self.category = category
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

function O:Refresh()
    if self.panel and self.panel:IsVisible() then
        for _, w in ipairs(widgets) do w:Load() end
    end
end

function O:Open()
    if InCombatLockdown() then
        ns.Print("the settings can't be opened in combat.")
        return
    end
    if not self.panel then
        ns.Print("the settings panel could not be created. Type /cri errors to see why.")
    elseif self.category and Settings and Settings.OpenToCategory then
        local id = self.category.GetID and self.category:GetID() or self.category.ID
        Settings.OpenToCategory(id)
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(self.panel)
        InterfaceOptionsFrame_OpenToCategory(self.panel)
    end
end
