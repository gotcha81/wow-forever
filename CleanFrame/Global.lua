-- CleanFrame: the Global settings, and per-frame reset / copy / undo.
--
-- The Global tab sets a value for all frames at once. Every frame (player, target, target
-- of target, focus, pet) still keeps its own full copy of every setting in
-- ns.db.frames[unit] (that is what the frames read when they draw), and the rule is:
--
--   a frame whose value is the SAME as Global follows Global: change Global and that
--   frame changes with it;
--   a frame whose value is DIFFERENT from Global overrides it: changing Global leaves it
--   alone. Setting it back to the Global value makes it follow Global again.
--
-- So "overrides Global" is simply "differs from Global"; nothing else is stored. The
-- Global values live in ns.db.global (the same shape as a frame's settings, but without
-- a position: positions are per frame only).
--
-- Each tab (Global and every frame) also has a one-step Undo: just before a change, the
-- tab's settings are copied; Undo puts that copy back. Quick repeated changes to the
-- same setting (dragging a slider, picking a colour) count as one change.
--
-- A setting is named by its path: a list of keys from the scope's table, e.g.
-- { "width" }, { "debuffs", "max" }, { "point", 3 }.

local _, ns = ...
local G = {}
ns.Global = G

local GROUP_SECONDS = 2 -- changes to the same setting within this time are one undo step

---------------------------------------------------------------------------------------
-- Table helpers
---------------------------------------------------------------------------------------

local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = Copy(x) end
    return out
end

