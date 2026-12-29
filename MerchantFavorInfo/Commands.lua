-- Merchant Favor Info: slash commands (/mfi and /merchantfavor).

local _, ns = ...

local HELP = {
    "/mfi : open or close the window",
    "/mfi crates | rewards | rep : open it on that page",
    "/mfi scan : scan the AH for all crates and what fills them",
    "/mfi errors : caught errors (/mfi errors clear empties the list)",
}

local PAGES = { crates = "crates", rewards = "rewards", rep = "planner", reputation = "planner" }

SLASH_MERCHANTFAVORINFO1 = "/mfi"
SLASH_MERCHANTFAVORINFO2 = "/merchantfavor"
SlashCmdList.MERCHANTFAVORINFO = ns.Safe("slash command", function(msg)
    local cmd, rest = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" then
        ns.Window:Toggle()
    elseif PAGES[cmd] then
        ns.Window:Open(PAGES[cmd])
    elseif cmd == "scan" then
        ns.Prices:Scan(ns.Suggest:ScanItems(ns.Data.CRATES), "all crates")
    elseif cmd == "errors" then
        if rest == "clear" then
            ns.ClearErrors()
            ns.Print("error log cleared.")
        else
            ns.ShowCopy("Merchant Favor Info errors (Ctrl+A, Ctrl+C to copy)", ns.ErrorReport())
        end
    else
        for _, line in ipairs(HELP) do ns.Print(line) end
    end
end)
