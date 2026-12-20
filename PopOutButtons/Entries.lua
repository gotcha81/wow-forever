-- PopOutButtons: what can go into a pop-out.
--
-- An entry is a small table saved in the pop-out's `entries` list:
--   { kind = "spell", id = spellID }
--   { kind = "item",  id = itemID }
--   { kind = "toy",   id = itemID }      a toy from the toy box
--   { kind = "mount", id = mountID }     cast through the mount's spell
--   { kind = "macro", name = "name" }    a general or character macro, by name
--   { kind = "set",   id = "..." }       a ready-made set that fills itself (see below)
--
-- Sets are expanded every time the pop-out is rebuilt, so they follow what you know:
--   "builtin:mage-teleports" / "builtin:mage-portals"
--       every known spell whose name starts like the game's "Teleport: Orgrimmar" /
--       "Portal: Orgrimmar" up to the colon. The prefix is read from the game, so it
--       works in every language.
--   "flyout:<id>"  every known spell in one of the game's own spellbook flyouts
--   "match:<text>" every known spell whose name contains the text
--
-- This file also builds the lists for the "Add" picker in the settings window and turns
-- whatever is on the mouse cursor into an entry (drag and drop).
--
-- All game calls go through small wrappers: the modern C_ API first, the older global
-- function as a fallback, so the addon keeps working if Forever has only one of them.

local _, ns = ...
local E = {}
ns.Entries = E

E.QUESTION_ICON = 134400 -- the game's question mark icon (INV_Misc_QuestionMark)

---------------------------------------------------------------------------------------
-- Game API wrappers
---------------------------------------------------------------------------------------

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return GetSpellInfo and (GetSpellInfo(id)) or nil
end

local function SpellIcon(id)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    return GetSpellTexture and GetSpellTexture(id) or nil
end

-- Known by this character (talents and overrides count as known).
local function SpellKnown(id)
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    if IsSpellKnownOrOverridesKnown and IsSpellKnownOrOverridesKnown(id) then return true end
    if IsSpellKnown and IsSpellKnown(id) then return true end
    return false
end

local function ItemName(id)
    if C_Item and C_Item.GetItemNameByID then return C_Item.GetItemNameByID(id) end
    return GetItemInfo and (GetItemInfo(id)) or nil
end

local function ItemIcon(id)
    if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
    return GetItemIcon and GetItemIcon(id) or nil
end

-- How many of the item you carry (bank not counted; charges counted).
local function ItemCount(id)
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id, false, true) or 0 end
    return GetItemCount and GetItemCount(id, false, true) or 0
end

