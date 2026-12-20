-- PopOutButtons: the secure pop-out buttons on top of the game's action bar slots.
--
-- How it fits together, for one pop-out on slot S (a game button such as
-- MultiBarBottomLeftButton5):
--
--   main    "PopOutButtons_S", a CheckButton that looks like an action button and
--           covers S exactly. It is parented to S's bar (not to S itself) so it follows
--           the bar's position, scale, fading and hiding (Edit Mode, vehicles), but does
--           not vanish when the game hides an EMPTY slot. Clicking it, or pressing S's
--           keybind, runs a secure snippet that shows / hides the flyout, so this works
--           in combat too.
--   flyout  a protected frame holding the row of buttons; shown / hidden by `main`.
--   buttons SecureActionButtons in the flyout, one per entry (spell, item, ...). After
--           one is clicked a secure wrapper closes the flyout again.
--
-- Combat: the game only lets addons create, move or change secure buttons out of combat.
-- Opening, closing and using the pop-out work in combat; any change (new entries, new
-- icon, learned spells) is applied right after combat (ns.OutOfCombat).
-- Secure frames can't be deleted: a removed pop-out's frames are hidden and kept for
-- reuse if a pop-out is made on the same slot again.

local ADDON_NAME, ns = ...
local B = {}
ns.Buttons = B

local E -- ns.Entries, set in Init (Entries.lua loads before this file, but keep it explicit)

B.pops = {}            -- slot key -> { slot, main, flyout, buttons = {}, bg }
local bindOwner        -- frame that owns our keybind overrides
local GAP = 4          -- pixels between buttons in the row

local DIRECTIONS = { UP = true, DOWN = true, LEFT = true, RIGHT = true }

---------------------------------------------------------------------------------------
-- Flyout arrow (the small triangle on the edge of the main button, like the game's
-- own flyout buttons). Our own art, Media/Arrow.tga (made by tools/make_arrow_texture.py):
-- a gold triangle pointing up. 0.1.0 used the game's flyout arrow atlas, but on Forever
-- it came out as a big triangle over the whole icon. Other directions turn the texture
-- by swapping its corner coordinates (8-value SetTexCoord), so it is never stretched.
---------------------------------------------------------------------------------------

local ARROW = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Arrow"
local ARROW_LONG, ARROW_SHORT = 12, 6 -- pixels; the art is 2:1
local ARROW_INSET = 1                 -- how far inside the button edge the arrow sits

-- Point the arrow `dir` and place it on that edge of the main button.
local function PlaceArrow(arrow, main, dir)
    arrow:SetTexture(ARROW)
    arrow:ClearAllPoints()
    if dir == "UP" then
        arrow:SetSize(ARROW_LONG, ARROW_SHORT)
        arrow:SetTexCoord(0, 0, 0, 1, 1, 0, 1, 1)
        arrow:SetPoint("TOP", main, "TOP", 0, -ARROW_INSET)
    elseif dir == "DOWN" then
        arrow:SetSize(ARROW_LONG, ARROW_SHORT)
        arrow:SetTexCoord(1, 1, 1, 0, 0, 1, 0, 0)
        arrow:SetPoint("BOTTOM", main, "BOTTOM", 0, ARROW_INSET)
    elseif dir == "LEFT" then
        arrow:SetSize(ARROW_SHORT, ARROW_LONG)
        arrow:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
        arrow:SetPoint("LEFT", main, "LEFT", ARROW_INSET, 0)
    else -- RIGHT
        arrow:SetSize(ARROW_SHORT, ARROW_LONG)
        arrow:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
        arrow:SetPoint("RIGHT", main, "RIGHT", -ARROW_INSET, 0)
    end
end

---------------------------------------------------------------------------------------
-- Icons. The saved icon may be a file ID (number), a texture path, or a bare icon
-- name like "INV_Misc_Rune_01" (then it is looked up in Interface\Icons).
---------------------------------------------------------------------------------------

function B:ResolveIcon(icon)
    if type(icon) == "number" then return icon end
    if type(icon) == "string" and icon ~= "" then
        local n = tonumber(icon)
        if n then return n end
        if not icon:find("[\\/]") then return "Interface\\Icons\\" .. icon end
        return icon
    end
    return nil
end

