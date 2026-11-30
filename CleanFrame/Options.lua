-- CleanFrame: the settings window, CleanFrame's own (Dungeon Journal look), opened with
-- /cfr, the minimap button, the game's addon menu, or the button on CleanFrame's page in
-- the game's AddOns settings. Built from plain widgets (no drop-down menus), so it works
-- whatever templates the client has.

local _, ns = ...
local O = {}
ns.Options = O

local TEXT_CHOICES = {
    { "none", "None" }, { "current", "Remaining (1234)" }, { "value", "Value (1234 / 2000)" },
    { "percent", "Percent (62%)" }, { "both", "Both (1234 / 2000  (62%))" },
}
local HEALTH_COLORS = { { "green", "Green" }, { "class", "Class colour for players" } }
local BAR_STYLES = {
    { "solid", "Solid" }, { "gradient", "Gradient" }, { "glossy", "Glossy" },
    { "striped", "Striped" }, { "classic", "Classic (the game's look)" },
}
local AURA_SIDES = {
    { "under", "Under the frame" }, { "above", "Above the frame" },
    { "left", "Left of the frame" }, { "right", "Right of the frame" },
}
local FRIENDLY_DEBUFFS = { { "dispellable", "Dispellable only" }, { "all", "All" } }
local ENEMY_DEBUFFS = { { "all", "All" }, { "mine", "Only mine" } }
local BORDER_MODES = {
    { "auto", "Level colour" }, -- on the player frame: class colour
    { "custom", "Custom colour" },
}

local widgets = {} -- each has :Load() to show the current value

local function Changed()
    ns.Frames:Refresh()
end

---------------------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------------------

