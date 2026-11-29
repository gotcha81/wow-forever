-- NPC Map Finder: the search bar in the world map's top bar.
--
--   32/40 | Eastern Kingdoms | Riverglades | [Find an NPC        ] [x] Keep pinned
--                                            Rexxar          Desolace
--                                            Rexxar's Pet    (2 NPCs) ...
--
-- Right after the map's title text, as wide as the room up to the next box or button
-- in the bar (the quest log's search, OpenMap's search, the window buttons). Type two
-- letters for the list; click a name (or press Enter for the first) to pin every spot
-- of every NPC with that name, plus the route of NPCs that walk around.
-- Our own frames on the map, made out of combat; nothing of Blizzard's or OpenMap's is
-- moved or changed.

local _, ns = ...
local S = {}
ns.Search = S

local GAP        = 8
local BOX_MIN    = 80
local BOX_MAX    = 200
local MAX_ROWS   = 10
local ROW_H      = 18

local keep = false -- "Keep pinned": unticked at every login (the user's default: remove)

function S:KeepPinned() return keep end

-- Positions are compared in SCREEN units: each frame can have its own scale (the bar's
-- text sits in a frame drawn at another scale than the map). Text has no
-- GetEffectiveScale on this client: its frame's.
local function Scale(obj)
    if obj.GetEffectiveScale then return obj:GetEffectiveScale() or 1 end
    local parent = obj.GetParent and obj:GetParent()
    return parent and parent.GetEffectiveScale and parent:GetEffectiveScale() or 1
end

-- The top bar's row: the height of the window's close button (it sits in the bar).
local function BarY(map)
    local border = map.BorderFrame
    for _, b in ipairs({ border and border.CloseButton, border and border.MaximizeMinimizeFrame, map.NavBar }) do
        if b and b.IsVisible and b:IsVisible() then
            local _, y = b:GetCenter()
            if y then return y * Scale(b) end
        end
    end
end

-- Shown and not see-through. Text has no GetEffectiveAlpha on this client (frames do):
-- its own alpha times its frame's.
local function Visible(region)
    if not region:IsVisible() then return false end
    local alpha = region.GetAlpha and region:GetAlpha() or 1
    local parent = region:GetParent()
    if parent and parent.GetEffectiveAlpha then alpha = alpha * (parent:GetEffectiveAlpha() or 1) end
    return alpha > 0.05
end

-- Where the bar's text ends (screen x) and its row (screen y): the right end of the last
-- visible text in the bar's row, left of `limit` (whoever draws it: the game's map
-- title, its navigation bar, another addon). Not text in edit boxes (search boxes).
function S:TextEnd(map, barY, limit)
    local best, bestY, bestName
    local skip = { [map.ScrollContainer or 0] = true, [self.holder or 0] = true,
                   [QuestMapFrame or 0] = true }
    local function Check(fs, where)
        if not (fs.GetText and Visible(fs)) then return end
        local text = fs:GetText()
        if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) or text:match("^%s*$") then return end
        local sc = Scale(fs)
        local cx, cy = fs:GetCenter()
        if not cy then return end
        cx, cy = cx * sc, cy * sc
        if math.abs(cy - barY) > 12 * sc then return end
        local sw = (fs:GetStringWidth() or 0) * sc
        local j = fs.GetJustifyH and fs:GetJustifyH() or "CENTER"
        local right
        if j == "LEFT" then right = (fs:GetLeft() or 0) * sc + sw
        elseif j == "RIGHT" then right = (fs:GetRight() or 0) * sc
        else right = cx + sw / 2 end
        if right and right < limit and (not best or right > best) then
            best, bestY, bestName = right, cy, where .. ': "' .. text:sub(1, 40) .. '"'
            self.barFrame = fs:GetParent()
        end
    end
    local function Walk(frame, depth, where)
        if skip[frame] or frame:GetObjectType() == "EditBox" or not frame:IsVisible() then return end
        for _, r in ipairs({ frame:GetRegions() }) do
            if r:GetObjectType() == "FontString" then Check(r, where) end
        end
        if depth >= 5 then return end
        for _, child in ipairs({ frame:GetChildren() }) do
            local name = child.GetDebugName and child:GetDebugName() or "?"
            Walk(child, depth + 1, where .. "." .. (name:match("[^%.]*$") or "?"))
        end
    end
    Walk(map, 0, "WorldMapFrame")
    self.found = bestName
    return best, bestY
