-- Crafting Info: built into the game's profession window (ProfessionsFrame).
--
--   Recipe list (the game's own):   Azure Silk Hood ............ +80s
--                                   Robe of Power
--   Selected recipe (details):      Crafting Info
--                                   Cost                 1g 20s
--                                   AH (after 5% cut)    2g 10s
--                                   Profit                 +80s
--                                   [i] Bolt of Silk Cloth x2    60s
--   Filter menu (the game's own):   Show (Crafting Info): All / Learned / Not learned
--   Under the recipe list:          [Scan AH: not learned] [Scan AH: reagents]
--
-- Profit (AH after the 5% cut minus the crafting cost) only shows once the product
-- has an AH price (a scan, Auctionator or TSM); nothing otherwise.
--
-- Only additions: our own font strings and frames on top of the game's window, hooked
-- with hooksecurefunc / callbacks (no Blizzard function is replaced). Every piece is
-- looked up by name and skipped if WoW Forever's window doesn't have it; /cri ui says
-- which pieces were found. If the recipe list isn't found, the separate panel
-- (Panel.lua) is used instead.

local _, ns = ...
local I = {}
ns.Integrated = I

local GREY = "|cff999999"
local found = {}   -- [piece] = true, for /cri ui
local installed = false
local filterSeen = false

local function Window() return _G.ProfessionsFrame end
local function Page() local w = Window(); return w and w.CraftingPage end
local function List() local p = Page(); return p and p.RecipeList end
local function Box() local l = List(); return l and l.ScrollBox end
local function Form() local p = Page(); return p and p.SchematicForm end

-- True when the game's recipe list is there, so the separate panel isn't needed.
function I:Active()
    return installed and found.list == true
end

local function Signed(v)
    return (v >= 0 and "|cff40ff40+" or "|cffff4040-") .. ns.Money(math.abs(v)) .. "|r"
end

---------------------------------------------------------------------------------------
-- Data: our record for one of the game's recipes
---------------------------------------------------------------------------------------

local byID, byName, builtFor

local function Record(recipeInfo)
    if type(recipeInfo) ~= "table" then return nil end
    local R = ns.Professions
    local list = R.current and R:List(R.current)
    if not byID or list ~= builtFor then
        byID, byName, builtFor = {}, {}, list
        for _, rec in ipairs(list or {}) do
            if rec.id then byID[rec.id] = rec end
            if rec.name then byName[rec.name] = rec end
        end
    end
    return (recipeInfo.recipeID and byID[recipeInfo.recipeID]) or (recipeInfo.name and byName[recipeInfo.name])
end

-- cost, missing, rows, net, profit (profit only when the product has an AH price)
local function Numbers(rec)
    local R = ns.Professions
    local cost, missing, rows = R:Cost(rec)
    local net = R:ProductValue(rec)
    local profit = (net and not missing and #rows > 0) and (net - cost) or nil
    return cost, missing, rows, net, profit
end

local function RecipeInfoOf(frame)
    local node = frame and frame.GetElementData and frame:GetElementData()
    local data = node and node.GetData and node:GetData()
    return data and data.recipeInfo
end

---------------------------------------------------------------------------------------
-- Recipe list: profit at the right of each recipe row
---------------------------------------------------------------------------------------

local function DecorateRow(frame)
    if not frame then return end
    local info = RecipeInfoOf(frame)
    local rec = info and Record(info)
    local profit = rec and select(5, Numbers(rec))
    if not profit then
        if frame.CRIProfit then frame.CRIProfit:Hide() end
        return
    end
    if not frame.CRIProfit then
        frame.CRIProfit = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.CRIProfit:SetPoint("RIGHT", frame, "RIGHT", -6, 0)
        frame.CRIProfit:SetJustifyH("RIGHT")
    end
    frame.CRIProfit:SetText(Signed(profit))
    frame.CRIProfit:Show()
end

local function DecorateAll()
    local box = Box()
    if box and box.ForEachFrame then
        box:ForEachFrame(function(frame) ns.Safe("recipe row", DecorateRow)(frame) end)
    end
end

---------------------------------------------------------------------------------------
-- Selected recipe: cost / AH / profit + reagent prices in the details
---------------------------------------------------------------------------------------

local MAX_REAGENTS = 8
local selected

local function CreateDetails(form)
    local d = CreateFrame("Frame", nil, form)
    d:SetSize(260, 60)
    d:SetPoint("TOPRIGHT", form, "TOPRIGHT", -12, -40) -- until the reagents are found (Place)
    d:SetFrameLevel(form:GetFrameLevel() + 20)
    d.lines = {}
    local function Line(i)
        local l = d.lines[i]
        if l then return l end
        l = {}
        l.left = d:CreateFontString(nil, "OVERLAY", i == 1 and "GameFontNormal" or "GameFontHighlightSmall")
        l.left:SetPoint("TOPLEFT", 0, -(i - 1) * 14 - (i > 1 and 4 or 0))
        l.left:SetJustifyH("LEFT")
        l.left:SetWidth(150)
        l.left:SetWordWrap(false)
        l.right = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l.right:SetPoint("TOPRIGHT", 0, -(i - 1) * 14 - (i > 1 and 4 or 0))
        l.right:SetJustifyH("RIGHT")
        d.lines[i] = l
        return l
    end
    d.Line = Line
    return d
end

-- Under the reagents: below the lowest shown reagent section of the game's details
-- (basic reagents, optional / finishing reagents), left-aligned with them.
local REAGENT_PARTS = { "Reagents", "OptionalReagents", "FinishingReagents" }

local function Place(d, form)
    local lowest, bottom
    for _, key in ipairs(REAGENT_PARTS) do
        local part = form[key]
        if part and part.IsShown and part:IsShown() then
            local b = part:GetBottom()
            if b and (not bottom or b < bottom) then lowest, bottom = part, b end
        end
    end
    d:ClearAllPoints()
    if lowest then
        d:SetPoint("TOPLEFT", lowest, "BOTTOMLEFT", 0, -12)
        found.reagentsAnchor = lowest == form.Reagents and "Reagents" or "below optional reagents"
    else
        d:SetPoint("TOPRIGHT", form, "TOPRIGHT", -12, -40)
        found.reagentsAnchor = false
    end
end

local function Icon(id)
    local icon = id and select(5, C_Item.GetItemInfoInstant(id))
    return icon and ("|T" .. icon .. ":0|t ") or ""
end

local function ShowDetails(recipeInfo)
    local form = Form()
    if not form then return end
    found.details = true
    I.details = I.details or CreateDetails(form)
    local d = I.details
    selected = recipeInfo or selected
    local rec = Record(selected)
    if not rec or not ns.db.integrated.details then d:Hide(); return end
    local cost, missing, rows, net, profit = Numbers(rec)
    local n = 0
    local function Add(left, right)
        n = n + 1
        local l = d.Line(n)
        l.left:SetText(left or "")
        l.right:SetText(right or "")
        l.left:Show(); l.right:Show()
    end
    Add("Crafting Info", "")
    if #rows > 0 then
        Add("Cost", ns.Money(cost) .. (missing and (GREY .. " +?|r") or ""))
    end
    if net then Add("AH (after 5% cut)", ns.Money(net)) end
    if profit then Add("Profit", Signed(profit)) end
    for i, c in ipairs(rows) do
        if i > MAX_REAGENTS then break end
        local price = c.cost and (ns.Money(c.cost) .. (c.tag == "vendor" and (GREY .. " (v)|r") or "")) or (GREY .. "?|r")
        Add(Icon(c.id) .. ns.Data.Name(c.id) .. " x" .. c.n, price)
    end
    for i = n + 1, #d.lines do d.lines[i].left:Hide(); d.lines[i].right:Hide() end
    d:SetHeight(n * 14 + 6)
    Place(d, form)
    -- the game lays the reagents out after Init: place again once it has
    C_Timer.After(0, ns.Safe("place details", function() Place(d, form) end))
    d:Show()
end

---------------------------------------------------------------------------------------
-- Filter menu: Show (Crafting Info) All / Learned / Not learned
---------------------------------------------------------------------------------------

local picked -- the last choice made in our filter part (if the game can't tell us)

local function ShowMode()
    local T = C_TradeSkillUI
    if not (T.GetShowLearned and T.GetShowUnlearned) then return picked end
    local learned, unlearned = T.GetShowLearned(), T.GetShowUnlearned()
    if learned and unlearned then return "all" end
    if learned then return "learned" end
    if unlearned then return "unlearned" end
    return picked
end

local Own -- the own not-learned list, below

local function SetShowMode(mode)
    local T = C_TradeSkillUI
    picked = mode
    T.SetShowLearned(mode ~= "unlearned")
    T.SetShowUnlearned(mode ~= "learned")
    -- the game's list rebuilds a moment later; then see whether it shows them
    C_Timer.After(0.3, ns.Safe("not learned list", function() Own:Update() end))
end

local function HookFilter()
    local T = C_TradeSkillUI
    if not (Menu and Menu.ModifyMenu and T and T.SetShowLearned and T.SetShowUnlearned) then return end
    found.filterApi = true
    Menu.ModifyMenu("MENU_PROFESSIONS_FILTER", function(_, root)
        filterSeen = true
        root:CreateDivider()
        root:CreateTitle("Show (Crafting Info)")
        for _, c in ipairs({ { "all", "All" }, { "learned", "Learned" }, { "unlearned", "Not learned" } }) do
            root:CreateRadio(c[2], function() return ShowMode() == c[1] end,
                ns.Safe("filter " .. c[1], function()
                    SetShowMode(c[1])
                end))
        end
    end)
end

---------------------------------------------------------------------------------------
-- Scan button under the recipe list
---------------------------------------------------------------------------------------

local function CreateScanButton()
    local list = List()
    if not list then return end
    local b = CreateFrame("Button", nil, list, "UIPanelButtonTemplate")
    b:SetSize(160, 22)
    b:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 0, -2)
    b:SetText("Scan AH: not learned")
    b:SetScript("OnClick", ns.Safe("scan button", function()
        local prof = ns.Professions.current
        if not prof then return end
        ns.Prices:ScanList(ns.Professions:UnlearnedScanItems(prof), prof .. ", not learned recipes")
    end))
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Scan AH: not learned")
        GameTooltip:AddLine("Looks up the reagents and products of this profession's not-learned recipes "
            .. "(not vendor items, not BoP products), so their profit can show. With the AH closed it runs "
            .. "when you next open it.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    found.scan = true

    -- next to it: the crafting reagents panel (Reagents.lua), opened on this profession
    local r = CreateFrame("Button", nil, list, "UIPanelButtonTemplate")
    r:SetSize(130, 22)
    r:SetPoint("LEFT", b, "RIGHT", 4, 0)
    r:SetText("Scan AH: reagents")
    r:SetScript("OnClick", ns.Safe("reagents button", function()
        ns.Reagents:Toggle(ns.Professions.current)
    end))
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Scan AH: crafting reagents")
        GameTooltip:AddLine("Pick which reagents of this (or any) profession to look up on the AH. "
            .. "Also on the Auction House window and with /cri reagents.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
end

---------------------------------------------------------------------------------------
-- Own not-learned list
--
-- WoW Forever's window can come up empty with "Not learned" (it hides the learned
-- recipes but doesn't list the unlearned ones), although the game does give them to
-- addons. Then this list is drawn in the empty recipe list, looking like the game's:
-- not-learned recipes (greyed), profit on the right when known, click for reagents.
---------------------------------------------------------------------------------------

Own = { rows = {}, expanded = {} }
local OWN_ROW = 20

-- How many recipes the game's list shows now, and how many of them are not learned.
local function NativeCounts()
    local box = Box()
    local provider = box and box.GetDataProvider and box:GetDataProvider()
    if not (provider and provider.ForEach) then return nil end
    local all, unlearned = 0, 0
    pcall(provider.ForEach, provider, function(node)
        local data = node and node.GetData and node:GetData()
        local info = data and data.recipeInfo
        if info then
            all = all + 1
            if not info.learned then unlearned = unlearned + 1 end
        end
    end, false)
    return all, unlearned
end
I.NativeCounts = NativeCounts

-- The game's search box (above the recipe list): its text, lower case, or nil.
local function SearchBox()
    local list = List()
    return list and (list.SearchBox or list.searchBox)
end

local function SearchText()
    local box = SearchBox()
    local text = box and box.GetText and box:GetText()
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
    text = text:match("^%s*(.-)%s*$"):lower()
    return text ~= "" and text or nil
end

-- A recipe matches the search when its name, its product or one of its reagents
-- contains the text (like the game's own search).
local function Matches(rec, text)
    if not text then return true end
    local function has(name) return type(name) == "string" and name:lower():find(text, 1, true) ~= nil end
    if has(rec.name) or (rec.out and has(ns.Data.Name(rec.out))) then return true end
    for _, r in ipairs(rec.reagents or {}) do
        if has(ns.Data.Name(r.id)) then return true end
    end
    return false
end

local function OwnEntries()
    local R = ns.Professions
    local out = {}
    local text = SearchText()
    for _, rec in ipairs((R.current and R:List(R.current)) or {}) do
        if rec.learned == false and Matches(rec, text) then
            local cost, missing, rows, net, profit = Numbers(rec)
            out[#out + 1] = { rec = rec, cost = cost, missing = missing, rows = rows, net = net, profit = profit }
        end
    end
    -- known profit first (highest on top), then by name
    table.sort(out, function(a, b)
        if (a.profit ~= nil) ~= (b.profit ~= nil) then return a.profit ~= nil end
        if a.profit and b.profit and a.profit ~= b.profit then return a.profit > b.profit end
        return (a.rec.name or "") < (b.rec.name or "")
    end)
    return out
end

function Own:Create()
    local box = Box()
    if self.frame or not box then return end
    local f = CreateFrame("Frame", nil, List())
    f:SetAllPoints(box)
    f:SetFrameLevel(box:GetFrameLevel() + 10)
    f:Hide()
    self.frame = f
    local ok, scroll = pcall(CreateFrame, "ScrollFrame", nil, f, "ScrollFrameTemplate")
    if not ok then scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate") end
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -18, 18)
    self.content = CreateFrame("Frame", nil, scroll)
    self.content:SetSize(10, 10)
    scroll:SetScrollChild(self.content)
    scroll:SetScript("OnSizeChanged", function(s, w) self.content:SetWidth(w) end)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.note:SetPoint("BOTTOMLEFT", 6, 2)
    f.note:SetPoint("BOTTOMRIGHT", -6, 2)
    f.note:SetJustifyH("LEFT")
    f.note:SetWordWrap(false)
    local search = SearchBox()
    if search and search.HookScript then
        search:HookScript("OnTextChanged", ns.Safe("search box", function()
            if Own.frame and Own.frame:IsShown() then Own:Fill() end
        end))
        found.search = true
    end
end

local function Atlas(tex, name, r, g, b, a)
    if not (tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)) then
        tex:SetColorTexture(r, g, b, a)
        return
    end
    tex:SetAtlas(name)
end

function Own:Row(i)
    local r = self.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, self.content)
    r:SetHeight(OWN_ROW)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * OWN_ROW)
    r:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    Atlas(r.hl, "Professions_Recipe_Hover", 1, 1, 1, 0.08)
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.label:SetPoint("LEFT", 8, 0)
    r.label:SetPoint("RIGHT", -70, 0)
    r.label:SetJustifyH("LEFT")
    r.label:SetWordWrap(false)
    r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.right:SetPoint("RIGHT", -6, 0)
    r.right:SetJustifyH("RIGHT")
    r:SetScript("OnClick", ns.Safe("not learned row", function(self)
        if self.recipe then
            Own.expanded[self.recipe] = not Own.expanded[self.recipe] or nil
            Own:Fill()
        end
    end))
    r:SetScript("OnEnter", ns.Safe("not learned tooltip", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        if self.entry then
            local e = self.entry
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Crafting Info (not learned)", 1, 0.82, 0)
            if #e.rows > 0 then
                GameTooltip:AddDoubleLine("Cost", ns.Money(e.cost) .. (e.missing and " +?" or ""), 1, 1, 1, 1, 1, 1)
            end
            if e.net then GameTooltip:AddDoubleLine("AH (after 5% cut)", ns.Money(e.net), 1, 1, 1, 1, 1, 1) end
            if e.profit then GameTooltip:AddDoubleLine("Profit", Signed(e.profit), 1, 1, 1, 1, 1, 1) end
            GameTooltip:AddLine("Click to show its reagents.", 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end))
    r:SetScript("OnLeave", GameTooltip_Hide)
    self.rows[i] = r
    return r
end

function Own:Fill()
    if not self.frame then return end
    local list = OwnEntries()
    local n = 0
    for _, e in ipairs(list) do
        n = n + 1
        local r = self:Row(n)
        r.recipe, r.itemID, r.entry = e.rec.name, e.rec.out, e
        r.label:SetFontObject("GameFontHighlight")
        r.label:SetText(GREY .. (Own.expanded[e.rec.name] and "- " or "+ ") .. (e.rec.name or "?") .. "|r")
        r.right:SetText(e.profit and Signed(e.profit) or "")
        r:Show()
        if Own.expanded[e.rec.name] then
            for _, c in ipairs(e.rows) do
                n = n + 1
                local s = self:Row(n)
                s.recipe, s.itemID, s.entry = nil, c.id, nil
                s.label:SetFontObject("GameFontHighlightSmall")
                s.label:SetText("      " .. Icon(c.id) .. ns.Data.Name(c.id) .. " x" .. c.n)
                s.right:SetText(c.cost and (ns.Money(c.cost) .. (c.tag == "vendor" and (GREY .. " (v)|r") or ""))
                    or (GREY .. "?|r"))
                s:Show()
            end
        end
    end
    for i = n + 1, #self.rows do self.rows[i]:Hide() end
    self.content:SetHeight(math.max(10, n * OWN_ROW))
    local priced = 0
    for _, e in ipairs(list) do if e.profit then priced = priced + 1 end end
    local text = SearchText()
    self.frame.note:SetText(("%d not learned (%d with profit)%s - Crafting Info list"):format(#list, priced,
        text and (' matching "' .. text .. '"') or ""))
end

-- Show the own list when "Not learned" is picked and the game's list has none of them.
function Own:Update()
    if not installed then return end
    local mode = ShowMode()
    local all, unlearned = NativeCounts()
    I.lastCheck = { mode = mode, all = all, unlearned = unlearned }
    local R = ns.Professions
    local have = false
    for _, rec in ipairs((R.current and R:List(R.current)) or {}) do
        if rec.learned == false then have = true; break end
    end
    local want = mode == "unlearned" and have and (unlearned or 0) == 0
    self:NoResultsText(not want)
    if not want then
        if self.frame then self.frame:Hide() end
        return
    end
    self:Create()
    if not self.frame then return end
    found.ownList = true
    self.frame:Show()
    self:Fill()
end

-- The game's "There are no results with your current filters" text sits under our
-- list: made invisible (alpha 0, so the game showing it again doesn't matter) while
-- our list is up, back to normal otherwise. Found by its field name, else by its text.
local function FindNoResults()
    local list = List()
    if not list then return end
    local known = list.NoResultsText or (list.ScrollBox and list.ScrollBox.NoResultsText)
    if known then return known end
    local function Search(frame, depth)
        for _, region in ipairs({ frame:GetRegions() }) do
            if region.GetText and region:GetObjectType() == "FontString" then
                local text = region:GetText()
                if type(text) == "string" and not (issecretvalue and issecretvalue(text))
                    and text:lower():find("no results", 1, true) then
                    return region
                end
            end
        end
        if depth >= 6 then return end
        for _, child in ipairs({ frame:GetChildren() }) do
            if child ~= Own.frame then
                local hit = Search(child, depth + 1)
                if hit then return hit end
            end
        end
    end
    -- the recipe list first, then the whole crafting page
    return Search(list, 0) or (Page() and Search(Page(), 0))
end

function Own:NoResultsText(visible)
    if not visible and not self.noResults then self.noResults = FindNoResults() end
    if not visible and not self.noResults then
        -- the game may set the text a moment later
        C_Timer.After(0.5, ns.Safe("no results text", function()
            if not self.noResults and self.frame and self.frame:IsShown() then
                self.noResults = FindNoResults()
                if self.noResults then found.noResults = true; self.noResults:SetAlpha(0) end
            end
        end))
    end
    local fs = self.noResults
    if not fs then return end
    found.noResults = true
    fs:SetAlpha(visible and 1 or 0)
end

---------------------------------------------------------------------------------------
-- Install / refresh
---------------------------------------------------------------------------------------

function I:Install()
    if installed or not Window() then return end
    local box = Box()
    if not box then return end
    installed = true
    found.window, found.list = true, true

    if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(box, function(_, frame)
            ns.Safe("recipe row", DecorateRow)(frame)
        end, I, true)
        found.rowHook = true
    elseif box.RegisterCallback and ScrollBoxListMixin and ScrollBoxListMixin.Event then
        box:RegisterCallback(ScrollBoxListMixin.Event.OnDataRangeChanged, function()
            ns.Safe("recipe rows", DecorateAll)()
        end, I)
        found.rowHook = true
    end

    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("ProfessionsRecipeListMixin.Event.OnRecipeSelected", function(_, info)
            ns.Safe("recipe selected", ShowDetails)(info)
        end, I)
    end
    local form = Form()
    if form and form.Init then
        hooksecurefunc(form, "Init", function(_, info) ns.Safe("recipe details", ShowDetails)(info) end)
    end

    HookFilter()
    ns.Safe("scan button", CreateScanButton)()
    if ns.Panel then ns.Panel:Hide() end
    DecorateAll()
end

-- New prices or a re-read profession: update what's on screen.
function I:Refresh()
    if not installed then return end
    local w = Window()
    if not (w and w:IsShown()) then return end
    byID, builtFor = nil, nil
    DecorateAll()
    if selected then ShowDetails(selected) end
    Own:Update()
end

function I:Start()
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:RegisterEvent("TRADE_SKILL_SHOW")
    f:SetScript("OnEvent", ns.Safe("window hooks", function(_, event, name)
        if event == "ADDON_LOADED" and name ~= "Blizzard_Professions" then return end
        C_Timer.After(0, ns.Safe("install window hooks", function() I:Install(); I:Refresh() end))
    end))
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Blizzard_Professions") then
        I:Install()
    end
end

-- /cri ui: which parts of the game's window were found.
function I:Report()
    local function yn(v) return v and "found" or "NOT found" end
    return table.concat({
        "Crafting Info: built into the game's profession window",
        "",
        "Profession window (ProfessionsFrame): " .. yn(Window() ~= nil),
        "Recipe list (CraftingPage.RecipeList.ScrollBox): " .. yn(Box() ~= nil),
        "Recipe details (CraftingPage.SchematicForm): " .. yn(Form() ~= nil),
        "Hooked in: " .. tostring(installed),
        "Row hook (profit per recipe): " .. yn(found.rowHook),
        "Filter API (C_TradeSkillUI.SetShowLearned/Unlearned + Menu): " .. yn(found.filterApi),
        "Filter menu opened with our options this session: " .. tostring(filterSeen),
        "Game's filter now: show learned = " .. tostring(C_TradeSkillUI.GetShowLearned and C_TradeSkillUI.GetShowLearned())
            .. ", show unlearned = " .. tostring(C_TradeSkillUI.GetShowUnlearned and C_TradeSkillUI.GetShowUnlearned())
            .. ", game's list now shows " .. tostring((NativeCounts())) .. " recipes",
        "Details box shown this session: " .. tostring(found.details == true),
        "Scan button: " .. yn(found.scan),
        "Details block placed under: " .. tostring(found.reagentsAnchor or "the top right (reagents not found)"),
        "Last 'Not learned' check: " .. (I.lastCheck and ("mode " .. tostring(I.lastCheck.mode)
            .. ", game's list shows " .. tostring(I.lastCheck.all) .. " recipes, "
            .. tostring(I.lastCheck.unlearned) .. " of them not learned") or "none yet"),
        "Own not-learned list used this session: " .. tostring(found.ownList == true),
        "Search box (filters our list too): " .. yn(found.search),
        "Game's \"no results\" text found (hidden under our list): " .. tostring(found.noResults == true),
        "Separate panel in use instead: " .. tostring(not I:Active()),
    }, "\n")
end
