-- Forever Quest Item Info: slash commands (/qii or /foreverquestiteminfo).
--   /qii                 help
--   /qii status          QuestieDB and quest index state
--   /qii item <id|link>  what the tooltip decides for one item, and why (copy window)
--   /qii errors          the error log (copy window); /qii errors clear empties it

local _, ns = ...

local function Help()
    ns.Print("version " .. ns.Version() .. ". Hover an item: quest items show the quest and whether you can delete them.")
    ns.Print("/qii status - QuestieDB and quest index state")
    ns.Print("/qii item <item ID or Shift-click an item> - why an item shows what it shows")
    ns.Print("/qii errors - caught errors (/qii errors clear to empty)")
end

local function Status()
    local D, I = ns.Data, ns.Index
    ns.Print("QuestieDB: " .. (D.ready and "connected" or ("not connected (" .. tostring(D.problem or "not started") .. ")")))
    local text = I.state
    if I.state == "items" then text = ("%d quests read, now reading items for keys"):format(I.questCount) end
    if I.state == "done" then text = ("done, %d quests and %d items read"):format(I.questCount, I.itemCount) end
    ns.Print("Quest index: " .. text)
    local A = ns.AttuneSource
    if A.loaded then
        local nq, ni = 0, 0
        for _ in pairs(A.quests) do nq = nq + 1 end
        for _ in pairs(A.items) do ni = ni + 1 end
        ns.Print(("Attune: %d key / raid attunement quests, %d items"):format(nq, ni))
    else
        ns.Print("Attune: not loaded (optional)")
    end
end

SLASH_FOREVERQUESTITEMINFO1 = "/qii"
SLASH_FOREVERQUESTITEMINFO2 = "/foreverquestiteminfo"
SlashCmdList.FOREVERQUESTITEMINFO = ns.Safe("slash command", function(msg)
    msg = strtrim(msg or "")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "status" then
        Status()
    elseif cmd == "item" then
        -- An item link (|Hitem:12345:...) or a plain ID.
        local id = tonumber(rest:match("item:(%d+)") or rest:match("^(%d+)$"))
        if not id then ns.Print("usage: /qii item <item ID or Shift-click an item>"); return end
        if not ns.Data.ready then ns.Print("QuestieDB is not connected, see /qii status."); return end
        ns.ShowCopy("Forever Quest Item Info: item " .. id, ns.Tooltip:Explain(id))
    elseif cmd == "errors" then
        if rest:lower() == "clear" then
            ns.ClearErrors()
            ns.Print("error log cleared.")
        else
            ns.ShowCopy("Forever Quest Item Info: errors", ns.ErrorReport())
        end
    else
        Help()
    end
end)
