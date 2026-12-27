-- Forever Quest Item Info: where you stand with a quest.
--
-- The four answers (the user's wording, shown under each "Quest" row):
--   "done"     Quest Complete - Can delete item   you finished it
--   "active"   Quest Not Completed                it is in your quest log
--   "none"     Not on Quest                       not in your log, not done
--   "trivial"  Quest is Trivial                   not done, and the LAST quest of its
--                                                 chain is grey for you; replaces
--                                                 "active" and "none"
-- Done and in-log come from the game; trivial uses QuestieDB's quest levels and the
-- chain followers from Index.lua.

local _, ns = ...

local S = {}
ns.Status = S

local MAX_CHAIN_STEPS = 60 -- safety net while walking a chain forward

local trivialCache = {}    -- [questId] = true/false, cleared on level up / index done

function S:ClearCache()
    wipe(trivialCache)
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

-- The last quests of the chain that questId is part of (walking forward through
-- the followers that are for your faction and class). A quest with no followers
-- is its own last quest. A chain can split, so there can be several.
local function ChainEnds(questId)
    local ends, seen = {}, { [questId] = true }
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
                queue[#queue + 1] = f
            end
        end
    end
    for _, q in ipairs(queue) do ends[#ends + 1] = q end -- hit the safety net
    return ends
end

-- True when every last quest of the chain is grey for you.
function S:IsTrivial(questId)
    local cached = trivialCache[questId]
    if cached ~= nil then return cached end
    local ends = ChainEnds(questId)
    local trivial = #ends > 0
    for _, q in ipairs(ends) do
        if not IsGrey(ns.Data:Quest(q, "questLevel")) then trivial = false; break end
    end
    trivialCache[questId] = trivial
    return trivial
end

-- "done", "active", "none" or "trivial" (see the top of this file).
function S:Get(questId)
    if S.IsDone(questId) then return "done" end
    if self:IsTrivial(questId) then return "trivial" end
    if S.IsInLog(questId) then return "active" end
    return "none"
end
