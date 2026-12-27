-- Forever Quest Item Info: where the quest facts come from.
--
-- QuestieDB (a required dependency) knows every Forever quest: its name, level,
-- objectives, the items it needs, what it unlocks next, and which items start a
-- quest. It is read at runtime through its public API (GetLibQuestieDB); none of
-- its data is copied into this addon. Every read is protected, so a QuestieDB
-- update that changes something only makes us show less, never error.
--
-- Your own progress (quest done, in your log) comes from the game itself, see
-- Status.lua.

local ADDON_NAME, ns = ...

local D = {}
ns.Data = D

-- The QuestieDB contract this was written against. Contract 7 is the current one
-- (QuestieDB 1.1.17); QuestieDB supports older contracts too, so a newer
-- QuestieDB keeps working until it drops this one.
local CONTRACT = 7
-- The LibQuestieDB global serves contract 5 (for older addons); used only when
-- GetLibQuestieDB is missing, i.e. an old QuestieDB.
local GLOBAL_CONTRACT = 5

-- Race bitmasks (Classic race IDs), used when QuestieDB doesn't give its own.
local ALLIANCE_RACES = 1 + 4 + 8 + 64 + 1024 -- Human, Dwarf, Night Elf, Gnome, Draenei
local HORDE_RACES    = 2 + 16 + 32 + 128 + 512 -- Orc, Undead, Tauren, Troll, Blood Elf

local band = bit and bit.band

D.ready = false   -- true once QuestieDB answered our contract
D.problem = nil   -- why not, for /qii status

function D:Init()
    local lib, message
    if type(_G.GetLibQuestieDB) == "function" then
        local ok, a, b = pcall(_G.GetLibQuestieDB, CONTRACT, ADDON_NAME)
        if ok then lib, message = a, b else message = tostring(a) end
    elseif type(_G.LibQuestieDB) == "table" and type(_G.LibQuestieDB.RequireContract) == "function" then
        local ok, good = pcall(_G.LibQuestieDB.RequireContract, GLOBAL_CONTRACT, ADDON_NAME)
        if ok and good then lib = _G.LibQuestieDB else message = "QuestieDB is too old or too new" end
    else
        message = "QuestieDB is not loaded"
    end
    if type(lib) ~= "table" or type(lib.Quest) ~= "table" or type(lib.Item) ~= "table" then
        self.problem = message or "QuestieDB did not answer"
        ns.Print("|cffff8040can't read QuestieDB (" .. self.problem .. "). Quest item lines are off.|r")
        return
    end
    self.lib = lib
    self.ready = true
end

local function SafeGet(entity, id, field)
    if type(entity) ~= "table" or type(entity.Get) ~= "function" then return nil end
    local ok, value = pcall(entity.Get, id, field)
    if ok then return value end
    return nil
end

-- One field of a quest or item, or nil.
function D:Quest(id, field) return self.lib and SafeGet(self.lib.Quest, id, field) end
function D:Item(id, field)  return self.lib and SafeGet(self.lib.Item, id, field) end

local function AllIds(entity)
    if type(entity) ~= "table" or type(entity.GetAllIds) ~= "function" then return {} end
    local ok, ids = pcall(entity.GetAllIds)
    if ok and type(ids) == "table" then return ids end
    return {}
end

-- Every quest / item ID QuestieDB knows, as a list.
function D:AllQuestIds() return self.lib and AllIds(self.lib.Quest) or {} end
function D:AllItemIds()  return self.lib and AllIds(self.lib.Item) or {} end

-- Is the quest repeatable? (QuestieDB specialFlags bit 1 = repeatable.)
function D:IsRepeatable(questId)
    local flags = self:Quest(questId, "specialFlags")
    return band ~= nil and type(flags) == "number" and band(flags, 1) ~= 0
end

---------------------------------------------------------------------------------------
-- Is a quest one of yours (your faction and class)?
---------------------------------------------------------------------------------------

local function FactionMask()
    local faction = UnitFactionGroup("player")
    local masks = D.lib and D.lib.Enum and D.lib.Enum.factionRaceMasks
    if type(masks) == "table" and type(masks[faction]) == "number" then return masks[faction] end
    if faction == "Alliance" then return ALLIANCE_RACES end
    if faction == "Horde" then return HORDE_RACES end
    return nil
end

local function ClassMask()
    local _, _, classId = UnitClass("player")
    return classId and 2 ^ (classId - 1) or nil
end

-- True when your character could do the quest: no race / class limit, or one that
-- includes you. Unknown masks count as "yes" (show rather than hide).
function D:IsForMe(questId)
    if not band then return true end
    local races = self:Quest(questId, "requiredRaces")
    local mine = FactionMask()
    if type(races) == "number" and races ~= 0 and mine and band(races, mine) == 0 then return false end
    local classes = self:Quest(questId, "requiredClasses")
    local myClass = ClassMask()
    if type(classes) == "number" and classes ~= 0 and myClass and band(classes, myClass) == 0 then return false end
    return true
end

-- The quest's name, or "Quest #id" when QuestieDB has none.
function D:QuestName(questId)
    local name = self:Quest(questId, "name")
    if type(name) == "string" and name ~= "" then return name end
    return "Quest #" .. tostring(questId)
end