-- Same value? Tables are compared key by key; numbers allow for rounding (scale steps).
local function Equal(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-6 end
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not Equal(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
G.Equal = Equal

-- Makes `dst` hold the same values as `src`, keeping dst's own nested tables (the settings
-- window holds on to them, e.g. a frame's debuffs table), and dropping keys src doesn't have.
local function Assign(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" and type(dst[k]) == "table" then
            Assign(dst[k], v)
        else
            dst[k] = Copy(v)
        end
    end
    for k in pairs(dst) do
        if src[k] == nil then dst[k] = nil end
    end
end

---------------------------------------------------------------------------------------
-- Reading and writing one setting
---------------------------------------------------------------------------------------

-- The table a scope's settings live in: "global" or a unit ("player", "target", ...).
local function Root(scope)
    if scope == "global" then return ns.db.global end
    return ns.db.frames[scope]
end

-- The table that holds the last key of `path`, and that key.
local function Parent(root, path)
    local t = root
    for i = 1, #path - 1 do
        t = t and t[path[i]]
    end
    return t, path[#path]
end

function G:Value(scope, path)
    local t, key = Parent(Root(scope), path)
    return t and t[key]
end

-- Does this frame's value differ from Global's (does it override Global)? Settings the
-- Global tab doesn't have (the position) never count.
function G:Differs(unit, path)
    local gt, key = Parent(ns.db.global, path)
    if not gt or gt[key] == nil then return false end
    return not Equal(self:Value(unit, path), gt[key])
end

---------------------------------------------------------------------------------------
-- Undo (one step per tab)
---------------------------------------------------------------------------------------

local undo = {}  -- [scope] = { data = copy, key = path text, time = GetTime() of the last change }

-- Everything a tab's change can touch: a frame tab changes its own frame (the player
-- tab also the in-combat / resting settings, the target tab also the combo points); the
-- Global tab changes Global and every frame that follows it.
local function Snapshot(scope)
    if scope == "global" then
        return { global = Copy(ns.db.global), frames = Copy(ns.db.frames) }
    end
    return { frame = Copy(ns.db.frames[scope]),
             status = scope == "player" and Copy(ns.db.status) or nil,
             combo = scope == "target" and Copy(ns.db.comboPoints) or nil }
end

-- Call before changing something on a tab. Saves the undo copy, unless this is the same
-- setting changed again within a moment (one slider drag = one undo step).
-- key: a text naming the setting, or nil for a one-off action (reset, copy from global).
function G:BeforeChange(scope, key)
    local u = undo[scope]
    local now = GetTime()
    if key and u and u.key == key and now - u.time < GROUP_SECONDS then
        u.time = now
        return
    end
    undo[scope] = { data = Snapshot(scope), key = key, time = now }
end

function G:CanUndo(scope)
    return undo[scope] ~= nil
end

-- Puts the tab's settings back as they were before its last change. Only one step.
function G:Undo(scope)
    local u = undo[scope]
    if not u then return false end
    undo[scope] = nil
    local d = u.data
    if scope == "global" then
        Assign(ns.db.global, d.global)
        for unit, s in pairs(d.frames) do
            local frame = ns.db.frames[unit]
            if frame then
                -- a frame dragged since then keeps its new place (Global has no position)
                local point = Copy(frame.point)
                Assign(frame, s)
                frame.point = point
            end
        end
    else
        Assign(ns.db.frames[scope], d.frame)
        if d.status then Assign(ns.db.status, d.status) end
        if d.combo then Assign(ns.db.comboPoints, d.combo) end
    end
    return true
end

-- Forget every undo step (after an import replaced all settings).
function G:ClearUndo()
    wipe(undo)
end

---------------------------------------------------------------------------------------
-- First start with Global (0.17.0, settings made before Global existed)
---------------------------------------------------------------------------------------

-- Every setting that all five frames already have the same value for becomes the Global
-- value, so frames set up alike follow Global from the start instead of all showing as
-- overriding it. Settings where the frames differ keep CleanFrame's default in Global.
function G:SeedFromFrames()
    local function Walk(gt, path)
        for k, v in pairs(gt) do
            path[#path + 1] = k
            if type(v) == "table" and not (v.r and v.g and v.b) then
                Walk(v, path)            -- a group of settings (debuffs, buffs)
            else
                local first, same = nil, true
                for i, unit in ipairs(ns.Frames.UNITS) do
                    local value = self:Value(unit, path)
                    if i == 1 then first = value elseif not Equal(value, first) then same = false end
                end
                if same and first ~= nil and type(first) == type(v) then gt[k] = Copy(first) end
            end
            path[#path] = nil
        end
    end
    Walk(ns.db.global, {})
end

---------------------------------------------------------------------------------------
-- Changes
---------------------------------------------------------------------------------------

-- Sets one setting on a tab. On the Global tab, every frame that had the same value as
-- Global (that followed it) gets the new value too; frames that differed keep theirs.
function G:Set(scope, path, value)
    self:BeforeChange(scope, table.concat(path, "."))
    local t, key = Parent(Root(scope), path)
    if not t then return end
    if scope == "global" then
        local old = t[key]
        for _, unit in ipairs(ns.Frames.UNITS) do
            local ft, fkey = Parent(ns.db.frames[unit], path)
            if ft and Equal(ft[fkey], old) then ft[fkey] = Copy(value) end
        end
    end
    t[key] = Copy(value)
end

-- "Reset to default values": the frame goes back to how CleanFrame first came, with its
-- own built-in differences (smaller target of target, buffs and debuffs on for target,
-- its default position). The player tab also resets the in-combat / resting settings,
-- the target tab the combo points (on/off per class included).
function G:Reset(unit)
    self:BeforeChange(unit, nil)
    Assign(ns.db.frames[unit], ns.defaults.frames[unit])
    if unit == "player" then Assign(ns.db.status, ns.defaults.status) end
    if unit == "target" then Assign(ns.db.comboPoints, ns.defaults.comboPoints) end
end

-- "Copy from global": every setting the Global tab has is copied to the frame, so the
-- frame follows Global again everywhere. Its position stays as it is.
function G:CopyFromGlobal(unit)
    self:BeforeChange(unit, nil)
    local frame = ns.db.frames[unit]
    for k, v in pairs(ns.db.global) do
        if type(v) == "table" and type(frame[k]) == "table" then
            Assign(frame[k], v)
        else
            frame[k] = Copy(v)
        end
    end
end