local function Label(parent, text, x, y, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y)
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
    cb:SetScript("OnClick", ns.Safe("option", function(self)
        if set(self:GetChecked() and true or false) == false then self:SetChecked(get()) end
    end))
    function cb:Load() self:SetChecked(get()) end
    widgets[#widgets + 1] = cb
    return cb
end

-- A button that steps through a list of choices.
local function Cycle(parent, text, x, y, width, choices, get, set)
    Label(parent, text, x, y - 4)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint("TOPLEFT", x + 130, y)
    local function Index()
        for i, c in ipairs(choices) do if c[1] == get() then return i end end
        return 1
    end
    function b:Load() self:SetText(choices[Index()][2]) end
    b:SetScript("OnClick", ns.Safe("option", function(self)
        set(choices[Index() % #choices + 1][1])
        self:Load()
        Changed()
    end))
    widgets[#widgets + 1] = b
    return b
end

-- withBox: a box next to the slider where the exact number can be typed (Enter).
local function Slider(parent, text, x, y, min, max, step, get, set, withBox)
    local label = Label(parent, text, x, y - 4)
    -- Drawn with plain colours, so it shows whatever artwork the client has.
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(180, 16)
    s:SetPoint("TOPLEFT", x + 130, y - 2)
    s:EnableMouse(true)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    track:SetHeight(6)
    track:SetColorTexture(0.25, 0.25, 0.25, 1)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 16)
    thumb:SetColorTexture(1, 0.82, 0, 1)
    s:SetThumbTexture(thumb)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)
    local value = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    value:SetPoint("LEFT", s, "RIGHT", 8, 0)
    local loading = true -- nothing is saved until the slider shows the real value
    local box
    if withBox then
        value:Hide()
        box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
        box:SetSize(60, 20)
        box:SetPoint("LEFT", s, "RIGHT", 14, 0)
        box:SetAutoFocus(false)
        box:SetJustifyH("CENTER")
        local function Commit(self)
            local n = tonumber(self:GetText())
            self:ClearFocus()
            if not n then s:Load(); return end
            n = math.max(min, math.min(max, math.floor(n / step + 0.5) * step))
            s:SetValue(n) -- the slider saves it and redraws
            self:SetText(tostring(n))
        end
        box:SetScript("OnEnterPressed", ns.Safe("option", Commit))
        box:SetScript("OnEditFocusLost", function(self) s:Load() end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    end
    local function Show(v)
        local text = step < 1 and ("%.2f"):format(v) or tostring(v)
        value:SetText(text)
        if box and not box:HasFocus() then box:SetText(text) end
    end
    s:SetScript("OnValueChanged", ns.Safe("option", function(self, v)
        v = math.floor(v / step + 0.5) * step
        Show(v)
        if loading or v == get() then return end
        set(v)
        Changed()
    end))
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(math.max(min, math.min(max, self:GetValue() + delta * step)))
    end)
    function s:Load()
        loading = true
        self:SetValue(get())
        Show(get())
        loading = false
    end
    s.label = label
    widgets[#widgets + 1] = s
    return s
end

local function PickColor(c, onChange)
    local before = { r = c.r, g = c.g, b = c.b }
    local function Apply()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        c.r, c.g, c.b = r, g, b
        onChange()
    end
    local function Cancel()
        c.r, c.g, c.b = before.r, before.g, before.b
        onChange()
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({ r = c.r, g = c.g, b = c.b, hasOpacity = false,
                                                  swatchFunc = Apply, cancelFunc = Cancel })
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.func = Apply
        ColorPickerFrame.cancelFunc = Cancel
        ColorPickerFrame:SetColorRGB(c.r, c.g, c.b)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
end

-- A colour button. title / tip: its tooltip (default: the custom border colour's).
local function Swatch(parent, x, y, getColor, title, tip)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(22, 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    b:SetBackdropBorderColor(0.8, 0.8, 0.8, 1)
    function b:Load()
        local c = getColor()
        self:SetBackdropColor(c.r, c.g, c.b, 1)
    end
    b:SetScript("OnClick", ns.Safe("colour", function(self)
        PickColor(getColor(), function() self:Load(); Changed() end)
    end))
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title or "Custom border colour")
        GameTooltip:AddLine(tip or "Used when the border is set to Custom colour.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    widgets[#widgets + 1] = b
    return b
end

---------------------------------------------------------------------------------------
-- The settings window: CleanFrame's own window (like Plater's or Gargul's), not a page
-- in the game's AddOns settings. Dungeon Journal look: dark brown with a gold border
-- and gold headings. A list of tabs on the left (General, then one per frame), the
-- chosen tab's settings on the right in a scroll area. Movable (drag it; the place is
-- remembered), Esc or the X closes it. The game's AddOns settings keep a small page
-- with a button that opens this window.
---------------------------------------------------------------------------------------

local WIN_W, WIN_H = 840, 620
local NAV_W = 160     -- the tab list on the left
local PAGE_W = 620    -- the settings pages on the right

-- Colours of the Dungeon Journal look (the same ones QuestJournal uses).
local DJ = {
    bg     = { 0.10, 0.07, 0.04, 0.96 }, -- window background: dark brown
    page   = { 0.16, 0.12, 0.07, 0.90 }, -- behind the settings: warm parchment brown
    nav    = { 0.07, 0.05, 0.03, 0.90 }, -- behind the tab list: darker
    border = { 0.85, 0.68, 0.30, 1 },    -- gold edges
    line   = { 0.85, 0.68, 0.30, 0.45 }, -- thin gold separator lines
}

-- A plain frame filled with one of the DJ colours, with a gold edge.
local function Panel(parent, color)
    local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
                    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
                    insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    p:SetBackdropColor(color[1], color[2], color[3], color[4])
    p:SetBackdropBorderColor(DJ.border[1], DJ.border[2], DJ.border[3], DJ.border[4])
    return p
end

-- A thin gold line across `parent` at height y (for separating parts).
local function GoldLine(parent, y, inset)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(DJ.line[1], DJ.line[2], DJ.line[3], DJ.line[4])
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", inset, y)
    line:SetPoint("TOPRIGHT", -inset, y)
    return line
end

-- One tab in the left list: a flat button with gold text; the chosen one is lit and white.
local function NavButton(parent, text, y, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(NAV_W - 12, 26)
    b:SetPoint("TOPLEFT", 6, y)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(DJ.border[1], DJ.border[2], DJ.border[3], 0.25)
    b.bg:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("LEFT", 10, 0)
    b.text:SetText(text)
    b:SetScript("OnClick", onClick)
    function b:SetChosen(on)
        self.bg:SetShown(on)
        self.text:SetFontObject(on and "GameFontHighlight" or "GameFontNormal")
    end
    return b
end

-- The window itself: frame, title bar, close button, tab list and page area.
-- Returns the window, the tab list frame and the scroll area for the pages.
local function CreateWindow()
    local f = CreateFrame("Frame", "CleanFrameOptionsWindow", UIParent, "BackdropTemplate")
    f:SetSize(WIN_W, WIN_H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
                    insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    f:SetBackdropColor(DJ.bg[1], DJ.bg[2], DJ.bg[3], DJ.bg[4])
    f:SetBackdropBorderColor(DJ.border[1], DJ.border[2], DJ.border[3], DJ.border[4])
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, relPoint, x, y = frame:GetPoint()
        ns.db.optionsWindow.point = { point, relPoint, x, y }
    end)
    local p = ns.db.optionsWindow.point
    f:SetPoint(p[1] or "CENTER", UIParent, p[2] or "CENTER", p[3] or 0, p[4] or 0)
    f:Hide()
    tinsert(UISpecialFrames, "CleanFrameOptionsWindow") -- Esc closes it

    -- title bar: the addon's icon, name and version, the close button
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("TOPLEFT", 14, -10)
    icon:SetTexture("Interface\\Icons\\Ability_Hunter_MarkedForDeath")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetText("CleanFrame")
    local version = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
    version:SetText("v" .. ns.Version())
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    GoldLine(f, -46, 10)

    -- left: the tab list; right: the page area with its scroll bar
    local nav = Panel(f, DJ.nav)
    nav:SetPoint("TOPLEFT", 10, -54)
    nav:SetPoint("BOTTOMLEFT", 10, 10)
    nav:SetWidth(NAV_W)
    local pageBg = Panel(f, DJ.page)
    pageBg:SetPoint("TOPLEFT", nav, "TOPRIGHT", 6, 0)
    pageBg:SetPoint("BOTTOMRIGHT", -10, 10)
    local scroll = CreateFrame("ScrollFrame", nil, pageBg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    return f, nav, scroll
end

-- The small page in the game's own AddOns settings: a button that opens the window.
local function CreateGamePage()
    local page = CreateFrame("Frame")
    page.name = "CleanFrame"
    Label(page, "CleanFrame", 12, -12, "GameFontNormalLarge")
    Label(page, "CleanFrame has its own settings window.", 12, -44)
    local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    b:SetSize(220, 26)
    b:SetPoint("TOPLEFT", 12, -70)
    b:SetText("Open CleanFrame settings")
    b:SetScript("OnClick", ns.Safe("open settings", function()
        -- close the game's settings first, so the two windows don't overlap
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        O:Open()
    end))
    Label(page, "Also: /cfr, the minimap button, or the game's addon menu.", 12, -106, "GameFontDisableSmall")
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(page, "CleanFrame")
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(page)
    end
end

function O:Create()
    local panel, nav, scroll = CreateWindow()
    self.panel = panel
    local db = ns.db

    -- Each tab is a page inside the scroll area; only the chosen one is shown.
    local holder = CreateFrame("Frame", nil, scroll)
    holder:SetSize(PAGE_W, 600)
    scroll:SetScrollChild(holder)

    local pages, tabs = {}, {}
    local function NewPage()
        local p = CreateFrame("Frame", nil, holder)
        p:SetPoint("TOPLEFT")
        p:SetSize(PAGE_W, 600)
        p:Hide()
        pages[#pages + 1] = p
        return p
    end
    local function Select(n)
        for i, p in ipairs(pages) do
            p:SetShown(i == n)
            if i == n then holder:SetHeight(p:GetHeight()) end
        end
        for i, t in ipairs(tabs) do t:SetChosen(i == n) end
        scroll:SetVerticalScroll(0)
        O.selected = n
    end

    -- The tab list: "General", a gold line, a "Frames" heading, then one tab per frame.
    local TAB_NAMES = { "General" }
    for _, unit in ipairs(ns.Frames.UNITS) do
        TAB_NAMES[#TAB_NAMES + 1] = unit == "targettarget" and "Target of target" or ns.Frames.LABELS[unit]
    end
    local ty = -10
    for i, name in ipairs(TAB_NAMES) do
        if i == 2 then
            ty = ty - 6
            GoldLine(nav, ty, 10)
            ty = ty - 8
            local heading = nav:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            heading:SetPoint("TOPLEFT", 14, ty)
            heading:SetText("FRAMES")
            ty = ty - 16
        end
        tabs[i] = NavButton(nav, name, ty, function() Select(i) end)
        ty = ty - 28
    end

    -- General
    local c = NewPage()
    local y = -8
    Check(c, "Unlock the frames (drag them to move)", 12, y,
        function() return not db.locked end,
        function(v) return ns.Frames:SetLocked(not v) end)
    y = y - 28
    Check(c, "Test mode: show every frame with sample data (ends when you close the settings or combat starts)", 12, y,
        function() return ns.Frames.testMode end,
        function(v) return ns.Frames:SetTestMode(v) end)
    y = y - 28
    Check(c, "Hide the game's own player, target, focus and pet frames (needs /reload)", 12, y,
        function() return db.hideBlizzard end,
        function(v) db.hideBlizzard = v; ns.Print("type /reload to apply this.") end)
    y = y - 28
    Check(c, "Show the minimap button", 12, y,
        function() return db.minimap.shown end,
        function(v) ns.MinimapButton:SetShown(v) end)
    y = y - 28
    local reset = CreateFrame("Button", nil, c, "UIPanelButtonTemplate")
    reset:SetSize(140, 22)
    reset:SetPoint("TOPLEFT", 16, y)
    reset:SetText("Reset positions")
    reset:SetScript("OnClick", ns.Safe("reset", function() ns.Frames:ResetPositions() end))
    y = y - 40

    Label(c, "Import / export", 12, y, "GameFontNormal")
    y = y - 22
    Label(c, "All settings as one line of text, to keep or share.", 16, y, "GameFontDisableSmall")
    y = y - 20
    local export = CreateFrame("Button", nil, c, "UIPanelButtonTemplate")
    export:SetSize(140, 22)
    export:SetPoint("TOPLEFT", 16, y)
    export:SetText("Export settings")
    export:SetScript("OnClick", ns.Safe("export", function() ns.Profiles:ShowExport() end))
    local import = CreateFrame("Button", nil, c, "UIPanelButtonTemplate")
    import:SetSize(140, 22)
    import:SetPoint("LEFT", export, "RIGHT", 8, 0)
    import:SetText("Import settings")
    import:SetScript("OnClick", ns.Safe("import", function() ns.Profiles:ShowImport() end))
    y = y - 40
    c:SetHeight(-y + 20)

    -- One tab per frame, every frame with the same settings.
    local SIZES = {
        { "Width", "width", 100, 400, 5 },
        { "Name bar height", "nameHeight", 8, 24, 1 },
        { "Health bar height", "healthHeight", 8, 60, 1 },
        { "Power bar height", "powerHeight", 3, 40, 1 },
        { "Border size", "borderSize", 1, 6, 1 },
        { "Scale", "scale", 0.5, 2, 0.05 },
    }
    for _, unit in ipairs(ns.Frames.UNITS) do
        local fs = db.frames[unit]
        c = NewPage()
        y = -8
        Check(c, "Show this frame", 12, y, function() return fs.shown end,
            function(v) fs.shown = v; Changed() end)
        y = y - 28
        if ns.Frames.PVP_UNITS[unit] then
            Check(c, "Show the faction crest before the level while PvP flagged", 12, y,
                function() return fs.pvpIcon end, function(v) fs.pvpIcon = v; Changed() end)
            y = y - 28
        end
        y = y - 8

        Label(c, "Bars", 12, y, "GameFontNormal")
        y = y - 24
        for _, t in ipairs({
            { "Health text, left", "healthLeft" }, { "Health text, right", "healthRight" },
            { "Power text, left", "powerLeft" }, { "Power text, right", "powerRight" },
        }) do
            local key = t[2]
            Cycle(c, t[1], 16, y, 220, TEXT_CHOICES, function() return fs[key] end, function(v) fs[key] = v end)
            y = y - 28
        end
        -- Raid target icon: after the left health text; the offset (slider or typed number)
        -- is the gap in pixels between that text and the icon.
        Check(c, "Show the raid target icon after the left health text", 16, y,
            function() return fs.raidIcon end, function(v) fs.raidIcon = v; Changed() end)
        y = y - 28
        Slider(c, "Raid target icon offset", 16, y, -20, 100, 1,
            function() return fs.raidIconOffset end, function(v) fs.raidIconOffset = v end, true)
        y = y - 28
        Slider(c, "Raid target icon size", 16, y, 8, 40, 1,
            function() return fs.raidIconSize end, function(v) fs.raidIconSize = v end, true)
        y = y - 28
        -- Outline around the icon (its own colour, white by default) for contrast on any bar.
        Check(c, "Outline around the raid target icon", 16, y,
            function() return fs.raidIconOutline end, function(v) fs.raidIconOutline = v; Changed() end)
        Swatch(c, 16 + 290, y, function() return fs.raidIconOutlineColor end,
            "Raid target icon outline colour", "The colour of the outline around the raid target icon.")
        y = y - 28
        Slider(c, "Outline thickness", 16, y, 1, 8, 1,
            function() return fs.raidIconOutlineSize end, function(v) fs.raidIconOutlineSize = v end, true)
        y = y - 28
        Cycle(c, "Health colour", 16, y, 220, HEALTH_COLORS,
            function() return fs.healthColor end, function(v) fs.healthColor = v end)
        y = y - 28
        Cycle(c, "Bar style", 16, y, 220, BAR_STYLES,
            function() return fs.barStyle end, function(v) fs.barStyle = v end)
        y = y - 36

        -- What is about to change: heals on the way, and the cost of the spell being cast.
        Label(c, "Incoming heals and spell cost", 12, y, "GameFontNormal")
        y = y - 24
        Check(c, "Show incoming heals on the health bar", 16, y, function() return fs.healPrediction end,
            function(v) fs.healPrediction = v; Changed() end)
        y = y - 28
        Slider(c, "Heal transparency %", 16, y, 0, 100, 5,
            function() return fs.healTransparency end, function(v) fs.healTransparency = v end)
        y = y - 28
        Check(c, "Show the cost of the spell you're casting on the power bar", 16, y,
            function() return fs.powerCost end, function(v) fs.powerCost = v; Changed() end)
        y = y - 28
        Slider(c, "Cost transparency %", 16, y, 0, 100, 5,
            function() return fs.costTransparency end, function(v) fs.costTransparency = v end)
        y = y - 36

        Label(c, "Size", 12, y, "GameFontNormal")
        y = y - 24
        for _, s in ipairs(SIZES) do
            local key = s[2]
            Slider(c, s[1], 16, y, s[3], s[4], s[5], function() return fs[key] end, function(v) fs[key] = v end)
            y = y - 28
        end
        y = y - 8

        -- Position: offset of the frame's centre from the screen centre. Slider or
        -- type the number (both work); dragging the frame updates them too.
        Label(c, "Position (offset from the screen centre)", 12, y, "GameFontNormal")
        y = y - 24
        for i, axis in ipairs({ { "X offset", 3, 2000 }, { "Y offset", 4, 1500 } }) do
            local index, range = axis[2], axis[3]
            Slider(c, axis[1], 16, y, -range, range, 1,
                function() return fs.point[index] end,
                function(v)
                    if fs.point[1] ~= "CENTER" then return end -- converted on the next layout
                    fs.point[index] = v
                end, true)
            y = y - 28
        end
        y = y - 8

        Label(c, "Border", 12, y, "GameFontNormal")
        y = y - 24
        Cycle(c, "Border colour", 16, y, 160, BORDER_MODES,
            function() return fs.border end, function(v) fs.border = v end)
        Swatch(c, 16 + 130 + 170, y, function() return fs.color end)
        if unit == "player" then
            Label(c, "(level colour = your class colour)", 16 + 130 + 200, y - 4, "GameFontDisableSmall")
        end
        y = y - 36

        if unit == "player" then
            local st = db.status
            Label(c, "In combat and resting", 12, y, "GameFontNormal")
            y = y - 24
            Check(c, "Icon on the name bar (swords in combat, Zzz while resting)", 16, y,
                function() return st.icons end, function(v) st.icons = v; Changed() end)
            y = y - 28
            Check(c, "Border colour while in combat / resting", 16, y,
                function() return st.border end, function(v) st.border = v; Changed() end)
            y = y - 28
            Label(c, "In combat", 40, y - 4)
            Swatch(c, 120, y, function() return st.combatColor end)
            Label(c, "Resting", 170, y - 4)
            Swatch(c, 230, y, function() return st.restColor end)
            y = y - 36
        end

        -- Buffs and debuffs: each in its own box, on its own side of the frame.
        local AURAS = {
            { "debuffs", "Debuffs", "Show debuffs" },
            { "buffs", "Buffs", "Show buffs (all of them, on friendly and enemy units)" },
        }
        for _, info in ipairs(AURAS) do
            local d = fs[info[1]]
            local word = info[2]
            Label(c, word, 12, y, "GameFontNormal")
            y = y - 24
            Check(c, info[3], 16, y, function() return d.shown end,
                function(v) d.shown = v; Changed() end)
            y = y - 28
            Cycle(c, "Position", 16, y, 160, AURA_SIDES,
                function() return d.position end, function(v) d.position = v end)
            y = y - 28
            if info[1] == "debuffs" then
                Cycle(c, "On friendly units", 16, y, 160, FRIENDLY_DEBUFFS,
                    function() return d.friendly end, function(v) d.friendly = v end)
                y = y - 28
                Cycle(c, "On enemy units", 16, y, 160, ENEMY_DEBUFFS,
                    function() return d.enemy end, function(v) d.enemy = v end)
                y = y - 28
            end
            for _, s in ipairs({
                { word .. " shown", "max", 1, 40, 1 },
                { word:sub(1, -2) .. " size", "size", 12, 40, 1 },
                { word .. " per row", "perRow", 2, 20, 1 },
            }) do
                local key = s[2]
                Slider(c, s[1], 16, y, s[3], s[4], s[5], function() return d[key] end, function(v) d[key] = v end)
                y = y - 28
            end
            y = y - 8
        end
        c:SetHeight(-y + 20)
    end

    panel:SetScript("OnShow", ns.Safe("options", function()
        for _, w in ipairs(widgets) do w:Load() end
        Select(O.selected or 1)
    end))
    -- Leaving the settings ends test mode, so the sample frames don't stay up.
    panel:SetScript("OnHide", ns.Safe("options", function()
        if ns.Frames.testMode and not InCombatLockdown() then ns.Frames:SetTestMode(false) end
    end))

    CreateGamePage()
end

-- Shows the current values again (after an import or a drag), if the panel is open.
function O:Reload()
    if self.panel and self.panel:IsVisible() then
        for _, w in ipairs(widgets) do w:Load() end
    end
end

-- Opens CleanFrame's settings window (/cfr, minimap button, addon menu, the button in
-- the game's AddOns settings). Opening it again while it is open closes it.
-- Out of combat only, as before: size and position changes wait for combat to end anyway.
function O:Open()
    if InCombatLockdown() then
        ns.Print("the settings can't be opened in combat.")
        return
    end
    if not self.panel then
        ns.Print("the settings window could not be created. Type /cfr errors to see why.")
    else
        self.panel:SetShown(not self.panel:IsShown())
    end
end