end

-- the left edge of the next box or button in the top bar after `from` (screen x)
function S:RightLimit(from, barY)
    local map = WorldMapFrame
    local best
    local function consider(f)
        if not (f and f ~= self.box and f.IsVisible and f:IsVisible() and f.GetLeft) then return end
        local sc = Scale(f)
        local l = f:GetLeft()
        local _, cy = f:GetCenter()
        if l and cy then l, cy = l * sc, cy * sc end
        if l and cy and l > from and math.abs(cy - barY) < 15 and (not best or l < best) then best = l end
    end
    local border = map.BorderFrame
    if border then
        consider(border.MaximizeMinimizeFrame)
        consider(border.CloseButton)
    end
    consider(QuestScrollFrame and QuestScrollFrame.SearchBox)
    consider(QuestMapFrame and QuestMapFrame.SearchBox)
    -- other addons' boxes on the map (OpenMap's search): edit boxes up to two levels down
    for _, child in ipairs({ map:GetChildren() }) do
        if child ~= map.ScrollContainer and child ~= self.holder then
            if child:GetObjectType() == "EditBox" then consider(child) end
            for _, sub in ipairs({ child:GetChildren() }) do
                if sub:GetObjectType() == "EditBox" then consider(sub) end
            end
        end
    end
    return best or (map:GetRight() and (map:GetRight() - 80) * Scale(map))
end

function S:Place()
    local map = WorldMapFrame
    local ms = Scale(map)
    local mapLeft, mapTop = map:GetLeft(), map:GetTop()
    local barY = BarY(map)
    if not (mapLeft and mapTop and barY) then return end
    mapLeft, mapTop = mapLeft * ms, mapTop * ms -- screen units from here on
    local limit = self:RightLimit(mapLeft, barY)
    -- finding the text must never stop the bar from showing: on an error, the fallback spot
    local ok, endX, textY = pcall(self.TextEnd, self, map, barY, limit)
    if not ok then self.found = "error: " .. tostring(endX); endX, textY = nil, nil end
    endX = endX or (mapLeft + 260 * ms)
    local cy = textY or barY
    -- our frames are the map's children: their offsets are in the map's units
    local function X(screen) return (screen - mapLeft) / ms end
    local function Y(screen) return (screen - mapTop) / ms end
    local sep = self.sep
    sep:ClearAllPoints()
    sep:SetPoint("LEFT", map, "TOPLEFT", X(endX) + GAP, Y(cy))
    local boxLeft = X(endX) + GAP + (sep:GetStringWidth() or 4) + GAP   -- map units
    local keepW = 22 + (self.keep.label:GetStringWidth() or 60) + GAP
    local right = X(self:RightLimit(mapLeft + boxLeft * ms, barY))
    local width = math.max(BOX_MIN, math.min(BOX_MAX, (right - GAP) - boxLeft - keepW))
    self.box:ClearAllPoints()
    self.box:SetPoint("LEFT", map, "TOPLEFT", boxLeft + 4, Y(cy))
    self.box:SetWidth(width)
    -- over whatever draws the bar (its frame may sit higher than the map's border)
    local bar = self.barFrame
    if bar and bar.GetFrameStrata then
        local strata, level = bar:GetFrameStrata(), bar:GetFrameLevel() + 10
        if self.holder:GetFrameStrata() ~= strata then self.holder:SetFrameStrata(strata) end
        if self.holder:GetFrameLevel() < level then
            self.holder:SetFrameLevel(level)
            self.box:SetFrameLevel(level + 1)
            self.keep:SetFrameLevel(level + 1)
        end
    end
    self.placedAfter = self.found
end

---------------------------------------------------------------------------------------
-- Results list
---------------------------------------------------------------------------------------

local zoneCache = {}
local function ZoneOf(e)
    if zoneCache[e.lower] == nil then
        local spot = ns.Data:Spots(e.ids[1])[1]
        local info = spot and C_Map.GetMapInfo(spot[1])
        zoneCache[e.lower] = info and info.name or false
    end
    return zoneCache[e.lower] or ""
end

function S:Row(i)
    local r = self.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, self.list)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", self.list, "RIGHT", -6, 0)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", 4, 0)
    r.name:SetJustifyH("LEFT")
    r.zone = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.zone:SetPoint("RIGHT", -4, 0)
    r.zone:SetJustifyH("RIGHT")
    r.name:SetPoint("RIGHT", r.zone, "LEFT", -6, 0)
    r.name:SetWordWrap(false)
    r:SetScript("OnClick", ns.Safe("pick NPC", function(self) if self.entry then S:Pick(self.entry) end end))
    self.rows[i] = r
    return r
