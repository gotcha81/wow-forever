-- Forever Quest Item Info: which quests use which item, and what comes after a quest.
--
-- QuestieDB stores facts per quest ("this quest needs item X"), not per item, so
-- answering "which quests need this item?" takes one pass over every quest. That
-- pass runs once per session, a few seconds after login, spread over many frames
-- (about 4 ms of each frame) so the game doesn't stutter. Until it is done, the
-- tooltip only knows items that start a quest (Item.startQuest), see Lookup.
--
-- A quest uses an item when the item is:
--   * an objective ("Bring 8 Scorpid Stingers")             objectives[3]
--   * the item a spell objective is cast with               objectives[6][n][3]
--   * needed but not an objective (a key, a tool)           requiredSourceItems
--   * handed to you by the quest giver to use or deliver    sourceItemId
--     (not when that item is the one that started the quest: then it is listed
--     as the item that starts the quest instead)
--   * the item that starts the quest                        startedBy[3] / Item.startQuest
--
-- The same pass also records each quest's followers (the quests it leads to), for
-- "Quest is Trivial": a chain is trivial when its last quest is grey. Followers
-- come from preQuestSingle / preQuestGroup (reversed), nextQuestInChain and
-- breadcrumbForQuestId.

local _, ns = ...

local I = {}
ns.Index = I

local FRAME_BUDGET_MS = 4

I.state = "waiting"  -- "waiting", "building", "done" or "off" (no QuestieDB)
I.usedBy = {}        -- [itemId] = { questId, ... } quests that need the item
I.startsQuest = {}   -- [itemId] = { questId, ... } quests the item starts
I.followers = {}     -- [questId] = { questId, ... } quests that come right after it
I.questCount = 0

-- Adds value to list t[key] once.
local function Add(t, key, value)
    if type(key) ~= "number" or type(value) ~= "number" or key <= 0 or value <= 0 then return end
    local list = t[key]
    if not list then list = {}; t[key] = list end
    for _, v in ipairs(list) do if v == value then return end end
    list[#list + 1] = value
end

local function ListOrEmpty(v) return type(v) == "table" and v or {} end

-- Records everything about one quest (see the list at the top of this file).
local function ScanQuest(D, questId, usedBy, startsQuest, followers)
    local startedBy = D:Quest(questId, "startedBy")
    local starterItems = {}
    for _, itemId in ipairs(type(startedBy) == "table" and ListOrEmpty(startedBy[3]) or {}) do
        starterItems[itemId] = true
        Add(startsQuest, itemId, questId)
    end

    local objectives = ListOrEmpty(D:Quest(questId, "objectives"))
    for _, item in ipairs(ListOrEmpty(objectives[3])) do
        if type(item) == "table" then Add(usedBy, item[1], questId) end
    end
    for _, spell in ipairs(ListOrEmpty(objectives[6])) do
        if type(spell) == "table" then Add(usedBy, spell[3], questId) end
    end
    for _, itemId in ipairs(ListOrEmpty(D:Quest(questId, "requiredSourceItems"))) do
        Add(usedBy, itemId, questId)
    end
    local source = D:Quest(questId, "sourceItemId")
    if type(source) == "number" and source > 0 and not starterItems[source] then
        Add(usedBy, source, questId)
    end

    -- Followers: a quest that needs this one first comes after it.
    for _, pre in ipairs(ListOrEmpty(D:Quest(questId, "preQuestSingle"))) do Add(followers, pre, questId) end
    for _, pre in ipairs(ListOrEmpty(D:Quest(questId, "preQuestGroup"))) do Add(followers, pre, questId) end
    Add(followers, questId, D:Quest(questId, "nextQuestInChain"))
    Add(followers, questId, D:Quest(questId, "breadcrumbForQuestId"))
end

function I:Start()
    if self.state ~= "waiting" then return end
    local D = ns.Data
    if not D.ready then self.state = "off"; return end
    self.state = "building"
    local ids = D:AllQuestIds()
    local usedBy, startsQuest, followers = {}, {}, {}
    local i = 0
    local runner = CreateFrame("Frame")
    runner:SetScript("OnUpdate", ns.Safe("quest index", function(frame)
        local stop = debugprofilestop() + FRAME_BUDGET_MS
        repeat
            i = i + 1
            local questId = ids[i]
            if questId == nil then
                -- Done: swap the finished tables in at once.
                frame:SetScript("OnUpdate", nil)
                self.usedBy, self.startsQuest, self.followers = usedBy, startsQuest, followers
                self.questCount = #ids
                self.state = "done"
                ns.Status:ClearCache()
                return
            end
            ScanQuest(D, questId, usedBy, startsQuest, followers)
        until debugprofilestop() > stop
    end))
end

-- The quests an item belongs to: { starts = { questId, ... }, uses = { questId, ... } }.
-- Before the index is built, only what the item itself tells QuestieDB.
function I:Lookup(itemId)
    local D = ns.Data
    local starts, uses = {}, {}
    local function addTo(list, q)
        if type(q) ~= "number" or q <= 0 then return end
        for _, v in ipairs(list) do if v == q then return end end
        list[#list + 1] = q
    end
    addTo(starts, D:Item(itemId, "startQuest"))
    for _, q in ipairs(self.startsQuest[itemId] or {}) do addTo(starts, q) end
    for _, q in ipairs(self.usedBy[itemId] or {}) do addTo(uses, q) end
    -- relatedQuests: hand-made links QuestieDB has for a few items.
    for _, q in ipairs(ListOrEmpty(D:Item(itemId, "relatedQuests"))) do addTo(uses, q) end
    return { starts = starts, uses = uses }
end

function I:Followers(questId)
    return self.followers[questId] or {}
end
