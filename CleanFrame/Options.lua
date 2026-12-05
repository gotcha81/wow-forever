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
-- Combo points: which edge of the target frame, and which way the row runs from its start.
local COMBO_LAYOUTS = {
    { "bottom-ltr", "Bottom, left to right" }, { "bottom-rtl", "Bottom, right to left" },
    { "top-ltr", "Top, left to right" },       { "top-rtl", "Top, right to left" },
    { "left-ttb", "Left, top to bottom" },     { "left-btt", "Left, bottom to top" },
    { "right-ttb", "Right, top to bottom" },   { "right-btt", "Right, bottom to top" },
}
local BORDER_MODES = {
    { "auto", "Level colour" }, -- on the player frame: class colour
    { "custom", "Custom colour" },
}

local widgets = {} -- each has :Load() to show the current value
local markers = {} -- gold dots on the frame tabs: { tex = texture, unit = unit, paths = { path, ... } }
local undoButtons = {} -- [scope] = the tab's Undo button (enabled only when there is something to undo)

-- The overrides markers and the Undo buttons show the current state.
local function RefreshState()
    for _, m in ipairs(markers) do
        local differs = false
        for _, path in ipairs(m.paths) do
            if ns.Global:Differs(m.unit, path) then differs = true end
        end
        m.tex:SetShown(differs)
    end
    for scope, b in pairs(undoButtons) do b:SetEnabled(ns.Global:CanUndo(scope)) end
end

