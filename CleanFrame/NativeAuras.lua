-- CleanFrame: buffs and debuffs drawn by the game itself (its "AuraContainer" frame).
--
-- Why: on WoW Forever addons cannot read auras while you are in combat (the game
-- makes them secret), so CleanFrame's own icons came up empty in every fight. The
-- game's AuraContainer frame is told a unit and a filter ("HELPFUL", "HARMFUL",
-- "HARMFUL|RAID", "HARMFUL|PLAYER") and then shows, sorts and updates the matching
-- auras on its own, in and out of combat. We only hand it our own textures (icon,
-- border, cooldown swipe, stack text) when it makes a button, and say where it goes.
--
-- Rules the game sets (learned from how other Forever addons use this frame):
--   * a container can only be created out of combat (it's a hard error in combat),
--     and it can never be destroyed: one that is no longer wanted is disabled and
--     hidden ("parked");
--   * new buttons may be made in combat; they are set up in initializeFrame, before
--     the game locks them, so nothing is changed on a button afterwards.
--
-- Each frame gets one buffs container and two debuff containers (one with the
-- friendly filter, one with the enemy filter); the right debuff one is shown for
-- the unit at hand. Settings (size, max, per row, side, filter) are baked into a
-- container, so a change builds a new one when you are out of combat.
--
-- Test mode and any client without AuraContainer keep the old icons (Frames.lua).
-- Every call into the container goes through Try, so a refusal is listed by
-- /cfr auras instead of failing silently.

local _, ns = ...

local A = {}
ns.NativeAuras = A

local WHITE = "Interface\\Buttons\\WHITE8X8"
local GAP = 3     -- same gap as the old boxes: frame to box, and box to box
local SPACING = 2 -- between two icons (as the old boxes)
local supported   -- nil = not probed yet, then true / false

-- Does this client have the AuraContainer frame? Probed once, out of combat.
function A:Supported()
    if supported ~= nil then return supported end
    if InCombatLockdown() then return false end -- ask again after combat
    if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer") end
    local ok, probe = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    supported = (ok and probe and type(probe.AddAuraGroup) == "function") and true or false
    if ok and probe then
        pcall(probe.SetEnabled, probe, false)
        pcall(probe.Hide, probe)
    end
    return supported
end

---------------------------------------------------------------------------------------
-- Buttons: our own look, handed to the game once when it makes a button
---------------------------------------------------------------------------------------

-- Same look as the old icons: a 1 px edge (dark for buffs, the debuff type's colour
-- for debuffs, red when it has no type), the icon inside it, a reversed cooldown
-- swipe and the stack count bottom right.
local Style -- defined below; InitButton wraps it so its errors are kept, not lost

A.inits, A.initError = 0, nil -- how many buttons the game asked us to set up (for /cfr auras)

local function InitButton(kind, size)
    return function(button)
        A.inits = A.inits + 1
        local ok, err = pcall(Style, button, kind, size)
        if not ok then A.initError = tostring(err) end
    end
end

Style = function(button, kind, size)
    do
        -- The game makes the button without a size: without this it is 0 x 0 and
        -- nothing shows, even though the game has put an aura on it.
        pcall(button.SetSize, button, size, size)
        local edge = button:CreateTexture(nil, "BACKGROUND")
        edge:SetAllPoints()
        if kind == "buffs" then
            edge:SetColorTexture(0.15, 0.15, 0.15, 1)
        else
            edge:SetColorTexture(0.8, 0, 0, 1)
            -- The game colours this texture by the aura's dispel type (magic, curse,
            -- ...) and hides it when there is none, so the red edge shows instead.
            local style = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
                and Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset
            local add = button.AddDispelTypeTexture or button.SetAuraBorder
            if style and add then
                local typed = button:CreateTexture(nil, "BORDER")
                typed:SetAllPoints()
                typed:SetTexture(WHITE)
                typed:Hide()
                pcall(add, button, typed, { style = style, showWhenHarmful = true, showWhenHelpful = false })
            end
        end

        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", -1, 1)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        pcall(button.SetIcon, button, icon)

        local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
        cd:SetAllPoints(icon)
        cd:SetReverse(true)
        if cd.SetDrawBling then cd:SetDrawBling(false) end
        if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
        pcall(button.SetDurationCooldown, button, cd)

        local count = button:CreateFontString(nil, "OVERLAY")
        count:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
        count:SetPoint("BOTTOMRIGHT", 0, 1)
        pcall(button.SetApplicationCount, button, count, {})

        -- The game shows the aura's tooltip on mouse-over, in combat too.
        pcall(button.SetMouseClickEnabled, button, false)
        pcall(button.SetMouseMotionEnabled, button, true)
        if button.SetHideTooltipInCombat then pcall(button.SetHideTooltipInCombat, button, false) end
        if button.SetTooltipAnchorPoint then pcall(button.SetTooltipAnchorPoint, button, "ANCHOR_BOTTOMRIGHT", 0, 0) end
    end
end

