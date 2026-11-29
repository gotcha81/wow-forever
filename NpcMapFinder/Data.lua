-- NPC Map Finder: NPC names, spots and walking routes from QuestieDB.
--
-- QuestieDB's public, versioned API (LibQuestieDB, contract 4) gives each NPC's name,
-- spawns ({ [areaID] = { {x, y}, ... } }, 0-100) and waypoints (walking routes, same
-- shape, a list of paths per area). Questie's ZoneDB (internal, every call protected)
-- turns area IDs into map IDs and gives dungeon entrances: an NPC inside a dungeon is
-- shown at the dungeon's entrance. Nothing is copied into this addon.

local _, ns = ...
local D = { names = {}, list = {} }
ns.Data = D

local CONTRACT = 4

function D:Init()
    if self.lib ~= nil then return self.lib ~= false end
    local lib = _G.LibQuestieDB
    if type(lib) ~= "table" or type(lib.RequireContract) ~= "function" or not lib.RequireContract(CONTRACT)
        or type(lib.Npc) ~= "table" then
        self.lib = false
        return false
    end
    self.lib = lib
    if QuestieLoader and type(QuestieLoader.ImportModule) == "function" then
        local ok, zoneDB = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
        if ok and type(zoneDB) == "table" then self.zoneDB = zoneDB end
    end
    return true
end

local function Get(id, field)
    local ok, value = pcall(D.lib.Npc.Get, id, field)
    if ok then return value end
end
D.Get = Get

function D:UiMap(areaID)
    local z = self.zoneDB
    if not z or type(z.GetUiMapIdByAreaId) ~= "function" then return nil end
    local ok, map = pcall(z.GetUiMapIdByAreaId, z, areaID)
    if ok and type(map) == "number" and map > 0 then return map end
end

function D:Dungeons()
    if self.dungeons then return self.dungeons end
    local out, z = {}, self.zoneDB
    if z and type(z.GetDungeons) == "function" then
        local ok, list = pcall(z.GetDungeons, z)
        if ok and type(list) == "table" then
            for areaID, e in pairs(list) do
                if type(e) == "table" and type(e[1]) == "string" then
                    local info = { name = e[1], entrances = e[4] or {} }
                    out[areaID] = info
                    for _, alt in ipairs(type(e[2]) == "table" and e[2] or {}) do out[alt] = out[alt] or info end
                end
            end
        end
    end
    self.dungeons = out
    return out
end

---------------------------------------------------------------------------------------
-- Name index: built the first time you click into the search, a few hundred NPCs a
-- frame so the game doesn't stutter. names[lower name] = { display name, ids = {...} }
---------------------------------------------------------------------------------------

function D:BuildIndex(onProgress)
    if self.state then return end
    if not self:Init() then self.state = "none"; return end
    self.state = "building"
    local ok, all = pcall(self.lib.Npc.GetAllIds)
    if not ok or type(all) ~= "table" then self.state = "none"; return end
    local i = 0
    local driver = CreateFrame("Frame")
    driver:SetScript("OnUpdate", ns.Safe("name index", function(f)
        for _ = 1, 500 do
            i = i + 1
            local id = all[i]
            if not id then
                f:SetScript("OnUpdate", nil)
                self.state = "done"
                if onProgress then onProgress() end
                return
            end
            local name = Get(id, "name")
            local spawns = Get(id, "spawns")
            local paths = Get(id, "waypoints")
            if type(name) == "string" and name ~= "" and
                ((type(spawns) == "table" and next(spawns)) or (type(paths) == "table" and next(paths))) then
                local key = name:lower()
                local e = self.names[key]
                if not e then
                    e = { name = name, lower = key, ids = {} }
                    self.names[key] = e
                    self.list[#self.list + 1] = e
                end
                e.ids[#e.ids + 1] = id
            end
        end
        if onProgress then onProgress() end
    end))
end

-- Up to `max` names containing `text` (names starting with it first, then shorter).
function D:Find(text, max)
    text = (text or ""):lower():match("^%s*(.-)%s*$")
    local found = {}
    if #text < 2 then return found end
    for _, e in ipairs(self.list) do
        local at = e.lower:find(text, 1, true)
        if at then found[#found + 1] = { e = e, start = at == 1 } end
    end
    table.sort(found, function(a, b)
        if a.start ~= b.start then return a.start end
        if #a.e.name ~= #b.e.name then return #a.e.name < #b.e.name end
        return a.e.name < b.e.name
    end)
    local out = {}
    for i = 1, math.min(max, #found) do out[i] = found[i].e end
    return out, #found
end

---------------------------------------------------------------------------------------
-- Spots and routes
---------------------------------------------------------------------------------------

-- { { map, x (0-1), y (0-1), inside = dungeon name or nil }, ... }
function D:Spots(id)
    local out = {}
    local spawns = Get(id, "spawns")
    if type(spawns) ~= "table" then return out end
    local dungeons = self:Dungeons()
    for areaID, coords in pairs(spawns) do
        local dungeon = dungeons[areaID]
        if dungeon then
            for _, e in ipairs(dungeon.entrances) do
                local map = type(e) == "table" and self:UiMap(e[1])
                if map and type(e[2]) == "number" and type(e[3]) == "number" and e[2] >= 0 then
                    out[#out + 1] = { map, e[2] / 100, e[3] / 100, inside = dungeon.name }
                end
            end
        elseif type(coords) == "table" then
            local map = self:UiMap(areaID)
            for _, c in ipairs(map and coords or {}) do
                if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and c[1] >= 0 then
                    out[#out + 1] = { map, c[1] / 100, c[2] / 100 }
                end
            end
        end
    end
    return out
end

-- Walking routes: { { {map, x, y}, {map, x, y}, ... }, ... } (one list per path).
function D:Routes(id)
    local out = {}
    local paths = Get(id, "waypoints")
    if type(paths) ~= "table" then return out end
    for areaID, list in pairs(paths) do
        local map = self:UiMap(areaID)
        for _, path in ipairs((map and type(list) == "table") and list or {}) do
            local route = {}
            for _, c in ipairs(type(path) == "table" and path or {}) do
                if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and c[1] >= 0 then
                    route[#route + 1] = { map, c[1] / 100, c[2] / 100 }
                end
            end
            if #route >= 2 then out[#out + 1] = route end
        end
    end
    return out
end

function D:Subtitle(id)
    local sub = Get(id, "subName")
    return type(sub) == "string" and sub ~= "" and sub or nil
end
