-- Merchant Favor Info: core (namespace, saved settings, error log, events).
-- Everything lives in the private addon namespace `ns`. The only globals are the
-- SavedVariables table, the slash commands, the Addon Compartment functions and a
-- few uniquely named frames.

local ADDON_NAME, ns = ...
ns.ADDON_NAME = ADDON_NAME

local PREFIX = "|cffffd100Merchant Favor Info|r: "

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(msg))
end

function ns.Version()
    return C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?"
end

---------------------------------------------------------------------------------------
-- Error log. Our own code runs through ns.Safe, so an error is logged instead of
-- popping up every frame. The same error only counts up, the chat notice shows at
-- most once per 10 seconds, at most 50 different errors are kept. It is saved in
-- MerchantFavorInfoDB.errorLog. /mfi errors shows it, /mfi errors clear empties it.
---------------------------------------------------------------------------------------

local MAX_ERRORS = 50
local NOTICE_EVERY = 10
local pendingErrors = {}
local lastNotice = -100

local function ErrorLog()
    return ns.db and ns.db.errorLog or pendingErrors
end

local function Handler(err)
    return { message = tostring(err), stack = debugstack and debugstack(2, 12, 0) or "" }
end

local function Record(where, info)
    local log = ErrorLog()
    local now = date and date("%Y-%m-%d %H:%M:%S") or ""
    for _, entry in ipairs(log) do
        if entry.message == info.message then
            entry.count = entry.count + 1
            entry.last = now
            return
        end
    end
    if #log >= MAX_ERRORS then table.remove(log, 1) end
    log[#log + 1] = { message = info.message, stack = info.stack, count = 1, where = where,
                      first = now, last = now, version = ns.Version() }
    local t = GetTime and GetTime() or 0
    if t - lastNotice > NOTICE_EVERY then
        lastNotice = t
        ns.Print(("|cffff8040caught an error (%d different so far). Type /mfi errors to see them.|r"):format(#log))
    end
end

-- Catch-all: every Lua error whose message or stack points into this addon's
-- folder goes into the log too. The handler that was there before (the game's
-- error popup, or BugSack/BugGrabber) still gets every error, unchanged.
do
    local previous = geterrorhandler and geterrorhandler()
    local busy = false
    local PATTERN = "AddOns[\\/]" .. ADDON_NAME .. "[\\/]"
    if seterrorhandler and type(previous) == "function" then
        seterrorhandler(function(msg, ...)
            if not busy then
                busy = true
                pcall(function()
                    local text = tostring(msg)
                    local stack = debugstack and debugstack(2, 20, 0) or ""
                    -- This handler is always on the stack itself; leave its
                    -- own lines out, or other addons' errors look like ours.
                    local own = {}
                    for line in stack:gmatch("[^\n]+") do
                        if not line:find(PATTERN .. "Core%.lua") then own[#own + 1] = line end
                    end
                    if text:find(PATTERN) or table.concat(own, "\n"):find(PATTERN) then
                        Record("lua error", { message = text, stack = stack })
                    end
                end)
                busy = false
            end
            return previous(msg, ...)
        end)
    end
end

function ns.Safe(where, fn)
    return function(...)
        local args, n = { ... }, select("#", ...)
        local ok, info = xpcall(function() return fn(unpack(args, 1, n)) end, Handler)
        if not ok then Record(where, type(info) == "table" and info or { message = tostring(info), stack = "" }) end
    end
end

function ns.ErrorReport()
    local log = ErrorLog()
    if #log == 0 then return "Merchant Favor Info " .. ns.Version() .. ": no errors recorded." end
    local out = { ("Merchant Favor Info %s error log: %d different errors"):format(ns.Version(), #log) }
    for i, e in ipairs(log) do
        out[#out + 1] = ""
        out[#out + 1] = ("--- Error %d: %d %s (in %s, version %s, first %s, last %s) ---"):format(
            i, e.count, e.count == 1 and "time" or "times", e.where or "?", e.version or "?", e.first or "?", e.last or "?")
        out[#out + 1] = e.message
        if e.stack and e.stack ~= "" then out[#out + 1] = e.stack end
    end
    return table.concat(out, "\n")
end

function ns.ClearErrors()
    wipe(ErrorLog())
end

-- A window with selectable text, for copying (Ctrl+A, Ctrl+C).
function ns.ShowCopy(title, text)
    local f = ns.copyFrame
    if not f then
        f = CreateFrame("Frame", "MerchantFavorInfoCopyFrame", UIParent, "BackdropTemplate")
        f:SetSize(560, 380)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
                        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
        f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.title:SetPoint("TOPLEFT", 12, -10)
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 12, -32)
        scroll:SetPoint("BOTTOMRIGHT", -30, 12)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        box:SetFontObject(ChatFontNormal)
        box:SetWidth(510)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(box)
        f.box = box
        tinsert(UISpecialFrames, "MerchantFavorInfoCopyFrame")
        ns.copyFrame = f
    end
    f.title:SetText(title)
    f.box:SetText(text)
    f:Show()
    f.box:SetFocus()
    f.box:HighlightText()
end

---------------------------------------------------------------------------------------
-- Saved settings and learned data (account wide)
---------------------------------------------------------------------------------------

local DEFAULTS = {
    page        = "crates", -- the page the window opens on
    onAH        = false,    -- open the window together with the Auction House
    ownFree     = false,    -- count what you already have as free, see Suggest.lua
    hideKnown   = false,    -- rewards page: hide recipes this character knows
    crateType   = "all",    -- crates page: chosen type
    rewardGroup = "all",    -- rewards page: chosen group
    ticked      = {},       -- [crate item ID] = true: crates ticked for scanning
    ahPrices    = {},       -- own AH scan, see Prices.lua
    vendorItems = {},       -- rewards learned at the vendors, see Rewards.lua
    errorLog    = {},
    -- pendingScan          -- a scan waiting for the Auction House, see Prices.lua
}

---------------------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", ns.Safe("events", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        self:UnregisterEvent("ADDON_LOADED")
        MerchantFavorInfoDB = MerchantFavorInfoDB or {}
        for k, v in pairs(DEFAULTS) do
            if MerchantFavorInfoDB[k] == nil or type(MerchantFavorInfoDB[k]) ~= type(v) then
                MerchantFavorInfoDB[k] = v
            end
        end
        ns.db = MerchantFavorInfoDB
        -- errors caught before the saved log was there
        for _, e in ipairs(pendingErrors) do table.insert(ns.db.errorLog, e) end
        wipe(pendingErrors)
    elseif event == "PLAYER_LOGIN" then
        -- Separate steps: if one fails (logged), the others still run.
        ns.Safe("AH prices", function() ns.Prices:Start() end)()
        ns.Safe("vendors", function() ns.Rewards:Start() end)()
        ns.Safe("AH tab", function() ns.AuctionTab:Start() end)()
    end
end))

---------------------------------------------------------------------------------------
-- Addon Compartment (the game's addon menu by the minimap). Named in the TOC.
---------------------------------------------------------------------------------------

local CompartmentClick = ns.Safe("addon menu click", function() ns.Window:Toggle() end)

local CompartmentEnter = ns.Safe("addon menu tooltip", function(_, button)
    GameTooltip:SetOwner(button or UIParent, "ANCHOR_LEFT")
    GameTooltip:SetText("Merchant Favor Info", 1, 0.82, 0)
    GameTooltip:AddLine("Click: open or close the window", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)

function MerchantFavorInfo_OnAddonCompartmentClick(...) CompartmentClick(...) end
function MerchantFavorInfo_OnAddonCompartmentEnter(...) CompartmentEnter(...) end
function MerchantFavorInfo_OnAddonCompartmentLeave() GameTooltip:Hide() end
