-- Forever Quest Item Info: the lines added to an item's tooltip.
--
-- Same style as Crafting Info: a label on the left, the value on the right. For
-- every quest the item belongs to (your faction and class, at most 3):
--
--   Quest                         The Missing Diplomat   (gold label, white name)
--   Quest Complete - Can delete item                     (status, see Status.lua)
--
-- Items that aren't quest items get no lines at all. "Quest item" means a real one:
-- the game calls it a quest item (item class or "Quest Item" binding), it starts a
-- quest, or it has no other use (can't be sold to a vendor and isn't a crafting
-- material). Trade goods that a quest happens to ask for (Linen Cloth, Light
-- Leather...) are left out on purpose, so they are never called deletable.
--
-- Key related items and repeatable quests are kept: their status row says "Keep
-- item - Key quest" / "Keep item - Repeatable quest" instead (see Status.lua), and
-- then no other row of that item says "Can delete item".

local _, ns = ...

local T = {}
ns.Tooltip = T

local MAX_QUESTS = 3

-- Item class and binding the game uses for quest items (Retail-style enums,
-- with their plain numbers as a fallback).
local QUEST_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12
local QUEST_BIND  = Enum and Enum.ItemBind and Enum.ItemBind.Quest or 4

-- Text and colour of each status row (the user's wording).
local STATUS = {
    key        = { "Keep item - Key quest", 0.4, 0.8, 1 },
    repeatable = { "Keep item - Repeatable quest", 0.4, 0.8, 1 },
    done    = { "Quest Complete - Can delete item", 0.25, 1, 0.25 },
    doneUsed = { "Quest Complete", 0.25, 1, 0.25 }, -- done, but another quest still needs the item
    active  = { "Quest Not Completed", 1, 0.82, 0 },
    none    = { "Not on Quest", 0.85, 0.85, 0.85 },
    trivial = { "Quest is Trivial", 0.5, 0.5, 0.5 },  -- the game's grey quest colour
}
-- Order of the quests in the tooltip: the ones that matter most first.
local ORDER = { active = 1, key = 2, repeatable = 3, none = 4, trivial = 5, done = 6 }

-- Is this a real quest item (see the top of this file)? Key related items always
-- count, even when they could be sold.
local function IsRealQuestItem(itemId, link, startsQuest)
    if startsQuest or ns.Status.IsKeyItem(itemId) then return true end
    local classId = select(6, C_Item.GetItemInfoInstant(itemId))
    if classId == QUEST_CLASS then return true end
    local info = { C_Item.GetItemInfo(link) }
    local sellPrice, bindType, isReagent = info[11], info[14], info[17]
    if bindType == QUEST_BIND then return true end
    if sellPrice == nil then
        -- Item not loaded by the game yet: go by QuestieDB's item class.
        return ns.Data:Item(itemId, "class") == QUEST_CLASS
    end
    return sellPrice == 0 and not isReagent
end

-- The quests to show for an item: { { id=, status= }, ... } sorted, or nil.
local function QuestsFor(itemId, link)
    local found = ns.Index:Lookup(itemId)
    local all, seen = {}, {}
    for _, list in ipairs({ found.starts, found.uses }) do
        for _, q in ipairs(list) do
            if not seen[q] then seen[q] = true; all[#all + 1] = q end
        end
    end
    if #all == 0 then return nil end
    if not IsRealQuestItem(itemId, link, #found.starts > 0) then return nil end

    -- Only your faction's and class's quests; if none are, show them all anyway
    -- (it is still a quest item, and hiding it would look like "not a quest item").
    local mine = {}
    for _, q in ipairs(all) do
        if ns.Data:IsForMe(q) then mine[#mine + 1] = q end
    end
    if #mine == 0 then mine = all end

    local itemIsKey = ns.Status.IsKeyItem(itemId)
    local quests = {}
    for _, q in ipairs(mine) do
        quests[#quests + 1] = { id = q, status = ns.Status:Get(q, itemIsKey), name = ns.Data:QuestName(q) }
    end
    table.sort(quests, function(a, b)
        if ORDER[a.status] ~= ORDER[b.status] then return ORDER[a.status] < ORDER[b.status] end
        return a.name < b.name
    end)
    return quests
end

function T:Add(tooltip, link)
    if not ns.Data.ready then return end
    local itemId = C_Item.GetItemInfoInstant(link)
    if type(itemId) ~= "number" then return end
    local quests = QuestsFor(itemId, link)
    if not quests then return end

    -- "Can delete item" only when no other quest of yours still needs it: one in
    -- your log, not started yet, key related or repeatable ("keep" wins, the user's
    -- choice). A trivial one doesn't count.
    local stillNeeded = false
    for _, q in ipairs(quests) do
        local s = q.status
        if s == "active" or s == "none" or s == "key" or s == "repeatable" then stillNeeded = true end
    end

    tooltip:AddLine(" ")
    for i, q in ipairs(quests) do
        if i > MAX_QUESTS then
            local more = #quests - MAX_QUESTS
            tooltip:AddLine(("+%d more %s"):format(more, more == 1 and "quest" or "quests"), 0.6, 0.6, 0.6)
            break
        end
        tooltip:AddDoubleLine("Quest", q.name, 1, 0.82, 0, 1, 1, 1)
        local key = q.status
        if key == "done" and stillNeeded then key = "doneUsed" end
        local s = STATUS[key]
        tooltip:AddLine(s[1], s[2], s[3], s[4])
    end
end

local function OnItem(tooltip)
    if not tooltip or not tooltip.GetItem or not tooltip.AddLine then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    local _, link = tooltip:GetItem()
    if not link then return end
    T:Add(tooltip, link)
    tooltip:Show() -- resize for the new lines
end

function T:Hook()
    local safe = ns.Safe("tooltip", OnItem)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, safe)
    else
        for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tt and tt.HookScript then tt:HookScript("OnTooltipSetItem", safe) end
        end
    end
end

-- A text report of one item, for /qii item (shows what the tooltip decides and why).
function T:Explain(itemId)
    local link = select(2, C_Item.GetItemInfo(itemId)) or ("item:" .. itemId)
    local found = ns.Index:Lookup(itemId)
    local out = { ("Item %d %s"):format(itemId, link),
                  ("Quest index: %s"):format(ns.Index.state) }
    local classId = select(6, C_Item.GetItemInfoInstant(itemId))
    local info = { C_Item.GetItemInfo(itemId) }
    out[#out + 1] = ("Item class %s, bind %s, sell price %s, crafting reagent %s, QuestieDB class %s"):format(
        tostring(classId), tostring(info[14]), tostring(info[11]), tostring(info[17]),
        tostring(ns.Data:Item(itemId, "class")))
    out[#out + 1] = "Real quest item: " .. tostring(IsRealQuestItem(itemId, link, #found.starts > 0))
    local itemIsKey = ns.Status.IsKeyItem(itemId)
    out[#out + 1] = ("Item is key related: %s (key item %s, Attune item %s; Attune %s)"):format(
        tostring(itemIsKey), tostring(ns.Index:IsKeyItem(itemId)), tostring(ns.AttuneSource:IsItem(itemId)),
        ns.AttuneSource.loaded and "loaded" or "not loaded")
    for _, part in ipairs({ { "Starts", found.starts }, { "Used by", found.uses } }) do
        for _, q in ipairs(part[2]) do
            out[#out + 1] = ("%s: %d %s - status %s, for you %s, level %s, repeatable %s, rewards key %s, Attune step %s"):format(
                part[1], q, ns.Data:QuestName(q), ns.Status:Get(q, itemIsKey), tostring(ns.Data:IsForMe(q)),
                tostring(ns.Data:Quest(q, "questLevel")), tostring(ns.Data:IsRepeatable(q)),
                tostring(ns.Index:RewardsKey(q)), tostring(ns.AttuneSource:IsQuest(q)))
        end
    end
    if #found.starts + #found.uses == 0 then out[#out + 1] = "No quest uses this item (by QuestieDB)." end
    return table.concat(out, "\n")
end
