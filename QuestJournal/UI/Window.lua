-- The journal window.
--
--   In progress (N)            chains you are on
--   <zone> (N)                 every other chain, by zone (yours first)
--   Trivial (N)                chains where every quest is grey for you
--   Completed (N)              chains you have finished
--
-- Nothing opens by itself: sections, chains and the earlier / next blocks open or
-- close only with their own +/- button (only "In progress" starts open). An open
-- chain shows the step you are on, with "[+] N earlier quests" above it and
-- "[+] N next quests" below it. Every step shows its XP, the chain header shows
-- the XP of the whole chain. A key icon follows the name of the quest (and chain) that rewards a key.
-- Quests that belong to no chain are listed the same way, as one-step entries.
-- The map button on a step puts its start and finish on the world map and minimap.
-- Top row: search box (chain name, quest names, zone), zone drop-down, faction.
-- Look: dungeon-journal style (dark stone frame, brown title band and section bars
-- with thin gold lines, brown list panel, flat dark controls), built from the
-- game's own textures only; see the Theme block below.

local ADDON_NAME, ns = ...

local W = { rows = {} }
ns.Window = W

local WIDTH, HEIGHT = 580, 620
local ROW_WIDTH = WIDTH - 66 -- frame edges, panel rim and scroll bar
-- Drawn inline, right after the name of the quest (or chain) that rewards a key.
local KEY_TAG = " |TInterface\\Icons\\INV_Misc_Key_03:14:14:0:0:64:64:5:59:5:59|t"
local MAP_ICON = "Interface\\Icons\\INV_Misc_Map_01"
local PLUS = "Interface\\Buttons\\UI-PlusButton-Up"
local MINUS = "Interface\\Buttons\\UI-MinusButton-Up"

local HEIGHTS = { section = 24, chain = 22, expander = 18, step = 32, note = 20 }
local INDENT = { section = 2, chain = 14, expander = 32, step = 32, note = 14 }

-- Colours follow the dark-stone-and-gold look of a dungeon journal: gold titles,
-- warm cream text and a muted parchment grey for secondary text.
local GOLD = "|cffffd145"
local GREY = "|cffb8ab94"
local BLUE = "|cff4da6ff"
local GREEN = "|cff40c040"
local TEAL = "|cff33cccc"

local FACTIONS = { "mine", "Horde", "Alliance", "Both" }

---------------------------------------------------------------------------------------
-- Theme: dungeon-journal style (dark stone, brown panels, thin gold lines)
---------------------------------------------------------------------------------------
-- Only the game's own built-in textures are used, tinted with the colours below.

local WHITE = "Interface\\Buttons\\WHITE8X8"
local THEME = {
    gold     = { 1.00, 0.82, 0.27 },       -- titles, control text
    cream    = { 1.00, 0.92, 0.72 },       -- normal text on dark
    muted    = { 0.72, 0.67, 0.58 },       -- secondary text
    band     = { 0.14, 0.10, 0.055, 0.96 }, -- title band and section bars
    line     = { 0.68, 0.52, 0.20 },       -- thin gold hairlines
    panel    = { 0.16, 0.12, 0.07, 0.96 },  -- the list panel
    panelRim = { 0.47, 0.34, 0.16, 1 },
    control  = { 0.12, 0.115, 0.105, 0.98 }, -- buttons, search box, drop-down
    controlRim = { 0.48, 0.40, 0.27, 1 },
}

-- A thin box with the tooltip border: used for the list panel and every control.
local function StyleBox(f, fill, rim)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(unpack(fill))
    f:SetBackdropBorderColor(unpack(rim))
end

-- A 1-pixel gold line along the top or bottom edge of `anchor`.
local function HairLine(parent, anchor, edge, alpha)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(WHITE)
    t:SetColorTexture(THEME.line[1], THEME.line[2], THEME.line[3], alpha)
    t:SetHeight(1)
    t:SetPoint(edge .. "LEFT", anchor, edge .. "LEFT", 0, 0)
    t:SetPoint(edge .. "RIGHT", anchor, edge .. "RIGHT", 0, 0)
    return t
end

-- A flat journal-style button: dark box, bronze rim, gold text, soft glow on hover.
-- SetText works on it like on a normal button.
local function JournalButton(parent, width, height)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, height)
    StyleBox(b, THEME.control, THEME.controlRim)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", 8, 0)
    fs:SetPoint("RIGHT", -8, 0)
    fs:SetWordWrap(false)
    fs:SetTextColor(unpack(THEME.gold))
    b:SetFontString(fs)
    return b
end

---------------------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------------------

