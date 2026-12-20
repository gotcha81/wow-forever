-- PopOutButtons: slash commands (/pob and /popout).

local _, ns = ...

local HELP = {
    "/pob : open the settings",
    "Shift+Alt right-click a slot on your action bars: make / edit / remove a pop-out there",
    "/pob list : your pop-outs in chat",
    "/pob errors : caught errors (/pob errors clear empties the list)",
}

SLASH_POPOUTBUTTONS1 = "/pob"
SLASH_POPOUTBUTTONS2 = "/popout"
SlashCmdList.POPOUTBUTTONS = ns.Safe("slash command", function(msg)
    local cmd, rest = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" then
        ns.Editor:Toggle()
    elseif cmd == "list" then
        local n = 0
        for slot, def in pairs(ns.char.popouts) do
            n = n + 1
            ns.Print(("%s: %s (%d entries)"):format(ns.Slots:Label(slot),
                def.title ~= "" and def.title or "no name", #def.entries))
        end
        if n == 0 then ns.Print("no pop-outs yet. Shift+Alt right-click a slot on your action bars to make one.") end
    elseif cmd == "errors" then
        if rest == "clear" then
            ns.ClearErrors()
            ns.Print("error log cleared.")
        else
            ns.ShowCopy("PopOut Buttons errors (Ctrl+A, Ctrl+C to copy)", ns.ErrorReport())
        end
    else
        for _, line in ipairs(HELP) do ns.Print(line) end
    end
end)
