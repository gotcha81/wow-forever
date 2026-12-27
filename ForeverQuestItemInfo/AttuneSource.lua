-- Forever Quest Item Info: attunement quests and items, from the Attune addon.
--
-- Attune (by CixiDelmont) is OPTIONAL. When it is loaded, its own data tables
-- (the global Attune_Data, read-only) say which quests and items are steps of an
-- attunement. Attune has no licence file, so nothing of it is copied into this
-- addon: it is only read at runtime, every read protected, and when Attune is
-- missing or changes its layout we simply know fewer attunement steps.
--
-- Only Attune's "KEYS / UNLOCKING" and "RAIDS" groups count (dungeon keys and raid
-- attunements like Onyxia). Its "DUNGEONS" group is ordinary dungeon quests and its
-- "MISC" group is left out too.
--
-- Attune_Data.attunes: { {ID=, NAME=, GROUP=<localized group name>}, ... }
-- Attune_Data.steps:   { {ID_ATTUNE=, TYPE="Pick Up"|"Turn In"|"Quest"|"Item"|...,
--                         ID_WOWHEAD=<quest or item ID as text>}, ... }

local _, ns = ...

local A = {}
ns.AttuneSource = A

A.loaded = false   -- true when Attune's data was read
A.quests = {}      -- [questId] = true: a step of a key / raid attunement
A.items = {}       -- [itemId] = true: an item step of a key / raid attunement

local QUEST_STEPS = { ["Pick Up"] = true, ["Turn In"] = true, ["Quest"] = true }

function A:Load()
    local data, lang = _G.Attune_Data, _G.AttuneLang
    if type(data) ~= "table" or type(data.attunes) ~= "table" or type(data.steps) ~= "table" then return end
    -- Group names are translated, so compare with Attune's own translation.
    local wanted = {}
    if type(lang) == "table" then
        for _, key in ipairs({ "KEYS", "RAIDS" }) do
            local ok, name = pcall(function() return lang[key] end)
            if ok and type(name) == "string" then wanted[name] = true end
        end
    end
    local attunes = {}
    for _, a in ipairs(data.attunes) do
        if type(a) == "table" and a.ID and wanted[a.GROUP] then attunes[tostring(a.ID)] = true end
    end
    local quests, items = {}, {}
    for _, s in ipairs(data.steps) do
        if type(s) == "table" and s.ID_ATTUNE and attunes[tostring(s.ID_ATTUNE)] then
            local id = tonumber(s.ID_WOWHEAD)
            if id and id > 0 then
                if QUEST_STEPS[s.TYPE] then quests[id] = true end
                if s.TYPE == "Item" then items[id] = true end
            end
        end
    end
    self.quests, self.items, self.loaded = quests, items, true
end

function A:IsQuest(questId) return self.quests[questId] == true end
function A:IsItem(itemId) return self.items[itemId] == true end
