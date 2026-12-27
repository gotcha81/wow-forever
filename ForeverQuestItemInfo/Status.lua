-- Forever Quest Item Info: where you stand with a quest.
--
-- The answers (the user's wording, shown under each "Quest" row):
--   "key"        Keep item - Key quest             the item is key related (below);
--                                                  replaces every other answer
--   "repeatable" Keep item - Repeatable quest      the quest can be done again;
--                                                  replaces every answer but "key"
--   "done"       Quest Complete - Can delete item  you finished it
--   "active"     Quest Not Completed               it is in your quest log
--   "none"       Not on Quest                      not in your log, not done
--   "trivial"    Quest is Trivial                  not done, and the LAST quest of its
--                                                  chain is grey for you; replaces
--                                                  "active" and "none"
--
-- Key related (any of these, the user picked all three):
--   * the item itself is a key (item class Key)
--   * the quest, or a later quest of its chain, gives a key as a reward
--   * the quest or the item is a step of a key / raid attunement in the Attune
--     addon (only while Attune is loaded, see AttuneSource.lua)
--
-- Done and in-log come from the game; the rest from QuestieDB (levels, flags,
-- chain followers and key rewards via Index.lua).

local _, ns = ...

local S = {}
ns.Status = S

local MAX_CHAIN_STEPS = 60 -- safety net while walking a chain forward
local KEY_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Key or 13

-- [questId] = { trivial = bool, key = bool }; cleared on level up and whenever the
-- index finishes a pass.
local chainCache = {}

function S:ClearCache()
    wipe(chainCache)
end

function S.IsDone(questId)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(questId) == true
    end
    return IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(questId) == true or false
end

function S.IsInLog(questId)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        return C_QuestLog.GetLogIndexForQuestID(questId) ~= nil
    end
    if C_QuestLog and C_QuestLog.IsOnQuest then
        return C_QuestLog.IsOnQuest(questId) == true
    end
    return false
end

-- Grey, by the game's own colour rule for a quest of this level.
-- A level of -1 (or none) means the quest scales to you: never grey.
local function IsGrey(level)
    if type(level) ~= "number" or level <= 0 then return false end
    if GetQuestDifficultyColor and QuestDifficultyColors and QuestDifficultyColors.trivial then
        return GetQuestDifficultyColor(level) == QuestDifficultyColors.trivial
    end
    local range = (GetQuestGreenRange and GetQuestGreenRange("player")) or 8
    return level < UnitLevel("player") - range
end

-- Walks forward from questId through the followers that are for your faction and
-- class. Returns the chain's last quests (a quest with no followers is its own
-- last quest; a chain can split, so there can be several) and every quest seen on
-- the way, questId included.
local function WalkChain(questId)
    local ends, seen, all = {}, { [questId] = true }, { questId }
    local queue, steps = { questId }, 0
    while #queue > 0 and steps < MAX_CHAIN_STEPS do
        steps = steps + 1
        local q = table.remove(queue, 1)
        local next = {}
        for _, f in ipairs(ns.Index:Followers(q)) do
            if not seen[f] and ns.Data:IsForMe(f) then next[#next + 1] = f end
        end
        if #next == 0 then
            ends[#ends + 1] = q
        else
            for _, f in ipairs(next) do
                seen[f] = true
                all[#all + 1] = f
                queue[#queue + 1] = f
            end
        end
    end
    for _, q in ipairs(queue) do ends[#ends + 1] = q end -- hit the safety net
    return ends, all
end

-- What the quest's chain says: trivial (every last quest grey) and key (the quest
-- or a later one rewards a key or is an attunement step).
local function Chain(questId)
    local c = chainCache[questId]
    if c then return c end
    local ends, all = WalkChain(questId)
    local trivial = #ends > 0
    for _, q in ipairs(ends) do
        if not IsGrey(ns.Data:Quest(q, "questLevel")) then trivial = false; break end
    end
    local key = false
    for _, q in ipairs(all) do
        if ns.Index:RewardsKey(q) or ns.AttuneSource:IsQuest(q) then key = true; break end
    end
    c = { trivial = trivial, key = key }
    chainCache[questId] = c
    return c
end

function S:IsTrivial(questId) return Chain(questId).trivial end

-- Is the item itself key related (a key, or an Attune attunement item)?
function S.IsKeyItem(itemId)
    if select(6, C_Item.GetItemInfoInstant(itemId)) == KEY_CLASS then return true end
    return ns.Index:IsKeyItem(itemId) or ns.AttuneSource:IsItem(itemId)
end

-- One of the answers at the top of this file. itemIsKey: S.IsKeyItem(item).
function S:Get(questId, itemIsKey)
    if itemIsKey or Chain(questId).key then return "key" end
    if ns.Data:IsRepeatable(questId) then return "repeatable" end
    if S.IsDone(questId) then return "done" end
    if self:IsTrivial(questId) then return "trivial" end
    if S.IsInLog(questId) then return "active" end
    return "none"
end
