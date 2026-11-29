-- Crafting Info: the crafting panel next to the profession window.
--
--   Crafting Info: Tailoring                                  [x]
--   [Show: Not learned v]  [Sort: Profit v]     [Scan AH: not learned]
--   Recipe                         Cost        AH       Profit
--   > Azure Silk Hood             1g 20s    2g 10s      +80s
--       [i] Bolt of Silk Cloth x2    60s
--       [i] Heavy Silken Thread x1   10s (vendor)
--   > Robe of Power                  4g       BoP         -
--   12 learned, 40 not learned
--
-- Show: all / learned / not learned (default: not learned). Click a recipe to see
-- its reagents. AH = what the product sells for after the 5% cut ("BoP" = binds on
-- pickup, never looked up). The Scan button looks up the reagents and products of
-- this profession's not-learned recipes (now if the AH is open, else when you next
-- open it). Only used when Integrated.lua can't build into the game's window
-- (or opened by hand with /cri panel).

local _, ns = ...
local P = {}
ns.Panel = P

local GREY = "|cff999999"
local ROW_H = 16
local WIDTH, HEIGHT = 420, 440
local COLS = { name = 12, cost = 228, ah = 298, profit = 368 } -- right edges for numbers (x)

local SHOW = { { "all", "All" }, { "learned", "Learned" }, { "unlearned", "Not learned" } }
local SORT = { { "profit", "Profit" }, { "name", "Name" }, { "cost", "Cost" } }

local expanded = {}  -- [recipe name] = true
local rows = {}      -- row buttons (pooled)

local function Money(v) return ns.Money(v) end

-- A small drop-down: a button that opens a list of choices under it.
local function Dropdown(parent, label, width, choices, get, set)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 20)
    local menu = CreateFrame("Frame", nil, b, "BackdropTemplate")
    menu:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
    menu:SetSize(width, #choices * 18 + 8)
    menu:SetFrameStrata("DIALOG")
    menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    menu:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
    menu:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    menu:Hide()
    function b:Load()
        local text = "?"
        for _, c in ipairs(choices) do if c[1] == get() then text = c[2] end end
        self:SetText(label .. ": " .. text .. "  v")
    end
    for i, c in ipairs(choices) do
        local o = CreateFrame("Button", nil, menu)
        o:SetSize(width - 8, 18)
        o:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 18)
        local fs = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", 4, 0)
        fs:SetText(c[2])
        local hl = o:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.15)
        o:SetScript("OnClick", ns.Safe("panel option", function()
            set(c[1])
            menu:Hide()
            b:Load()
            P:Refresh()
        end))
    end
    b:SetScript("OnClick", function() menu:SetShown(not menu:IsShown()) end)
    b:SetScript("OnHide", function() menu:Hide() end)
    b:Load()
    return b
end

---------------------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------------------

local function Entries(profName)
    local R = ns.Professions
    local show = ns.db.panel.show
    local out, nLearned, nNot = {}, 0, 0
    for _, rec in ipairs(R:List(profName) or {}) do
        local learned = rec.learned ~= false
        if learned then nLearned = nLearned + 1 else nNot = nNot + 1 end
        if show == "all" or (show == "learned") == learned then
            local each, missing, costRows = R:Cost(rec)
            local net, why = R:ProductValue(rec)
            out[#out + 1] = { rec = rec, learned = learned, cost = each, missing = missing, rows = costRows,
                              net = net, why = why,
                              profit = (net and not missing and #costRows > 0) and (net - each) or nil }
        end
    end
    local sort = ns.db.panel.sort
    table.sort(out, function(a, b)
        if sort == "profit" and a.profit ~= b.profit then
            if a.profit == nil then return false end
            if b.profit == nil then return true end
            return a.profit > b.profit
        elseif sort == "cost" and a.cost ~= b.cost then
            return a.cost < b.cost
        end
        return (a.rec.name or "") < (b.rec.name or "")
    end)
    return out, nLearned, nNot
end

---------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------

local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, P.content)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", P.content, "RIGHT", 0, 0)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", COLS.name, 0)
    r.name:SetWidth(COLS.cost - COLS.name - 70)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    for _, key in ipairs({ "cost", "ah", "profit" }) do
        local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("RIGHT", r, "LEFT", COLS[key], 0)
        fs:SetJustifyH("RIGHT")
        r[key] = fs
    end
    r:SetScript("OnClick", ns.Safe("panel click", function(self)
        if self.recipe then
            expanded[self.recipe] = not expanded[self.recipe] or nil
            P:Refresh()
        end
    end))
    r:SetScript("OnEnter", ns.Safe("panel tooltip", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        GameTooltip:Show()
    end))
    r:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = r
    return r
end

local function Icon(id)
    local icon = id and select(5, C_Item.GetItemInfoInstant(id))
    return icon and ("|T" .. icon .. ":0|t ") or ""
end

local AH_WHY = { BoP = "BoP", none = "none listed", unchecked = "?", ["no item"] = "-" }