---------------------------------------------------------------------------------------
-- Containers
---------------------------------------------------------------------------------------

-- How icons flow from the frame outwards, per side: the corner the first icon sits
-- in, and which way rows and lines grow (as the old boxes did).
local FLOW = {
    under = { corner = "TOPLEFT",     h = "Right", v = "Down" },
    above = { corner = "BOTTOMLEFT",  h = "Right", v = "Up" },
    right = { corner = "TOPLEFT",     h = "Right", v = "Down" },
    left  = { corner = "TOPRIGHT",    h = "Left",  v = "Down" },
}

local function SideOf(d)
    return FLOW[d.position] and d.position or "under"
end

-- Everything that is baked into a container; a different value needs a new one.
local function Signature(filter, d)
    return table.concat({ filter, d.max, d.size, d.perRow, SideOf(d) }, "|")
end

local function Park(c)
    if not c then return end
    pcall(c.SetEnabled, c, false)
    c:Hide()
end

-- Calls a container method, keeping the first few failures on the container
-- (shown by /cfr auras) instead of losing them silently.
local function Try(c, name, ...)
    local fn = c[name]
    if type(fn) ~= "function" then
        c.errs = c.errs or {}
        c.errs[#c.errs + 1] = name .. ": missing"
        return false
    end
    local ok, err = pcall(fn, c, ...)
    if not ok then
        c.errs = c.errs or {}
        if #c.errs < 8 then c.errs[#c.errs + 1] = name .. ": " .. tostring(err) end
    end
    return ok
end

local function NewContainer(f, kind, filter, d)
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, f, "CustomAuraContainerTemplate")
    if not ok or not c then return nil end
    -- Set up the way Plater does it (its auras show in combat on Forever): off
    -- while it is set up, the game's default processing policy (setting "None"
    -- seemed to stop it showing anything), group + layout, then on, then the unit.
    Try(c, "SetEnabled", false)
    c:SetFrameLevel(f:GetFrameLevel() + 5)
    c:SetSize(1, 1) -- the game sizes it to the icons it shows
    local flow = FLOW[SideOf(d)]
    local FD, AX = AnchorUtil and AnchorUtil.FlowDirection, AnchorUtil and AnchorUtil.FlowLayoutAxis
    if AX then Try(c, "SetFlowLayoutAxis", AX.Horizontal) end
    Try(c, "SetFlowLayoutAnchorPoint", flow.corner)
    if FD then Try(c, "SetFlowLayoutGrowthDirection", FD[flow.h], FD[flow.v]) end
    if c.SetFlowLayoutMaximumLineSize then -- wrap after perRow icons
        local perRow = math.max(1, math.min(d.perRow, d.max))
        Try(c, "SetFlowLayoutMaximumLineSize", perRow * d.size + (perRow - 1) * SPACING + 0.4)
    end
    local perRow = math.max(1, math.min(d.perRow, d.max))
    local layout = { elementWidth = d.size, elementHeight = d.size, elementSpacing = SPACING, lineSpacing = SPACING,
                     maximumLineSize = perRow * d.size + (perRow - 1) * SPACING + 0.4 }
    local opts = {
        maxFrameCount = d.max,
        layout = layout,
        initializeFrame = InitButton(kind, d.size),
    }
    if AuraContainerSortMethod and AuraContainerSortMethod.Default then opts.sortMethod = AuraContainerSortMethod.Default end
    if AuraContainerSortDirection and AuraContainerSortDirection.Normal then opts.sortDirection = AuraContainerSortDirection.Normal end
    if not Try(c, "AddAuraGroup", "auras", filter, opts) then
        A.lastBuildError = c.errs and c.errs[#c.errs] -- shown by /cfr auras
        Park(c)
        return nil
    end
    Try(c, "SetAuraGroupLayout", "auras", layout)
    Try(c, "SetEnabled", true)
    Try(c, "SetUnit", f.unit)
    c.sig = Signature(filter, d)
    return c
end

-- The containers a frame needs, by slot: "buffs", "debuffs.friendly", "debuffs.enemy".
local function Wanted(f)
    local s = ns.db.frames[f.unit]
    local out = {}
    if s.buffs.shown then out.buffs = { kind = "buffs", filter = "HELPFUL", d = s.buffs } end
    if s.debuffs.shown then
        local d = s.debuffs
        out["debuffs.friendly"] = { kind = "debuffs", d = d,
            filter = d.friendly == "all" and "HARMFUL" or "HARMFUL|RAID" } -- RAID: ones you can dispel
        out["debuffs.enemy"] = { kind = "debuffs", d = d,
            filter = d.enemy == "mine" and "HARMFUL|PLAYER" or "HARMFUL" }
    end
    return out
end

-- Makes (or keeps) the containers of one frame to match its settings. Out of
-- combat only; returns false when nothing could be done now.
function A:Build(f)
    if InCombatLockdown() or not self:Supported() or not f.auras then return false end
    f.native = f.native or {}
    local want = Wanted(f)
    for _, slot in ipairs({ "buffs", "debuffs.friendly", "debuffs.enemy" }) do
        local w, c = want[slot], f.native[slot]
        if not w then
            Park(c); f.native[slot] = nil
        elseif not c or c.sig ~= Signature(w.filter, w.d) then
            Park(c)
            f.native[slot] = NewContainer(f, w.kind, w.filter, w.d)
        end
    end
    f.nativePlaced = nil -- place again on the next update
    return true
end

function A:BuildAll(frames)
    for _, f in pairs(frames) do self:Build(f) end
end

-- Hides a frame's containers (test mode, or the old icons are in use).
function A:Hide(f)
    if not f.native then return end
    for _, c in pairs(f.native) do c:Hide() end
    f.nativePlaced = nil
end

-- Make the containers read the unit again (after the unit changed: a new target,
-- focus, pet or target of target). As Plater does: on, set the unit, and since
-- the unit token ("target") stays the same, ask it to read every aura again.
function A:Reread(f)
    if not (f and f.native) then return end
    for _, c in pairs(f.native) do
        Try(c, "SetEnabled", true)
        Try(c, "SetUnit", f.unit)
        Try(c, "UpdateAllAuras")
    end
end

-- Puts the shown containers next to the frame. On a side used by both, the debuffs
-- sit next to the frame and the buffs beyond them (anchored to the debuffs, so the
-- game's own sizing moves them; nothing has to be measured).
local function Place(f, debuffC)
    local s = ns.db.frames[f.unit]
    local prev = {}
    for _, item in ipairs({ { debuffC, s.debuffs }, { f.native.buffs, s.buffs } }) do
        local c, d = item[1], item[2]
        if c then
            local side = SideOf(d)
            local p = prev[side]
            c:ClearAllPoints()
            if side == "above" then
                if p then c:SetPoint("BOTTOMLEFT", p, "TOPLEFT", 0, GAP) else c:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, GAP) end
            elseif side == "left" then
                if p then c:SetPoint("TOPRIGHT", p, "TOPLEFT", -GAP, 0) else c:SetPoint("TOPRIGHT", f, "TOPLEFT", -GAP, 0) end
            elseif side == "right" then
                if p then c:SetPoint("TOPLEFT", p, "TOPRIGHT", GAP, 0) else c:SetPoint("TOPLEFT", f, "TOPRIGHT", GAP, 0) end
            else
                if p then c:SetPoint("TOPLEFT", p, "BOTTOMLEFT", 0, -GAP) else c:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -GAP) end
            end
            prev[side] = c
        end
    end
