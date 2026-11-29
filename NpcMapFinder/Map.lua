-- NPC Map Finder: pins and walking routes on the world map.
--
-- Our own frame on the map's canvas, redrawn while the map is open. On OpenMap's
-- stitched map positions go through its public API (OpenMapAPI.CanvasFromWorldPos),
-- so the pins show at every zoom; on Blizzard's own maps through C_Map. Nothing of
-- Blizzard's or OpenMap's is changed.
--
-- Lifetime (the user's rules): a new search replaces the pins; closing the map removes
-- them unless "Keep pinned" is ticked; kept pins last until you log out or /reload
-- (they're never saved). Loading screens don't touch them.

local _, ns = ...
local M = { pins = {}, lines = {}, spots = {}, routes = {} }
ns.Map = M

local PIN_SIZE   = 22                          -- screen pixels
local LINE_W     = 3
local ROUTE      = { 1.00, 0.82, 0.00, 0.85 }  -- gold, like the game's tracked waypoint
local REDRAW     = 0.1
local MAX_SPOTS  = 400

local function OpenMap()
    local api = _G.OpenMapAPI
    if type(api) ~= "table" or type(api.IsStitched) ~= "function" then return nil end
    local ok, on = pcall(api.IsStitched)
    return ok and on and api or nil
end

local function Num(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return tonumber(v)
end

-- a spot on a map (0-1) -> the game world (yards + continent), worked out once per spot
local function ToWorld(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if not ok or type(pos) ~= "table" then return nil end
    local wx, wy = pos.x, pos.y
    if (wx == nil or wy == nil) and pos.GetXY then wx, wy = pos:GetXY() end
    wx, wy, continent = Num(wx), Num(wy), Num(continent)
    if wx and wy and continent then return wx, wy, continent end
end

-- the game world -> the map canvas now showing (0-1; OpenMap shows beyond 0-1)
local function ToCanvas(api, w)
    if not w then return nil end
    if api then
        local ok, x, y = pcall(api.CanvasFromWorldPos, w[3], w[1], w[2])
        if ok and type(x) == "number" and type(y) == "number" then return x, y end
        return nil
    end
    local mapID = WorldMapFrame:GetMapID()
    if not (mapID and C_Map.GetMapPosFromWorldPos) then return nil end
    local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, w[3], CreateVector2D(w[1], w[2]), mapID)
    if not ok or type(pos) ~= "table" then return nil end
    local x, y = pos.x, pos.y
    if (x == nil or y == nil) and pos.GetXY then x, y = pos:GetXY() end
    x, y = Num(x), Num(y)
    if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
end

---------------------------------------------------------------------------------------
-- What's pinned
---------------------------------------------------------------------------------------

function M:HasPins() return #self.spots > 0 or #self.routes > 0 end

function M:Clear()
    wipe(self.spots)
    wipe(self.routes)
    self.label = nil
    self:Draw()
end

-- Pins every spot (and walking route) of these NPC IDs. Returns spots, routes.
function M:Set(name, ids)
    wipe(self.spots)
    wipe(self.routes)
    self.label = name
    local D = ns.Data
    for _, id in ipairs(ids) do
        local sub = D:Subtitle(id)
        for _, s in ipairs(D:Spots(id)) do
            if #self.spots >= MAX_SPOTS then break end
            local wx, wy, c = ToWorld(s[1], s[2], s[3])
            if wx then
                self.spots[#self.spots + 1] = { world = { wx, wy, c }, map = s[1], x = s[2], y = s[3],
                                                name = name, sub = sub, inside = s.inside }
            end
        end
        for _, route in ipairs(D:Routes(id)) do
            local pts = {}
            for _, p in ipairs(route) do
                local wx, wy, c = ToWorld(p[1], p[2], p[3])
                if wx then pts[#pts + 1] = { wx, wy, c } end
            end
            if #pts >= 2 then self.routes[#self.routes + 1] = pts end
        end
    end
    self:Draw()
    return #self.spots, #self.routes
end

-- Where to look: the first spot (for the map to open on its zone), or nil.
function M:FirstSpot() return self.spots[1] end

---------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------

local function Atlas(tex, name, fallback)
    if tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) then
        tex:SetAtlas(name)
    else
        tex:SetTexture(fallback)
    end
end

function M:Pin(i)
    local p = self.pins[i]
    if p then return p end
    p = CreateFrame("Button", nil, self.frame)
    p.tex = p:CreateTexture(nil, "OVERLAY")
    p.tex:SetAllPoints()
    Atlas(p.tex, "Waypoint-MapPin-Tracked", "Interface\\Minimap\\ObjectIcons")
    p:SetScript("OnEnter", ns.Safe("pin tooltip", function(self)
        local s = self.spot
        if not s then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(s.name, 1, 0.82, 0)
        if s.sub then GameTooltip:AddLine("<" .. s.sub .. ">", 1, 1, 1) end
        local info = C_Map.GetMapInfo(s.map)
        GameTooltip:AddLine(("%s  %.1f, %.1f"):format(info and info.name or "?", s.x * 100, s.y * 100), 0.8, 0.8, 0.8)
        if s.inside then GameTooltip:AddLine("Inside " .. s.inside .. " (shown at its entrance)", 0.8, 0.8, 0.8) end
        GameTooltip:AddLine("NPC Map Finder", 0.5, 0.5, 0.5)
        GameTooltip:Show()
    end))
    p:SetScript("OnLeave", GameTooltip_Hide)
    self.pins[i] = p
    return p
end

function M:Line(i)
    local l = self.lines[i]
    if not l then
        l = self.frame:CreateLine(nil, "ARTWORK")
        self.lines[i] = l
    end
    return l
end

function M:Level(api)
    local level
    local ok, manager = pcall(WorldMapFrame.GetPinFrameLevelsManager, WorldMapFrame)
    if ok and manager and manager.GetValidFrameLevel then
        local ok2, v = pcall(manager.GetValidFrameLevel, manager, "PIN_FRAME_LEVEL_AREA_POI")
        if ok2 and type(v) == "number" then level = v + 5 end
    end
    level = level or (self.canvas:GetFrameLevel() + 20)
    if api and type(api.ArtTopLevel) == "function" then
        local ok3, top = pcall(api.ArtTopLevel)
        if ok3 and type(top) == "number" and top >= level then level = top + 2 end
    end
    return level
end

function M:Draw()
    if not self.frame then return end
    local nPins, nLines = 0, 0
    local canvas = self.canvas
    local w, h = canvas:GetSize()
    if self:HasPins() and WorldMapFrame:IsShown() and w and w > 0 and h and h > 0 then
        local api = OpenMap()
        self.frame:SetFrameLevel(self:Level(api))
        local ok, scale = pcall(WorldMapFrame.GetCanvasScale, WorldMapFrame)
        scale = (ok and type(scale) == "number" and scale > 0) and scale or 1
        local lo, hi = 0, 1
        if api then lo, hi = -4, 5 end
        for _, route in ipairs(self.routes) do
            for i = 1, #route - 1 do
                local a, b = route[i], route[i + 1]
                if a[3] == b[3] then
                    local x1, y1 = ToCanvas(api, a)
                    local x2, y2 = ToCanvas(api, b)
                    if x1 and x2 and x1 >= lo and x1 <= hi and x2 >= lo and x2 <= hi then
                        nLines = nLines + 1
                        local l = self:Line(nLines)
                        l:SetColorTexture(ROUTE[1], ROUTE[2], ROUTE[3], ROUTE[4])
                        l:SetThickness(LINE_W / scale)
                        l:SetStartPoint("TOPLEFT", canvas, x1 * w, -y1 * h)
                        l:SetEndPoint("TOPLEFT", canvas, x2 * w, -y2 * h)
                        l:Show()
                    end
                end
            end
        end
        local size = PIN_SIZE / scale
        for _, s in ipairs(self.spots) do
            local x, y = ToCanvas(api, s.world)
            if x and x >= lo and x <= hi and y >= lo and y <= hi then
                nPins = nPins + 1
                local p = self:Pin(nPins)
                p.spot = s
                p:SetSize(size, size)
                p:ClearAllPoints()
                p:SetPoint("BOTTOM", canvas, "TOPLEFT", x * w, -y * h) -- the pin's tip on the spot
                p:Show()
            end
        end
    end
    for i = nPins + 1, #self.pins do self.pins[i]:Hide() end
    for i = nLines + 1, #self.lines do self.lines[i]:Hide() end
end

function M:Start()
    if self.frame then return end
    if not (WorldMapFrame and WorldMapFrame.GetCanvas) then
        ns.Print("|cffff8040couldn't find the world map, so pins can't be drawn.|r")
        return
    end
    local canvas = WorldMapFrame:GetCanvas()
    local f = CreateFrame("Frame", nil, canvas)
    f:SetAllPoints(canvas)
    self.frame, self.canvas = f, canvas
    local wait = 0
    local SafeDraw = ns.Safe("draw pins", function() M:Draw() end)
    f:SetScript("OnUpdate", function(_, dt) -- only while the map is open
        wait = wait - dt
        if wait > 0 then return end
        wait = REDRAW
        SafeDraw()
    end)
    -- closing the map removes the pins, unless "Keep pinned" is ticked
    WorldMapFrame:HookScript("OnHide", ns.Safe("map closed", function()
        if not ns.Search:KeepPinned() then M:Clear() end
    end))
end