-- The icon the main button shows: the chosen one, else the first entry's, else "?".
function B:MainIcon(def)
    local icon = self:ResolveIcon(def.icon)
    if icon then return icon end
    local first = E:Expand(def.entries)[1]
    return first and E:Icon(first) or E.QUESTION_ICON
end

---------------------------------------------------------------------------------------
-- Visual updates (safe in combat: no secure changes). Cooldown values can be secret
-- numbers on Forever, so they go straight to the widget inside pcall, no maths.
---------------------------------------------------------------------------------------

local function UpdateCooldown(button, e)
    local cd = button.cooldown
    if not cd then return end
    local ok, start, duration, enabled = pcall(E.Cooldown, E, e)
    if not ok or start == nil then
        if cd.Clear then cd:Clear() end
        return
    end
    if CooldownFrame_Set and pcall(CooldownFrame_Set, cd, start, duration, enabled) then return end
    pcall(cd.SetCooldown, cd, start, duration)
end

-- Refresh icon colour, count and cooldown of one button in the row.
local function UpdateButton(button)
    local e = button.entry
    if not e then return end
    local okUse, usable = pcall(E.Usable, E, e)
    button.icon:SetDesaturated(okUse and not usable)
    button.icon:SetVertexColor(1, 1, 1)
    if button.Count then
        local okCount, n = pcall(E.Count, E, e)
        if okCount and type(n) == "number" and not (issecretvalue and issecretvalue(n)) then
            button.Count:SetText(n ~= 1 and tostring(n) or "")
        else
            button.Count:SetText("")
        end
    end
    UpdateCooldown(button, e)
end

-- Refresh every button of the pop-outs that are open right now.
function B:UpdateOpen()
    for _, p in pairs(self.pops) do
        if p.flyout:IsShown() then
            for _, b in ipairs(p.buttons) do
                if b:IsShown() then UpdateButton(b) end
            end
        end
    end
end

---------------------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------------------

local function MainOnEnter(main)
    local p = B.pops[main.slot]
    local def = ns.char.popouts[main.slot]
    if not (p and def) then return end
    GameTooltip:SetOwner(main, "ANCHOR_RIGHT")
    GameTooltip:SetText(def.title ~= "" and def.title or "Pop-out", 1, 0.82, 0)
    local n = #E:Expand(def.entries)
    if n == 0 then
        GameTooltip:AddLine("Empty: drag a spell, item, toy, mount or macro here", 1, 1, 1, true)
    else
        GameTooltip:AddLine(("%d button%s"):format(n, n == 1 and "" or "s"), 0.8, 0.8, 0.8)
    end
    GameTooltip:AddLine("Click: open / close", 0.6, 0.8, 1)
    GameTooltip:AddLine("Drag something here: add it", 0.6, 0.8, 1)
    GameTooltip:AddLine("Shift+Alt right-click: edit or remove", 0.6, 0.8, 1)
    GameTooltip:Show()
end

local function ButtonOnEnter(button)
    if not button.entry then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    E:SetTooltip(button.entry)
    GameTooltip:Show()
end

local function HideTooltip() GameTooltip:Hide() end

---------------------------------------------------------------------------------------
-- Drag and drop onto the main button: add what is on the cursor to the pop-out.
---------------------------------------------------------------------------------------

function B:AddEntry(slot, e)
    local def = ns.char.popouts[slot]
    if not (def and e) then return false end
    local key = E:Key(e)
    for _, old in ipairs(def.entries) do
        if E:Key(old) == key then
            ns.Print(E:Name(e) .. " is already in this pop-out.")
            return false
        end
    end
    def.entries[#def.entries + 1] = e
    self:Refresh(slot)
    if ns.Editor then ns.Editor:Changed(slot) end
    return true
end

local function MainOnReceiveDrag(main)
    if not GetCursorInfo() then return end
    local e = E:FromCursor()
    if not e then
        ns.Print("that can't go into a pop-out (spells, items, toys, mounts, macros and spellbook groups can).")
        return
    end
    ClearCursor()
    if B:AddEntry(main.slot, e) then
        ns.Print(("added %s%s"):format(E:Name(e), InCombatLockdown() and " (shows after combat)" or ""))
    end
end

---------------------------------------------------------------------------------------
-- Creating the frames (out of combat only)
---------------------------------------------------------------------------------------

-- The secure snippet run when the main button is clicked or its keybind is pressed.
-- Keybinds arrive as the made-up mouse button "Keybind" (see ApplyBindings) and act on
-- key DOWN; mouse clicks act on button UP. Both directions are registered so a keybind
-- works whatever the game's "cast on key down" option is; the other half is ignored.
local TOGGLE_SNIPPET = [=[
    if button == "Keybind" then
        if not down then return end
    elseif down then
        return
    end
    local flyout = self:GetFrameRef("flyout")
    if flyout:IsShown() then flyout:Hide() else flyout:Show() end
]=]

-- Runs before a row button's own click: on the UP half (after the action has fired,
-- whichever half the game uses for it) ask for the post snippet, which closes the row.
local CLOSE_PRE = [=[ if not down then return nil, "close" end ]=]
local CLOSE_POST = [=[ owner:GetFrameRef("flyout"):Hide() ]=]