-- After any setting changed: redraw the frames, update the markers and Undo buttons.
-- Every widget's setter calls this itself (the widgets don't).
local function Changed()
    ns.Frames:Refresh()
    RefreshState()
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
        set(choices[Index() % #choices + 1][1]) -- (the setter redraws)
        self:Load()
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
        set(v) -- (the setter redraws)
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

-- Opens the game's colour picker on colour `c` ({ r, g, b }); every pick (and Cancel,
-- with the colour from before) calls set({ r, g, b }) with a new table.
local function PickColor(c, set)
    local before = { r = c.r, g = c.g, b = c.b }
    local function Apply()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        set({ r = r, g = g, b = b })
    end
    local function Cancel()
        set({ r = before.r, g = before.g, b = before.b })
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

-- A colour button. getColor returns the current { r, g, b }; setColor gets the new one
-- (and redraws). title / tip: its tooltip (default: the custom border colour's).
local function Swatch(parent, x, y, getColor, setColor, title, tip)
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
        PickColor(getColor(), function(c) setColor(c); self:Load() end)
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
        -- show current values: the same setting can sit on two tabs (General and Global)
        for _, w in ipairs(widgets) do w:Load() end
        RefreshState()
        for i, p in ipairs(pages) do
            p:SetShown(i == n)
            if i == n then holder:SetHeight(p:GetHeight()) end
        end
        for i, t in ipairs(tabs) do t:SetChosen(i == n) end
        scroll:SetVerticalScroll(0)
        O.selected = n
    end

    -- The tab list: "General", "Global", a gold line, a "Frames" heading, then one tab per
    -- frame. The pages are made below in the same order.
    local TAB_NAMES = { "General", "Global" }
    for _, unit in ipairs(ns.Frames.UNITS) do
        TAB_NAMES[#TAB_NAMES + 1] = unit == "targettarget" and "Target of target" or ns.Frames.LABELS[unit]
    end
    local ty = -10
    for i, name in ipairs(TAB_NAMES) do
        if i == 3 then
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

    -- The Global tab and one tab per frame are built by the same function, so they have
    -- the same settings. scope = "global" or a unit. Every setting is read and written
    -- through ns.Global (see Global.lua): on the Global tab a change also goes to every
    -- frame that follows Global; on a frame tab a gold dot marks each setting that differs
    -- from Global (overrides it).
    local SIZES = {
        { "Width", "width", 100, 400, 5 },
        { "Name bar height", "nameHeight", 8, 24, 1 },
        { "Health bar height", "healthHeight", 8, 60, 1 },
        { "Power bar height", "powerHeight", 3, 40, 1 },
        { "Border size", "borderSize", 1, 6, 1 },
        { "Scale", "scale", 0.5, 2, 0.05 },
    }
    local G = ns.Global

    -- A small button on a page; onClick runs, then everything redraws.
    local function PageButton(page, text, x, y, width, tip, onClick)
        local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
        b:SetSize(width, 22)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(text)
        b:SetScript("OnClick", ns.Safe("option", function()
            onClick()
            for _, w in ipairs(widgets) do w:Load() end
            Changed()
        end))
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(text)
            GameTooltip:AddLine(tip, 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        return b
    end

    local function BuildSettingsPage(scope)
        local isGlobal = scope == "global"
        local page = NewPage()
        local y = -8

        -- getter and setter for one setting (path = list of keys) on this tab
        local function Get(path) return function() return G:Value(scope, path) end end
        local function Set(path) return function(v) G:Set(scope, path, v); Changed() end end
        -- the gold "overrides Global" dot in front of a row (frame tabs only)
        local function Mark(rowY, ...)
            if isGlobal then return end
            local dot = page:CreateTexture(nil, "OVERLAY")
            dot:SetSize(6, 6)
            dot:SetPoint("TOPLEFT", 4, rowY - 9)
            dot:SetColorTexture(DJ.border[1], DJ.border[2], DJ.border[3], 1)
            dot:Hide()
            markers[#markers + 1] = { tex = dot, unit = scope, paths = { ... } }
        end
        local function CheckRow(text, x, path)
            Check(page, text, x, y, Get(path), Set(path))
            Mark(y, path)
            y = y - 28
        end
        local function CycleRow(text, width, choices, path)
            Cycle(page, text, 16, y, width, choices, Get(path), Set(path))
            Mark(y, path)
            y = y - 28
        end
        local function SliderRow(text, min, max, step, path, withBox)
            Slider(page, text, 16, y, min, max, step, Get(path), Set(path), withBox)
            Mark(y, path)
            y = y - 28
        end

        -- top: what this tab is, and its buttons
        if isGlobal then
            Label(page, "Settings for all frames at once.", 12, y, "GameFontNormal")
            y = y - 18
            Label(page, "A frame whose value is the same as here follows these settings; a frame with its own,\n" ..
                "different value keeps it (marked with a gold dot on that frame's tab).", 12, y, "GameFontDisableSmall")
            y = y - 30
        else
            Label(page, "A gold dot marks a setting that differs from the Global tab (it overrides it).",
                12, y, "GameFontDisableSmall")
            y = y - 20
            PageButton(page, "Reset to default values", 12, y, 170,
                "Puts this frame back to how CleanFrame first came, its position too.",
                function() G:Reset(scope) end)
            PageButton(page, "Copy from global", 188, y, 130,
                "Copies every Global setting to this frame, so it follows Global again. The position stays.",
                function() G:CopyFromGlobal(scope) end)
        end
        undoButtons[scope] = PageButton(page, "Undo", isGlobal and 12 or 324, y, 80,
            "Takes back the last change made on this tab (one step).",
            function() G:Undo(scope) end)
        y = y - 36

        CheckRow(isGlobal and "Show the frames" or "Show this frame", 12, { "shown" })
        if isGlobal or ns.Frames.PVP_UNITS[scope] then
            CheckRow("Show the faction crest before the level while PvP flagged" ..
                (isGlobal and " (not on the pet frame)" or ""), 12, { "pvpIcon" })
        end
        y = y - 8

        Label(page, "Bars", 12, y, "GameFontNormal")
        y = y - 24
        for _, t in ipairs({
            { "Health text, left", "healthLeft" }, { "Health text, right", "healthRight" },
            { "Power text, left", "powerLeft" }, { "Power text, right", "powerRight" },
        }) do
            CycleRow(t[1], 220, TEXT_CHOICES, { t[2] })
        end
        -- Raid target icon: after the left health text; the offset (slider or typed number)
        -- is the gap in pixels between that text and the icon.
        CheckRow("Show the raid target icon after the left health text", 16, { "raidIcon" })
        SliderRow("Raid target icon offset", -20, 100, 1, { "raidIconOffset" }, true)
        SliderRow("Raid target icon size", 8, 40, 1, { "raidIconSize" }, true)
        -- Outline around the icon (its own colour, white by default) for contrast on any bar.
        Swatch(page, 16 + 290, y, Get({ "raidIconOutlineColor" }), Set({ "raidIconOutlineColor" }),
            "Raid target icon outline colour", "The colour of the outline around the raid target icon.")
        Check(page, "Outline around the raid target icon", 16, y, Get({ "raidIconOutline" }), Set({ "raidIconOutline" }))
        Mark(y, { "raidIconOutline" }, { "raidIconOutlineColor" })
        y = y - 28
        SliderRow("Outline thickness", 1, 8, 1, { "raidIconOutlineSize" }, true)
        CycleRow("Health colour", 220, HEALTH_COLORS, { "healthColor" })
        CycleRow("Bar style", 220, BAR_STYLES, { "barStyle" })
        y = y - 8

        -- What is about to change: heals on the way, and the cost of the spell being cast.
        Label(page, "Incoming heals and spell cost", 12, y, "GameFontNormal")
        y = y - 24
        CheckRow("Show incoming heals on the health bar", 16, { "healPrediction" })
        SliderRow("Heal transparency %", 0, 100, 5, { "healTransparency" })
        CheckRow("Show the cost of the spell you're casting on the power bar", 16, { "powerCost" })
        SliderRow("Cost transparency %", 0, 100, 5, { "costTransparency" })
        y = y - 8

        Label(page, "Size", 12, y, "GameFontNormal")
        y = y - 24
        for _, s in ipairs(SIZES) do
            SliderRow(s[1], s[3], s[4], s[5], { s[2] })
        end
        y = y - 8

        -- Position (frame tabs only: one position for all frames would stack them): offset of
        -- the frame's centre from the screen centre. Slider or type the number; dragging the
        -- frame updates them too.
        if not isGlobal then
            local fs = db.frames[scope]
            Label(page, "Position (offset from the screen centre)", 12, y, "GameFontNormal")
            y = y - 24
            for _, axis in ipairs({ { "X offset", 3, 2000 }, { "Y offset", 4, 1500 } }) do
                local index, range = axis[2], axis[3]
                Slider(page, axis[1], 16, y, -range, range, 1,
                    function() return fs.point[index] end,
                    function(v)
                        if fs.point[1] ~= "CENTER" then return end -- converted on the next layout
                        G:Set(scope, { "point", index }, v)
                        Changed()
                    end, true)
                y = y - 28
            end
            y = y - 8
        end

        Label(page, "Border", 12, y, "GameFontNormal")
        y = y - 24
        Cycle(page, "Border colour", 16, y, 160, BORDER_MODES, Get({ "border" }), Set({ "border" }))
        Swatch(page, 16 + 130 + 170, y, Get({ "color" }), Set({ "color" }))
        Mark(y, { "border" }, { "color" })
        if scope == "player" or isGlobal then
            Label(page, "(level colour = your class colour on the player frame)", 16 + 130 + 200, y - 4,
                "GameFontDisableSmall")
        end
        y = y - 36
        -- Spiky border on elites (bigger on bosses), in the border colour.
        CheckRow("Spiky border while the unit is elite (bigger spikes on bosses)", 16, { "eliteSpikes" })
        SliderRow("Spike size", 2, 12, 1, { "eliteSpikeSize" }, true)
        y = y - 8

        -- Combo points: target frame only (not part of Global). Undo and Reset on the target
        -- tab cover these too. On / off is stored per class (see Core.lua).
        if scope == "target" then
            local cp = db.comboPoints
            local function ComboSet(key)
                return function(v)
                    G:BeforeChange("target", "combo." .. key)
                    cp[key] = v
                    Changed()
                end
            end
            local function ComboGet(key) return function() return cp[key] end end
            local _, class = UnitClass("player")
            local className = (class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class or "?"
            Label(page, "Combo points", 12, y, "GameFontNormal")
            y = y - 24
            Check(page, "Show combo points on the target frame (for your class: " .. className .. ")", 16, y,
                function() return ns.Frames:ComboEnabled() end,
                function(v)
                    if not class then return false end
                    G:BeforeChange("target", "combo.byClass")
                    cp.byClass[class] = v
                    Changed()
                end)
            y = y - 22
            Label(page, "On by default for rogues and druids. Other classes can turn it on, but without combo\n" ..
                "points the circles stay empty.", 44, y, "GameFontDisableSmall")
            y = y - 32
            Cycle(page, "Edge and direction", 16, y, 220, COMBO_LAYOUTS, ComboGet("layout"), ComboSet("layout"))
            y = y - 28
            for _, t in ipairs({
                { "Circle size", "pointSize", 6, 40 }, { "Gap between circles", "spacing", 0, 30 },
                { "Edge thickness", "edgeThickness", 0, 6 },
                { "X offset", "offsetX", -200, 200 }, { "Y offset", "offsetY", -200, 200 },
            }) do
                Slider(page, t[1], 16, y, t[3], t[4], 1, ComboGet(t[2]), ComboSet(t[2]), true)
                y = y - 28
            end
            Label(page, "(X / Y offset 0 = the circle centres sit on the middle of the border line)", 16, y,
                "GameFontDisableSmall")
            y = y - 22
            Label(page, "Filled", 16, y - 4)
            Swatch(page, 70, y, ComboGet("fillColor"), ComboSet("fillColor"),
                "Filled colour", "A combo point you have.")
            Label(page, "Empty", 110, y - 4)
            Swatch(page, 160, y, ComboGet("emptyColor"), ComboSet("emptyColor"),
                "Empty colour", "A combo point you don't have yet.")
            Label(page, "Edge", 200, y - 4)
            Swatch(page, 240, y, ComboGet("edgeColor"), ComboSet("edgeColor"),
                "Edge colour", "The ring around every circle.")
            y = y - 36
        end

        -- In combat / resting: player frame only (not part of Global). Undo on the player tab
        -- covers these too.
        if scope == "player" then
            local st = db.status
            local function StatusSet(key)
                return function(v)
                    G:BeforeChange("player", "status." .. key)
                    st[key] = v
                    Changed()
                end
            end
            Label(page, "In combat and resting", 12, y, "GameFontNormal")
            y = y - 24
            Check(page, "Icon on the name bar (swords in combat, Zzz while resting)", 16, y,
                function() return st.icons end, StatusSet("icons"))
            y = y - 28
            Check(page, "Border colour while in combat / resting", 16, y,
                function() return st.border end, StatusSet("border"))
            y = y - 28
            Label(page, "In combat", 40, y - 4)
            Swatch(page, 120, y, function() return st.combatColor end, StatusSet("combatColor"),
                "In combat colour", "The border colour while you are in combat.")
            Label(page, "Resting", 170, y - 4)
            Swatch(page, 230, y, function() return st.restColor end, StatusSet("restColor"),
                "Resting colour", "The border colour while you are resting.")
            y = y - 36
        end

        -- Buffs and debuffs: each in its own box, on its own side of the frame.
        local AURAS = {
            { "debuffs", "Debuffs", "Show debuffs" },
            { "buffs", "Buffs", "Show buffs (all of them, on friendly and enemy units)" },
        }
        for _, info in ipairs(AURAS) do
            local kind, word = info[1], info[2]
            Label(page, word, 12, y, "GameFontNormal")
            y = y - 24
            CheckRow(info[3], 16, { kind, "shown" })
            CycleRow("Position", 160, AURA_SIDES, { kind, "position" })
            if kind == "debuffs" then
                CycleRow("On friendly units", 160, FRIENDLY_DEBUFFS, { kind, "friendly" })
                CycleRow("On enemy units", 160, ENEMY_DEBUFFS, { kind, "enemy" })
            end
            SliderRow(word .. " shown", 1, 40, 1, { kind, "max" })
            SliderRow(word:sub(1, -2) .. " size", 12, 40, 1, { kind, "size" })
            SliderRow(word .. " per row", 2, 20, 1, { kind, "perRow" })
            y = y - 8
        end
        page:SetHeight(-y + 20)
    end

    BuildSettingsPage("global")
    for _, unit in ipairs(ns.Frames.UNITS) do BuildSettingsPage(unit) end

    panel:SetScript("OnShow", ns.Safe("options", function()
        for _, w in ipairs(widgets) do w:Load() end
        RefreshState()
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
        RefreshState()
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