local function ColorFor(level, done)
    if done then return GREY end
    if not level or not GetQuestDifficultyColor then return "|cffffffff" end
    local c = GetQuestDifficultyColor(level)
    if type(c) ~= "table" then return "|cffffffff" end
    local function B(v) return math.floor((v or 1) * 255 + 0.5) end
    return ("|cff%02x%02x%02x"):format(B(c.r), B(c.g), B(c.b))
end

local function XPText(xp, estimate)
    if not xp or xp <= 0 then return GREY .. "? XP|r" end
    return (estimate and "~" or "") .. ns.XP.Format(xp) .. " XP"
end

local function ItemName(id)
    local name
    if C_Item and C_Item.GetItemNameByID then
        local ok, n = pcall(C_Item.GetItemNameByID, id)
        if ok then name = n end
    end
    return name or ns.Data:Item(id, "name") or ("item #" .. id)
end

local function WhoText(list)
    local D = ns.Data
    local who = list[1]
    if not who then return nil end
    local name = who.name or (who.kind .. " #" .. who.id)
    if who.kind == "item" then return name .. " (item)" end
    local place = D:PlaceText(who)
    return place and (name .. " (" .. place .. ")") or name
end

local function FactionLabel()
    local f = ns.db.faction
    if f == "mine" then return "My faction" end
    return f -- "Horde", "Alliance" or "Both"
end

local function CurrentZoneName()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, uiMapId = pcall(C_Map.GetBestMapForUnit, "player")
    if not ok or not uiMapId then return nil end
    return ns.Data.MapName(uiMapId)
end

local function SectionOpen(key, default)
    local v = ns.charDB.sections[key]
    if v == nil then return default end
    return v
end

-- Chains are closed until you open them with their + button.
local function ChainOpen(line)
    return ns.charDB.chains[line.id] == true
end

---------------------------------------------------------------------------------------
-- Search and zone filter (for this session; the search clears when the window closes)
---------------------------------------------------------------------------------------

W.search = ""   -- lower case
W.zone = nil    -- nil = all zones, else a section name (line.group)