local function CreatePop(slot)
    local blizz = ns.Slots:Button(slot)
    if not blizz then return nil end
    local name = "PopOutButtons_" .. slot
    local parent = blizz:GetParent() or UIParent

    -- Inherit order matters: the secure template comes LAST so its OnClick wins.
    local main = CreateFrame("CheckButton", name, parent, "ActionButtonTemplate, SecureHandlerClickTemplate")
    main.slot = slot
    main:RegisterForClicks("AnyUp", "AnyDown")
    main:SetAttribute("_onclick", TOGGLE_SNIPPET)
    main:SetScript("OnEnter", MainOnEnter)
    main:SetScript("OnLeave", HideTooltip)
    main:SetScript("OnReceiveDrag", MainOnReceiveDrag)
    main:HookScript("OnMouseUp", function(self)
        if GetCursorInfo() then MainOnReceiveDrag(self) end
    end)
    -- A CheckButton flips its checked look on every click; keep it in step with the row.
    main:SetScript("PostClick", function(self) self:SetChecked(self.flyout:IsShown()) end)
    if main.Name then main.Name:SetText("") end

    main.arrow = main:CreateTexture(nil, "OVERLAY", nil, 2)

    local flyout = CreateFrame("Frame", name .. "Flyout", main, "SecureFrameTemplate")
    flyout:SetAllPoints(main)
    flyout:Hide()
    flyout:SetScript("OnShow", function()
        main:SetChecked(true)
        B:UpdateOpen()
    end)
    flyout:SetScript("OnHide", function() main:SetChecked(false) end)
    main.flyout = flyout
    main:SetFrameRef("flyout", flyout)

    -- A dark strip behind the row, like the game's flyouts.
    local bg = flyout:CreateTexture(nil, "BACKGROUND")
    bg:SetColorTexture(0, 0, 0, 0.55)

    return { slot = slot, main = main, flyout = flyout, buttons = {}, bg = bg }
end

