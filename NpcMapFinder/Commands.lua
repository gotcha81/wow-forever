-- NPC Map Finder: slash commands (/nmf and /npcmapfinder).

local _, ns = ...

local HELP = {
    "/nmf : open the map with the NPC search ready to type in",
    "/nmf <name> : open the map and search for that NPC",
    "/nmf clear : remove the pins",
    "/nmf ui : what the search bar was placed after (for troubleshooting)",
    "/nmf errors : caught errors (/nmf errors clear empties the list)",
}

SLASH_NPCMAPFINDER1 = "/nmf"
SLASH_NPCMAPFINDER2 = "/npcmapfinder"
SlashCmdList.NPCMAPFINDER = ns.Safe("slash command", function(msg)
    msg = (msg or ""):match("^%s*(.-)%s*$")
    local cmd, rest = msg:lower():match("^(%S*)%s*(.-)$")
    if cmd == "help" or cmd == "?" then
        for _, line in ipairs(HELP) do ns.Print(line) end
    elseif cmd == "ui" then
        ns.Print("search bar placed after: " .. tostring(ns.Search.placedAfter or "nothing found (fallback spot)"))
        local box = ns.Search.box
        if box then
            local x, y = box:GetCenter()
            local bar = ns.Search.barFrame
            ns.Print(("search box: shown %s, visible %s, at %s, %s; %s level %d%s"):format(
                tostring(box:IsShown()), tostring(box:IsVisible()), tostring(x and math.floor(x)), tostring(y and math.floor(y)),
                box:GetFrameStrata(), box:GetFrameLevel(),
                bar and ("; bar frame " .. bar:GetFrameStrata() .. " level " .. bar:GetFrameLevel()
                    .. ", scale " .. ("%.2f"):format(bar:GetEffectiveScale()) .. " vs map "
                    .. ("%.2f"):format(WorldMapFrame:GetEffectiveScale())) or ""))
        end
    elseif cmd == "clear" then
        ns.Map:Clear()
        ns.Print("pins removed.")
    elseif cmd == "errors" then
        if rest == "clear" then
            ns.ClearErrors()
            ns.Print("error log cleared.")
        else
            ns.ShowCopy("NPC Map Finder errors (Ctrl+A, Ctrl+C to copy)", ns.ErrorReport())
        end
    else
        ns.Search:Focus(msg)
    end
end)
