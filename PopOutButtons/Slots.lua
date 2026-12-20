-- PopOutButtons: the game's own action bar slots.
--
-- A pop-out is tied to one slot, identified by the slot's button frame name
-- (e.g. "ActionButton5" or "MultiBarBottomLeftButton5"). This file knows which
-- frames exist, what to call them in the UI ("Action Bar 2, slot 5") and which
-- keybind command belongs to each slot (so the slot's key can open the pop-out).
-- Nothing here changes the game's bars.

local _, ns = ...
local Slots = {}
ns.Slots = Slots

-- The game's action bars, in the order and with the numbers the game's Edit Mode uses.
-- prefix  = button frame name without the number (1-12)
-- binding = keybind command without the number (from the game's Bindings.xml)
local BARS = {
    { prefix = "ActionButton",              binding = "ACTIONBUTTON",          bar = 1 },
    { prefix = "MultiBarBottomLeftButton",  binding = "MULTIACTIONBAR1BUTTON", bar = 2 },
    { prefix = "MultiBarBottomRightButton", binding = "MULTIACTIONBAR2BUTTON", bar = 3 },
    { prefix = "MultiBarRightButton",       binding = "MULTIACTIONBAR3BUTTON", bar = 4 },
    { prefix = "MultiBarLeftButton",        binding = "MULTIACTIONBAR4BUTTON", bar = 5 },
    { prefix = "MultiBar5Button",           binding = "MULTIACTIONBAR5BUTTON", bar = 6 },
    { prefix = "MultiBar6Button",           binding = "MULTIACTIONBAR6BUTTON", bar = 7 },
    { prefix = "MultiBar7Button",           binding = "MULTIACTIONBAR7BUTTON", bar = 8 },
}
local BUTTONS_PER_BAR = 12

-- slot key -> { bar = n, index = n, binding = "COMMAND" }
local info = {}
for _, b in ipairs(BARS) do
    for i = 1, BUTTONS_PER_BAR do
        info[b.prefix .. i] = { bar = b.bar, index = i, binding = b.binding .. i }
    end
end

-- Is this a slot key we know? (Saved data could hold anything.)
function Slots:IsSlot(key)
    return type(key) == "string" and info[key] ~= nil
end

-- The game's button frame for a slot, or nil if this client doesn't have it.
function Slots:Button(key)
    if not self:IsSlot(key) then return nil end
    local f = _G[key]
    if type(f) == "table" and f.GetObjectType then return f end
    return nil
end

-- "Action Bar 2, slot 5" (for menus, tooltips and the settings window).
function Slots:Label(key)
    local i = info[key]
    if not i then return tostring(key) end
    return ("Action Bar %d, slot %d"):format(i.bar, i.index)
end

-- Sort key so lists show bar 1 slot 1 first.
function Slots:Order(key)
    local i = info[key]
    return i and (i.bar * 100 + i.index) or 99999
end

-- The keys bound to the slot (e.g. { "5", "SHIFT-5" }); empty table if none.
function Slots:Keys(key)
    local i = info[key]
    if not i or not GetBindingKey then return {} end
    return { GetBindingKey(i.binding) }
end

-- Every slot key whose button exists right now (for the Shift+Alt menu catchers).
function Slots:AllExisting()
    local out = {}
    for _, b in ipairs(BARS) do
        for i = 1, BUTTONS_PER_BAR do
            local key = b.prefix .. i
            if self:Button(key) then out[#out + 1] = key end
        end
    end
    return out
end