end

function S:ShowResults()
    local text = self.box:GetText() or ""
    local list = self.list
    if not self.box:HasFocus() or #text:match("^%s*(.-)%s*$") < 2 then list:Hide(); return end
    local D = ns.Data
    local found, total = {}, 0
    local message
    if D.state == "none" then
        message = "QuestieDB isn't loaded: no NPC data."
    else
        found, total = D:Find(text, MAX_ROWS)
        if #found == 0 then
            message = D.state == "building" and ("Reading NPC names... " .. #D.list) or "No NPC found."
        end
    end
    self.first = found[1]
    local n = 0
    for _, e in ipairs(found) do
        n = n + 1
        local r = self:Row(n)
        r.entry = e
        r.name:SetText(e.name .. (#e.ids > 1 and ("  |cff999999(" .. #e.ids .. " NPCs)|r") or ""))
        r.zone:SetText(ZoneOf(e))
        r:Show()
    end
    if message or total > MAX_ROWS then
        n = n + 1
        local r = self:Row(n)
        r.entry = nil
        r.name:SetText("|cff999999" .. (message or ("... and " .. (total - MAX_ROWS) .. " more: type more letters")) .. "|r")
        r.zone:SetText("")
        r:Show()
    end
    for i = n + 1, #self.rows do self.rows[i]:Hide() end
    list:SetHeight(12 + n * ROW_H)
    list:Show()
end

function S:Pick(e)
    self.box:ClearFocus()
    self.list:Hide()
    local M = ns.Map
    local spots, routes = M:Set(e.name, e.ids)
    if spots == 0 and routes == 0 then
        ns.Print(e.name .. ": no spot of it is on the world map.")
        return
    end
    ns.Print(("%s: %d spot%s pinned%s."):format(e.name, spots, spots == 1 and "" or "s",
        routes > 0 and (", walking route shown") or ""))
    self:LookAt()
end

-- Move the map to the pins: OpenMap glides there; Blizzard's map opens the first one's zone.
function S:LookAt()
    local M = ns.Map
    local first = M:FirstSpot()
    if not first then return end
    local api = _G.OpenMapAPI
    if type(api) == "table" and type(api.IsStitched) == "function" and api.IsStitched() then
        local u0, v0, u1, v1
        for _, s in ipairs(M.spots) do
            local ok, u, v = pcall(api.WorldFromMap, s.map, s.x, s.y)
            if ok and u and v then
                u0, v0 = math.min(u0 or u, u), math.min(v0 or v, v)
                u1, v1 = math.max(u1 or u, u), math.max(v1 or v, v)
            end
        end
        if u0 then
            local close = (u1 - u0) < 0.02 and (v1 - v0) < 0.02
            pcall(api.ShowWorld, (u0 + u1) / 2, (v0 + v1) / 2, close and 14 or nil)
        end
    elseif first.map then
        pcall(WorldMapFrame.SetMapID, WorldMapFrame, first.map)
    end
end

---------------------------------------------------------------------------------------
-- Building it
---------------------------------------------------------------------------------------

function S:Create()
    local map = WorldMapFrame
    local holder = CreateFrame("Frame", nil, map)
    holder:SetAllPoints(map)
    holder:EnableMouse(false)
    local border = map.BorderFrame
    local level = math.max(map:GetFrameLevel() + 8, (border and border:GetFrameLevel() or 0) + 3)
    holder:SetFrameLevel(level)
    self.holder = holder

    self.sep = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.sep:SetText("|")
    self.sep:SetTextColor(0.6, 0.6, 0.6)

    local box = CreateFrame("EditBox", "NpcMapFinderSearchBox", holder, "SearchBoxTemplate")
    box:SetSize(BOX_MAX, 20)
    box:SetAutoFocus(false)
    box:SetFrameLevel(level + 1)
    if box.Instructions then box.Instructions:SetText("Find an NPC") end
    self.box = box

    local check = CreateFrame("CheckButton", nil, holder, "UICheckButtonTemplate")
    check:SetSize(22, 22)
    check:SetPoint("LEFT", box, "RIGHT", 4, 0)
    check:SetFrameLevel(level + 1)
    check.label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    check.label:SetPoint("LEFT", check, "RIGHT", 0, 1)
    check.label:SetText("Keep pinned")
    check:SetChecked(keep)
    check:SetScript("OnClick", function(self) keep = self:GetChecked() and true or false end)
    check:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Keep pinned")
        GameTooltip:AddLine("Ticked: the pins stay when you close the map, until you log out or /reload. "
            .. "Unticked: closing the map removes them.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    check:SetScript("OnLeave", GameTooltip_Hide)
    self.keep = check

    local list = CreateFrame("Frame", nil, holder, "BackdropTemplate")
    list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -2)
    list:SetWidth(300)
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                       edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
                       insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    list:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
    list:EnableMouse(true)
    list:Hide()
    self.list, self.rows = list, {}

    local function Refresh() S:ShowResults() end
    box:HookScript("OnEditFocusGained", ns.Safe("search focus", function()
        ns.Data:BuildIndex(function() if box:HasFocus() then Refresh() end end)
        Refresh()
    end))
    box:HookScript("OnTextChanged", ns.Safe("search typing", function(_, user)
        Refresh()
        -- the box emptied by you (its x, or deleting): the pins go too
        if user ~= false and (box:GetText() or "") == "" and not box:HasFocus() then ns.Map:Clear() end
    end))
    box:SetScript("OnEnterPressed", ns.Safe("search enter", function()
        if list:IsShown() and S.first then S:Pick(S.first) else box:ClearFocus() end
    end))
    box:HookScript("OnEscapePressed", function() list:Hide() end)
    box:HookScript("OnEditFocusLost", function()
        C_Timer.After(0.2, function() if not box:HasFocus() then list:Hide() end end)
    end)
    if box.clearButton or box.ClearButton then
        (box.clearButton or box.ClearButton):HookScript("OnClick", ns.Safe("search clear", function() ns.Map:Clear() end))
    end
    map:HookScript("OnHide", ns.Safe("search map closed", function()
        box:ClearFocus()
        list:Hide()
        if not keep then box:SetText("") end
    end))

    -- the title changes with every zone and the window with every resize: placed again a
    -- few times a second while the map is open
    local wait = 0
    local SafePlace = ns.Safe("place search bar", function() S:Place() end)
    holder:SetScript("OnUpdate", function(_, dt)
        wait = wait - dt
        if wait > 0 then return end
        wait = 0.5
        SafePlace()
    end)
    SafePlace()
end

function S:Start()
    if self.started then return end
    if not (WorldMapFrame and WorldMapFrame.BorderFrame) then
        ns.Print("|cffff8040couldn't find the world map's top bar, so there's no search bar. /nmf errors may say more.|r")
        return
    end
    self.started = true
    if InCombatLockdown() then -- the map is a protected window in combat
        local f = CreateFrame("Frame")
        f:RegisterEvent("PLAYER_REGEN_ENABLED")
        f:SetScript("OnEvent", ns.Safe("search bar after combat", function(self)
            self:UnregisterAllEvents()
            S:Create()
        end))
        return
    end
    self:Create()
end

-- /nmf <name>: open the map and search
function S:Focus(text)
    if not WorldMapFrame:IsShown() then ToggleWorldMap() end
    if not self.box then return end
    self.box:SetFocus()
    if text and text ~= "" then self.box:SetText(text) end
end
