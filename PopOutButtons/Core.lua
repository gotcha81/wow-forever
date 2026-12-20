-- PopOutButtons: core (namespace, saved settings, error log, combat queue, events).
--
-- What the addon does: any slot on the game's own action bars can be turned into a
-- "pop-out" button. Clicking it (or pressing the slot's keybind) opens a row of
-- buttons, each one a spell, item, toy, mount or macro, like the game's own mage
-- teleport flyout but with any content you choose.
--
-- Everything lives in the private addon namespace `ns`. The only globals are the
-- SavedVariables tables, the slash command, the Addon Compartment functions and the
-- uniquely named frames (secure buttons need a global name for click keybinds).
--
-- Files:
--   Core.lua       this file
--   Slots.lua      the game's action bar slots: button frames, names, keybinds
--   Entries.lua    what can go into a pop-out (spell/item/toy/mount/macro/set):
--                  icon, name, tooltip, secure attributes, ready-made sets, pick lists
--   Buttons.lua    the secure pop-out buttons drawn on top of the slots
--   SlotMenu.lua   Shift+Alt right-click menu on any slot (make / edit / remove)
--   IconPicker.lua the icon browser (like the macro window's)
--   Editor.lua     the settings window: list of pop-outs and the pop-out editor
--   Commands.lua   /pob and /popout

local ADDON_NAME, ns = ...
ns.ADDON_NAME = ADDON_NAME

local PREFIX = "|cffffd100PopOut Buttons|r: "

-- Print one line to the chat window, with the addon name in front.
function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(msg))
end

-- The addon version from the TOC ("?" if the game can't tell).
function ns.Version()
    return C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?"
end

---------------------------------------------------------------------------------------
-- Error log (same pattern as the other addons in this repo). Our own code runs through
-- ns.Safe, so an error is logged instead of popping up every frame. The same error only
-- counts up, the chat notice shows at most once per 10 seconds, at most 50 different
-- errors are kept. Saved in PopOutButtonsDB.errorLog. /pob errors shows it.
---------------------------------------------------------------------------------------

local MAX_ERRORS = 50
local NOTICE_EVERY = 10
local pendingErrors = {}   -- errors caught before the saved variables are loaded
local lastNotice = -100

local function ErrorLog()
    return ns.db and ns.db.errorLog or pendingErrors
end

local function Handler(err)
    return { message = tostring(err), stack = debugstack and debugstack(2, 12, 0) or "" }
end

-- Add one error to the log (or count it up if the same message is already there).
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
        ns.Print(("|cffff8040caught an error (%d different so far). Type /pob errors to see them.|r"):format(#log))
    end
end

-- Catch-all: every Lua error whose message or stack points into this addon's folder
-- goes into the log too. The handler that was there before (the game's error popup,
-- or BugSack/BugGrabber) still gets every error, unchanged.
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
                    -- This handler is always on the stack itself; leave its own lines
                    -- out, or other addons' errors would look like ours.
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

-- Wrap a function so an error inside it is logged instead of thrown.
-- where: a short text saying what the function does (shown in the log).
function ns.Safe(where, fn)
    return function(...)
        local args, n = { ... }, select("#", ...)
        local ok, info = xpcall(function() return fn(unpack(args, 1, n)) end, Handler)
        if not ok then Record(where, type(info) == "table" and info or { message = tostring(info), stack = "" }) end
    end
end

-- The whole error log as one block of text (for the copy window).
function ns.ErrorReport()
    local log = ErrorLog()
    if #log == 0 then return "PopOut Buttons " .. ns.Version() .. ": no errors recorded." end
    local out = { ("PopOut Buttons %s error log: %d different errors"):format(ns.Version(), #log) }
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
        f = CreateFrame("Frame", "PopOutButtonsCopyFrame", UIParent, "BackdropTemplate")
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
        tinsert(UISpecialFrames, "PopOutButtonsCopyFrame")
        ns.copyFrame = f
    end
    f.title:SetText(title)
    f.box:SetText(text)
    f:Show()
    f.box:SetFocus()
    f.box:HighlightText()
end

---------------------------------------------------------------------------------------
-- Settings.
--   PopOutButtonsDB (account wide): the error log and where the settings window was left.
--   PopOutButtonsCharDB (per character): the pop-outs themselves, because action bars
--   and known spells differ per character.
--
-- One pop-out, stored under the slot's button frame name (e.g. "MultiBarBottomLeftButton5"):
--   { title = "Teleports",           -- shown in the tooltip and the settings window
--     icon  = 135759 or "path" or nil, -- the main button's icon; nil = first entry's icon
--     direction = "UP",              -- UP / DOWN / LEFT / RIGHT: which way the row opens
--     entries = { {kind="spell", id=3567}, {kind="set", id="builtin:mage-teleports"}, ... } }
-- See Entries.lua for every entry kind.
---------------------------------------------------------------------------------------

ns.defaults = {
    editorWindow = { point = { "CENTER", "CENTER", 0, 0 } },
    errorLog = {},
}
ns.charDefaults = {
    popouts = {},
}

-- Fill in missing keys from a defaults table (never overwrites saved values).
local function ApplyDefaults(db, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(db[k]) ~= "table" then db[k] = {} end
            if k ~= "errorLog" and k ~= "popouts" then ApplyDefaults(db[k], v) end
        elseif db[k] == nil then
            db[k] = v
        end
    end
end

---------------------------------------------------------------------------------------
-- Combat queue. Secure buttons (and keybind overrides) can only be created, moved or
-- changed out of combat. ns.OutOfCombat runs fn now, or, during combat, once combat
-- ends. The same key queued twice runs only once (the latest fn wins).
-- Returns true if it ran now, false if it was queued.
---------------------------------------------------------------------------------------

local queued, queueOrder = {}, {}

function ns.OutOfCombat(key, fn)
    if InCombatLockdown() then
        if not queued[key] then queueOrder[#queueOrder + 1] = key end
        queued[key] = fn
        return false
    end
    fn()
    return true
end

local function RunQueue()
    local order = queueOrder
    queueOrder = {}
    for _, key in ipairs(order) do
        local fn = queued[key]
        queued[key] = nil
        if fn then ns.Safe("after combat: " .. tostring(key), fn)() end
    end
end

---------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")

local function OnEvent(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        PopOutButtonsDB = PopOutButtonsDB or {}
        PopOutButtonsCharDB = PopOutButtonsCharDB or {}
        ApplyDefaults(PopOutButtonsDB, ns.defaults)
        ApplyDefaults(PopOutButtonsCharDB, ns.charDefaults)
        ns.db = PopOutButtonsDB
        ns.char = PopOutButtonsCharDB
        for _, e in ipairs(pendingErrors) do table.insert(ns.db.errorLog, e) end
        wipe(pendingErrors)
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_LOGIN" then
        -- Separate steps: if one fails (logged), the others still run.
        ns.Safe("create pop-out buttons", function() ns.Buttons:Init() end)()
        ns.Safe("create slot menu", function() ns.SlotMenu:Init() end)()
    elseif event == "PLAYER_REGEN_ENABLED" then
        RunQueue()
    end
end

events:SetScript("OnEvent", ns.Safe("events", OnEvent))

---------------------------------------------------------------------------------------
-- Addon Compartment (the game's addon menu by the minimap). Named in the TOC.
---------------------------------------------------------------------------------------

local CompartmentClick = ns.Safe("addon menu click", function() ns.Editor:Toggle() end)

local CompartmentEnter = ns.Safe("addon menu tooltip", function(_, button)
    local owner = button or (type(_) == "table" and _) or UIParent
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("PopOut Buttons", 1, 0.82, 0)
    GameTooltip:AddLine("Click: open the settings", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Shift+Alt right-click an action bar slot to make a pop-out", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)

function PopOutButtons_OnAddonCompartmentClick(...) CompartmentClick(...) end
function PopOutButtons_OnAddonCompartmentEnter(...) CompartmentEnter(...) end
function PopOutButtons_OnAddonCompartmentLeave() GameTooltip:Hide() end