local function SearchText(line)
    if not line.searchText then
        local parts = { line.name, line.group or "" }
        for _, id in ipairs(line.steps) do parts[#parts + 1] = ns.Chains:QuestName(id) end
        line.searchText = table.concat(parts, "\n"):lower()
    end
    return line.searchText
end

function W:Filtering()
    return self.search ~= "" or self.zone ~= nil
end

function W:Matches(line)
    if self.zone and line.group ~= self.zone then return false end
    if self.search ~= "" and not SearchText(line):find(self.search, 1, true) then return false end
    return true
end

---------------------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------------------

function W:Create()
    local f = CreateFrame("Frame", "QuestJournalFrame", UIParent, "BackdropTemplate")
    self.frame = f
    f:SetSize(WIDTH, HEIGHT)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    -- Dark stone with the dialog box border, like a dungeon journal.
    f:SetBackdrop({ bgFile = "Interface\\FrameGeneral\\UI-Background-Rock",
                    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 24,
                    tile = true, tileSize = 16, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
    f:SetBackdropColor(0.045, 0.042, 0.037, 0.99)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, relPoint, x, y = frame:GetPoint()
        ns.db.window.point = { point, relPoint, x, y }
    end)
    local p = ns.db.window.point
    f:SetPoint(p[1] or "CENTER", UIParent, p[2] or "CENTER", p[3] or 0, p[4] or 0)
    f:Hide()
    tinsert(UISpecialFrames, "QuestJournalFrame") -- Esc closes it

    -- Title band: dark brown strip with a thin gold line above and below.
    local band = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    band:SetColorTexture(unpack(THEME.band))
    band:SetPoint("TOPLEFT", 12, -10)
    band:SetPoint("TOPRIGHT", -12, -10)
    band:SetHeight(34)
    HairLine(f, band, "TOP", 0.65)
    HairLine(f, band, "BOTTOM", 0.45)

    -- Round "portrait" book icon at the left of the band (plain square if masks are missing).
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("LEFT", band, "LEFT", 6, 0)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Book_11")
    pcall(icon.SetMask, icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("CENTER", band, "CENTER", 0, 0)
    title:SetTextColor(0.96, 0.79, 0.25)
    title:SetText("Quest Journal")

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -3, -3)

    -- Chain count, at the right end of the title band.
    self.info = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    self.info:SetPoint("RIGHT", band, "RIGHT", -28, 0)
    self.info:SetJustifyH("RIGHT")
    self.info:SetTextColor(unpack(THEME.muted))

    -- One slim row under the band: search box, zone drop-down, faction button.
    -- The search box is our own dark box (not SearchBoxTemplate) so it matches the
    -- rest; it has a "Search..." hint and a small x to clear it.
    local holder = CreateFrame("Frame", nil, f, "BackdropTemplate")
    holder:SetSize(230, 24)
    holder:SetPoint("TOPLEFT", 16, -52)
    StyleBox(holder, THEME.control, THEME.controlRim)
    local box = CreateFrame("EditBox", "QuestJournalSearchBox", holder)
    box:SetPoint("TOPLEFT", 8, -2)
    box:SetPoint("BOTTOMRIGHT", -22, 2)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetTextColor(unpack(THEME.cream))
    box:SetAutoFocus(false)
    local hint = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("LEFT", 0, 0)
    hint:SetTextColor(unpack(THEME.muted))
    hint:SetText("Search...")
    box.hint = hint
    local clear = CreateFrame("Button", nil, holder)
    clear:SetSize(16, 16)
    clear:SetPoint("RIGHT", -4, 0)
    local x = clear:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    x:SetPoint("CENTER", 0, 1)
    x:SetTextColor(unpack(THEME.muted))
    x:SetText("x")
    clear:SetFontString(x)
    clear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    clear:Hide()
    clear:SetScript("OnClick", function() box:SetText(""); box:ClearFocus() end)
    box:SetScript("OnTextChanged", ns.Safe("search", function(b)
        local text = (b:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        b.hint:SetShown(b:GetText() == "")
        clear:SetShown(b:GetText() ~= "")
        if text ~= W.search then
            W.search = text
            W:Update()
        end
    end))
    box:SetScript("OnEscapePressed", function(b) b:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(b) b:ClearFocus() end)
    self.searchBox = box

    -- Zone drop-down button, with a small down arrow like the journal's selectors.
    local zone = JournalButton(f, 170, 24)
    zone:SetPoint("LEFT", holder, "RIGHT", 8, 0)
    zone:GetFontString():SetPoint("RIGHT", -20, 0)
    local caret = zone:CreateTexture(nil, "OVERLAY")
    caret:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    caret:SetSize(12, 12)
    caret:SetPoint("RIGHT", -7, -3)
    zone:SetScript("OnClick", ns.Safe("zone menu", function() W:ToggleZoneMenu() end))
    self.zoneButton = zone

    -- Faction filter: click to go round yours / Horde / Alliance / both.
    local faction = JournalButton(f, 100, 24)
    faction:GetFontString():SetJustifyH("CENTER")
    faction:SetPoint("LEFT", zone, "RIGHT", 6, 0)
    faction:SetScript("OnClick", ns.Safe("faction", function()
        local cur = 1
        for i, v in ipairs(FACTIONS) do if v == ns.db.faction then cur = i end end
        ns.db.faction = FACTIONS[cur % #FACTIONS + 1]
        W:Update()
    end))
    faction:SetScript("OnEnter", ns.Safe("faction tooltip", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText("Faction filter", 1, 0.82, 0)
        GameTooltip:AddLine("Click to switch: yours, Horde, Alliance, both.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("Chains you are on or have finished always show.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end))
    faction:SetScript("OnLeave", GameTooltip_Hide)
    self.factionButton = faction

    -- The list sits on a brown "page" panel with a bronze rim.
    local panel = CreateFrame("Frame", nil, f, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", 14, -84)
    panel:SetPoint("BOTTOMRIGHT", -14, 14)
    StyleBox(panel, THEME.panel, THEME.panelRim)
    -- A faint parchment wash over the panel, like the journal's pages.
    local wash = panel:CreateTexture(nil, "BACKGROUND", nil, 2)
    wash:SetPoint("TOPLEFT", 3, -3)
    wash:SetPoint("BOTTOMRIGHT", -3, 3)
    wash:SetTexture("Interface\\QuestFrame\\QuestBG")
    wash:SetVertexColor(1, 0.96, 0.84)
    wash:SetAlpha(0.10)

    local scroll = CreateFrame("ScrollFrame", "QuestJournalScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(ROW_WIDTH, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.content = scroll, content

    f:SetScript("OnShow", ns.Safe("window show", function() W:Update() end))
    f:SetScript("OnHide", ns.Safe("window hide", function()
        if W.zoneMenu then W.zoneMenu:Hide() end
        W.search = ""
        W.searchBox:SetText("")
        W.searchBox:ClearFocus()
    end))
end

---------------------------------------------------------------------------------------
-- Zone drop-down: a small list under the zone button
---------------------------------------------------------------------------------------

local MENU_ROW = 18

local function ZoneNames()
    local seen, names = {}, {}
    for _, line in ipairs(ns.Chains.lines or {}) do
        local g = line.group
        if g and not seen[g] and ns.Chains.FactionAllows(line.side) then
            seen[g] = true
            names[#names + 1] = g
        end
    end
    table.sort(names)
    return names
end

function W:ToggleZoneMenu()
    local menu = self.zoneMenu
    if menu and menu:IsShown() then menu:Hide(); return end
    if not ns.ready then return end
    if not menu then
        menu = CreateFrame("Frame", nil, self.frame, "BackdropTemplate")
        menu:SetFrameStrata("DIALOG")
        menu:SetSize(210, 320)
        menu:SetPoint("TOPLEFT", self.zoneButton, "BOTTOMLEFT", 0, -2)
        StyleBox(menu, { 0.055, 0.05, 0.043, 0.99 }, { 0.57, 0.43, 0.20, 1 })
        menu:EnableMouse(true)
        local scroll = CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 6, -6)
        scroll:SetPoint("BOTTOMRIGHT", -26, 6)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(176, 1)
        scroll:SetScrollChild(content)
        menu.content, menu.buttons = content, {}
        self.zoneMenu = menu
    end

    local entries = { false } -- false = all zones
    for _, name in ipairs(ZoneNames()) do entries[#entries + 1] = name end
    for i, name in ipairs(entries) do
        local b = menu.buttons[i]
        if not b then
            b = CreateFrame("Button", nil, menu.content)
            b:SetSize(176, MENU_ROW)
            b:SetPoint("TOPLEFT", 0, -(i - 1) * MENU_ROW)
            b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.text:SetPoint("LEFT", 4, 0)
            b.text:SetPoint("RIGHT", -4, 0)
            b.text:SetJustifyH("LEFT")
            b.text:SetWordWrap(false)
            b.text:SetTextColor(0.95, 0.83, 0.53)
            b:SetScript("OnClick", ns.Safe("zone pick", function(btn)
                W.zone = btn.zone or nil
                menu:Hide()
                W:Update()
            end))
            menu.buttons[i] = b
        end
        b.zone = name
        local selected = (name or nil) == self.zone
        b.text:SetText((selected and GOLD or "") .. (name or "All zones") .. (selected and "|r" or ""))
        b:Show()
    end
    for i = #entries + 1, #menu.buttons do menu.buttons[i]:Hide() end
    menu.content:SetHeight(#entries * MENU_ROW)
    menu:Show()
end

function W:Toggle()
    if not self.frame then return end
    self.frame:SetShown(not self.frame:IsShown())
    if self.frame:IsShown() and not ns.ready then
        ns.Print("still reading the quest data, one moment...")
    end
end

---------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------

local function RowTooltip(row) W:ShowTooltip(row) end

-- Only the +/- button opens or closes something.
local function ToggleClick(btn)
    local d = btn:GetParent().data
    if not d then return end
    local cdb = ns.charDB
    if d.type == "section" then
        cdb.sections[d.section] = not d.open
    elseif d.type == "chain" then
        cdb.chains[d.line.id] = not d.open
    elseif d.type == "expander" then
        local t = d.which == "earlier" and cdb.earlier or cdb.later
        t[d.line.id] = not d.open or nil
    else
        return
    end
    W:Update()
end

local function MapClick(btn)
    local row = btn:GetParent()
    local d = row.data
    if d and d.type == "step" then
        ns.MapPins:Toggle(d.line.steps[d.index])
        W:Update()
    end
end

function W:GetRow(i)
    local row = self.rows[i]
    if row then return row end
    row = CreateFrame("Frame", nil, self.content)
    row:SetWidth(ROW_WIDTH)
    row:EnableMouse(true) -- for the tooltips; the row itself is not a button

    -- Section rows sit on a brown bar with a gold line under it (journal header).
    row.bar = row:CreateTexture(nil, "BACKGROUND")
    row.bar:SetColorTexture(unpack(THEME.band))
    row.bar:SetPoint("TOPLEFT", 0, -1)
    row.bar:SetPoint("BOTTOMRIGHT", 0, 1)
    row.barLine = HairLine(row, row.bar, "BOTTOM", 0.55)

    -- Soft glow while the mouse is over a chain or quest row. A plain Frame has no
    -- HIGHLIGHT layer, so it is shown from OnEnter / OnLeave.
    row.glow = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.glow:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.glow:SetBlendMode("ADD")
    row.glow:SetAlpha(0.45)
    row.glow:SetAllPoints()
    row.glow:Hide()

    row.toggle = CreateFrame("Button", nil, row)
    row.toggle:SetSize(16, 16)
    row.toggle.tex = row.toggle:CreateTexture(nil, "ARTWORK")
    row.toggle.tex:SetAllPoints()
    row.toggle:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
    row.toggle:SetScript("OnClick", ns.Safe("toggle", ToggleClick))

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)

    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetJustifyH("RIGHT")

    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    row.sub:SetTextColor(unpack(THEME.muted))

    row.map = CreateFrame("Button", nil, row)
    row.map:SetSize(18, 18)
    row.map:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -2)
    row.map.tex = row.map:CreateTexture(nil, "ARTWORK")
    row.map.tex:SetAllPoints()
    row.map.tex:SetTexture(MAP_ICON)
    row.map.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.map:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    row.map:SetScript("OnClick", ns.Safe("map button", MapClick))
    row.map:SetScript("OnEnter", ns.Safe("map button tooltip", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText("Show on map", 1, 0.82, 0)
        GameTooltip:AddLine("Marks where this quest starts (S) and where you hand it in (E) on the world map and minimap.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("Click again to remove the marks.", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end))
    row.map:SetScript("OnLeave", GameTooltip_Hide)

    row:SetScript("OnEnter", ns.Safe("row tooltip", function(r)
        local t = r.data and r.data.type
        r.glow:SetShown(t == "chain" or t == "step")
        RowTooltip(r)
    end))
    row:SetScript("OnLeave", function(r)
        r.glow:Hide()
        GameTooltip_Hide()
    end)
    self.rows[i] = row
    return row
end

function W:Layout(row, d)
    local indent = INDENT[d.type] or 0
    row:SetHeight(HEIGHTS[d.type] or 20)
    row.toggle:Hide(); row.map:Hide(); row.sub:Hide()
    row.text:ClearAllPoints(); row.right:ClearAllPoints(); row.sub:ClearAllPoints()
    row.text:SetFontObject(d.type == "section" and "GameFontNormalLarge" or
                           d.type == "expander" and "GameFontHighlightSmall" or "GameFontNormal")
    -- Gold for section headers, warm cream for everything else (inline colour codes
    -- in the text still win).
    if d.type == "section" then row.text:SetTextColor(1.00, 0.78, 0.20)
    else row.text:SetTextColor(unpack(THEME.cream)) end
    row.right:SetTextColor(unpack(d.type == "section" and THEME.muted or THEME.cream))
    local isSection = d.type == "section"
    row.bar:SetShown(isSection)
    row.barLine:SetShown(isSection)
    row.glow:Hide()

    local x = indent + (isSection and 4 or 0)
    if d.type == "chain" or d.type == "expander" or (d.type == "section" and not d.locked) then
        row.toggle.tex:SetTexture(d.open and MINUS or PLUS)
        row.toggle:ClearAllPoints()
        row.toggle:SetPoint("LEFT", row, "LEFT", x, 0)
        row.toggle:Show()
        x = x + 18
    end

    local rightEdge = -4
    if d.type == "step" and d.mapButton then
        row.map:Show()
        row.map.tex:SetDesaturated(not d.pinned)
        row.map:SetAlpha(d.pinned and 1 or 0.75)
        rightEdge = -26
    end

    if d.type == "step" then
        row.text:SetPoint("TOPLEFT", row, "TOPLEFT", x, -3)
        row.right:SetPoint("TOPRIGHT", row, "TOPRIGHT", rightEdge, -4)
        row.text:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
        row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", indent + 18, -17)
        row.sub:SetPoint("RIGHT", row, "RIGHT", rightEdge, 0)
        row.sub:SetText(d.sub or "")
        row.sub:Show()
    else
        row.text:SetPoint("LEFT", row, "LEFT", x, 0)
        row.right:SetPoint("RIGHT", row, "RIGHT", rightEdge, 0)
        row.text:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    end
    row.text:SetText(d.text or "")
    row.right:SetText(d.right or "")
end

---------------------------------------------------------------------------------------
-- Building the row list
---------------------------------------------------------------------------------------

local function StepRow(line, i, isCurrent)
    local C, D = ns.Chains, ns.Data
    local id = line.steps[i]
    local st = line.state
    local done = st.done[i]
    local level = C:QuestLevel(id)
    local tag = ""
    if done then
        tag = GREEN .. " done|r"
    elseif C.IsReady(id) then
        tag = GREEN .. " [Ready to turn in]|r"
    elseif C.InLog(id) then
        tag = BLUE .. " [On quest]|r"
    end
    if line.dungeonOf[id] then tag = tag .. TEAL .. " [Dungeon: " .. line.dungeonOf[id] .. "]|r" end
    if line.optional[id] then tag = tag .. GREY .. " [Optional]|r" end
    local marker = isCurrent and not done and (GOLD .. "> |r") or ""
    local text = ("%s%s%d/%d|r  %s[%s] %s|r%s%s"):format(marker, GREY, i, #line.steps,
        ColorFor(level, done), level or "?", C:QuestName(id), line.keyOf[id] and KEY_TAG or "", tag)
    local xp, est = ns.XP:Get(id)

    local sub
    if D.questie then
        local from, to = WhoText(D:Givers(id)), WhoText(D:TurnIns(id))
        sub = ("From: %s   >   To: %s"):format(from or "?", to or "?")
    else
        sub = "Install Questie to see who gives and takes this quest."
    end
    return { type = "step", line = line, index = i, text = text, sub = sub,
             right = XPText(xp, est), mapButton = D.questie, pinned = ns.MapPins.questId == id }
end

local function AddChain(rows, line, sectionKey)
    local C = ns.Chains
    local st = line.state
    local open = ChainOpen(line)
    local total, left, est = C:ChainXP(line)
    local levels = st.minLevel and (st.minLevel == st.maxLevel and tostring(st.minLevel)
        or (st.minLevel .. "-" .. st.maxLevel)) or "?"
    local side = ""
    if line.side ~= "Both" and ns.db.faction == "Both" then
        side = line.side == "Horde" and " |cffff4040[H]|r" or " |cff4080ff[A]|r"
    end
    local where = sectionKey == "zone" and "" or (line.group and (GREY .. "  " .. line.group .. "|r") or "")
    local count = line.single and "single quest" or (#line.steps .. " quests")
    local text = ("%s%s|r%s%s  %s(%s, %s)|r%s"):format(GOLD, line.name, line.hasKey and KEY_TAG or "",
        side, GREY, levels, count, where)
    local right
    if line.single then
        right = XPText(total, est)
    elseif st.started and st.status ~= "completed" then
        right = ("%s left of %s"):format(XPText(left, est), XPText(total, est))
    else
        right = "Chain total " .. XPText(total, est)
    end
    rows[#rows + 1] = { type = "chain", line = line, open = open, text = text, right = right }
    if not open then return end

    local cur = st.current
    local cdb = ns.charDB
    if cur > 1 then
        local eo = cdb.earlier[line.id] and true or false
        rows[#rows + 1] = { type = "expander", line = line, which = "earlier", open = eo,
                            text = eo and "Hide earlier quests" or ("%d earlier %s"):format(cur - 1, cur - 1 == 1 and "quest" or "quests") }
        if eo then
            for i = 1, cur - 1 do rows[#rows + 1] = StepRow(line, i, false) end
        end
    end
    rows[#rows + 1] = StepRow(line, cur, true)
    local after = #line.steps - cur
    if after > 0 then
        local lo = cdb.later[line.id] and true or false
        rows[#rows + 1] = { type = "expander", line = line, which = "later", open = lo,
                            text = lo and "Hide next quests" or ("%d next %s"):format(after, after == 1 and "quest" or "quests") }
        if lo then
            for i = cur + 1, #line.steps do rows[#rows + 1] = StepRow(line, i, false) end
        end
    end
end

-- While searching or a zone is picked, sections without matches are left out and
-- the others show their matches (the chains themselves stay closed).
local function AddSection(rows, key, label, lines, defaultOpen, kind)
    local filtering = W:Filtering()
    if filtering then
        local kept = {}
        for _, line in ipairs(lines) do
            if W:Matches(line) then kept[#kept + 1] = line end
        end
        lines = kept
        if #lines == 0 then return 0 end
    end
    local open = filtering or SectionOpen(key, defaultOpen)
    rows[#rows + 1] = { type = "section", section = key, open = open, locked = filtering,
                        text = ("%s %s(%d)|r"):format(label, GREY, #lines) }
    if not open then return #lines end
    if #lines == 0 then
        rows[#rows + 1] = { type = "note", text = GREY .. "Nothing here yet.|r" }
        return 0
    end
    for _, line in ipairs(lines) do AddChain(rows, line, kind or key) end
    return #lines
end

function W:BuildRows()
    local rows = {}
    if not ns.ready then
        rows[1] = { type = "note", text = GREY .. "Reading the quest data, one moment...|r" }
        return rows, 0
    end
    if not ns.Data.questie then
        rows[#rows + 1] = { type = "note",
            text = "|cffff8040Questie not found:|r only chains the game itself knows are shown." }
    end
    local s = ns.Chains:Sections()
    local function ByLevel(a, b)
        local la, lb = a.state.minLevel or 0, b.state.minLevel or 0
        if la ~= lb then return la < lb end
        return a.name < b.name
    end
    -- "In progress" (the quests you have) is A-Z by the name shown, ignoring case;
    -- the browsing sections stay sorted by level.
    local function ByName(x, y)
        local nx, ny = x.name:lower(), y.name:lower()
        if nx ~= ny then return nx < ny end
        return x.id < y.id
    end
    table.sort(s.active, ByName)
    table.sort(s.trivial, ByLevel)
    table.sort(s.completed, ByLevel)

    -- Only "In progress" starts open (showing chain names); everything else opens
    -- when you click its + button, and stays as you left it.
    local shown = AddSection(rows, "active", "In progress", s.active, true)

    local here = CurrentZoneName()
    local names = {}
    for name in pairs(s.zones) do names[#names + 1] = name end
    table.sort(names, function(a, b)
        if a == here then return true end
        if b == here then return false end
        return a < b
    end)
    for _, name in ipairs(names) do
        local list = s.zones[name]
        table.sort(list, ByLevel)
        shown = shown + AddSection(rows, "zone:" .. name,
            name == here and (name .. GREEN .. " (you are here)|r") or name, list, false, "zone")
    end

    shown = shown + AddSection(rows, "trivial", "Trivial", s.trivial, false)
    shown = shown + AddSection(rows, "completed", "Completed", s.completed, false)
    if shown == 0 and W:Filtering() then
        rows[#rows + 1] = { type = "note", text = GREY .. "No chains match.|r" }
    end
    return rows, shown
end

function W:Update()
    if not self.frame then return end
    self.factionButton:SetText(FactionLabel())
    self.zoneButton:SetText(self.zone or "All zones")
    if not self.frame:IsShown() then return end -- redrawn on show
    ns.XP:NewDraw()
    local rows, shown = self:BuildRows()
    self.info:SetText(ns.ready and ("%d listed"):format(shown) or "")
    local y = 0
    for i, d in ipairs(rows) do
        local row = self:GetRow(i)
        row.data = d
        self:Layout(row, d)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -y)
        row:Show()
        y = y + row:GetHeight()
    end
    for i = #rows + 1, #self.rows do
        self.rows[i]:Hide()
        self.rows[i].data = nil
    end
    self.content:SetHeight(math.max(y, 1))
end

---------------------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------------------

-- Your status for step i of a chain, as coloured text for a tooltip. Uses the same
-- rules as the step rows: "Completed" also covers a done alternative quest and an
-- optional breadcrumb you are already past.
local function StatusText(line, i)
    local C = ns.Chains
    local id = line.steps[i]
    if C:StepDone(line, id, i) then return GREEN .. "Completed|r" end
    if C.IsReady(id) then return GREEN .. "Ready to turn in|r" end
    if C.InLog(id) then return BLUE .. "On quest|r" end
    return GREY .. "Not done|r"
end

-- While the search box has text, a chain's tooltip lists the quests of that chain
-- whose names match the search, each with your status. Search results stay closed,
-- so this tells you whether you already did the quest you looked for without
-- opening the chain. Nothing is added when only the chain's zone matched.
local function AddSearchMatches(line)
    if W.search == "" then return end
    local C = ns.Chains
    local header = false
    for i, id in ipairs(line.steps) do
        local name = C:QuestName(id)
        if name:lower():find(W.search, 1, true) then
            if not header then
                GameTooltip:AddLine("Matching your search:", 1, 0.82, 0)
                header = true
            end
            GameTooltip:AddDoubleLine("  " .. name, StatusText(line, i), 1, 1, 1)
        end
    end
end

local function AddRewards(line, id)
    local items = ns.Chains:RewardItems(line, id)
    local any = false
    if items and #items > 0 then
        GameTooltip:AddLine("Rewards" .. (#items > 1 and " (some may be a choice):" or ":"), 1, 0.82, 0)
        for _, itemId in ipairs(items) do
            local isKey = line.keyOf[id] and ns.Data:Item(itemId, "class") == 13
            GameTooltip:AddLine("  " .. ItemName(itemId) .. (isKey and "  |cffffd100(key)|r" or ""), 1, 1, 1)
        end
        any = true
    end
    if GetQuestLogRewardMoney then
        local ok, money = pcall(GetQuestLogRewardMoney, id)
        if ok and type(money) == "number" and money > 0 and GetCoinTextureString then
            GameTooltip:AddLine((any and "  " or "Rewards: ") .. GetCoinTextureString(money), 1, 1, 1)
        end
    end
end

function W:ShowTooltip(row)
    local d = row.data
    if not d or (d.type ~= "step" and d.type ~= "chain") then return end
    local C, D = ns.Chains, ns.Data
    local line = d.line
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")

    if d.type == "chain" then
        GameTooltip:SetText(line.name, 1, 0.82, 0)
        GameTooltip:AddLine(("%s, %s"):format(line.single and "Single quest (not part of a chain)" or (#line.steps .. " quests"),
            line.side == "Both" and "both factions" or line.side .. " only"), 0.8, 0.8, 0.8)
        -- A single quest is its own search result: show its status right away.
        if line.single then GameTooltip:AddLine("Status: " .. StatusText(line, 1), 1, 1, 1) end
        if not line.single then AddSearchMatches(line) end
        local first = line.steps[1]
        if not line.single then GameTooltip:AddLine("Starts with: " .. C:QuestName(first), 1, 1, 1, true) end
        if D.questie then
            local from = WhoText(D:Givers(first))
            if from then GameTooltip:AddLine((line.single and "From " or "  from ") .. from, 0.8, 0.8, 0.8, true) end
        end
        if not line.single then GameTooltip:AddLine("Ends with: " .. C:QuestName(line.id), 1, 1, 1, true) end
        if line.hasKey then GameTooltip:AddLine("This chain rewards a key.", 1, 0.82, 0) end
        local total, left, est = C:ChainXP(line)
        GameTooltip:AddLine(("XP: %s for the whole chain, %s left"):format(XPText(total, est), XPText(left, est)), 0.6, 0.85, 1)
        if est then GameTooltip:AddLine("~ = estimate until the game sends the exact value", 0.5, 0.5, 0.5, true) end
        GameTooltip:AddLine("Final reward:", 1, 0.82, 0)
        AddRewards(line, line.id)
        GameTooltip:Show()
        return
    end

    local id = line.steps[d.index]
    local level, scales = C:QuestLevel(id)
    GameTooltip:SetText(C:QuestName(id), 1, 1, 1)
    GameTooltip:AddLine(("Step %d of %d in %s"):format(d.index, #line.steps, line.name), 0.8, 0.8, 0.8, true)
    GameTooltip:AddLine("Status: " .. StatusText(line, d.index), 1, 1, 1)
    GameTooltip:AddLine(("Level %s%s, needs level %d"):format(level or "?", scales and " (scales)" or "", C:RequiredLevel(id)), 0.8, 0.8, 0.8)
    if line.dungeonOf[id] then GameTooltip:AddLine("Done inside " .. line.dungeonOf[id], 0.2, 0.8, 0.8) end
    if line.optional[id] then GameTooltip:AddLine("Optional: it only sends you on to the next quest.", 0.6, 0.6, 0.6, true) end

    if D.questie then
        local givers, turnIns = D:Givers(id), D:TurnIns(id)
        if givers[1] then GameTooltip:AddLine("Start: " .. WhoText(givers), 1, 1, 1, true) end
        if turnIns[1] then GameTooltip:AddLine("Finish: " .. WhoText(turnIns), 1, 1, 1, true) end
    end

    -- Objectives: live progress if it is in your log, else Questie's text.
    local shown = false
    if C.InLog(id) and C_QuestLog and C_QuestLog.GetQuestObjectives then
        local ok, objs = pcall(C_QuestLog.GetQuestObjectives, id)
        if ok and type(objs) == "table" and #objs > 0 then
            GameTooltip:AddLine("Objectives:", 1, 0.82, 0)
            for _, o in ipairs(objs) do
                if type(o) == "table" and o.text then
                    local c = o.finished and 0.25 or 1
                    GameTooltip:AddLine("  " .. o.text, c, 1, c, true)
                end
            end
            shown = true
        end
    end
    if not shown and D.questie then
        local texts = D:Quest(id, "objectivesText")
        if type(texts) == "table" and #texts > 0 then
            GameTooltip:AddLine("Objectives:", 1, 0.82, 0)
            for _, t in ipairs(texts) do
                if type(t) == "string" then GameTooltip:AddLine("  " .. t, 1, 1, 1, true) end
            end
        end
    end

    local xp, est = ns.XP:Get(id)
    GameTooltip:AddLine("XP: " .. XPText(xp, est), 0.6, 0.85, 1)
    AddRewards(line, id)
    local alts = line.alternatives[id]
    if alts then GameTooltip:AddLine("You can do another quest instead of this one; either counts.", 0.6, 0.6, 0.6, true) end
    GameTooltip:Show()
end