end

-- Called on every redraw of a frame (Frames.lua UpdateAuras). Shows the right
-- debuff container for the unit (friendly or enemy filter) and places them.
-- Returns true when the game's containers are in use for this frame.
function A:Update(f, isEnemy)
    local n = f.native
    if not n then return false end
    local s = ns.db.frames[f.unit]
    if (s.buffs.shown and not n.buffs) or (s.debuffs.shown and not (n["debuffs.friendly"] and n["debuffs.enemy"])) then
        return false -- not built (yet): the old icons stay
    end
    local debuffC = isEnemy and n["debuffs.enemy"] or n["debuffs.friendly"]
    local other = isEnemy and n["debuffs.friendly"] or n["debuffs.enemy"]
    if other then other:Hide() end
    if debuffC then debuffC:Show() end
    if n.buffs then n.buffs:Show() end
    if f.nativePlaced ~= (debuffC or false) then
        if pcall(Place, f, debuffC) then f.nativePlaced = debuffC or false end
    end
    return true
end

-- A number for the report: rounded, or "secret" (sizes of these frames may be
-- hidden from addons and can't be printed then).
local function F_Num(v)
    if issecretvalue and issecretvalue(v) then return "secret" end
    if type(v) ~= "number" then return tostring(v) end
    return ("%.0f"):format(v)
end

-- Lines for /cfr auras.
function A:Report(f)
    local out = {}
    local n = f.native
    out[#out + 1] = ("  native (game-drawn) auras on %s: supported %s, built %s, last build error %s"):format(
        f.unit, tostring(supported), tostring(n ~= nil), tostring(A.lastBuildError))
    out[#out + 1] = ("  icon buttons set up so far (all frames): %d, last setup error %s"):format(
        A.inits, tostring(A.initError))
    if n then
        for slot, c in pairs(n) do
            local sig = tostring(c.sig)
            local okR, l, b, w, h = pcall(c.GetRect, c)
            local rect = okR and l and ("%s,%s %sx%s"):format(
                F_Num(l), F_Num(b), F_Num(w), F_Num(h)) or "none (not placed)"
            out[#out + 1] = ("    %s: shown %s, visible %s, rect %s, settings %s"):format(
                slot, tostring(c:IsShown()), tostring(c:IsVisible()), rect, sig)
            for _, e in ipairs(c.errs or {}) do out[#out + 1] = "      failed: " .. e end
        end
    end
    return out
end
