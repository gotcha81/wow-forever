-- Crafting Info: "Scan AH: crafting reagents".
--
--   Crafting Info: Scan AH for crafting reagents                     [x]
--   Alchemy (2)      Tailoring: 54 reagents, 3 ticked   [Tick all] [Untick all]
--   Blacksmithing    [x] [i] Linen Cloth                    12s   (5 min)
--   Cooking          [ ] [i] Wool Cloth                     not checked
--   ...              [x] [i] Silk Cloth                     none listed
--   Tailoring (3)
--                    [Scan AH Tailoring (3)] [Scan AH: all professions (469)]
--
-- Pick a profession on the left (you don't need to have it), tick the reagents to look
-- up and press "Scan AH <profession>". Nothing is scanned until you press it (the
-- automatic scan when the AH opens doesn't include these). "Scan AH: all professions"
-- looks up every listed reagent of every profession, ticked or not (the user's
-- choice), each item once. With the AH closed, the
-- list is kept and runs when you next open it.
--
-- Reagents of a profession: the built-in list (ReagentData.lua), plus the reagents of
-- every recipe your characters have opened in that profession (learned or not), plus
-- CraftLib's recipes if that addon is installed. Items a vendor always sells (no
-- limit) are never listed or scanned.
--
-- Ticks are saved account wide by item: CraftingInfoDB.reagentScan[itemID] = true.
-- An item in two professions (Linen Cloth in Tailoring and First Aid) is ticked in both.
--
-- Where: a "Crafting reagents" tab in the Auction House window's own tab row (after
-- Buy / Sell / Auctions), a "Scan AH: reagents" button under the profession window's
-- recipe list, and /cri reagents (anywhere).
--
-- Look: the panel uses the Auction House's own frame, inset and list textures (atlases
-- such as "auctionhouse-nav-button"), so it reads as part of the AH. Every one of those
-- is checked before use: when a template or atlas is missing, a plain fallback is drawn.

local _, ns = ...
local G = {}
ns.Reagents = G

local ORDER = { "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "First Aid",
                "Leatherworking", "Mining", "Tailoring" }
local WIDTH, HEIGHT = 520, 480
local LEFT_W = 130
local ROW_H = 20
local GREY = "|cff999999"

---------------------------------------------------------------------------------------
-- Look helpers (Auction House theme with fallbacks)
---------------------------------------------------------------------------------------

-- CreateFrame with the first template that exists. Unknown templates make CreateFrame
-- throw, so each try is wrapped in pcall. "" = no template.
local function TryCreate(kind, name, parent, ...)
    for i = 1, select("#", ...) do
        local tpl = select(i, ...)
        local ok, f = pcall(CreateFrame, kind, name, parent, tpl ~= "" and tpl or nil)
        if ok and f then return f, tpl end
    end
end

-- Put an atlas on a texture if the game has it; false if not (caller draws a fallback).
local function Atlas(tex, name)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) then
        tex:SetAtlas(name)
        return true
    end
    return false
end

-- A dark inset box like the AH's category list and item list. bgAtlas is the AH's
-- background art for that box.
local function Inset(parent, bgAtlas)
    local box, tpl = TryCreate("Frame", nil, parent, "InsetFrameTemplate", "BackdropTemplate")
    if tpl == "BackdropTemplate" then
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
                          edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
                          insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        box:SetBackdropColor(0, 0, 0, 0.6)
        box:SetBackdropBorderColor(0.5, 0.5, 0.5)
    end
    local bg = box:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetPoint("TOPLEFT", 3, -3)
    bg:SetPoint("BOTTOMRIGHT", -3, 3)
    if not Atlas(bg, bgAtlas) then bg:Hide() end
    return box
end

---------------------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------------------

local function CraftLibAPI()
    local lib = _G.CraftLib
    if type(lib) == "table" and type(lib.GetProfessions) == "function" then return lib end
end

