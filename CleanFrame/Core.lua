-- CleanFrame: core (namespace, saved settings, error log, events).
-- Everything lives in the private addon namespace `ns`. The only globals are the
-- SavedVariables table, the slash commands, the Addon Compartment functions and a
-- few uniquely named frames.

local ADDON_NAME, ns = ...
ns.ADDON_NAME = ADDON_NAME

local PREFIX = "|cffffd100CleanFrame|r: "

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
-- CleanFrameDB.errorLog. /cfr errors shows it, /cfr errors clear empties it.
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
        ns.Print(("|cffff8040caught an error (%d different so far). Type /cfr errors to see them.|r"):format(#log))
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
    if #log == 0 then return "CleanFrame " .. ns.Version() .. ": no errors recorded." end
    local out = { ("CleanFrame %s error log: %d different errors"):format(ns.Version(), #log) }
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
        f = CreateFrame("Frame", "CleanFrameCopyFrame", UIParent, "BackdropTemplate")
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
        tinsert(UISpecialFrames, "CleanFrameCopyFrame")
        ns.copyFrame = f
    end
    f.title:SetText(title)
    f.box:SetText(text)
    f:Show()
    f.box:SetFocus()
    f.box:HighlightText()
end

---------------------------------------------------------------------------------------
-- Settings (account wide)
---------------------------------------------------------------------------------------

-- debuffs: buffs and debuffs on by default; spikes: spiky border on elites on by default.
local function FrameDefaults(point, x, y, scale, debuffs, spikes)
    return {
        shown = true,
        scale = scale,
        -- Text on each side of a bar: "none", "current" (1234), "value" (1234 / 2000),
        -- "percent" or "both".
        healthLeft   = "percent",
        healthRight  = "value",
        powerLeft    = "percent",
        powerRight   = "value",
        healthColor  = "green",   -- "green" or "class" (class colour for players)
        barStyle     = "solid",   -- solid / gradient / glossy / striped / classic
        -- Incoming heals on the health bar and the cost of your own cast on the power
        -- bar, both drawn see-through (0 = solid, 100 = invisible).
        healPrediction   = true,
        healTransparency = 50,
        powerCost        = true,
        costTransparency = 50,
        width        = 200,
        nameHeight   = 12,
        healthHeight = 22,
        powerHeight  = 10,
        borderSize   = 2,
        point = { point, "TOPLEFT", x, y },
        -- Buffs and debuffs: two separate boxes of icons outside the frame (on by default
        -- for target and target of target). position: under / above / left / right.
        -- Debuffs on a friendly unit: "dispellable" (only what you can dispel) or "all";
        -- on an enemy unit: "all" or "mine" (only the ones you cast). Buffs: all of them.
        debuffs = { shown = debuffs, max = 16, size = 20, perRow = 8, position = "under",
                    friendly = "dispellable", enemy = "all" },
        buffs   = { shown = debuffs, max = 16, size = 20, perRow = 8, position = "under" },
        pvpIcon = true,                      -- faction crest before the level while PvP flagged (not on the pet frame)
        -- Raid target icon (skull, cross, ...) on the health bar, right after the left text;
        -- raidIconOffset = pixels between the end of that text and the icon (negative = closer);
        -- raidIconSize = the icon's width and height in pixels.
        raidIcon       = true,
        raidIconOffset = 4,
        raidIconSize   = 16,
        -- An outline around the icon in its own colour, so it shows on any bar colour;
        -- raidIconOutlineSize = how many pixels it reaches past the icon on each side.
        raidIconOutline      = true,
        raidIconOutlineColor = { r = 1, g = 1, b = 1 },
        raidIconOutlineSize  = 2,
        -- Spiky border while the unit is elite (rare elite too): small triangles all around
        -- the frame in the border colour; on a boss they are 1.6 times as big. On by default
        -- for the target frame only. eliteSpikeSize = how far a spike sticks out, in pixels.
        eliteSpikes    = spikes and true or false,
        eliteSpikeSize = 4,
        border = "auto",                     -- "auto" (level colour; class colour on your own frame) or "custom"
        color = { r = 0.6, g = 0.6, b = 0.6 }, -- the custom border colour
    }
end

ns.defaults = {
    locked       = true,
    hideBlizzard = true,      -- hide the game's own frames (needs /reload)
    minimap      = { shown = true, angle = 200 },
    optionsWindow = { point = { "CENTER", "CENTER", 0, 0 } }, -- where the settings window was left (not exported)
    -- In combat / resting on your own frame: an icon on the name bar and the border colour.
    status = {
        icons       = true,
        border      = true,
        combatColor = { r = 1, g = 0.1, b = 0.1 },
        restColor   = { r = 1, g = 0.82, b = 0 },
    },
    -- Combo points: circles on the edge of the TARGET frame only (Target tab; not part of
    -- Global). See "Combo points" in Frames.lua for how they are placed and filled.
    comboPoints = {
        -- On / off per class (the settings are account wide, a rogue and a mage share
        -- them). On by default for the classes that have combo points.
        byClass = { WARRIOR = false, PALADIN = false, HUNTER = false, ROGUE = true, PRIEST = false,
                    SHAMAN = false, MAGE = false, WARLOCK = false, DRUID = true, DEATHKNIGHT = false,
                    MONK = false, DEMONHUNTER = false, EVOKER = false },
        -- Which edge of the frame, and which way the row runs from where it starts:
        -- bottom-ltr (default), bottom-rtl, top-ltr, top-rtl, left-ttb, left-btt, right-ttb, right-btt.
        layout        = "bottom-ltr",
        pointSize     = 14,  -- circle width and height in pixels (white edge included)
        spacing       = 3,   -- pixels between two circles
        edgeThickness = 2,   -- the white edge, in pixels (0 = no edge)
        offsetX       = 0,   -- moves the whole row; 0 / 0 = circle centres on the middle of the border line
        offsetY       = 0,
        fillColor  = { r = 0.9, g = 0.05, b = 0.05 }, -- a combo point you have
        emptyColor = { r = 0.15, g = 0.15, b = 0.15 }, -- a slot you don't have yet
        edgeColor  = { r = 1, g = 1, b = 1 },
    },
    frames = {     -- every frame has all its own settings (one settings tab each)
        player       = FrameDefaults("TOPLEFT", 20, -20, 1, false),
        target       = FrameDefaults("TOPLEFT", 260, -20, 1, true, true),
        targettarget = FrameDefaults("TOPLEFT", 480, -40, 0.75, true),
        focus        = FrameDefaults("TOPLEFT", 260, -110, 0.9, false),
        pet          = FrameDefaults("TOPLEFT", 20, -90, 0.8, false), -- also a mind-controlled unit
    },
    errorLog = {},
}

-- The Global tab's values (see Global.lua): the same settings as a frame, without a
-- position. A frame with the same value as Global follows it; a different value overrides it.
do
    local g = FrameDefaults("CENTER", 0, 0, 1, false)
    g.point = nil
    ns.defaults.global = g
end

local function ApplyDefaults(db, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(db[k]) ~= "table" then
                db[k] = {}
                if k ~= "errorLog" then ApplyDefaults(db[k], v) end
            elseif k ~= "errorLog" then
                ApplyDefaults(db[k], v)
            end
        elseif db[k] == nil then
            db[k] = v
        end
    end
end

-- Copy of the default values for one key (used by "reset positions").
function ns.DefaultsFor(unit)
    local d = ns.defaults.frames[unit]
    return { d.point[1], d.point[2], d.point[3], d.point[4] }
end

---------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")

local function OnEvent(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        CleanFrameDB = CleanFrameDB or {}
        -- Settings that used to be shared by all frames (sizes up to 0.2.4, texts and
        -- health colour up to 0.5.0): give each frame those values once.
        local old = CleanFrameDB
        local SHARED = { "width", "nameHeight", "healthHeight", "powerHeight", "borderSize",
                         "healthLeft", "healthRight", "powerLeft", "powerRight", "healthColor" }
        if type(old.frames) == "table" then
            if not old.perFrameDebuffs then
                -- 0.5.0 saved debuffs as on for every frame, but showed them only on
                -- target and target of target: keep it that way.
                for unit, s in pairs(old.frames) do
                    if type(s) == "table" and type(s.debuffs) == "table"
                        and unit ~= "target" and unit ~= "targettarget" then
                        s.debuffs.shown = false
                    end
                end
            end
            for _, key in ipairs(SHARED) do
                if old[key] ~= nil then
                    for _, s in pairs(old.frames) do
                        if type(s) == "table" and s[key] == nil then s[key] = old[key] end
                    end
                end
            end
        end
        for _, key in ipairs(SHARED) do old[key] = nil end
        old.perFrameDebuffs = true
        local hadGlobal = type(old.global) == "table" -- Global came in 0.17.0
        ApplyDefaults(CleanFrameDB, ns.defaults)
        ns.db = CleanFrameDB
        -- first start with Global: settings all frames share become the Global values
        if not hadGlobal then ns.Global:SeedFromFrames() end
        ns.db.healthText, ns.db.powerText = nil, nil -- 0.1.0 settings, replaced by left/right
        for _, e in ipairs(pendingErrors) do table.insert(ns.db.errorLog, e) end
        wipe(pendingErrors)
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_LOGIN" then
        ns.db.locked = true -- always start locked
        -- Separate steps: if one fails (logged), the others still run.
        ns.Safe("create settings", function() ns.Options:Create() end)()
        ns.Safe("create minimap button", function() ns.MinimapButton:Create() end)()
        ns.Safe("create frames", function() ns.Frames:Create() end)()
    end
end

events:SetScript("OnEvent", ns.Safe("events", OnEvent))

---------------------------------------------------------------------------------------
-- Addon Compartment (the game's addon menu by the minimap). Named in the TOC.
---------------------------------------------------------------------------------------

local CompartmentClick = ns.Safe("addon menu click", function() ns.Options:Open() end)

local CompartmentEnter = ns.Safe("addon menu tooltip", function(_, button)
    local owner = button or (type(_) == "table" and _) or UIParent
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("CleanFrame", 1, 0.82, 0)
    GameTooltip:AddLine("Click: open the settings", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)

function CleanFrame_OnAddonCompartmentClick(...) CompartmentClick(...) end
function CleanFrame_OnAddonCompartmentEnter(...) CompartmentEnter(...) end
function CleanFrame_OnAddonCompartmentLeave() GameTooltip:Hide() end
