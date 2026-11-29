-- Crafting Info: slash commands (/cri and /craftinginfo).

local _, ns = ...

local HELP = {
    "/cri : open the settings",
    "/cri salvager : Arcane Salvager auto / on / off (or: /cri salvager auto | on | off)",
    "/cri scan : look up AH prices now: disenchant materials, your items, your recipes' reagents and products (Auction House open)",
    "/cri reagents : pick crafting reagents per profession and scan the AH for them (any profession)",
    "/cri panel : show / hide the separate crafting panel (only needed if it can't be built into the game's window)",
    "/cri ui : what was found in the game's profession window (for troubleshooting)",
    "/cri stats : what you have logged, without vs with the Salvager",
    "/cri buffs : your buffs now (to find a Salvager buff)",
    "/cri errors : caught errors (/cri errors clear empties the list)",
}

SLASH_CRAFTINGINFO1 = "/cri"
SLASH_CRAFTINGINFO2 = "/craftinginfo"
SlashCmdList.CRAFTINGINFO = ns.Safe("slash command", function(msg)
    local cmd, rest = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" then
        ns.Options:Open()
    elseif cmd == "salvager" or cmd == "salv" then
        if rest == "auto" or rest == "on" or rest == "off" then
            ns.Logger:SetSalvager(rest)
        else
            ns.Logger:CycleSalvager()
        end
    elseif cmd == "scan" then
        ns.Prices:Scan(true)
    elseif cmd == "reagents" or cmd == "reagent" then
        ns.Reagents:Toggle()
    elseif cmd == "panel" then
        ns.Panel:Toggle()
    elseif cmd == "ui" then
        ns.ShowCopy("Crafting Info: profession window (Ctrl+A, Ctrl+C to copy)", ns.Integrated:Report())
    elseif cmd == "stats" then
        ns.ShowCopy("Crafting Info stats (Ctrl+A, Ctrl+C to copy)", ns.Logger:StatsReport())
    elseif cmd == "buffs" then
        ns.ShowCopy("Crafting Info: your buffs (Ctrl+A, Ctrl+C to copy)", ns.Logger:BuffReport())
    elseif cmd == "errors" then
        if rest == "clear" then
            ns.ClearErrors()
            ns.Print("error log cleared.")
        else
            ns.ShowCopy("Crafting Info errors (Ctrl+A, Ctrl+C to copy)", ns.ErrorReport())
        end
    else
        for _, line in ipairs(HELP) do ns.Print(line) end
    end
end)