-- The spell an item casts when used (nil = the item can't be used).
local function ItemSpell(id)
    if C_Item and C_Item.GetItemSpell then return C_Item.GetItemSpell(id) end
    return GetItemSpell and GetItemSpell(id) or nil
end

local function IsToy(id)
    if PlayerHasToy and PlayerHasToy(id) then return true end
    return C_ToyBox and C_ToyBox.GetToyInfo and C_ToyBox.GetToyInfo(id) ~= nil or false
end

local function ToyInfo(id) -- itemID, name, icon
    if C_ToyBox and C_ToyBox.GetToyInfo then return C_ToyBox.GetToyInfo(id) end
end

-- name, spellID, icon, isActive, isUsable, sourceType, isFavorite, isFactionSpecific,
-- faction, shouldHideOnChar, isCollected
local function MountInfo(id)
    if C_MountJournal and C_MountJournal.GetMountInfoByID then return C_MountJournal.GetMountInfoByID(id) end
end

local function MacroInfo(name) -- name, icon, body
    if GetMacroInfo and name then return GetMacroInfo(name) end
end

-- name, numSlots, isKnown of one of the game's spellbook flyouts.
local function FlyoutInfo(id)
    if GetFlyoutInfo then
        local name, _, numSlots, isKnown = GetFlyoutInfo(id)
        return name, numSlots or 0, isKnown
    end
    return nil, 0, false
end

-- Every known spell in a game flyout, as { id, name, icon } tables.
local function FlyoutSpells(id)
    local out = {}
    local _, numSlots = FlyoutInfo(id)
    if not GetFlyoutSlotInfo then return out end
    for slot = 1, numSlots do
        local spellID, _, isKnown, name = GetFlyoutSlotInfo(id, slot)
        if spellID and isKnown then
            out[#out + 1] = { id = spellID, name = name or SpellName(spellID) or "?", icon = SpellIcon(spellID) }
        end
    end
    return out
end

---------------------------------------------------------------------------------------
-- Spellbook scan (cached until SPELLS_CHANGED; Buttons.lua calls E:Invalidate()).
-- Gives every known, active (not passive) spell, including the spells inside the
-- game's flyouts (mage teleports sit in a flyout on retail-style clients), plus the
-- list of flyouts themselves.
---------------------------------------------------------------------------------------

local cache -- { spells = { {id, name, icon}, ... }, flyouts = { {id, name, icon}, ... } }

function E:Invalidate()
    cache = nil
end

local function Scan()
    if cache then return cache end
    local spells, flyouts, seen = {}, {}, {}
    local function AddSpell(id, name, icon)
        if id and not seen[id] then
            seen[id] = true
            spells[#spells + 1] = { id = id, name = name or SpellName(id) or "?", icon = icon or SpellIcon(id) }
        end
    end
    local function AddFlyout(id, name, icon)
        if not id then return end
        flyouts[#flyouts + 1] = { id = id, name = name or FlyoutInfo(id) or ("Flyout " .. id), icon = icon }
        for _, s in ipairs(FlyoutSpells(id)) do AddSpell(s.id, s.name, s.icon) end
    end

    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and Enum and Enum.SpellBookItemType then
        -- Modern spellbook API (retail 11.0 and later).
        local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local li = C_SpellBook.GetSpellBookSkillLineInfo(line)
            if li and not li.shouldHide and not li.offSpecID then
                for i = li.itemIndexOffset + 1, li.itemIndexOffset + li.numSpellBookItems do
                    local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
                    if item then
                        if item.itemType == Enum.SpellBookItemType.Spell and not item.isPassive and not item.isOffSpec then
                            AddSpell(item.spellID, item.name, item.iconID)
                        elseif item.itemType == Enum.SpellBookItemType.Flyout then
                            AddFlyout(item.actionID, item.name, item.iconID)
                        end
                    end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellBookItemInfo then
        -- Older spellbook API.
        local book = BOOKTYPE_SPELL or "spell"
        for tab = 1, GetNumSpellTabs() do
            local _, _, offset, numSpells, _, offSpec = GetSpellTabInfo(tab)
            if not offSpec or offSpec == 0 then
                for i = offset + 1, offset + numSpells do
                    local kind, id = GetSpellBookItemInfo(i, book)
                    local icon = GetSpellBookItemTexture and GetSpellBookItemTexture(i, book)
                    if kind == "SPELL" and not (IsPassiveSpell and IsPassiveSpell(i, book)) then
                        AddSpell(id, GetSpellBookItemName and GetSpellBookItemName(i, book), icon)
                    elseif kind == "FLYOUT" then
                        AddFlyout(id, nil, icon)
                    end
                end
            end
        end
    end
    table.sort(spells, function(a, b) return a.name < b.name end)
    cache = { spells = spells, flyouts = flyouts }
    return cache
end

---------------------------------------------------------------------------------------
-- Ready-made sets
---------------------------------------------------------------------------------------

-- Built-in sets. probe = spells whose name gives the prefix (the first one the game
-- knows by ID wins; your character doesn't need to know it).
local BUILTIN = {
    { key = "mage-teleports", label = "Mage teleports (all you know)", probe = { 3567, 3561, 3563, 3566, 3562, 3565 } },
    { key = "mage-portals",   label = "Mage portals (all you know)",   probe = { 11417, 10059, 11418, 11420, 11416, 11419 } },
}
local builtinByKey = {}
for _, b in ipairs(BUILTIN) do builtinByKey[b.key] = b end

-- "Teleport:" from "Teleport: Orgrimmar" (lower case), or nil if no probe spell has a name.
local function BuiltinPrefix(b)
    for _, id in ipairs(b.probe) do
        local name = SpellName(id)
        local prefix = name and name:match("^(.-:)")
        if prefix then return prefix:lower() end
    end
end

-- A readable name for a set id.
function E:SetLabel(id)
    local kind, arg = tostring(id):match("^(%a+):(.*)$")
    if kind == "builtin" and builtinByKey[arg] then return builtinByKey[arg].label end
    if kind == "flyout" then
        local name = FlyoutInfo(tonumber(arg))
        return (name or ("Spell group " .. arg)) .. " (all you know)"
    end
    if kind == "match" then return ('Spells named "%s"'):format(arg) end
    return "Unknown set"
end

-- The spells a set gives right now, as { id, name, icon } tables, sorted by name.
function E:SetSpells(id)
    local kind, arg = tostring(id):match("^(%a+):(.*)$")
    local out = {}
    if kind == "flyout" then
        out = FlyoutSpells(tonumber(arg) or 0)
    elseif kind == "builtin" or kind == "match" then
        local prefix, text
        if kind == "builtin" then
            local b = builtinByKey[arg]
            prefix = b and BuiltinPrefix(b)
            if not prefix then return out end
        else
            text = arg:lower()
            if text == "" then return out end
        end
        for _, s in ipairs(Scan().spells) do
            local name = s.name:lower()
            if (prefix and name:sub(1, #prefix) == prefix) or (text and name:find(text, 1, true)) then
                out[#out + 1] = s
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

---------------------------------------------------------------------------------------
-- Entries: name, icon, tooltip, usable, cooldown, count, secure attributes
---------------------------------------------------------------------------------------

-- A short text for an entry's kind (for the settings window).
function E:KindLabel(e)
    return ({ spell = "Spell", item = "Item", toy = "Toy", mount = "Mount", macro = "Macro", set = "Set" })[e.kind] or "?"
end

function E:Name(e)
    if e.kind == "spell" then return SpellName(e.id) or ("Spell " .. tostring(e.id)) end
    if e.kind == "item" then return ItemName(e.id) or ("Item " .. tostring(e.id)) end
    if e.kind == "toy" then
        local _, name = ToyInfo(e.id)
        return name or ItemName(e.id) or ("Toy " .. tostring(e.id))
    end
    if e.kind == "mount" then return (MountInfo(e.id)) or ("Mount " .. tostring(e.id)) end
    if e.kind == "macro" then return e.name or "?" end
    if e.kind == "set" then return self:SetLabel(e.id) end
    return "?"
end

function E:Icon(e)
    local icon
    if e.kind == "spell" then icon = SpellIcon(e.id)
    elseif e.kind == "item" then icon = ItemIcon(e.id)
    elseif e.kind == "toy" then icon = select(3, ToyInfo(e.id)) or ItemIcon(e.id)
    elseif e.kind == "mount" then icon = select(3, MountInfo(e.id))
    elseif e.kind == "macro" then icon = select(2, MacroInfo(e.name))
    elseif e.kind == "set" then
        local first = self:SetSpells(e.id)[1]
        icon = first and first.icon
    end
    return icon or self.QUESTION_ICON
end

-- Can the entry be used by this character at all? (Unusable ones are shown greyed out.)
function E:Usable(e)
    if e.kind == "spell" then return SpellKnown(e.id) end
    if e.kind == "item" then return ItemCount(e.id) > 0 end
    if e.kind == "toy" then return not PlayerHasToy or PlayerHasToy(e.id) end
    if e.kind == "mount" then
        local info = { MountInfo(e.id) }
        return info[11] ~= false and info[10] ~= true
    end
    if e.kind == "macro" then return MacroInfo(e.name) ~= nil end
    return true
end

-- The number shown in the corner (items only), or nil.
function E:Count(e)
    if e.kind == "item" then return ItemCount(e.id) end
    return nil
end

-- start, duration, enabled of the entry's cooldown, or nil. The values may be secret
-- on Forever (see the repo's notes): the caller only passes them on to the cooldown
-- widget, never does maths on them.
function E:Cooldown(e)
    local spellID = (e.kind == "spell" and e.id) or (e.kind == "mount" and select(2, MountInfo(e.id)))
    if spellID then
        if C_Spell and C_Spell.GetSpellCooldown then
            local cd = C_Spell.GetSpellCooldown(spellID)
            if cd then return cd.startTime, cd.duration, cd.isEnabled end
        elseif GetSpellCooldown then
            return GetSpellCooldown(spellID)
        end
    elseif e.kind == "item" or e.kind == "toy" then
        if C_Container and C_Container.GetItemCooldown then return C_Container.GetItemCooldown(e.id) end
        if GetItemCooldown then return GetItemCooldown(e.id) end
    end
    return nil
end

-- Fill the game tooltip for an entry (the caller has set the owner).
function E:SetTooltip(e)
    local tt = GameTooltip
    if e.kind == "spell" then tt:SetSpellByID(e.id)
    elseif e.kind == "item" then tt:SetItemByID(e.id)
    elseif e.kind == "toy" then
        if tt.SetToyByItemID then tt:SetToyByItemID(e.id) else tt:SetItemByID(e.id) end
    elseif e.kind == "mount" then
        local spellID = select(2, MountInfo(e.id))
        if spellID then tt:SetSpellByID(spellID) else tt:SetText(self:Name(e)) end
    else
        tt:SetText(self:Name(e), 1, 1, 1)
        if e.kind == "macro" then tt:AddLine("Macro", 0.7, 0.7, 0.7) end
    end
end

-- The secure attributes a button needs to use an entry. Only called out of combat.
-- Clears whatever the button did before.
local ATTRIBUTES = { "type", "spell", "item", "toy", "macro", "macrotext" }
function E:ApplyAttributes(button, e)
    for _, a in ipairs(ATTRIBUTES) do button:SetAttribute(a, nil) end
    if not e then return end
    if e.kind == "spell" then
        button:SetAttribute("type", "spell")
        button:SetAttribute("spell", e.id)
    elseif e.kind == "mount" then
        local spellID = select(2, MountInfo(e.id))
        if spellID then
            button:SetAttribute("type", "spell")
            button:SetAttribute("spell", spellID)
        end
    elseif e.kind == "item" then
        button:SetAttribute("type", "item")
        button:SetAttribute("item", "item:" .. e.id)
    elseif e.kind == "toy" then
        button:SetAttribute("type", "toy")
        button:SetAttribute("toy", e.id)
    elseif e.kind == "macro" then
        button:SetAttribute("type", "macro")
        button:SetAttribute("macro", e.name)
    end
end

-- A string that is the same for the same entry (to drop duplicates).
function E:Key(e)
    return tostring(e.kind) .. ":" .. tostring(e.id or e.name)
end

-- The buttons a pop-out shows: sets expanded into their spells, duplicates removed.
-- Hand-picked entries are kept even if unusable (shown greyed out); sets only give
-- spells you know.
-- Returns the list, plus a second list: for each button, the position in `entries` it
-- came from (several buttons share one position when they come from a set). Dragging
-- a button in the row uses that to move or remove the right saved entry.
function E:Expand(entries)
    local out, from, seen = {}, {}, {}
    local function Add(e, index)
        local k = self:Key(e)
        if not seen[k] then
            seen[k] = true
            out[#out + 1] = e
            from[#from + 1] = index
        end
    end
    for index, e in ipairs(entries or {}) do
        if e.kind == "set" then
            for _, s in ipairs(self:SetSpells(e.id)) do Add({ kind = "spell", id = s.id }, index) end
        else
            Add(e, index)
        end
    end
    return out, from
end

-- Is a saved entry well formed? (Saved data could have been edited by hand.)
function E:Valid(e)
    if type(e) ~= "table" then return false end
    if e.kind == "macro" then return type(e.name) == "string" and e.name ~= "" end
    if e.kind == "set" then return type(e.id) == "string" end
    return (e.kind == "spell" or e.kind == "item" or e.kind == "toy" or e.kind == "mount") and type(e.id) == "number"
end

---------------------------------------------------------------------------------------
-- Drag and drop: whatever is on the mouse cursor as an entry (nil if it can't be used).
---------------------------------------------------------------------------------------

function E:FromCursor()
    if not GetCursorInfo then return nil end
    local kind, a, b, c = GetCursorInfo()
    if kind == "spell" then
        -- "spell", spellbook index, book type, spellID
        local id = c
        if not id and GetSpellBookItemInfo then id = select(2, GetSpellBookItemInfo(a, b)) end
        return id and { kind = "spell", id = id } or nil
    elseif kind == "item" then
        if IsToy(a) then return { kind = "toy", id = a } end
        return { kind = "item", id = a }
    elseif kind == "macro" then
        local name = GetMacroInfo and GetMacroInfo(a)
        return name and { kind = "macro", name = name } or nil
    elseif kind == "mount" then
        -- The first value is the mount ID on current clients; older clients gave the
        -- mount journal's list position, so try that too.
        if MountInfo(a) then return { kind = "mount", id = a } end
        local id = C_MountJournal and C_MountJournal.GetDisplayedMountID and C_MountJournal.GetDisplayedMountID(a)
        return id and MountInfo(id) and { kind = "mount", id = id } or nil
    elseif kind == "flyout" then
        -- One of the game's spellbook flyouts (e.g. the mage Teleport group): add it as a set.
        return { kind = "set", id = "flyout:" .. tostring(a) }
    end
    return nil
end

---------------------------------------------------------------------------------------
-- Lists for the "Add" picker in the settings window. Each returns rows:
--   { entry = {...}, name = "text", icon = icon, note = "small grey text" or nil }
-- search: lower-case text the name must contain ("" = everything).
---------------------------------------------------------------------------------------

local function Matches(name, search)
    return search == "" or (name or ""):lower():find(search, 1, true) ~= nil
end

local function SortRows(rows)
    table.sort(rows, function(a, b) return a.name < b.name end)
    return rows
end

function E:ListSpells(search)
    local rows = {}
    for _, s in ipairs(Scan().spells) do
        if Matches(s.name, search) then
            rows[#rows + 1] = { entry = { kind = "spell", id = s.id }, name = s.name, icon = s.icon }
        end
    end
    return rows
end

-- Items in your bags that can be used (they have a "Use:" spell).
function E:ListItems(search)
    local rows, seen = {}, {}
    if not (C_Container and C_Container.GetContainerNumSlots) then return rows end
    local lastBag = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + 1
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id and not seen[id] then
                seen[id] = true
                local name = ItemName(id) or (info.hyperlink and info.hyperlink:match("%[(.-)%]"))
                if name and ItemSpell(id) and Matches(name, search) then
                    rows[#rows + 1] = { entry = { kind = "item", id = id }, name = name, icon = info.iconFileID or ItemIcon(id) }
                end
            end
        end
    end
    return SortRows(rows)
end

-- Toys you own. The game only hands out the toys its Toy Box filter shows, so if a toy
-- is missing, check the Toy Box filters (Collections > Toy Box).
function E:ListToys(search)
    local rows = {}
    if not (C_ToyBox and C_ToyBox.GetNumFilteredToys and C_ToyBox.GetToyFromIndex) then return rows end
    for i = 1, C_ToyBox.GetNumFilteredToys() do
        local id = C_ToyBox.GetToyFromIndex(i)
        if id and id > 0 and (not PlayerHasToy or PlayerHasToy(id)) then
            local _, name, icon = ToyInfo(id)
            if name and Matches(name, search) then
                rows[#rows + 1] = { entry = { kind = "toy", id = id }, name = name, icon = icon }
            end
        end
    end
    return SortRows(rows)
end

-- Mounts you have collected that this character can use.
function E:ListMounts(search)
    local rows = {}
    if not (C_MountJournal and C_MountJournal.GetMountIDs) then return rows end
    for _, id in ipairs(C_MountJournal.GetMountIDs()) do
        local name, _, icon, _, _, _, _, _, _, hide, collected = MountInfo(id)
        if name and collected and not hide and Matches(name, search) then
            rows[#rows + 1] = { entry = { kind = "mount", id = id }, name = name, icon = icon }
        end
    end
    return SortRows(rows)
end

-- General macros (1-120) and this character's macros (121 and up).
function E:ListMacros(search)
    local rows = {}
    if not (GetNumMacros and GetMacroInfo) then return rows end
    local general, perChar = GetNumMacros()
    local first = MAX_ACCOUNT_MACROS or 120
    local function Add(index, note)
        local name, icon = GetMacroInfo(index)
        if name and Matches(name, search) then
            rows[#rows + 1] = { entry = { kind = "macro", name = name }, name = name, icon = icon, note = note }
        end
    end
    for i = 1, general or 0 do Add(i, "general") end
    for i = first + 1, first + (perChar or 0) do Add(i, "character") end
    return SortRows(rows)
end

-- Ready-made sets: the built-in ones, every flyout in your spellbook, and (when there
-- is search text) "spells named <text>".
function E:ListSets(search)
    local rows = {}
    local function Add(id)
        local spells = self:SetSpells(id)
        rows[#rows + 1] = { entry = { kind = "set", id = id }, name = self:SetLabel(id),
                            icon = spells[1] and spells[1].icon or self.QUESTION_ICON,
                            note = ("%d known"):format(#spells) }
    end
    for _, b in ipairs(BUILTIN) do
        if BuiltinPrefix(b) and Matches(b.label, search) then Add("builtin:" .. b.key) end
    end
    for _, f in ipairs(Scan().flyouts) do
        if Matches(f.name, search) then Add("flyout:" .. f.id) end
    end
    if search ~= "" then Add("match:" .. search) end
    return rows
end
