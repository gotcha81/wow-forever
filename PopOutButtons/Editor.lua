-- PopOutButtons: the settings window (/pob).
--
-- Left: the list of your pop-outs (this character). Right: the editor for the one you
-- picked:
--   * Name           shown in the main button's tooltip
--   * Icon           type an icon ID / name / path, or Browse (icon grid), or Auto
--                    (= the first entry's icon)
--   * Opens          which way the row pops out: up / down / left / right
--   * Buttons        what is in the pop-out, in order: move up / down, remove. Drag a
--                    spell, item, toy, mount or macro onto this list (or onto the pop-out
--                    button itself) to add it.
--   * Add            pick from lists with a search box: Spells, Items (usable, in your
--                    bags), Toys, Mounts, Macros, Sets (ready-made, fill themselves)
--   * Remove pop-out
-- Every change is saved at once and the pop-out is rebuilt (after combat, if in combat).

local _, ns = ...
local Ed = {}
ns.Editor = Ed

local E -- ns.Entries
local W, H = 780, 640
local ROW = 24

local frame
local selected -- slot key of the pop-out being edited
local addTab = "spells"
local addSearch = ""

---------------------------------------------------------------------------------------
-- Small UI helpers
---------------------------------------------------------------------------------------

local function Label(parent, text, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    fs:SetText(text)
    return fs
end

local function Button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", ns.Safe("button " .. text, onClick))
    return b
end

local function EditBox(parent, width)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 20)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    return box
end

-- A scrolling list. list:SetRows(data, setup) shows one row per data item;
-- setup(row, item, index) fills a row (rows are re-used). Rows have .icon, .text, .note.
local function List(parent, width, height)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetSize(width, height)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(width, 1)
    scroll:SetScrollChild(content)
    local bg = scroll:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", -4, 4)
    bg:SetPoint("BOTTOMRIGHT", 4, -4)
    bg:SetColorTexture(0, 0, 0, 0.35)
    scroll.rows = {}

    local function MakeRow(i)
        local row = CreateFrame("Button", nil, content)
        row:SetSize(width, ROW)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(ROW - 4, ROW - 4)
        row.icon:SetPoint("LEFT", 2, 0)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.text:SetJustifyH("LEFT")
        row.note = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.note:SetJustifyH("RIGHT")
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        row.selectedTex = row:CreateTexture(nil, "BACKGROUND")
        row.selectedTex:SetAllPoints()
        row.selectedTex:SetColorTexture(1, 0.82, 0, 0.18)
        row.selectedTex:Hide()
        scroll.rows[i] = row
        return row
    end

    function scroll:SetRows(data, setup)
        for i, item in ipairs(data) do
            local row = self.rows[i] or MakeRow(i)
            row.selectedTex:Hide()
            setup(row, item, i)
            row:Show()
        end
        for i = #data + 1, #self.rows do self.rows[i]:Hide() end
        content:SetHeight(math.max(1, #data * ROW))
        if #data * ROW <= height then self:SetVerticalScroll(0) end
    end
    return scroll
end

---------------------------------------------------------------------------------------
-- Changing the selected pop-out
---------------------------------------------------------------------------------------

local function Def() return selected and ns.char.popouts[selected] end

-- Save a change and rebuild the pop-out on the bar.
local function Apply()
    if not selected then return end
    if not ns.Buttons:Refresh(selected) then
        ns.Print("in combat: the change shows when combat ends.")
    end
end

local function MoveEntry(i, delta)
    local def = Def()
    local j = i + delta
    if not def or j < 1 or j > #def.entries then return end
    def.entries[i], def.entries[j] = def.entries[j], def.entries[i]
    Apply()
    Ed:Render()
end

local function RemoveEntry(i)
    local def = Def()
    if not def then return end
    table.remove(def.entries, i)
    Apply()
    Ed:Render()
end

local function AddFromCursor()
    if not (selected and GetCursorInfo()) then return end
    local e = E:FromCursor()
    ClearCursor()
    if not e then
        ns.Print("that can't go into a pop-out (spells, items, toys, mounts, macros and spellbook groups can).")
        return
    end
    ns.Buttons:AddEntry(selected, e)
end

---------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------

local ADD_TABS = {
    { key = "spells", label = "Spells", fn = "ListSpells" },
    { key = "items",  label = "Items",  fn = "ListItems" },
    { key = "toys",   label = "Toys",   fn = "ListToys" },
    { key = "mounts", label = "Mounts", fn = "ListMounts" },
    { key = "macros", label = "Macros", fn = "ListMacros" },
    { key = "sets",   label = "Sets",   fn = "ListSets" },
}
local MAX_RESULTS = 200 -- more than this: type in the search box to narrow it down

-- The left list: every pop-out of this character, bar 1 slot 1 first.
local function RenderPopList()
    local slots = {}
    for slot in pairs(ns.char.popouts) do slots[#slots + 1] = slot end
    table.sort(slots, function(a, b) return ns.Slots:Order(a) < ns.Slots:Order(b) end)
    frame.popList:SetRows(slots, function(row, slot)
        local def = ns.char.popouts[slot]
        row.icon:SetTexture(ns.Buttons:MainIcon(def))
        row.text:SetText(def.title ~= "" and def.title or ns.Slots:Label(slot))
        row.text:SetWidth(frame.popList:GetWidth() - ROW - 10)
        row.note:SetText("")
        if slot == selected then row.selectedTex:Show() end
        row:SetScript("OnClick", function() Ed:Open(slot) end)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(ns.Slots:Label(slot), 1, 0.82, 0)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end)
    frame.emptyHint:SetShown(#slots == 0)
end

-- The "Buttons" list: what is in the selected pop-out.
local function RenderEntries(def)
    local list = frame.entryList
    list:SetRows(def.entries, function(row, e, i)
        row.icon:SetTexture(E:Icon(e))
        row.text:SetText(E:Name(e))
        row.text:SetWidth(list:GetWidth() - 230)
        row.note:ClearAllPoints()
        row.note:SetPoint("RIGHT", row, "RIGHT", -150, 0)
        local note = E:KindLabel(e)
        if e.kind == "set" then note = ("Set, %d known"):format(#E:SetSpells(e.id)) end
        row.note:SetText(note)
        if not row.up then
            row.up = Button(row, "Up", 44, function(self) MoveEntry(self:GetParent().index, -1) end)
            row.up:SetPoint("RIGHT", row, "RIGHT", -100, 0)
            row.down = Button(row, "Down", 50, function(self) MoveEntry(self:GetParent().index, 1) end)
            row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)
            row.del = Button(row, "X", 26, function(self) RemoveEntry(self:GetParent().index) end)
            row.del:SetPoint("LEFT", row.down, "RIGHT", 2, 0)
        end
        row.index = i
        row.up:SetEnabled(i > 1)
        row.down:SetEnabled(i < #def.entries)
        row:SetScript("OnClick", nil)
        row:SetScript("OnReceiveDrag", AddFromCursor)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if e.kind == "set" then
                GameTooltip:SetText(E:Name(e), 1, 0.82, 0)
                for _, s in ipairs(E:SetSpells(e.id)) do GameTooltip:AddLine(s.name, 1, 1, 1) end
                GameTooltip:AddLine("Fills itself with what you know.", 0.6, 0.8, 1, true)
            else
                E:SetTooltip(e)
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end)
    frame.entryHint:SetShown(#def.entries == 0)
end

-- The "Add" list: results of the current tab and search text.
local function RenderAdd()
    local tab
    for _, t in ipairs(ADD_TABS) do
        local active = t.key == addTab
        t.button:SetEnabled(not active)
        if active then tab = t end
    end
    local rows = E[tab.fn](E, addSearch)
    local more = #rows > MAX_RESULTS
    if more then
        local cut = {}
        for i = 1, MAX_RESULTS do cut[i] = rows[i] end
        rows = cut
    end
    frame.addMore:SetText(more and ("First %d shown: type to narrow down."):format(MAX_RESULTS)
        or (#rows == 0 and "Nothing found." or ""))
    local list = frame.addList
    list:SetRows(rows, function(row, r)
        row.icon:SetTexture(r.icon or E.QUESTION_ICON)
        row.text:SetText(r.name)
        row.text:SetWidth(list:GetWidth() - 140)
        row.note:ClearAllPoints()
        row.note:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        row.note:SetText((r.note and (r.note .. "   ") or "") .. "|cff80c0ffclick to add|r")
        row:SetScript("OnClick", function()
            if not selected then return end
            ns.Buttons:AddEntry(selected, r.entry)
        end)
        row:SetScript("OnReceiveDrag", nil)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if r.entry.kind == "set" then
                GameTooltip:SetText(r.name, 1, 0.82, 0)
                local spells = E:SetSpells(r.entry.id)
                for _, s in ipairs(spells) do GameTooltip:AddLine(s.name, 1, 1, 1) end
                if #spells == 0 then GameTooltip:AddLine("You know none of these yet.", 0.8, 0.8, 0.8) end
                GameTooltip:AddLine("Fills itself: spells you learn later are added on their own.", 0.6, 0.8, 1, true)
            else
                E:SetTooltip(r.entry)
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end)
end

-- Redraw the whole window from the saved settings.
function Ed:Render()
    if not (frame and frame:IsShown()) then return end
    if selected and not ns.char.popouts[selected] then selected = nil end
    RenderPopList()
    local def = Def()
    frame.editor:SetShown(def ~= nil)
    frame.noSelection:SetShown(def == nil)
    if not def then return end

    frame.header:SetText(ns.Slots:Label(selected))
    if not frame.nameBox:HasFocus() then frame.nameBox:SetText(def.title or "") end
    frame.iconPreview:SetTexture(ns.Buttons:MainIcon(def))
    if not frame.iconBox:HasFocus() then frame.iconBox:SetText(def.icon and tostring(def.icon) or "") end
    frame.iconAuto:SetText(def.icon and "" or "(auto: first button's icon)")
    for dir, b in pairs(frame.dirButtons) do b:SetEnabled(def.direction ~= dir) end
    RenderEntries(def)
    RenderAdd()
end

---------------------------------------------------------------------------------------
-- Building the window (once)
---------------------------------------------------------------------------------------

local function SavePosition()
    local point, _, relPoint, x, y = frame:GetPoint(1)
    ns.db.editorWindow.point = { point, relPoint, x, y }
end

local function Create()
    E = ns.Entries
    frame = CreateFrame("Frame", "PopOutButtonsEditor", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    local p = ns.db.editorWindow.point
    frame:SetPoint(p[1] or "CENTER", UIParent, p[2] or "CENTER", p[3] or 0, p[4] or 0)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 24,
                        insets = { left = 6, right = 6, top = 6, bottom = 6 } })
    frame:SetBackdropColor(0.06, 0.06, 0.07, 0.97)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        SavePosition()
    end)
    frame:SetScript("OnHide", function() ns.IconPicker:Hide() end)
    tinsert(UISpecialFrames, "PopOutButtonsEditor") -- Esc closes it

    local title = Label(frame, "PopOut Buttons " .. ns.Version(), "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -16)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    -- Left: list of pop-outs ----------------------------------------------------------
    local leftLabel = Label(frame, "Your pop-outs")
    leftLabel:SetPoint("TOPLEFT", 18, -46)
    frame.popList = List(frame, 190, H - 150)
    frame.popList:SetPoint("TOPLEFT", 18, -68)
    frame.emptyHint = Label(frame, "None yet.", "GameFontDisable")
    frame.emptyHint:SetPoint("TOPLEFT", frame.popList, "TOPLEFT", 4, -4)
    local how = Label(frame, "Shift+Alt right-click a slot on your action bars to make a pop-out there.", "GameFontHighlightSmall")
    how:SetPoint("TOPLEFT", frame.popList, "BOTTOMLEFT", 0, -12)
    how:SetWidth(210)
    how:SetJustifyH("LEFT")

    -- Right: nothing selected ---------------------------------------------------------
    local x0 = 250
    frame.noSelection = Label(frame, "Pick a pop-out on the left, or make one: hold Shift+Alt and right-click a slot on your action bars.", "GameFontHighlight")
    frame.noSelection:SetPoint("TOPLEFT", x0, -70)
    frame.noSelection:SetWidth(W - x0 - 30)
    frame.noSelection:SetJustifyH("LEFT")

    -- Right: the editor ---------------------------------------------------------------
    local ed = CreateFrame("Frame", nil, frame)
    ed:SetPoint("TOPLEFT", x0, -40)
    ed:SetPoint("BOTTOMRIGHT", -20, 16)
    frame.editor = ed
    local edW = W - x0 - 20 - 30 -- room for the scroll bars

    frame.header = Label(ed, "", "GameFontNormalLarge")
    frame.header:SetPoint("TOPLEFT", 0, -6)

    -- Name
    local nameLabel = Label(ed, "Name:")
    nameLabel:SetPoint("TOPLEFT", 0, -40)
    frame.nameBox = EditBox(ed, 260)
    frame.nameBox:SetPoint("LEFT", nameLabel, "LEFT", 70, 0)
    frame.nameBox:SetScript("OnTextChanged", function(self, user)
        local def = Def()
        if user and def then
            def.title = self:GetText()
            RenderPopList()
        end
    end)
    frame.nameBox:SetScript("OnEnterPressed", frame.nameBox.ClearFocus)

    -- Icon
    local iconLabel = Label(ed, "Icon:")
    iconLabel:SetPoint("TOPLEFT", 0, -78)
    local preview = ed:CreateTexture(nil, "ARTWORK")
    preview:SetSize(36, 36)
    preview:SetPoint("LEFT", iconLabel, "LEFT", 64, 0)
    frame.iconPreview = preview
    frame.iconBox = EditBox(ed, 150)
    frame.iconBox:SetPoint("LEFT", preview, "RIGHT", 12, 0)
    local function SetIcon(value)
        local def = Def()
        if not def then return end
        if value == "" then value = nil end
        def.icon = tonumber(value) or value
        Apply()
        Ed:Render()
    end
    frame.iconBox:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        SetIcon(strtrim(self:GetText()))
    end)
    frame.iconBox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Icon ID, icon name or texture path", 1, 1, 1)
        GameTooltip:AddLine("e.g. 135759, Spell_Arcane_TeleportOrgrimmar or Interface\\Icons\\...", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("Press Enter to use it. Empty = the first button's icon.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    frame.iconBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local browse = Button(ed, "Browse...", 90, function()
        ns.IconPicker:Open(frame, function(icon) SetIcon(icon) end)
    end)
    browse:SetPoint("LEFT", frame.iconBox, "RIGHT", 8, 0)
    local auto = Button(ed, "Auto", 60, function() SetIcon("") end)
    auto:SetPoint("LEFT", browse, "RIGHT", 4, 0)
    frame.iconAuto = Label(ed, "", "GameFontDisableSmall")
    frame.iconAuto:SetPoint("TOPLEFT", frame.iconBox, "BOTTOMLEFT", -4, -4)

    -- Direction
    local dirLabel = Label(ed, "Opens:")
    dirLabel:SetPoint("TOPLEFT", 0, -122)
    frame.dirButtons = {}
    local prevB
    for _, d in ipairs({ { "UP", "Up" }, { "DOWN", "Down" }, { "LEFT", "Left" }, { "RIGHT", "Right" } }) do
        local dir = d[1]
        local b = Button(ed, d[2], 64, function()
            local def = Def()
            if not def then return end
            def.direction = dir
            Apply()
            Ed:Render()
        end)
        if prevB then b:SetPoint("LEFT", prevB, "RIGHT", 4, 0) else b:SetPoint("LEFT", dirLabel, "LEFT", 70, 0) end
        frame.dirButtons[dir] = b
        prevB = b
    end

    -- Entries
    local entriesLabel = Label(ed, "Buttons in this pop-out (drag spells, items, ... onto this list to add them):")
    entriesLabel:SetPoint("TOPLEFT", 0, -156)
    frame.entryList = List(ed, edW, 164)
    frame.entryList:SetPoint("TOPLEFT", 4, -178)
    frame.entryList:EnableMouse(true)
    frame.entryList:SetScript("OnReceiveDrag", AddFromCursor)
    frame.entryList:SetScript("OnMouseUp", AddFromCursor)
    frame.entryHint = Label(ed, "Empty. Drag something here, or add from the lists below.", "GameFontDisable")
    frame.entryHint:SetPoint("TOPLEFT", frame.entryList, "TOPLEFT", 6, -6)

    -- Add
    local addLabel = Label(ed, "Add:")
    addLabel:SetPoint("TOPLEFT", 0, -360)
    local prevTab
    for _, t in ipairs(ADD_TABS) do
        local b = Button(ed, t.label, 66, function()
            addTab = t.key
            RenderAdd()
        end)
        if prevTab then b:SetPoint("LEFT", prevTab, "RIGHT", 2, 0) else b:SetPoint("LEFT", addLabel, "LEFT", 40, 0) end
        t.button = b
        prevTab = b
    end
    local search = EditBox(ed, 110)
    search:SetPoint("LEFT", prevTab, "RIGHT", 12, 0)
    search:SetScript("OnTextChanged", function(self)
        addSearch = strtrim(self:GetText() or ""):lower()
        RenderAdd()
    end)
    search:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Search", 1, 1, 1)
        GameTooltip:AddLine("On the Sets tab, any text also offers a set of every spell whose name contains it.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    search:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local searchLabel = Label(ed, "search", "GameFontDisableSmall")
    searchLabel:SetPoint("BOTTOMLEFT", search, "TOPLEFT", 0, 0)
    frame.addList = List(ed, edW, 164)
    frame.addList:SetPoint("TOPLEFT", 4, -386)
    frame.addMore = Label(ed, "", "GameFontDisableSmall")
    frame.addMore:SetPoint("TOPLEFT", frame.addList, "BOTTOMLEFT", 0, -6)

    -- Remove
    local remove = Button(ed, "Remove pop-out", 130, function()
        if selected then Ed:ConfirmRemove(selected) end
    end)
    remove:SetPoint("BOTTOMRIGHT", 0, 0)

    StaticPopupDialogs["POPOUTBUTTONS_REMOVE"] = {
        text = "Remove the pop-out on %s?",
        button1 = YES or "Yes",
        button2 = NO or "No",
        OnAccept = function(_, slot)
            ns.Safe("remove pop-out", function()
                ns.Buttons:Remove(slot)
                if selected == slot then selected = nil end
                Ed:Render()
                ns.Print(ns.Slots:Label(slot) .. ": pop-out removed.")
            end)()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
end

---------------------------------------------------------------------------------------
-- Public functions
---------------------------------------------------------------------------------------

-- Open the window, optionally on one pop-out (slot key).
function Ed:Open(slot)
    if not frame then Create() end
    if slot then selected = slot end
    frame:Show()
    self:Render()
end

function Ed:Toggle()
    if frame and frame:IsShown() then frame:Hide() else self:Open() end
end

-- A pop-out changed somewhere else (drag and drop on the bar): redraw if it is shown.
function Ed:Changed(slot)
    if frame and frame:IsShown() then self:Render() end
end

-- Two slots swapped their pop-outs (Shift+drag on the bar): keep editing the same one.
function Ed:Moved(a, b)
    if selected == a then selected = b elseif selected == b then selected = a end
    self:Changed()
end

-- Ask, then remove the pop-out on a slot.
function Ed:ConfirmRemove(slot)
    if not frame then Create() end
    local dialog = StaticPopup_Show("POPOUTBUTTONS_REMOVE", ns.Slots:Label(slot))
    if dialog then dialog.data = slot end
end