-- Row button number i of a pop-out (created on first use).
local function GetButton(p, i)
    local b = p.buttons[i]
    if b then return b end
    b = CreateFrame("CheckButton", p.main:GetName() .. "Button" .. i, p.flyout, "ActionButtonTemplate, SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetScript("OnEnter", ButtonOnEnter)
    b:SetScript("OnLeave", HideTooltip)
    b:SetScript("PostClick", function(self) self:SetChecked(false) end)
    if b.HotKey then b.HotKey:SetText("") end
    if b.Name then b.Name:SetText("") end
    SecureHandlerWrapScript(b, "OnClick", p.main, CLOSE_PRE, CLOSE_POST)
    p.buttons[i] = b
    return b
end

---------------------------------------------------------------------------------------
-- Layout (out of combat only)
---------------------------------------------------------------------------------------

-- Place the main button on its slot, set its icon / arrow / keybind text, and build
-- the row from the pop-out's entries.
local function Layout(p, def)
    local blizz = ns.Slots:Button(p.slot)
    local main, flyout = p.main, p.flyout
    main:ClearAllPoints()
    main:SetAllPoints(blizz)
    main:SetFrameStrata(blizz:GetFrameStrata())
    main:SetFrameLevel(blizz:GetFrameLevel() + 10)
    main:Show()

    main.icon:SetTexture(B:MainIcon(def))
    local dir = DIRECTIONS[def.direction] and def.direction or "UP"
    PlaceArrow(main.arrow, main, dir)

    if main.HotKey then
        local key = ns.Slots:Keys(p.slot)[1]
        main.HotKey:SetText(key and GetBindingText and GetBindingText(key, true) or "")
    end

    -- Buttons in the row are the size of the slot (in the main button's own scale).
    local size = main:GetWidth()
    if not size or size < 10 then size = blizz:GetWidth() or 45 end
    if size < 10 then size = 45 end

    local entries = E:Expand(def.entries)
    local prev
    for i, e in ipairs(entries) do
        local b = GetButton(p, i)
        b.entry = e
        E:ApplyAttributes(b, e)
        b.icon:SetTexture(E:Icon(e))
        b:SetSize(size, size)
        b:ClearAllPoints()
        local anchor = prev or main
        local gap = prev and GAP or (GAP + 2)
        if dir == "UP" then
            b:SetPoint("BOTTOM", anchor, "TOP", 0, gap)
        elseif dir == "DOWN" then
            b:SetPoint("TOP", anchor, "BOTTOM", 0, -gap)
        elseif dir == "LEFT" then
            b:SetPoint("RIGHT", anchor, "LEFT", -gap, 0)
        else
            b:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
        end
        b:Show()
        prev = b
    end
    -- Hide (and disarm) buttons left over from a longer list.
    for i = #entries + 1, #p.buttons do
        local b = p.buttons[i]
        b.entry = nil
        E:ApplyAttributes(b, nil)
        b:Hide()
    end

    -- Background strip from the first to the last button.
    local bg = p.bg
    bg:ClearAllPoints()
    if #entries > 0 then
        local first, last = p.buttons[1], p.buttons[#entries]
        local tl, br = first, last
        if dir == "UP" or dir == "LEFT" then tl, br = last, first end
        bg:SetPoint("TOPLEFT", tl, "TOPLEFT", -3, 3)
        bg:SetPoint("BOTTOMRIGHT", br, "BOTTOMRIGHT", 3, -3)
        bg:Show()
    else
        bg:Hide()
    end

    if flyout:IsShown() then B:UpdateOpen() end
end

---------------------------------------------------------------------------------------
-- Keybinds: the slot's own keys click our main button instead (override bindings,
-- set out of combat, dropped again when the pop-out is removed).
---------------------------------------------------------------------------------------

function B:ApplyBindings()
    ns.OutOfCombat("bindings", function()
        ClearOverrideBindings(bindOwner)
        for slot, p in pairs(self.pops) do
            if ns.char.popouts[slot] and p.main:IsShown() then
                for _, key in ipairs(ns.Slots:Keys(slot)) do
                    SetOverrideBindingClick(bindOwner, false, key, p.main:GetName(), "Keybind")
                end
            end
        end
    end)
end

---------------------------------------------------------------------------------------
-- Public functions
---------------------------------------------------------------------------------------

-- Build or rebuild one pop-out from its saved settings (or hide it if it was removed).
-- During combat the work waits until combat ends. Returns true if done now.
function B:Refresh(slot)
    return ns.OutOfCombat("refresh:" .. slot, function()
        local def = ns.char.popouts[slot]
        local p = self.pops[slot]
        if not def then
            if p then
                p.flyout:Hide()
                p.main:Hide()
            end
        else
            if not p then
                p = CreatePop(slot)
                if not p then return end -- this client has no such slot
                self.pops[slot] = p
            end
            Layout(p, def)
        end
        self:ApplyBindings()
    end)
end

-- Rebuild every pop-out (after login, learning spells, Edit Mode changes ...).
function B:RefreshAll()
    for slot in pairs(ns.char.popouts) do self:Refresh(slot) end
    for slot in pairs(self.pops) do
        if not ns.char.popouts[slot] then self:Refresh(slot) end
    end
end

-- Make a new, empty pop-out on a slot. Returns its settings table.
function B:Create(slot)
    local def = ns.char.popouts[slot]
    if def then return def end
    def = { title = "", icon = nil, direction = "UP", entries = {} }
    ns.char.popouts[slot] = def
    self:Refresh(slot)
    return def
end

function B:Remove(slot)
    ns.char.popouts[slot] = nil
    self:Refresh(slot)
end

-- Close every open pop-out (out of combat only; in combat a click closes it).
function B:CloseAll()
    if InCombatLockdown() then return end
    for _, p in pairs(self.pops) do p.flyout:Hide() end
end

-- Is the mouse over a pop-out's main button or one of its row buttons?
local function MouseOverPop(p)
    if p.main:IsMouseOver() then return true end
    for _, b in ipairs(p.buttons) do
        if b:IsShown() and b:IsMouseOver() then return true end
    end
    return false
end

---------------------------------------------------------------------------------------
-- Start-up and events
---------------------------------------------------------------------------------------

-- Delay rebuilds a little so a burst of events (learning several spells, bag sorting)
-- causes one rebuild, not dozens.
local pendingRefresh = false
local function RefreshSoon()
    if pendingRefresh then return end
    pendingRefresh = true
    C_Timer.After(0.3, function()
        pendingRefresh = false
        ns.Safe("rebuild pop-outs", function() B:RefreshAll() end)()
    end)
end

local REBUILD_EVENTS = {
    SPELLS_CHANGED = true, LEARNED_SPELL_IN_TAB = true, PLAYER_SPECIALIZATION_CHANGED = true,
    UPDATE_MACROS = true, NEW_MOUNT_ADDED = true, TOYS_UPDATED = true, NEW_TOY_ADDED = true,
    EDIT_MODE_LAYOUTS_UPDATED = true,
}
local VISUAL_EVENTS = {
    SPELL_UPDATE_COOLDOWN = true, BAG_UPDATE_COOLDOWN = true, ACTIONBAR_UPDATE_COOLDOWN = true,
    BAG_UPDATE_DELAYED = true, SPELL_UPDATE_USABLE = true,
}

function B:Init()
    E = ns.Entries
    bindOwner = CreateFrame("Frame", "PopOutButtonsBindings", UIParent)

    -- Drop saved pop-outs on slots that don't exist, and bad entries.
    for slot, def in pairs(ns.char.popouts) do
        if not ns.Slots:IsSlot(slot) or type(def) ~= "table" then
            ns.char.popouts[slot] = nil
        else
            if type(def.entries) ~= "table" then def.entries = {} end
            for i = #def.entries, 1, -1 do
                if not E:Valid(def.entries[i]) then table.remove(def.entries, i) end
            end
            if type(def.title) ~= "string" then def.title = "" end
            if not DIRECTIONS[def.direction] then def.direction = "UP" end
        end
    end

    local events = CreateFrame("Frame")
    for event, on in pairs(REBUILD_EVENTS) do if on then pcall(events.RegisterEvent, events, event) end end
    for event in pairs(VISUAL_EVENTS) do pcall(events.RegisterEvent, events, event) end
    events:RegisterEvent("UPDATE_BINDINGS")
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED") -- item names/icons arrive late after login
    pcall(events.RegisterEvent, events, "GLOBAL_MOUSE_DOWN")
    events:SetScript("OnEvent", ns.Safe("pop-out events", function(_, event, arg1)
        if REBUILD_EVENTS[event] then
            if event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_TAB" or event == "PLAYER_SPECIALIZATION_CHANGED" then
                E:Invalidate()
            end
            RefreshSoon()
        elseif event == "GET_ITEM_INFO_RECEIVED" then
            -- Other addons (auction scans) make this fire thousands of times: only
            -- rebuild when the item is one of ours.
            for _, def in pairs(ns.char.popouts) do
                for _, e in ipairs(def.entries) do
                    if (e.kind == "item" or e.kind == "toy") and e.id == arg1 then return RefreshSoon() end
                end
            end
        elseif VISUAL_EVENTS[event] then
            B:UpdateOpen()
        elseif event == "UPDATE_BINDINGS" then
            B:RefreshAll() -- keybind text on the buttons + the override bindings
        elseif event == "GLOBAL_MOUSE_DOWN" then
            -- Out of combat a click anywhere else closes an open row (like the game's
            -- flyouts). In combat that isn't allowed; click the main button instead.
            if InCombatLockdown() then return end
            for _, p in pairs(B.pops) do
                if p.flyout:IsShown() and not MouseOverPop(p) then p.flyout:Hide() end
            end
        end
    end))

    self:RefreshAll()
end