local function IsVendor(id)
    if ns.Professions:IsVendorItem(id) then return true end
    local lib = CraftLibAPI()
    if lib and type(lib.GetVendorBuyPrice) == "function" then
        local ok, v = pcall(lib.GetVendorBuyPrice, lib, id)
        if ok and v then return true end
    end
    return false
end

-- Every profession to show: the built-in ones, plus any profession your characters
-- have opened or CraftLib knows.
function G:Professions()
    local seen, list = {}, {}
    for _, p in ipairs(ORDER) do seen[p] = true; list[#list + 1] = p end
    local extra = {}
    for _, profs in pairs(ns.db.recipes) do
        if type(profs) == "table" then
            for name in pairs(profs) do
                if type(name) == "string" and name ~= "?" and not seen[name] then seen[name] = true; extra[#extra + 1] = name end
            end
        end
    end
    local lib = CraftLibAPI()
    if lib then
        local ok, profs = pcall(lib.GetProfessions, lib)
        for _, p in pairs(ok and type(profs) == "table" and profs or {}) do
            local name = type(p) == "table" and p.name
            if type(name) == "string" and not seen[name] then seen[name] = true; extra[#extra + 1] = name end
        end
    end
    table.sort(extra)
    for _, p in ipairs(extra) do list[#list + 1] = p end
    return list
end

-- The reagents of one profession (item IDs, vendor items left out), sorted by name.
-- Gathered once per opening of the panel (G.cache is emptied when it opens).
G.cache = {}
local function Gather(prof)
    local set = {}
    for _, id in ipairs(ns.REAGENT_DATA[prof] or {}) do set[id] = true end
    for _, profs in pairs(ns.db.recipes) do
        local p = type(profs) == "table" and profs[prof]
        for _, rec in ipairs(type(p) == "table" and type(p.list) == "table" and p.list or {}) do
            for _, r in ipairs(rec.reagents or {}) do
                if r.id then set[r.id] = true end
            end
        end
    end
    local lib = CraftLibAPI()
    if lib then
        local ok, profs = pcall(lib.GetProfessions, lib)
        for _, p in pairs(ok and type(profs) == "table" and profs or {}) do
            if type(p) == "table" and p.name == prof then
                for _, rec in ipairs(type(p.recipes) == "table" and p.recipes or {}) do
                    for _, r in ipairs(type(rec.reagents) == "table" and rec.reagents or {}) do
                        if type(r.itemId) == "number" then set[r.itemId] = true end
                    end
                end
            end
        end
    end
    local list = {}
    for id in pairs(set) do
        if not IsVendor(id) then list[#list + 1] = id end
    end
    return list
end

function G:Items(prof)
    if not self.cache[prof] then self.cache[prof] = Gather(prof) end
    local list = {}
    for i, id in ipairs(self.cache[prof]) do list[i] = id end
    local names = {}
    for _, id in ipairs(list) do names[id] = ns.Data.Name(id) end
    table.sort(list, function(a, b)
        if names[a] ~= names[b] then return names[a] < names[b] end
        return a < b
    end)
    return list
end

function G:Ticked(id) return ns.db.reagentScan[id] == true end

function G:SetTicked(id, on)
    ns.db.reagentScan[id] = on and true or nil
end

-- The ticked reagents of one profession.
function G:TickedItems(prof)
    local out = {}
    for _, id in ipairs(self:Items(prof)) do
        if self:Ticked(id) then out[#out + 1] = id end
    end
    return out
end

function G:Scan(prof)
    local ids = self:TickedItems(prof)
    if #ids == 0 then
        ns.Print("tick the " .. prof .. " reagents to look up first.")
        return
    end
    ns.Prices:ScanList(ids, prof .. " reagents")
end

-- Every listed reagent of every profession, ticks ignored, each item once.
function G:AllItems()
    local seen, out = {}, {}
    for _, prof in ipairs(self:Professions()) do
        for _, id in ipairs(self:Items(prof)) do
            if not seen[id] then seen[id] = true; out[#out + 1] = id end
        end
    end
    return out
end

function G:ScanAll()
    ns.Prices:ScanList(self:AllItems(), "all professions' reagents")
end

---------------------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------------------

local rows, profButtons = {}, {}

local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, G.content)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", G.content, "RIGHT", 0, 0)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    if not Atlas(hl, "auctionhouse-ui-row-highlight") then hl:SetColorTexture(1, 1, 1, 0.08) end
    hl:SetBlendMode("ADD")
    r.check = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
    r.check:SetSize(20, 20)
    r.check:SetPoint("LEFT", 0, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(16, 16)
    r.icon:SetPoint("LEFT", r.check, "RIGHT", 2, 0)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    r.name:SetPoint("RIGHT", r, "RIGHT", -110, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.price = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.price:SetPoint("RIGHT", -4, 0)
    r.price:SetJustifyH("RIGHT")
    local function Toggle(on)
        if not r.id then return end
        G:SetTicked(r.id, on)
        G:Refresh()
    end
    r.check:SetScript("OnClick", ns.Safe("reagent tick", function(self) Toggle(self:GetChecked()) end))
    r:SetScript("OnClick", ns.Safe("reagent tick", function() Toggle(not G:Ticked(r.id)) end))
    r:SetScript("OnEnter", ns.Safe("reagent tooltip", function(self)
        if not self.id then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.id)
        GameTooltip:Show()
    end))
    r:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = r
    return r
end

local function PriceText(id)
    local price, source, seenAt, none = ns.Prices:Get(id)
    if price then
        local age = (source == "scan" and seenAt) and (GREY .. " (" .. ns.Prices:Age(seenAt) .. ")|r") or ""
        return ns.Money(price) .. age
    end
    if none then return GREY .. "none listed (" .. ns.Prices:Age(seenAt) .. ")|r" end
    return GREY .. "not checked|r"
end

-- A profession button in the left list, drawn like the AH's category buttons.
local function ProfButton(i)
    local b = profButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, G.cats)
    b:SetHeight(20)
    b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 21)
    b:SetPoint("RIGHT", G.cats, "RIGHT", -4, 0)
    local normal = b:CreateTexture(nil, "BACKGROUND")
    normal:SetAllPoints()
    if not Atlas(normal, "auctionhouse-nav-button") then normal:Hide() end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    if Atlas(hl, "auctionhouse-nav-button-highlight") then hl:SetBlendMode("ADD")
    else hl:SetColorTexture(1, 1, 1, 0.12) end
    b.sel = b:CreateTexture(nil, "ARTWORK")
    b.sel:SetAllPoints()
    if Atlas(b.sel, "auctionhouse-nav-button-select") then b.sel:SetBlendMode("ADD")
    else b.sel:SetColorTexture(1, 0.82, 0, 0.18) end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetPoint("RIGHT", -4, 0)
    b.text:SetJustifyH("LEFT")
    b:SetScript("OnClick", ns.Safe("reagent profession", function(self)
        ns.db.reagents.prof = self.prof
        G.scroll:SetVerticalScroll(0)
        G:Refresh()
    end))
    profButtons[i] = b
    return b
end

function G:Create()
    if self.frame then return end
    -- The AH's own window frame (gold-edged, title bar, close button), without the
    -- portrait circle: docked at the AH's right edge a portrait would cover its corner.
    local f, tpl = TryCreate("Frame", "CraftingInfoReagentFrame", UIParent,
                             "PortraitFrameTemplate", "ButtonFrameTemplate", "BackdropTemplate")
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    local themed = tpl ~= "BackdropTemplate"
    if themed then
        if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
        if f.NineSlice and NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
            pcall(NineSliceUtil.ApplyLayoutByName, f.NineSlice, "ButtonFrameTemplateNoPortrait")
        end
        if f.PortraitContainer then f.PortraitContainer:Hide() end
        if f.portrait then f.portrait:Hide() end
        if f.Inset then f.Inset:Hide() end -- ButtonFrameTemplate's big inset; we draw our own
    else
        f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 24,
                        insets = { left = 6, right = 6, top = 6, bottom = 6 } })
        f:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
    end
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not self.onAH then self:StartMoving() end end)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, "CraftingInfoReagentFrame")
    self.frame = f

    -- title: in the template's title bar when themed
    local TITLE = "Crafting Info: Scan AH for crafting reagents"
    local titleText = f.TitleContainer and f.TitleContainer.TitleText or f.TitleText
    if themed and f.SetTitle then
        f:SetTitle(TITLE)
    elseif themed and titleText then
        titleText:SetText(TITLE)
    else
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.title:SetPoint("TOPLEFT", 14, -12)
        f.title:SetText(TITLE)
    end
    if not (themed and f.CloseButton) then
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)
    end

    -- left: profession list, in an inset like the AH's category list
    local top = themed and -28 or -34
    self.cats = Inset(f, "auctionhouse-background-categories")
    self.cats:SetPoint("TOPLEFT", 8, top)
    self.cats:SetPoint("BOTTOMLEFT", 8, 66)
    self.cats:SetWidth(LEFT_W)

    local right = LEFT_W + 14
    f.header = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.header:SetPoint("TOPLEFT", right + 2, top - 6)
    f.header:SetJustifyH("LEFT")

    local none = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    none:SetSize(80, 22)
    none:SetPoint("TOPRIGHT", -10, top - 20)
    none:SetText("Untick all")
    local all = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    all:SetSize(70, 22)
    all:SetPoint("RIGHT", none, "LEFT", -4, 0)
    all:SetText("Tick all")
    local function SetAll(on)
        for _, id in ipairs(G:Items(ns.db.reagents.prof)) do G:SetTicked(id, on) end
        G:Refresh()
    end
    all:SetScript("OnClick", ns.Safe("tick all", function() SetAll(true) end))
    none:SetScript("OnClick", ns.Safe("untick all", function() SetAll(false) end))

    -- right: reagent list, in an inset like the AH's item list. The modern thin scroll
    -- bar (ScrollFrameTemplate) is what the AH uses; the old one is the fallback.
    local list = Inset(f, "auctionhouse-background-index")
    list:SetPoint("TOPLEFT", right, top - 46)
    list:SetPoint("BOTTOMRIGHT", -8, 66)
    local scroll = TryCreate("ScrollFrame", nil, list, "ScrollFrameTemplate", "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -24, 4)
    self.content = CreateFrame("Frame", nil, scroll)
    self.content:SetSize(WIDTH - right - 8 - 28, 10)
    scroll:SetScrollChild(self.content)
    self.scroll = scroll

    local scan = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    scan:SetHeight(24)
    scan:SetPoint("BOTTOMLEFT", right, 34)
    scan:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -184, 34)
    scan:SetScript("OnClick", ns.Safe("scan reagents", function() G:Scan(ns.db.reagents.prof) end))
    scan:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self:GetText())
        GameTooltip:AddLine("Looks up the lowest AH price of every ticked reagent. With the Auction House "
            .. "closed, the list runs when you next open it.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    scan:SetScript("OnLeave", GameTooltip_Hide)
    f.scan = scan

    local scanAll = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    scanAll:SetHeight(24)
    scanAll:SetPoint("LEFT", scan, "RIGHT", 4, 0)
    scanAll:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    scanAll:SetScript("OnClick", ns.Safe("scan all reagents", function() G:ScanAll() end))
    scanAll:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Scan AH: all professions")
        GameTooltip:AddLine(("Looks up every listed reagent of every profession, ticked or not: %d items, "
            .. "each once. That takes several minutes. With the Auction House closed, it runs when you "
            .. "next open it."):format(self.count or 0), 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    scanAll:SetScript("OnLeave", GameTooltip_Hide)
    f.scanAll = scanAll

    f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.footer:SetPoint("BOTTOMLEFT", 12, 12)
    f.footer:SetPoint("BOTTOMRIGHT", -12, 12)
    f.footer:SetJustifyH("LEFT")
    f.footer:SetText("Items a vendor always sells are left out. Ticks are saved for all your characters.")

    f:SetScript("OnShow", ns.Safe("reagent panel", function()
        wipe(G.cache)
        G:Refresh()
        G:TabState()
    end))
    f:SetScript("OnHide", ns.Safe("reagent panel closed", function()
        G:OnUserClose()
        G:TabState()
    end))

    -- names and icons arrive a moment after they're first asked for
    local pending = false
    f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    f:SetScript("OnEvent", function(self)
        if pending or not self:IsShown() then return end
        pending = true
        C_Timer.After(0.3, ns.Safe("reagent names", function() pending = false; G:Refresh() end))
    end)
end

function G:Refresh()
    local f = self.frame
    if not (f and f:IsShown()) then return end
    local profs = self:Professions()
    local prof = ns.db.reagents.prof
    local valid = false
    for _, p in ipairs(profs) do if p == prof then valid = true end end
    if not valid then prof = profs[1]; ns.db.reagents.prof = prof end

    for i, p in ipairs(profs) do
        local b = ProfButton(i)
        b.prof = p
        local n = #self:TickedItems(p)
        b.text:SetText(n > 0 and (p .. " |cffffffff(" .. n .. ")|r") or p)
        b.sel:SetShown(p == prof)
        b:Show()
    end
    for i = #profs + 1, #profButtons do profButtons[i]:Hide() end

    local items = self:Items(prof)
    local ticked = 0
    for i, id in ipairs(items) do
        local r = Row(i)
        r.id = id
        local on = self:Ticked(id)
        if on then ticked = ticked + 1 end
        r.check:SetChecked(on)
        r.icon:SetTexture(C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or 134400)
        r.name:SetText(ns.Data.Name(id))
        r.price:SetText(PriceText(id))
        r:Show()
    end
    for i = #items + 1, #rows do rows[i]:Hide(); rows[i].id = nil end
    self.content:SetHeight(math.max(10, #items * ROW_H))
    f.header:SetText(("%s: %d reagents, %d ticked"):format(prof, #items, ticked))
    f.scan:SetText(("Scan AH %s (%d)"):format(prof, ticked))
    f.scan:SetEnabled(ticked > 0)
    local n = #self:AllItems()
    f.scanAll.count = n
    f.scanAll:SetText(("Scan AH: all professions (%d)"):format(n))
end

-- Open on a profession; onAH = docked to the Auction House window.
function G:Show(prof, host)
    self:Create()
    if prof then ns.db.reagents.prof = prof end
    local f = self.frame
    f:ClearAllPoints()
    if host then
        -- docked at the AH's right edge, as tall as the AH so the two read as one
        f.onAH = true
        f:SetPoint("TOPLEFT", host, "TOPRIGHT", 2, 0)
        f:SetHeight(math.max(HEIGHT, host:GetHeight() or 0))
    else
        f.onAH = false
        f:SetPoint("CENTER")
        f:SetHeight(HEIGHT)
    end
    if f:IsShown() then self:Refresh() else f:Show() end
end

function G:Toggle(prof)
    self:Create()
    if self.frame:IsShown() and not prof then self.frame:Hide() else self:Show(prof, self:AHHost()) end
end

---------------------------------------------------------------------------------------
-- Auction House: a tab in the AH's own tab row (after Buy / Sell / Auctions)
---------------------------------------------------------------------------------------

function G:AHHost()
    local ah = _G.AuctionHouseFrame or _G.AuctionFrame
    if ah and ah:IsShown() then return ah end
end

-- The AH's bottom tabs: the modern AuctionHouseFrame.Tabs (other addons such as
-- Auctionator add theirs there too) or the old AuctionFrameTab1..n.
local function AHTabs(ah)
    local list = {}
    for _, t in ipairs(type(ah.Tabs) == "table" and ah.Tabs or {}) do list[#list + 1] = t end
    for i = 1, 20 do
        local t = _G["AuctionFrameTab" .. i]
        if not t then break end
        list[#list + 1] = t
    end
    return list
end

-- Put our tab right after the rightmost shown AH tab, with the same gap the AH uses
-- between its own tabs. Re-done each time the AH opens (other addons add tabs late).
local function PlaceTab(ah, tab)
    local last, lastRight
    for _, t in ipairs(AHTabs(ah)) do
        if t ~= tab and t.IsShown and t:IsShown() then
            local r = t:GetRight()
            if r and (not lastRight or r > lastRight) then last, lastRight = t, r end
        end
    end
    tab:ClearAllPoints()
    if not last then
        tab:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 20, 2)
        return
    end
    local gap = 3
    local _, rel, _, x = last:GetPoint(1)
    for _, t in ipairs(AHTabs(ah)) do
        if rel == t and type(x) == "number" then gap = x end
    end
    tab:SetPoint("LEFT", last, "RIGHT", gap, 0)
end

-- The tab looks selected while the panel is open, like the AH's own tabs. A selected
-- tab is disabled by the game's tab code; the panel's X / Escape closes it.
function G:TabState()
    local t = self.tab
    if not t or not t.themed then return end
    local open = self.frame and self.frame:IsShown() and self.frame.onAH
    if open then pcall(PanelTemplates_SelectTab, t) else pcall(PanelTemplates_DeselectTab, t) end
end

local function AttachTab()
    local ah = _G.AuctionHouseFrame or _G.AuctionFrame
    if not ah then return end
    if not G.tab then
        -- the game's tab template (the one Buy / Sell / Auctions are drawn with); a
        -- plain button if this client doesn't have it. Named because the game's tab
        -- functions look parts up by name on older clients.
        local t, tpl = TryCreate("Button", "CraftingInfoAHReagentTab", ah,
                                 "PanelTabButtonTemplate", "CharacterFrameTabButtonTemplate", "UIPanelButtonTemplate")
        t.themed = tpl ~= "UIPanelButtonTemplate"
        if not t.themed then t:SetSize(130, 22) end
        t:SetText("Crafting reagents")
        if t.themed then pcall(PanelTemplates_TabResize, t, 0) end
        t.host = ah
        t:SetScript("OnClick", ns.Safe("reagent tab", function()
            if SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            ns.db.reagents.onAH = true
            G:Show(nil, ah)
        end))
        t:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Crafting Info: Scan AH for crafting reagents")
            GameTooltip:AddLine("Pick reagents per profession and look up their AH prices.", 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        t:SetScript("OnLeave", GameTooltip_Hide)
        G.tab = t
    end
    PlaceTab(ah, G.tab)
    G.tab:Show()
    if ns.db.reagents.onAH then G:Show(nil, ah) end
    G:TabState()
end

function G:Start()
    local f = CreateFrame("Frame")
    pcall(f.RegisterEvent, f, "AUCTION_HOUSE_SHOW")
    pcall(f.RegisterEvent, f, "AUCTION_HOUSE_CLOSED")
    f:SetScript("OnEvent", ns.Safe("reagent AH events", function(_, event)
        if event == "AUCTION_HOUSE_SHOW" then
            C_Timer.After(0, ns.Safe("reagent tab", AttachTab))
        elseif G.frame and G.frame.onAH then
            -- the AH closed: closing the panel with it isn't "closing it by hand"
            G.closingWithAH = true
            G.frame:Hide()
            G.closingWithAH = false
        end
    end))
end

-- Closing the docked panel by hand (X / Escape) means: don't open it with the AH next time.
function G:OnUserClose()
    if self.frame and self.frame.onAH and not self.closingWithAH then ns.db.reagents.onAH = false end
end