local function FillRecipe(r, e)
    local rec = e.rec
    r.recipe, r.itemID = rec.name, rec.out
    local mark = expanded[rec.name] and "- " or "+ "
    local color = e.learned and "|cffffffff" or GREY
    r.name:SetText(mark .. Icon(rec.out) .. color .. (rec.name or "?") .. "|r")
    r.cost:SetText(#e.rows == 0 and "-" or (Money(e.cost) .. (e.missing and (GREY .. " +?|r") or "")))
    r.ah:SetText(e.net and Money(e.net) or (GREY .. AH_WHY[e.why or "unchecked"] .. "|r"))
    if e.profit then
        r.profit:SetText((e.profit >= 0 and "|cff40ff40+" or "|cffff4040-") .. Money(math.abs(e.profit)) .. "|r")
    else
        r.profit:SetText(GREY .. "-|r")
    end
end

local function FillReagent(r, c)
    r.recipe, r.itemID = nil, c.id
    r.name:SetText("      " .. Icon(c.id) .. ns.Data.Name(c.id) .. " x" .. c.n)
    if c.cost then
        r.cost:SetText(Money(c.cost) .. (c.tag == "vendor" and (GREY .. " (v)|r") or ""))
    else
        r.cost:SetText(GREY .. (ns.Professions:IsVendorItem(c.id) and "vendor ?" or "?") .. "|r")
    end
    r.ah:SetText("")
    r.profit:SetText("")
end

---------------------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------------------

local HOSTS = { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }

local function Host()
    for _, name in ipairs(HOSTS) do
        local f = _G[name]
        if f and f.IsShown and f:IsShown() then return f end
    end
end

local function Anchor()
    local f = P.frame
    f:ClearAllPoints()
    local host = Host()
    if host then
        f:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
    else
        f:SetPoint("RIGHT", UIParent, "RIGHT", -40, 0)
    end
end

function P:Create()
    local f = CreateFrame("Frame", "CraftingInfoPanel", UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, HEIGHT)
    f:SetFrameStrata("HIGH")
    f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
                    insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    f:EnableMouse(true)
    f:Hide()
    self.frame = f

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -10)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function()
        ns.db.panel.shown = false
        f:Hide()
        ns.Print("crafting panel hidden. /cri panel shows it again.")
    end)

    local db = ns.db.panel
    local show = Dropdown(f, "Show", 130, SHOW, function() return db.show end, function(v) db.show = v end)
    show:SetPoint("TOPLEFT", 10, -30)
    local sort = Dropdown(f, "Sort", 100, SORT, function() return db.sort end, function(v) db.sort = v end)
    sort:SetPoint("LEFT", show, "RIGHT", 6, 0)
    local scan = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    scan:SetSize(150, 20)
    scan:SetPoint("LEFT", sort, "RIGHT", 6, 0)
    scan:SetText("Scan AH: not learned")
    scan:SetScript("OnClick", ns.Safe("panel scan", function()
        local prof = ns.Professions.current
        if not prof then return end
        ns.Prices:ScanList(ns.Professions:UnlearnedScanItems(prof), prof .. ", not learned recipes")
    end))
    scan:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Scan AH: not learned")
        GameTooltip:AddLine("Looks up the reagents and products of this profession's not-learned recipes "
            .. "(not vendor items, not BoP products). With the AH closed it runs when you next open it.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    scan:SetScript("OnLeave", GameTooltip_Hide)

    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", 8, -56)
    header:SetSize(WIDTH - 40, ROW_H)
    for key, text in pairs({ name = "Recipe", cost = "Cost", ah = "AH (after cut)", profit = "Profit" }) do
        local fs = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        if key == "name" then fs:SetPoint("LEFT", COLS.name, 0) else fs:SetPoint("RIGHT", header, "LEFT", COLS[key], 0) end
        fs:SetText(text)
    end

    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -74)
    scroll:SetPoint("BOTTOMRIGHT", -30, 30)
    self.content = CreateFrame("Frame", nil, scroll)
    self.content:SetSize(WIDTH - 40, 10)
    scroll:SetScrollChild(self.content)

    f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.footer:SetPoint("BOTTOMLEFT", 12, 10)
    f.footer:SetPoint("BOTTOMRIGHT", -12, 10)
    f.footer:SetJustifyH("LEFT")
end

function P:Refresh()
    local f = self.frame
    if not f or not f:IsShown() then return end
    Anchor()
    local prof = ns.Professions.current
    f.title:SetText("Crafting Info: " .. (prof or "open a profession"))
    local list, nLearned, nNot = Entries(prof)
    local n = 0
    for _, e in ipairs(list) do
        n = n + 1
        FillRecipe(Row(n), e)
        rows[n]:Show()
        if expanded[e.rec.name] then
            for _, c in ipairs(e.rows) do
                n = n + 1
                FillReagent(Row(n), c)
                rows[n]:Show()
            end
        end
    end
    for i = n + 1, #rows do rows[i]:Hide() end
    self.content:SetHeight(math.max(10, n * ROW_H))
    local note = ("%d learned, %d not learned."):format(nLearned, nNot)
    if nNot == 0 and nLearned > 0 then note = note .. " The game listed no not-learned recipes for this profession." end
    if not prof then note = "Open a profession window so its recipes can be read." end
    f.footer:SetText(note)
end

function P:Show()
    if not self.frame or not ns.db.panel.shown then return end
    -- built into the game's window instead (Integrated.lua); /cri panel still opens this one
    if ns.Integrated and ns.Integrated:Active() then return end
    self.frame:Show()
    self:Refresh()
end

function P:Hide()
    if self.frame then self.frame:Hide() end
end

function P:Toggle()
    ns.db.panel.shown = not ns.db.panel.shown
    if ns.db.panel.shown then
        self.frame:Show()
        self:Refresh()
        ns.Print("crafting panel shown (it opens with the profession window).")
    else
        self:Hide()
        ns.Print("crafting panel hidden.")
    end
end
