-- PopOutButtons: Shift+Alt right-click menu on the game's action bar slots.
--
-- While Shift+Alt are held (and you are out of combat), a see-through "catcher" button
-- is laid over every visible action bar slot, highlighted on mouse-over. Right-clicking
-- one opens a menu: "Make pop-out here", or for a slot that has one "Edit pop-out" and
-- "Remove pop-out". Releasing the keys hides the catchers again.
--
-- Why catchers instead of hooking the game's buttons: a right-click on a game action
-- button would also USE what is in that slot. The catchers are ordinary (not secure)
-- frames over the slots, so the click never reaches the slot and nothing is cast.

local _, ns = ...
local M = {}
ns.SlotMenu = M

local catchers = {} -- slot key -> catcher button
local shown = false

-- Shift and Alt down, Ctrl not (Ctrl+Shift+Alt stays free for other addons).
local function ModifiersHeld()
    return IsShiftKeyDown() and IsAltKeyDown() and not IsControlKeyDown()
end

-- Open the menu for one slot. Uses the game's menu system (MenuUtil) when it exists;
-- without it the settings window opens on that slot instead.
function M:Open(slot, owner)
    local def = ns.char.popouts[slot]
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        if not def then ns.Buttons:Create(slot) end
        ns.Editor:Open(slot)
        return
    end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(ns.Slots:Label(slot))
        if def then
            root:CreateButton("Edit pop-out...", function() ns.Editor:Open(slot) end)
            root:CreateButton("Remove pop-out", function() ns.Editor:ConfirmRemove(slot) end)
        else
            root:CreateButton("Make pop-out here", function()
                ns.Buttons:Create(slot)
                ns.Editor:Open(slot)
            end)
        end
        root:CreateButton("Open settings", function() ns.Editor:Open() end)
    end)
end

local function CatcherOnClick(self, button)
    if button == "RightButton" then
        ns.Safe("slot menu", function() M:Open(self.slot, self) end)()
    end
end

local function CatcherOnEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.Slots:Label(self.slot), 1, 0.82, 0)
    if ns.char.popouts[self.slot] then
        GameTooltip:AddLine("Right-click: edit or remove the pop-out", 1, 1, 1)
    else
        GameTooltip:AddLine("Right-click: make a pop-out here", 1, 1, 1)
        if HasAction and self.blizz.action and HasAction(self.blizz.action) then
            GameTooltip:AddLine("The pop-out covers what is in this slot now.", 1, 0.5, 0.25, true)
        end
    end
    GameTooltip:Show()
end

local function GetCatcher(slot)
    local c = catchers[slot]
    if c then return c end
    local blizz = ns.Slots:Button(slot)
    c = CreateFrame("Button", nil, UIParent)
    c.slot, c.blizz = slot, blizz
    c:SetFrameStrata("DIALOG")
    c:RegisterForClicks("RightButtonUp", "LeftButtonUp")
    c:SetScript("OnClick", CatcherOnClick)
    c:SetScript("OnEnter", CatcherOnEnter)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Thin gold outline so you see which slots can be picked; brighter on mouse-over.
    local edge = c:CreateTexture(nil, "BORDER")
    edge:SetAllPoints()
    edge:SetColorTexture(1, 0.82, 0, 0.25)
    local hl = c:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.35)
    catchers[slot] = c
    return c
end

-- Show catchers over every slot you can see right now (out of combat only).
local function ShowCatchers()
    if shown or InCombatLockdown() then return end
    shown = true
    for _, slot in ipairs(ns.Slots:AllExisting()) do
        local blizz = ns.Slots:Button(slot)
        local pop = ns.Buttons.pops[slot]
        local visible = blizz:IsVisible() or (pop and pop.main:IsVisible())
        -- An empty slot can be hidden by the game while its bar is visible.
        if not visible and blizz:GetParent() and blizz:GetParent():IsVisible() then visible = true end
        if visible then
            local c = GetCatcher(slot)
            c:ClearAllPoints()
            c:SetAllPoints(blizz)
            c:Show()
        end
    end
end

local function HideCatchers()
    if not shown then return end
    shown = false
    for _, c in pairs(catchers) do c:Hide() end
end

function M:Init()
    local f = CreateFrame("Frame")
    f:RegisterEvent("MODIFIER_STATE_CHANGED")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent", ns.Safe("slot menu keys", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" or not ModifiersHeld() then
            HideCatchers()
        else
            ShowCatchers()
        end
    end))
end
