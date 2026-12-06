-- CleanFrame: the unit frames (player, target, target of target, focus).
--
-- Each frame, top to bottom, inside a coloured border:
--   name bar   : small, the name on the left, "Elite" / "Boss" on the right
--   health bar : text on the left and on the right, each none / value / percent / both
--                (default: percent left, value right; also "remaining" = current only),
--                with the unit's raid target icon right after the left text
--   power bar  : mana, rage, energy, ... in its own colour, same text choices
-- and on the target frame only: your combo points as circles on its edge.
-- An elite's frame can get a spiky border (bigger spikes on a boss).
--
-- The frames are secure unit buttons, so left-click targets and right-click opens
-- the unit's menu, also in combat. Sizes and positions can only change out of
-- combat (a game rule for secure frames); a change made in combat is applied
-- right after it.

local _, ns = ...
local F = {}
ns.Frames = F

-- "pet" is also the unit you control with Mind Control or another possess:
-- the game has no separate frame or unit for that (its own pet frame shows it).
F.UNITS = { "player", "target", "targettarget", "focus", "pet" }
F.LABELS = { player = "Player", target = "Target", targettarget = "Target of target", focus = "Focus",
             pet = "Pet" }

local WHITE = "Interface\\Buttons\\WHITE8X8"
local MEDIA = "Interface\\AddOns\\CleanFrame\\Media\\"
-- Bar styles (the "Bar style" setting). All are tinted with the bar colour.
F.BAR_STYLES = {
    solid    = WHITE,                                   -- one flat colour (default)
    gradient = MEDIA .. "BarGradient",                  -- light top, darker bottom
    glossy   = MEDIA .. "BarGlossy",                    -- shine on the top half
    striped  = MEDIA .. "BarStriped",                   -- faint diagonal stripes
    classic  = "Interface\\TargetingFrame\\UI-StatusBar", -- the game's own bar look
}
local BAR_TEXTURE = WHITE
local frames = {}
F.frames = frames
local layoutPending = false
-- See "Secret values" below; needed this early by the colour helpers.
local IsSecretValue = issecretvalue or function() return false end

---------------------------------------------------------------------------------------
-- Colours and text
---------------------------------------------------------------------------------------

local function ClassColor(unit)
    local _, class = UnitClass(unit)
    local c = class and (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class)
        or RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if c then return c.r, c.g, c.b end
    return 0.6, 0.6, 0.6
end

-- The game's own "con" colour for a level: grey, green, yellow, orange or red.
local function LevelColor(unit)
    local level = UnitLevel(unit)
    if IsSecretValue(level) then return 1, 0.82, 0 end
    if not level or level <= 0 then return 1, 0.1, 0.1 end -- "??" level: much higher than you
    local c
    if GetCreatureDifficultyColor then
        c = GetCreatureDifficultyColor(level)
    elseif GetQuestDifficultyColor then
        c = GetQuestDifficultyColor(level)
    end
    if c then return c.r, c.g, c.b end
    return 1, 0.82, 0
end

local function BorderColor(unit, settings)
    if settings.border == "custom" then
        local c = settings.color
        return c.r, c.g, c.b
    end
    if unit == "player" then return ClassColor("player") end
    return LevelColor(unit)
end

local function Short(v)
    if AbbreviateLargeNumbers then return AbbreviateLargeNumbers(v) end
    return tostring(v)
end

local function BarText(mode, cur, max)
    if mode == "none" or not max or max <= 0 then return "" end
    local pct = math.floor(cur / max * 100 + 0.5)
    if mode == "current" then
        return Short(cur)
    elseif mode == "value" then
        return Short(cur) .. " / " .. Short(max)
    elseif mode == "percent" then
        return pct .. "%"
    end
    return ("%s / %s  (%d%%)"):format(Short(cur), Short(max), pct)
end
F.BarText = BarText

---------------------------------------------------------------------------------------
-- Secret values. The Forever client hides health and power from addon code as
-- "secret" numbers: an addon may not do maths or comparisons with them, only hand
-- them to the game (status bars, SetFormattedText), which shows the real number.
-- So for a secret number the text is built by the game, and the percent comes
-- from the game's own UnitHealthPercent / UnitPowerPercent.
---------------------------------------------------------------------------------------

local IsSecret = issecretvalue or function() return false end
F.IsSecret = IsSecret

local function SafeMax(max)
    if IsSecret(max) then return max end
    return (max and max > 0) and max or 1
end

-- The game's own percent (0-100), or nil when the client can't give one.
local function GamePercent(unit, kind)
    local curve = CurveConstants and CurveConstants.ScaleTo100
    if not curve then return nil end
    -- The two take different arguments (warcraft.wiki.gg):
    --   UnitHealthPercent(unit [, usePredicted [, curve]])
    --   UnitPowerPercent(unit [, powerType [, unmodified [, curve]]])
    -- Without the curve in the right place the game returns 0-1 (full = "1%").
    local ok, pct
    if kind == "health" then
        if not UnitHealthPercent then return nil end
        ok, pct = pcall(UnitHealthPercent, unit, true, curve)
    else
        if not UnitPowerPercent then return nil end
        local powerType = UnitPowerType(unit)
        ok, pct = pcall(UnitPowerPercent, unit, powerType, false, curve)
    end
    if ok then return pct end
end

-- A number for display: shortened (12.3K) when the game allows it for this value.
local function Display(v)
    if AbbreviateLargeNumbers then
        local ok, s = pcall(AbbreviateLargeNumbers, v)
        if ok then return s end
    end
    return v
end

-- Shown where a number can't be read (yet).
local UNKNOWN = ""  -- the user prefers an empty space over "-"

local function SetBarText(fs, mode, cur, max, unit, kind)
    if not IsSecret(cur) and not IsSecret(max) then
        fs:SetText(BarText(mode, cur, max))
        return
    end
    if mode == "none" then fs:SetText(""); return end
    local ok = pcall(function()
        local pct = (mode == "percent" or mode == "both") and GamePercent(unit, kind)
        if mode == "current" then
            fs:SetFormattedText("%s", Display(cur))
        elseif mode == "value" then
            fs:SetFormattedText("%s / %s", Display(cur), Display(max))
        elseif mode == "percent" then
            if pct then fs:SetFormattedText("%.0f%%", pct) else fs:SetText(UNKNOWN) end
        elseif pct then
            fs:SetFormattedText("%s / %s  (%.0f%%)", Display(cur), Display(max), pct)
        else
            fs:SetFormattedText("%s / %s", Display(cur), Display(max))
        end
    end)
    if not ok then fs:SetText(UNKNOWN) end
end

-- The nameplate unit ("nameplate3", ...) showing the same unit, if one is near.
local function NameplateUnit(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return nil end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return nil end
    for _, plate in ipairs(plates) do
        local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if token then
            local same, isIt = pcall(UnitIsUnit, token, unit)
            if same and not IsSecret(isIt) and isIt then return token end
        end
    end
end

-- Current and maximum health or power. When the game hides them for the unit
-- itself, they are read from its nameplate when one is near (as nameplate
-- addons do). Returns cur, max and the unit token they came from.
local function Values(unit, kind)
    local cur, max
    if kind == "health" then
        cur, max = UnitHealth(unit), UnitHealthMax(unit)
    else
        cur, max = UnitPower(unit), UnitPowerMax(unit)
    end
    if (IsSecret(cur) or IsSecret(max)) and unit ~= "player" then
        local plate = NameplateUnit(unit)
        if plate then
            local c, m
            if kind == "health" then
                c, m = UnitHealth(plate), UnitHealthMax(plate)
            else
                c, m = UnitPower(plate), UnitPowerMax(plate)
            end
            if not IsSecret(c) and not IsSecret(m) then return c, m, plate end
        end
    end
    return cur, max, unit
end

-- A yes/no from the game, false when it is hidden from addons too.
local function Flag(fn, unit)
    if not fn then return false end
    local ok, v = pcall(fn, unit)
    if not ok or IsSecret(v) then return false end
    return v and true or false
end

-- "boss", "elite" (rare elites too) or nil. A boss is a world boss, or an elite whose
-- level is hidden ("??"). Hidden (secret) answers count as not elite.
local function EliteKind(unit)
    local c = UnitClassification and UnitClassification(unit)
    local level = UnitLevel(unit)
    if IsSecretValue(c) then return nil end
    if IsSecretValue(level) then level = 0 end
    if c == "worldboss" or (level == -1 and (c == "elite" or c == "rareelite")) then
        return "boss"
    elseif c == "elite" or c == "rareelite" then
        return "elite"
    end
    return nil
end

-- "Elite" or "Boss" (or nothing), coloured, for the name bar.
local function Classification(unit)
    local kind = EliteKind(unit)
    if kind == "boss" then return "|cffff3030Boss|r" end
    if kind == "elite" then return "|cffffd100Elite|r" end
    return ""
end

-- "level name" (level first: it matters more). Level -1 (too high to see, e.g. bosses) shows "??". Secret values
-- go straight to SetFormattedText, which can show them without reading them.
local function SetNameLevel(f, name, level)
    if name == nil then f.name:SetText(""); return end
    if level == nil or (not IsSecret(level) and level == 0) then
        f.name:SetFormattedText("%s", name)
    elseif not IsSecret(level) and level < 0 then
        f.name:SetFormattedText("?? %s", name)
    else
        f.name:SetFormattedText("%s %s", level, name)
    end
end

local function PowerColor(unit)
    local ptype, token = UnitPowerType(unit)
    local c = PowerBarColor and (PowerBarColor[token] or PowerBarColor[ptype])
    if c then return c.r, c.g, c.b end
    return 0.2, 0.4, 1
end

---------------------------------------------------------------------------------------
-- Buffs and debuffs: two separate boxes of icons outside the frame. Each box has its
-- own side: under (default), above, left or right. When both are on the same side,
-- the debuffs sit next to the frame and the buffs beyond them.
--
-- What shows (per frame; friendly and enemy units have their own debuff choice):
--   debuffs on a friendly unit: "dispellable" (only what you can dispel, default) or "all"
--   debuffs on an enemy unit:   "all" (default) or "mine" (only the ones you cast)
--   buffs: always all of them
-- The filtering is done by the game (the filter string), so nothing is compared
-- here. Aura data may be secret too, so it is only handed to the game (textures,
-- cooldown swipe, stack text) and never used in maths.
---------------------------------------------------------------------------------------

F.AURA_KINDS = { "debuffs", "buffs" } -- the first one sits closest to the frame
F.AURA_SIDES = { under = true, above = true, left = true, right = true }
local SAMPLE_ICONS = { debuffs = "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
                       buffs   = "Interface\\Icons\\Spell_Holy_WordFortitude" }
local GAP = 3 -- between the frame and a box, and between two boxes on the same side

-- An enemy is a unit you can attack. Unknown (hidden from addons) counts as friendly.
local function IsEnemy(unit)
    if not UnitCanAttack then return false end
    local ok, v = pcall(UnitCanAttack, "player", unit)
    if not ok or IsSecretValue(v) then return false end
    return v and true or false
end

local function AuraFilter(kind, unit, d)
    if kind == "buffs" then return "HELPFUL" end
    if IsEnemy(unit) then
        return d.enemy == "mine" and "HARMFUL|PLAYER" or "HARMFUL"
    end
    return d.friendly == "all" and "HARMFUL" or "HARMFUL|RAID" -- RAID: ones you can dispel
end

local lastAuraError -- the last error a game aura call gave (for /cfr auras)

local function GetAura(unit, i, filter)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
        if ok and type(a) == "table" then return a end
        if not ok then lastAuraError = tostring(a) end
        return nil
    end
    if UnitAura then
        local name, icon, count, dtype, duration, expiration = UnitAura(unit, i, filter)
        if name then
            return { icon = icon, applications = count, dispelName = dtype,
                     duration = duration, expirationTime = expiration, index = i }
        end
    end
end

local function AuraTooltip(icon)
    local box = icon:GetParent()
    local f = box:GetParent()
    if icon.sample or not icon.aura or not UnitExists(f.unit) then return end
    GameTooltip:SetOwner(icon, "ANCHOR_BOTTOMRIGHT")
    local id = icon.aura.auraInstanceID
    if box.kind == "buffs" then
        if id and GameTooltip.SetUnitBuffByAuraInstanceID then
            GameTooltip:SetUnitBuffByAuraInstanceID(f.unit, id, icon.filter)
        else
            GameTooltip:SetUnitBuff(f.unit, icon.index, icon.filter)
        end
    else
        if id and GameTooltip.SetUnitDebuffByAuraInstanceID then
            GameTooltip:SetUnitDebuffByAuraInstanceID(f.unit, id, icon.filter)
        else
            GameTooltip:SetUnitDebuff(f.unit, icon.index, icon.filter)
        end
    end
    GameTooltip:Show()
end

local function AuraIcon(box, i)
    local icon = box.icons[i]
    if icon then return icon end
    icon = CreateFrame("Frame", nil, box)
    icon:EnableMouse(true)
    icon.border = icon:CreateTexture(nil, "BACKGROUND")
    icon.border:SetAllPoints()
    icon.border:SetColorTexture(0.8, 0, 0, 1)
    icon.tex = icon:CreateTexture(nil, "ARTWORK")
    icon.tex:SetPoint("TOPLEFT", 1, -1)
    icon.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.cd = CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")
    icon.cd:SetAllPoints(icon.tex)
    icon.cd:SetReverse(true)
    if icon.cd.SetHideCountdownNumbers then icon.cd:SetHideCountdownNumbers(true) end
    icon.count = icon:CreateFontString(nil, "OVERLAY")
    icon.count:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    icon.count:SetPoint("BOTTOMRIGHT", 0, 1)
    icon:SetScript("OnEnter", ns.Safe("aura tooltip", AuraTooltip))
    icon:SetScript("OnLeave", GameTooltip_Hide)
    box.icons[i] = icon
    return icon
end

local function Side(d)
    return F.AURA_SIDES[d.position] and d.position or "under"
end

-- Places icon i in its row and column. Rows grow away from the frame: down when
-- under, left or right of it, up when above it. Left of the frame, the first icon
-- is the one closest to the frame (on the right).
local function PlaceIcon(box, icon, i, d, side)
    local step = d.size + 2
    local col = (i - 1) % d.perRow
    local row = math.floor((i - 1) / d.perRow)
    icon:SetSize(d.size, d.size)
    icon:ClearAllPoints()
    if side == "above" then
        icon:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", col * step, row * step)
    elseif side == "left" then
        icon:SetPoint("TOPRIGHT", box, "TOPRIGHT", -col * step, -row * step)
    else
        icon:SetPoint("TOPLEFT", box, "TOPLEFT", col * step, -row * step)
    end
end

local function SetStacks(icon, unit, a)
    local n = a.applications
    if IsSecretValue(n) then
        -- The game builds the text itself (empty for 0 or 1 stacks).
        local ok = a.auraInstanceID and C_UnitAuras.GetAuraApplicationDisplayCount
            and pcall(function()
                icon.count:SetText(C_UnitAuras.GetAuraApplicationDisplayCount(unit, a.auraInstanceID, 2, 99))
            end)
        if not ok then icon.count:SetText("") end
    else
        icon.count:SetText((n and n > 1) and n or "")
    end
end

local function SetSwipe(icon, unit, a)
    local dur, exp = a.duration, a.expirationTime
    if not IsSecretValue(dur) and not IsSecretValue(exp) then
        if dur and dur > 0 and exp then icon.cd:SetCooldown(exp - dur, dur) else icon.cd:Clear() end
        return
    end
    -- Secret: let the game draw the swipe from its own duration object, if it can.
    local ok = a.auraInstanceID and C_UnitAuras.GetAuraDuration and icon.cd.SetCooldownFromDurationObject
        and pcall(function()
            icon.cd:SetCooldownFromDurationObject(C_UnitAuras.GetAuraDuration(unit, a.auraInstanceID))
        end)
    if not ok then icon.cd:Clear() end
end

-- Debuffs: the colour of their type (magic, curse, ...), red if unknown.
-- Buffs: a thin dark edge.
local function SetIconBorder(icon, kind, a)
    if kind == "buffs" then
        icon.border:SetColorTexture(0.15, 0.15, 0.15, 1)
        return
    end
    local c
    local t = a and a.dispelName
    if a and not IsSecretValue(t) and DebuffTypeColor then c = DebuffTypeColor[t or "none"] or DebuffTypeColor.none end
    if c then icon.border:SetColorTexture(c.r, c.g, c.b, 1) else icon.border:SetColorTexture(0.8, 0, 0, 1) end
end

-- Space a box takes from the frame outwards (0 when it shows nothing).
local function BoxDepth(box, d, side)
    local n = box.count or 0
    if n == 0 then return 0 end
    local step = d.size + 2
    if side == "left" or side == "right" then return math.min(n, d.perRow) * step - 2 end
    return math.ceil(n / d.perRow) * step - 2
end

-- Puts each box on its side of the frame; a second box on the same side goes
-- beyond the first one. Plain frames, so this works in combat too.
local function PlaceBoxes(f)
    local used = {}
    for _, kind in ipairs(F.AURA_KINDS) do
        local box = f.auras[kind]
        local d = ns.db.frames[f.unit][kind]
        local side = Side(d)
        local off = GAP + (used[side] or 0)
        box:ClearAllPoints()
        if side == "above" then
            box:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, off)
        elseif side == "left" then
            box:SetPoint("TOPRIGHT", f, "TOPLEFT", -off, 0)
        elseif side == "right" then
            box:SetPoint("TOPLEFT", f, "TOPRIGHT", off, 0)
        else
            box:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -off)
        end
        box:SetSize(math.max(1, d.perRow * (d.size + 2)), d.size)
        local depth = BoxDepth(box, d, side)
        if depth > 0 then used[side] = (used[side] or 0) + depth + GAP end
    end
end

function F:UpdateAuras(f, sample)
    if not f.auras then return end
    -- Normally the game draws the auras (NativeAuras.lua): they work in combat,
    -- where addons can't read auras. The icons below are for test mode and for
    -- clients without the game's aura frame.
    local NA = ns.NativeAuras
    if NA and not sample and NA:Update(f, IsEnemy(f.unit)) then
        for _, kind in ipairs(F.AURA_KINDS) do
            local box = f.auras[kind]
            for i = 1, #box.icons do box.icons[i]:Hide(); box.icons[i].aura = nil end
            box.count = 0
            box.last = { at = GetTime(), combat = InCombatLockdown() and true or false, filter = "native", shown = 0 }
        end
        return
    end
    if NA then NA:Hide(f) end
    for _, kind in ipairs(F.AURA_KINDS) do
        local box = f.auras[kind]
        local d = ns.db.frames[f.unit][kind]
        local side = Side(d)
        local filter = not sample and AuraFilter(kind, f.unit, d) or nil
        local shown = 0
        if d.shown then
            for i = 1, d.max do
                local a
                if sample then
                    a = { icon = SAMPLE_ICONS[kind] }
                else
                    a = GetAura(f.unit, i, filter)
                end
                if not a then break end
                local icon = AuraIcon(box, i)
                PlaceIcon(box, icon, i, d, side)
                icon.aura, icon.index, icon.filter, icon.sample = a, i, filter, sample
                icon.tex:SetTexture(a.icon)
                if sample then
                    icon.count:SetText(""); icon.cd:Clear(); SetIconBorder(icon, kind, nil)
                else
                    pcall(SetStacks, icon, f.unit, a)
                    pcall(SetSwipe, icon, f.unit, a)
                    pcall(SetIconBorder, icon, kind, a)
                end
                icon:Show()
                shown = i
            end
        end
        for i = shown + 1, #box.icons do
            box.icons[i]:Hide()
            box.icons[i].aura = nil
        end
        box.count = shown
        -- remembered for /cfr auras: what the last update found, and when
        if not sample then
            box.last = { at = GetTime(), combat = InCombatLockdown() and true or false,
                         filter = filter, shown = shown }
        end
    end
    PlaceBoxes(f)
end

-- /cfr auras: what the game gives for the target's (and your own) buffs and
-- debuffs right now, and what the frame's last update found. For finding why
-- the boxes are empty in combat. Returns the report as text (lines).
function F:AuraReport()
    local out = {}
    local function Add(fmt, ...) out[#out + 1] = fmt:format(...) end
    local function Kind(v)
        if v == nil then return "nil" end
        if IsSecret(v) then return "secret" end
        return type(v)
    end
    local secretFn = C_Secrets and C_Secrets.ShouldAurasBeSecret
    local okS, secret = pcall(secretFn or function() return "n/a" end)
    Add("CleanFrame %s aura report | in combat: %s | C_Secrets.ShouldAurasBeSecret: %s",
        (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("CleanFrame", "Version")) or "?",
        tostring(InCombatLockdown()), okS and (IsSecret(secret) and "secret" or tostring(secret)) or "error")
    Add("APIs: GetAuraDataByIndex %s, GetUnitAuras %s, GetAuraSlots %s, UnitAura %s",
        tostring(C_UnitAuras and C_UnitAuras.GetAuraDataByIndex ~= nil), tostring(C_UnitAuras and C_UnitAuras.GetUnitAuras ~= nil),
        tostring(C_UnitAuras and C_UnitAuras.GetAuraSlots ~= nil), tostring(UnitAura ~= nil))
    for _, unit in ipairs({ "target", "player" }) do
        if UnitExists(unit) then
            local okA, canAttack = pcall(UnitCanAttack or function() end, "player", unit)
            local okP, isPlayer = pcall(UnitIsPlayer, unit)
            Add("== %s: player %s, can attack %s (counts as %s)", unit,
                okP and Kind(isPlayer) == "boolean" and tostring(isPlayer) or Kind(isPlayer),
                okA and (Kind(canAttack) == "boolean" and tostring(canAttack) or Kind(canAttack)) or "error",
                IsEnemy(unit) and "enemy" or "friendly")
            for _, filter in ipairs({ "HELPFUL", "HARMFUL", "HARMFUL|RAID", "HARMFUL|PLAYER" }) do
                lastAuraError = nil
                local n, first = 0, nil
                for i = 1, 40 do
                    local a = GetAura(unit, i, filter)
                    if not a then break end
                    n = n + 1
                    first = first or a
                end
                local line = ("  %-15s GetAuraDataByIndex: %d"):format(filter, n)
                if lastAuraError then line = line .. " | error: " .. lastAuraError end
                if first then
                    line = line .. (" | 1st: icon %s, name %s, duration %s, instanceID %s"):format(
                        Kind(first.icon), Kind(first.name), Kind(first.duration), Kind(first.auraInstanceID))
                end
                if C_UnitAuras and C_UnitAuras.GetUnitAuras then
                    local ok, list = pcall(C_UnitAuras.GetUnitAuras, unit, filter)
                    line = line .. " | GetUnitAuras: " .. (ok and (type(list) == "table" and #list or Kind(list)) or ("error " .. tostring(list)))
                end
                out[#out + 1] = line
            end
        else
            Add("== %s: none", unit)
        end
    end
    for _, unit in ipairs({ "target", "player" }) do
        local f = frames[unit]
        if f and f.auras then
            for _, kind in ipairs(F.AURA_KINDS) do
                local box, d = f.auras[kind], ns.db.frames[unit][kind]
                local last = box.last
                Add("  frame %s %s: setting shown %s | box shown %s, visible %s | last update %s",
                    unit, kind, tostring(d.shown), tostring(box:IsShown()), tostring(box:IsVisible()),
                    last and ("%.1fs ago, in combat %s, filter %s, found %d"):format(
                        GetTime() - last.at, tostring(last.combat), tostring(last.filter), last.shown) or "never")
            end
            if ns.NativeAuras then
                for _, l in ipairs(ns.NativeAuras:Report(f)) do out[#out + 1] = l end
            end
        end
    end
    return out
end

---------------------------------------------------------------------------------------
-- Drawing one frame
---------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------
-- Incoming heals and spell cost. Both are extra bars laid over the health / power
-- bar and anchored to the end of its fill, so no maths on the (secret) values is
-- needed: the game sizes them from the same max as the bar under them.
--   heal: starts where the health ends, health colour, see-through.
--   cost: ends where the power ends (fills to the left), the bar's background
--         colour laid over the fill, so that part of the power looks see-through.
---------------------------------------------------------------------------------------

F.castCost, F.castGUID = nil, nil -- the spell you're casting now and its cost

local GetCost = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost

local function CastCost(spellID)
    if not spellID or not GetCost then return nil end
    local ok, costs = pcall(GetCost, spellID)
    local ptype = UnitPowerType("player")
    if not ok or type(costs) ~= "table" or IsSecret(ptype) then return nil end
    for _, c in ipairs(costs) do
        if type(c) == "table" and not IsSecret(c.type) and c.type == ptype then
            local cost = c.cost
            if IsSecret(cost) then return cost end
            if type(cost) == "number" and cost > 0 then return cost end
        end
    end
    return nil
end

local function SetHealthColor(f, r, g, b)
    f.health:SetStatusBarColor(r, g, b)
    f.heal:SetStatusBarColor(r, g, b, 1 - ns.db.frames[f.unit].healTransparency / 100)
end

local function ShowHeal(f, amount, max)
    if not ns.db.frames[f.unit].healPrediction or amount == nil then f.heal:Hide(); return end
    f.heal:SetMinMaxValues(0, max)
    f.heal:SetValue(amount)
    f.heal:Show()
end

local function ShowCost(f, cost, max)
    local db = ns.db.frames[f.unit]
    if not db.powerCost or cost == nil then f.cost:Hide(); return end
    f.cost:SetMinMaxValues(0, max)
    f.cost:SetValue(cost)
    f.cost:SetStatusBarColor(0.1, 0.1, 0.1, db.costTransparency / 100)
    f.cost:Show()
end

local function IncomingHeals(unit)
    if not UnitGetIncomingHeals then return nil end
    local ok, v = pcall(UnitGetIncomingHeals, unit)
    if ok then return v end
    return nil
end

---------------------------------------------------------------------------------------
-- In combat / resting (your own frame): an icon on the name bar and the border colour.
---------------------------------------------------------------------------------------

F.inCombat = false -- kept from PLAYER_REGEN_DISABLED / _ENABLED

local COMBAT_ATLAS = "UI-HUD-UnitFrame-Player-CombatIcon"
local STATE_FILE = "Interface\\CharacterFrame\\UI-StateIcon" -- resting left half, combat right half

local function PlayerState()
    if F.inCombat or Flag(UnitAffectingCombat, "player") then return "combat" end
    if IsResting then
        local ok, rest = pcall(IsResting)
        if ok and not IsSecret(rest) and rest then return "resting" end
    end
    return nil
end

local function SetStateIcon(tex, state)
    if state == "combat" then
        if tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(COMBAT_ATLAS)
            and pcall(tex.SetAtlas, tex, COMBAT_ATLAS) then
            return
        end
        tex:SetTexture(STATE_FILE)
        tex:SetTexCoord(0.5, 1, 0, 0.484375)
    else
        tex:SetTexture(STATE_FILE)
        tex:SetTexCoord(0, 0.5, 0, 0.421875)
    end
end

-- state: "combat", "resting" or nil. Call after the normal border colour is set.
local function ShowPlayerState(f, state)
    local st = ns.db.status
    local icon = f.stateIcon
    if state and st.icons then
        if icon.state ~= state then SetStateIcon(icon, state); icon.state = state end
        icon:Show()
        f.class:SetPoint("RIGHT", icon, "LEFT", -2, 0)
    else
        icon:Hide()
        f.class:SetPoint("RIGHT", f.nameBar, "RIGHT", -3, 0)
    end
    if state and st.border then
        local c = state == "combat" and st.combatColor or st.restColor
        f.border:SetBackdropBorderColor(c.r, c.g, c.b, 1)
    end
end

---------------------------------------------------------------------------------------
-- PvP: the unit's faction crest at the left of the name bar, before the level,
-- while the unit is flagged for PvP (also free-for-all). Per frame on/off; not on
-- the pet frame (the game doesn't show it there either).
---------------------------------------------------------------------------------------

F.PVP_UNITS = { player = true, target = true, targettarget = true, focus = true }
local PVP_ATLAS = { Horde = "UI-HUD-UnitFrame-Player-PVP-HordeIcon",
                    Alliance = "UI-HUD-UnitFrame-Player-PVP-AllianceIcon" }
local PVP_FILE = { Horde = "Interface\\TargetingFrame\\UI-PVP-Horde",
                   Alliance = "Interface\\TargetingFrame\\UI-PVP-Alliance" }

local function Faction(unit)
    if not UnitFactionGroup then return nil end
    local ok, faction = pcall(UnitFactionGroup, unit)
    if not ok or IsSecret(faction) then return nil end
    if faction == "Horde" or faction == "Alliance" then return faction end
end

local function SetCrest(tex, faction)
    local atlas = PVP_ATLAS[faction]
    if tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
        and pcall(tex.SetAtlas, tex, atlas) then
        return
    end
    tex:SetTexture(PVP_FILE[faction])
    tex:SetTexCoord(0, 0.62, 0, 0.62) -- the crest sits in the top-left of the file
end

-- faction: "Horde" / "Alliance" to show that crest, nil to hide it.
local function ShowPvP(f, faction)
    local icon = f.pvpIcon
    if not icon then return end
    if faction and ns.db.frames[f.unit].pvpIcon then
        if icon.faction ~= faction then SetCrest(icon, faction); icon.faction = faction end
        icon:Show()
        f.name:SetPoint("LEFT", icon, "RIGHT", 1, 0)
    else
        icon:Hide()
        f.name:SetPoint("LEFT", f.nameBar, "LEFT", 3, 0)
    end
end

local function PvPFaction(unit)
    if Flag(UnitIsPVP, unit) or Flag(UnitIsPVPFreeForAll, unit) then return Faction(unit) end
end

---------------------------------------------------------------------------------------
-- Raid target icon (skull, cross, star, ...) on the health bar, right after the left
-- text: "85% [skull]          4200/5000". The icon is anchored to the end of the left
-- text, so it follows the text's width without any maths on the (possibly secret)
-- numbers. "Raid target icon offset" moves it further right (or left, if negative).
-- Per frame: on/off (default on), offset (default 4) and size (default 16).
--
-- Outline: so the icon stands out on any bar colour (a green triangle on a green bar),
-- two slightly bigger copies of the same icon are drawn behind it, greyed and tinted with
-- the outline colour (white by default); only their edge shows around the icon. Copies of
-- the icon, not a square frame, because Forever hides whether a unit has an icon at all
-- (see RaidIconIndex): the game draws nothing for the copies either when there is none,
-- so the outline never shows on an unmarked unit. Per frame on/off, colour, thickness.
---------------------------------------------------------------------------------------

-- All eight icons sit in one file, a 4 x 4 grid (row 1: star circle diamond triangle,
-- row 2: moon square cross skull).
local RAID_ICONS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
-- Sample icons for test mode and unlocked frames, a different one per frame, so the
-- offset can be set without being in a group.
local SAMPLE_RAID_ICON = { player = 1, target = 8, targettarget = 7, focus = 2, pet = 5 }

-- The unit's raid target icon number: 1-8, nil when it has none, or a SECRET value. On
-- WoW Forever the game hides this number from addons (seen in game with /cfr raidicon:
-- "game index secret", also solo), so it is passed on as it is; see PaintRaidIcon.
local function RaidIconIndex(unit)
    if not GetRaidTargetIndex then return nil end
    local ok, index = pcall(GetRaidTargetIndex, unit)
    if not ok then return nil end
    if IsSecret(index) then return index end
    if type(index) == "number" and index >= 1 and index <= 8 then return index end
end

-- Puts icon `index` (1-8 or a secret value) on texture `tex`. Returns true if it worked.
-- A secret index can't be compared or used for maths, but the game's own
-- SetRaidTargetIconTexture still draws it (and draws nothing when the unit has no icon);
-- the same way the Nucleus addon does it on Forever (confirmed in game, 0.14.2).
local function PaintRaidIcon(tex, index)
    if IsSecret(index) then
        tex.index = nil -- the texture is the game's now; repaint fully next time
        return SetRaidTargetIconTexture and pcall(SetRaidTargetIconTexture, tex, index) or false
    end
    if tex.index ~= index then
        if tex.sheet then
            -- the icon's cell in the 4 x 4 sheet
            local col, row = (index - 1) % 4, math.floor((index - 1) / 4)
            tex:SetTexture(RAID_ICONS) -- (the game's setter may have changed it)
            tex:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
        else
            -- no sheet on this client: the game's one-file-per-icon art instead
            tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. index)
            tex:SetTexCoord(0, 1, 0, 1)
        end
        tex.index = index
    end
    return true
end

-- index: 1-8 or a secret value shows that icon (if the frame's setting is on) with its
-- outline (if that is on too); nil hides both.
local function ShowRaidIcon(f, index)
    local s = ns.db.frames[f.unit]
    local icon = f.raidIcon
    local on = index ~= nil and s.raidIcon
    icon:SetShown(on and PaintRaidIcon(icon, index) or false)
    local c = s.raidIconOutlineColor
    for _, copy in ipairs(f.raidOutline) do
        local shown = on and s.raidIconOutline and PaintRaidIcon(copy, index) or false
        if shown then
            -- set again after painting, in case the game's setter resets them
            copy:SetDesaturated(true)
            copy:SetVertexColor(c.r, c.g, c.b, 1)
        end
        copy:SetShown(shown)
    end
end

-- /cfr raidicon: why the raid target icon does or doesn't show, one chat line per frame
-- (setting, the game's icon number, whether the icon is shown and visible, its size, where
-- it sits, the texture). For finding out what the client does; nothing is changed.
function F:RaidIconReport()
    local function Show(v)
        if v == nil then return "nil" end
        if IsSecret(v) then return "secret" end
        if type(v) == "number" then return ("%.1f"):format(v) end
        return tostring(v)
    end
    for _, unit in ipairs(F.UNITS) do
        local f, s = frames[unit], ns.db.frames[unit]
        local icon = f and f.raidIcon
        if icon then
            local okIdx, idx = pcall(GetRaidTargetIndex or function() end, unit)
            local l, b, w, h = icon:GetRect()
            local tw = f.healthLeft:GetStringWidth()
            ns.Print(("%s: setting %s, offset %s, size %s | game index %s | shown %s, visible %s | rect %s,%s %sx%s | left text width %s | texture %s"):format(
                unit, tostring(s.raidIcon), tostring(s.raidIconOffset), tostring(s.raidIconSize),
                okIdx and Show(idx) or "error", tostring(icon:IsShown()), tostring(icon:IsVisible()),
                Show(l), Show(b), Show(w), Show(h), Show(tw), Show(icon:GetTexture())))
        end
    end
end

---------------------------------------------------------------------------------------
-- Combo points (TARGET frame only): a row of circles on one edge of the frame, one per
-- combo point you can have (5 normally). A point you have is filled red, one you don't
-- have yet is dark; every circle has a white edge. All colours, the size, the gap, the
-- edge thickness, which edge and which way the row runs, and an X / Y offset are
-- settings (ns.db.comboPoints, Target tab).
--
-- Placement: by default (offset 0 / 0) each circle's centre sits on the middle of the
-- frame's border line, so half the circle is inside the frame and half outside. The row
-- starts near one corner of the chosen edge ("bottom-ltr": bottom edge, starting at the
-- left, running right) and the X / Y offset then moves the whole row.
--
-- Filling without reading the number: your combo points may be a secret value on Forever
-- (like health), which can't be compared. So each circle's red fill is a StatusBar running
-- from i-1 to i, given the combo points as its value: the game clamps it, so circle i is
-- full when you have i or more points and empty otherwise. No maths on the value at all.
--
-- On / off is per class (byClass): on by default for rogues and druids, the classes with
-- combo points. Any class can turn it on; without combo points the circles stay empty.
---------------------------------------------------------------------------------------

local CIRCLE = MEDIA .. "Circle"       -- a white disc (tools/make_bar_textures.py), tinted here
local COMBO_START = 4                  -- pixels from the frame's corner to the first circle
local COMBO_MAX_FALLBACK = 5           -- circles when the game can't tell how many points you can have
-- the power type number of combo points (4 on every client that has Enum.PowerType)
local POWER_COMBO = Enum and Enum.PowerType and Enum.PowerType.ComboPoints or 4

-- Is "Show combo points" on for the class you are playing now?
function F:ComboEnabled()
    local _, class = UnitClass("player")
    return class ~= nil and ns.db.comboPoints.byClass[class] == true
end

-- Your combo points (a number, or a secret value) and how many you can have (a plain
-- number: 5 when the game hides it or gives something odd).
local function ComboValues()
    local cur, max
    local ok, v = pcall(UnitPower, "player", POWER_COMBO)
    if ok then cur = v end
    local okMax, m = pcall(UnitPowerMax, "player", POWER_COMBO)
    if okMax then max = m end
    -- Older clients keep combo points on the target instead of on you.
    if (cur == nil or (not IsSecret(cur) and cur == 0)) and GetComboPoints then
        local okOld, old = pcall(GetComboPoints, "player", "target")
        if okOld and old ~= nil and (IsSecret(old) or old > 0) then cur = old end
    end
    if type(max) ~= "number" or IsSecret(max) or max < 1 or max > 10 then max = COMBO_MAX_FALLBACK end
    return cur or 0, max
end

-- One circle: the edge (full size, edge colour), the empty slot on top of it, and the red
-- fill on top of that (a StatusBar, see above). Sizes and colours are set by LayoutCombo.
local function NewComboSlot(holder)
    local slot = CreateFrame("Frame", nil, holder)
    slot.edge = slot:CreateTexture(nil, "BACKGROUND")
    slot.edge:SetTexture(CIRCLE)
    slot.edge:SetAllPoints()
    slot.empty = slot:CreateTexture(nil, "ARTWORK")
    slot.empty:SetTexture(CIRCLE)
    slot.empty:SetPoint("CENTER")
    slot.fill = CreateFrame("StatusBar", nil, slot)
    slot.fill:SetStatusBarTexture(CIRCLE)
    slot.fill:SetFrameLevel(slot:GetFrameLevel() + 1)
    slot.fill:SetPoint("CENTER")
    return slot
end

-- Puts every circle in its place and gives it its size and colours, from the settings.
-- The circles are plain (not secure) frames, so this also works in combat.
local function LayoutCombo(f)
    local cp = ns.db.comboPoints
    local half = ns.db.frames[f.unit].borderSize / 2 -- the middle of the border line
    local edge, dir = (cp.layout or ""):match("^(%a+)%-(%a+)$")
    local size = cp.pointSize
    local inner = math.max(1, size - 2 * cp.edgeThickness) -- the coloured part inside the edge
    local step = size + cp.spacing
    for i, slot in ipairs(f.combo.slots) do
        slot:SetSize(size, size)
        slot.empty:SetSize(inner, inner)
        slot.fill:SetSize(inner, inner)
        slot.edge:SetVertexColor(cp.edgeColor.r, cp.edgeColor.g, cp.edgeColor.b, 1)
        slot.edge:SetShown(cp.edgeThickness > 0)
        slot.empty:SetVertexColor(cp.emptyColor.r, cp.emptyColor.g, cp.emptyColor.b, 1)
        slot.fill:SetStatusBarColor(cp.fillColor.r, cp.fillColor.g, cp.fillColor.b, 1)
        -- distance of this circle's centre from the starting corner, along the edge
        local along = COMBO_START + size / 2 + (i - 1) * step
        local anchor, x, y
        if edge == "top" then
            anchor = dir == "rtl" and "TOPRIGHT" or "TOPLEFT"
            x, y = dir == "rtl" and -along or along, -half
        elseif edge == "left" then
            anchor = dir == "btt" and "BOTTOMLEFT" or "TOPLEFT"
            x, y = half, dir == "btt" and along or -along
        elseif edge == "right" then
            anchor = dir == "btt" and "BOTTOMRIGHT" or "TOPRIGHT"
            x, y = -half, dir == "btt" and along or -along
        else -- bottom (the default)
            anchor = dir == "rtl" and "BOTTOMRIGHT" or "BOTTOMLEFT"
            x, y = dir == "rtl" and -along or along, half
        end
        slot:ClearAllPoints()
        slot:SetPoint("CENTER", f, anchor, x + cp.offsetX, y + cp.offsetY)
    end
end

-- Shows `max` circles with the first `cur` of them filled (cur may be a secret value),
-- or hides them all when the setting is off for your class.
local function ShowCombo(f, cur, max)
    local holder = f.combo
    if not holder then return end
    if not F:ComboEnabled() then holder:Hide(); return end
    local created = false
    for i = #holder.slots + 1, max do
        holder.slots[i] = NewComboSlot(holder)
        created = true
    end
    if created then LayoutCombo(f) end
    for i, slot in ipairs(holder.slots) do
        if i <= max then
            slot.fill:SetMinMaxValues(i - 1, i)
            slot.fill:SetValue(cur) -- clamped by the game: full when cur >= i, empty otherwise
            slot:Show()
        else
            slot:Hide()
        end
    end
    holder:Show()
end

-- Druids only have combo points in cat form, so the circles show only then. Cat form is
-- the one form whose power is energy (more reliable than form numbers, which differ
-- between clients); GetShapeshiftFormID() == 1 (cat) is the fallback if the power type
-- can't be read. Every other class: always (when the setting is on).
local POWER_ENERGY = Enum and Enum.PowerType and Enum.PowerType.Energy or 3
local function ComboFormOk()
    local _, class = UnitClass("player")
    if class ~= "DRUID" then return true end
    local ok, pType = pcall(UnitPowerType, "player")
    if ok and type(pType) == "number" and not IsSecret(pType) then return pType == POWER_ENERGY end
    return GetShapeshiftFormID ~= nil and GetShapeshiftFormID() == 1
end

-- The real combo points (not the test mode sample): shown, or hidden when a druid isn't
-- in cat form.
local function ShowRealCombo(f)
    if ComboFormOk() then ShowCombo(f, ComboValues()) else f.combo:Hide() end
end

-- Redraws only the combo points (your power or form changed). Not in test mode: that has its own.
function F:UpdateCombo()
    local f = frames.target
    if not f or not f.combo or self.testMode or not UnitExists("target") then return end
    ShowRealCombo(f)
end

---------------------------------------------------------------------------------------
-- Spiky border on elites: small triangles sticking out all around the frame while its
-- unit is elite (rare elite too), in the same colour as the border (so they follow the
-- level colour). On a boss the spikes are BOSS_SPIKE_SCALE times as big (and so fewer).
-- Per frame on/off (default: target frame only) and size (how far a spike sticks out).
--
-- Every spike is the same white triangle (Media/Spike.tga, pointing up), turned to face
-- its edge with SetTexCoord. Its base is twice as wide as it is long. Each edge gets as
-- many whole spikes as fit, centred on that edge; they sit just outside the frame.
---------------------------------------------------------------------------------------

local SPIKE = MEDIA .. "Spike"
local BOSS_SPIKE_SCALE = 1.6
-- SetTexCoord(ULx, ULy, LLx, LLy, URx, URy, LRx, LRy) for a spike pointing that way:
-- the texture's tip (top middle) goes to the outer side.
local SPIKE_COORDS = {
    top    = { 0, 0, 0, 1, 1, 0, 1, 1 }, -- as drawn: tip up
    bottom = { 0, 1, 0, 0, 1, 1, 1, 0 }, -- flipped upside down
    left   = { 0, 0, 1, 0, 0, 1, 1, 1 }, -- tip to the left
    right  = { 0, 1, 1, 1, 0, 0, 1, 0 }, -- tip to the right
}

-- Places the spikes for this frame's current size, spike size and kind (elite / boss).
-- Only redone when one of those changed (Draw runs often).
local function LayoutSpikes(f, kind)
    local s = ns.db.frames[f.unit]
    local len = s.eliteSpikeSize * (kind == "boss" and BOSS_SPIKE_SCALE or 1)
    len = math.max(1, math.floor(len + 0.5))
    local base = 2 * len
    local w, h = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
    local key = ("%s:%d:%d:%d"):format(kind, len, w, h)
    if f.spikes.key == key then return end
    f.spikes.key = key
    local n = 0
    local function Spike(side, x, y)
        n = n + 1
        local t = f.spikes.tex[n]
        if not t then
            t = f.spikes:CreateTexture(nil, "BACKGROUND")
            t:SetTexture(SPIKE)
            f.spikes.tex[n] = t
        end
        t:SetTexCoord(unpack(SPIKE_COORDS[side]))
        t:ClearAllPoints()
        if side == "top" or side == "bottom" then
            t:SetSize(base, len)
            t:SetPoint(side == "top" and "BOTTOMLEFT" or "TOPLEFT", f,
                       side == "top" and "TOPLEFT" or "BOTTOMLEFT", x, 0)
        else
            t:SetSize(len, base)
            t:SetPoint(side == "left" and "BOTTOMRIGHT" or "BOTTOMLEFT", f,
                       side == "left" and "BOTTOMLEFT" or "BOTTOMRIGHT", 0, y)
        end
        t:Show()
    end
    -- top and bottom: x = the spike's left side from the frame's left edge
    local across = math.floor(w / base)
    local startX = (w - across * base) / 2
    for i = 0, across - 1 do
        Spike("top", startX + i * base, 0)
        Spike("bottom", startX + i * base, 0)
    end
    -- left and right: y = the spike's bottom from the frame's bottom edge
    local down = math.floor(h / base)
    local startY = (h - down * base) / 2
    for i = 0, down - 1 do
        Spike("left", 0, startY + i * base)
        Spike("right", 0, startY + i * base)
    end
    for i = n + 1, #f.spikes.tex do f.spikes.tex[i]:Hide() end
end

-- kind: "elite", "boss" or nil. Shows the spikes (when the frame's setting is on) in the
-- border's current colour, so call it after the border colour is set.
local function ShowSpikes(f, kind)
    if not kind or not ns.db.frames[f.unit].eliteSpikes then f.spikes:Hide(); return end
    LayoutSpikes(f, kind)
    local r, g, b = f.border:GetBackdropBorderColor()
    for _, t in ipairs(f.spikes.tex) do t:SetVertexColor(r or 1, g or 0.82, b or 0, 1) end
    f.spikes:Show()
end

local function ShowPlaceholder(f)
    -- Unlocked and nothing to show: a sample so the frame can be placed.
    local s = ns.db.frames[f.unit]
    f.heal:Hide(); f.cost:Hide()
    f.name:SetText(F.LABELS[f.unit])
    f.class:SetText(f.unit == "player" and "" or "|cffffd100Elite|r")
    ShowPvP(f, PvPFaction("player")) -- only when you really are flagged
    ShowRaidIcon(f, SAMPLE_RAID_ICON[f.unit]) -- sample, so the offset can be set
    f.health:SetMinMaxValues(0, 100); f.health:SetValue(75)
    f.health:SetStatusBarColor(0, 0.8, 0)
    f.healthLeft:SetText(BarText(s.healthLeft, 7500, 10000))
    f.healthRight:SetText(BarText(s.healthRight, 7500, 10000))
    f.power:SetMinMaxValues(0, 100); f.power:SetValue(50)
    f.power:SetStatusBarColor(0, 0.44, 0.87)
    f.powerLeft:SetText(BarText(s.powerLeft, 500, 1000))
    f.powerRight:SetText(BarText(s.powerRight, 500, 1000))
    local r, g, b = 1, 0.82, 0
    if s.border == "custom" then r, g, b = s.color.r, s.color.g, s.color.b
    elseif f.unit == "player" then r, g, b = ClassColor("player") end
    f.border:SetBackdropBorderColor(r, g, b, 1)
    F:UpdateAuras(f, true) -- sample icons show where the buffs and debuffs will be
    ShowSpikes(f, f.unit ~= "player" and "elite" or nil) -- the sample is "Elite"
    if f.combo then ShowCombo(f, 3, COMBO_MAX_FALLBACK) end -- sample: 3 of 5, so they can be placed
end

---------------------------------------------------------------------------------------
-- Test mode: every frame shown with sample data (a different level colour, tag
-- and power type on each), the health moving slowly, and sample buffs and debuffs, so all
-- settings can be seen at once. Not saved; it ends when combat starts.
---------------------------------------------------------------------------------------

F.testMode = false

local function PowerTypeColor(token, r, g, b)
    local c = PowerBarColor and PowerBarColor[token]
    if c then return c.r, c.g, c.b end
    return r, g, b
end

local TEST = {
    player       = { hp = 0.85, max = 12500, pmax = 8000, offset = 0 },
    target       = { name = "Test Elite", level = 62, tag = "|cffffd100Elite|r", color = { 1, 0.5, 0.25 },
                     hp = 0.62, max = 48000, pmax = 100, power = "RAGE", offset = 1, kind = "elite" },
    targettarget = { name = "Test Boss", level = -1, tag = "|cffff3030Boss|r", color = { 1, 0.1, 0.1 },
                     hp = 0.35, max = 950000, pmax = 100, power = "ENERGY", offset = 2, kind = "boss" },
    focus        = { name = "Test Mob", level = 58, tag = "", color = { 0.25, 0.75, 0.25 },
                     hp = 0.9, max = 3200, pmax = 2400, power = "MANA", offset = 3 },
    pet          = { name = "Test Pet", level = 60, tag = "|cffc080ffMind controlled|r", color = { 1, 0.82, 0 },
                     hp = 0.5, max = 6100, pmax = 1500, power = "MANA", offset = 4 },
}

local function ShowTest(f)
    local s = ns.db.frames[f.unit]
    local t = TEST[f.unit]
    local wave = math.sin((GetTime() + t.offset * 1.7) * 0.8)
    local hp = math.floor(t.max * math.max(0.02, math.min(1, t.hp + 0.15 * wave)))
    local pw = math.floor(t.pmax * (0.5 + 0.4 * math.sin(GetTime() * 0.6 + t.offset)))

    SetNameLevel(f, t.name or UnitName("player") or "Player", t.level or UnitLevel("player"))
    f.class:SetText(t.tag or "")
    ShowPvP(f, PvPFaction("player")) -- only when you really are flagged
    ShowRaidIcon(f, SAMPLE_RAID_ICON[f.unit]) -- sample, so the offset can be set
    f.health:SetMinMaxValues(0, t.max); f.health:SetValue(hp)
    if s.healthColor == "class" and f.unit == "player" then
        SetHealthColor(f, ClassColor("player"))
    else
        SetHealthColor(f, 0, 0.8, 0)
    end
    ShowHeal(f, math.floor(t.max * 0.12), t.max)                          -- sample heal on the way
    ShowCost(f, f.unit == "player" and math.floor(t.pmax * 0.15) or nil, t.pmax) -- sample cast
    f.healthLeft:SetText(BarText(s.healthLeft, hp, t.max))
    f.healthRight:SetText(BarText(s.healthRight, hp, t.max))
    f.power:SetMinMaxValues(0, t.pmax); f.power:SetValue(pw)
    if t.power then
        f.power:SetStatusBarColor(PowerTypeColor(t.power, 0.2, 0.4, 1))
    else
        f.power:SetStatusBarColor(PowerColor("player"))
    end
    f.powerLeft:SetText(BarText(s.powerLeft, pw, t.pmax))
    f.powerRight:SetText(BarText(s.powerRight, pw, t.pmax))

    local r, g, b
    if s.border == "custom" then
        r, g, b = s.color.r, s.color.g, s.color.b
    elseif f.unit == "player" then
        r, g, b = ClassColor("player")
    else
        r, g, b = t.color[1], t.color[2], t.color[3]
    end
    f.border:SetBackdropBorderColor(r, g, b, 1)
    if f.unit == "player" then ShowPlayerState(f, "resting") end -- sample: resting
    ShowSpikes(f, t.kind) -- sample elite (target) and boss (target of target)
    F:UpdateAuras(f, true)
    -- sample combo points: counting up 0, 1, ... 5, then again (one step every 1.5 s)
    if f.combo then ShowCombo(f, math.floor(GetTime() / 1.5) % (COMBO_MAX_FALLBACK + 1), COMBO_MAX_FALLBACK) end
end

function F:SetTestMode(on)
    if InCombatLockdown() then
        ns.Print("test mode can't be started in combat.")
        return false
    end
    self.testMode = on and true or false
    self:Refresh()
    if self.testMode then
        ns.Print("test mode on: every frame shows sample data (the pet frame only with a pet). It ends when you close the settings, when combat starts, or with /cfr test.")
    else
        ns.Print("test mode off.")
    end
    return true
end

function F:Draw(f)
    local unit = f.unit
    if self.testMode then ShowTest(f); return end
    if not UnitExists(unit) then
        if not ns.db.locked then ShowPlaceholder(f) end
        return
    end
    local db = ns.db.frames[unit] -- this frame's own settings

    SetNameLevel(f, UnitName(unit), UnitLevel(unit))
    local tag = Classification(unit)
    if unit == "pet" and (Flag(UnitIsPossessed, "pet") or Flag(UnitIsCharmed, "pet")) then
        tag = (tag ~= "" and (tag .. "  ") or "") .. "|cffc080ffMind controlled|r"
    end
    f.class:SetText(tag)
    ShowPvP(f, PvPFaction(unit))
    ShowRaidIcon(f, RaidIconIndex(unit))

    -- health
    local hp, hpMax, hpUnit = Values(unit, "health")
    f.health:SetMinMaxValues(0, SafeMax(hpMax))
    f.health:SetValue(hp)
    if db.healthColor == "class" and Flag(UnitIsPlayer, unit) then
        SetHealthColor(f, ClassColor(unit))
    else
        SetHealthColor(f, 0, 0.8, 0)
    end
    ShowHeal(f, IncomingHeals(unit), SafeMax(hpMax))
    local status
    if UnitIsConnected and not Flag(UnitIsConnected, unit) and Flag(UnitIsPlayer, unit) then
        status = "Offline"
    elseif Flag(UnitIsGhost, unit) then
        status = "Ghost"
    elseif Flag(UnitIsDead, unit) then
        status = "Dead"
    end
    if status then
        f.heal:Hide()
        f.healthLeft:SetText(status)
        f.healthRight:SetText("")
    else
        SetBarText(f.healthLeft, db.healthLeft, hp, hpMax, hpUnit, "health")
        SetBarText(f.healthRight, db.healthRight, hp, hpMax, hpUnit, "health")
    end

    -- power (mana, rage, energy, ...)
    local pw, pwMax, pwUnit = Values(unit, "power")
    f.power:SetMinMaxValues(0, SafeMax(pwMax))
    f.power:SetValue(pw)
    f.power:SetStatusBarColor(PowerColor(unit))
    ShowCost(f, unit == "player" and F.castCost or nil, SafeMax(pwMax))
    SetBarText(f.powerLeft, db.powerLeft, pw, pwMax, pwUnit, "power")
    SetBarText(f.powerRight, db.powerRight, pw, pwMax, pwUnit, "power")

    f.border:SetBackdropBorderColor(BorderColor(unit, db))
    if unit == "player" then ShowPlayerState(f, PlayerState()) end
    ShowSpikes(f, EliteKind(unit)) -- after the border colour: the spikes take it
    if f.combo then ShowRealCombo(f) end
    self:UpdateAuras(f)
end

function F:DrawAll()
    for _, f in pairs(frames) do self:Draw(f) end
end

---------------------------------------------------------------------------------------
-- Sizes and positions (out of combat only)
---------------------------------------------------------------------------------------

-- Offset of the frame's centre from the screen centre, in the frame's own units
-- (what SetPoint("CENTER", UIParent, "CENTER", x, y) takes).
local function CenterOffset(f)
    local cx, cy = f:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if not cx or not ux then return nil end
    local fs, us = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    return math.floor((cx * fs - ux * us) / fs + 0.5), math.floor((cy * fs - uy * us) / fs + 0.5)
end

local function ApplyLayout(f)
    local db = ns.db.frames[f.unit] -- every size is per frame
    local s = db
    local b = db.borderSize
    local tex = F.BAR_STYLES[db.barStyle] or F.BAR_STYLES.solid
    f.health:SetStatusBarTexture(tex)
    f.power:SetStatusBarTexture(tex)
    f.heal:SetStatusBarTexture(tex)
    -- the overlays hang off the end of the fill (set again in case the bar made a
    -- new fill texture) and are as wide as the whole bar
    local hpFill, pwFill = f.health:GetStatusBarTexture(), f.power:GetStatusBarTexture()
    f.heal:ClearAllPoints()
    f.heal:SetPoint("TOPLEFT", hpFill, "TOPRIGHT")
    f.heal:SetPoint("BOTTOMLEFT", hpFill, "BOTTOMRIGHT")
    f.heal:SetWidth(db.width)
    f.cost:ClearAllPoints()
    f.cost:SetPoint("TOPRIGHT", pwFill, "TOPRIGHT")
    f.cost:SetPoint("BOTTOMRIGHT", pwFill, "BOTTOMRIGHT")
    f.cost:SetWidth(db.width)
    f:SetScale(s.scale)
    f:SetSize(db.width + 2 * b, db.nameHeight + db.healthHeight + db.powerHeight + 2 * b + 2)
    f:ClearAllPoints()
    f:SetPoint(s.point[1], UIParent, s.point[2], s.point[3], s.point[4])
    -- Positions are kept as an offset from the screen centre (the X / Y offset in
    -- the settings). Older or default positions are converted once, in place.
    if s.point[1] ~= "CENTER" or s.point[2] ~= "CENTER" then
        local x, y = CenterOffset(f)
        if x then
            s.point = { "CENTER", "CENTER", x, y }
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "CENTER", x, y)
        end
    end

    f.border:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = b,
                           insets = { left = b, right = b, top = b, bottom = b } })
    f.border:SetBackdropColor(0, 0, 0, 0.65)

    f.nameBar:ClearAllPoints()
    f.nameBar:SetPoint("TOPLEFT", f, "TOPLEFT", b, -b)
    f.nameBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -b, -b)
    f.nameBar:SetHeight(db.nameHeight)
    local fontSize = math.max(7, db.nameHeight - 2)
    f.name:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")
    f.class:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")
    if f.stateIcon then f.stateIcon:SetSize(db.nameHeight + 2, db.nameHeight + 2) end
    if f.pvpIcon then f.pvpIcon:SetSize(db.nameHeight + 2, db.nameHeight + 2) end

    f.health:ClearAllPoints()
    f.health:SetPoint("TOPLEFT", f.nameBar, "BOTTOMLEFT", 0, -1)
    f.health:SetPoint("TOPRIGHT", f.nameBar, "BOTTOMRIGHT", 0, -1)
    f.health:SetHeight(db.healthHeight)
    local hpFont = math.max(8, math.min(14, db.healthHeight - 6))
    f.healthLeft:SetFont(STANDARD_TEXT_FONT, hpFont, "OUTLINE")
    f.healthRight:SetFont(STANDARD_TEXT_FONT, hpFont, "OUTLINE")
    -- raid target icon: right after the left health text, its own size setting
    f.raidIcon:SetSize(db.raidIconSize, db.raidIconSize)
    f.raidIcon:ClearAllPoints()
    f.raidIcon:SetPoint("LEFT", f.healthLeft, "RIGHT", db.raidIconOffset, 0)
    -- its outline: copies centred on the icon, the outline thickness bigger on every side
    local outlineSize = db.raidIconSize + 2 * db.raidIconOutlineSize
    for _, copy in ipairs(f.raidOutline) do
        copy:SetSize(outlineSize, outlineSize)
        copy:ClearAllPoints()
        copy:SetPoint("CENTER", f.raidIcon, "CENTER")
    end

    f.power:ClearAllPoints()
    f.power:SetPoint("TOPLEFT", f.health, "BOTTOMLEFT", 0, -1)
    f.power:SetPoint("TOPRIGHT", f.health, "BOTTOMRIGHT", 0, -1)
    f.power:SetHeight(db.powerHeight)
    local pwFont = math.max(7, math.min(12, db.powerHeight - 1))
    f.powerLeft:SetFont(STANDARD_TEXT_FONT, pwFont, "OUTLINE")
    f.powerRight:SetFont(STANDARD_TEXT_FONT, pwFont, "OUTLINE")
    f.powerLeft:SetShown(db.powerHeight >= 8)  -- too thin for text below that
    f.powerRight:SetShown(db.powerHeight >= 8)
    f.spikes.key = nil -- the frame's size may have changed: place the spikes again
    -- combo points (target frame): their place depends on the border size too
    if f.combo then LayoutCombo(f) end
    -- buff and debuff boxes: placed by UpdateAuras (their place depends on how
    -- many icons show), which runs on the redraw right after this
end

-- Shown / hidden. Locked: the game shows the frame only while its unit exists.
-- Unlocked or test mode: every enabled frame is shown, except the pet frame,
-- which shows only while you have a pet (or a mind-controlled unit).
local function ApplyVisibility(f)
    local s = ns.db.frames[f.unit]
    UnregisterUnitWatch(f)
    if not s.shown then
        f:Hide()
    elseif (ns.db.locked and not F.testMode) or f.unit == "pet" then
        RegisterUnitWatch(f)
    else
        f:Show()
    end
    f.dragHint:SetShown(not ns.db.locked)
end

-- Call after any setting changed. Colours and text change at once; sizes,
-- positions and visibility wait until combat ends.
function F:Refresh()
    if InCombatLockdown() then
        if not layoutPending then
            layoutPending = true
            ns.Print("in combat: the new size and position are applied when combat ends.")
        end
    else
        layoutPending = false
        for _, f in pairs(frames) do
            ApplyLayout(f)
            ApplyVisibility(f)
        end
        -- the game's aura containers carry the aura settings: new ones if they changed
        if ns.NativeAuras then ns.NativeAuras:BuildAll(frames) end
    end
    self:DrawAll()
end

function F:SetLocked(locked)
    if InCombatLockdown() then
        ns.Print("can't unlock the frames in combat.")
        return false
    end
    ns.db.locked = locked and true or false
    self:Refresh()
    return true
end

function F:ResetPositions()
    if InCombatLockdown() then
        ns.Print("can't move the frames in combat.")
        return
    end
    for _, unit in ipairs(F.UNITS) do ns.db.frames[unit].point = ns.DefaultsFor(unit) end
    self:Refresh()
end

---------------------------------------------------------------------------------------
-- Creating the frames
---------------------------------------------------------------------------------------

local function OnDragStart(f)
    if not ns.db.locked and not InCombatLockdown() then f:StartMoving() end
end

local function OnDragStop(f)
    f:StopMovingOrSizing()
    local x, y = CenterOffset(f)
    if x then
        ns.db.frames[f.unit].point = { "CENTER", "CENTER", x, y }
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end
    ns.Options:Reload() -- the X / Y offset in the settings follow the drag
end

local function OnEnter(f)
    if not UnitExists(f.unit) then return end
    GameTooltip_SetDefaultAnchor(GameTooltip, f)
    GameTooltip:SetUnit(f.unit)
    GameTooltip:Show()
end

local function NewBar(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture(BAR_TEXTURE)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.bg:SetColorTexture(0.1, 0.1, 0.1, 0.8)
    bar:SetClipsChildren(true) -- heal / cost overlays never show outside the bar
    return bar
end

-- An extra bar on top of `bar` (incoming heals, spell cost); anchored in ApplyLayout.
local function NewOverlay(bar, reverse)
    local o = CreateFrame("StatusBar", nil, bar)
    o:SetFrameLevel(bar:GetFrameLevel() + 1)
    o:SetStatusBarTexture(WHITE)
    if reverse then o:SetReverseFill(true) end
    o:Hide()
    return o
end

-- A text on the left and one on the right of a bar (on a layer above the overlays).
local function SideTexts(bar, size)
    local holder = CreateFrame("Frame", nil, bar)
    holder:SetAllPoints()
    holder:SetFrameLevel(bar:GetFrameLevel() + 3)
    bar = holder
    local left = bar:CreateFontString(nil, "OVERLAY")
    left:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    left:SetPoint("LEFT", 4, 0)
    left:SetJustifyH("LEFT")
    local right = bar:CreateFontString(nil, "OVERLAY")
    right:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    right:SetPoint("RIGHT", -4, 0)
    right:SetJustifyH("RIGHT")
    return left, right
end

local function CreateUnitFrame(unit)
    local f = CreateFrame("Button", "CleanFrame_" .. unit, UIParent, "SecureUnitButtonTemplate")
    f.unit = unit
    f:SetAttribute("unit", unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f:RegisterForClicks("AnyUp")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", ns.Safe("drag", OnDragStart))
    f:SetScript("OnDragStop", ns.Safe("drag", OnDragStop))
    f:SetScript("OnEnter", ns.Safe("tooltip", OnEnter))
    f:SetScript("OnLeave", GameTooltip_Hide)

    -- The border and background sit on a plain child frame (not the secure one).
    f.border = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.border:SetAllPoints()
    f.border:SetFrameLevel(f:GetFrameLevel())

    f.nameBar = CreateFrame("Frame", nil, f)
    f.nameBar.bg = f.nameBar:CreateTexture(nil, "BACKGROUND")
    f.nameBar.bg:SetAllPoints()
    f.nameBar.bg:SetColorTexture(0.12, 0.12, 0.12, 0.9)
    f.name = f.nameBar:CreateFontString(nil, "OVERLAY")
    f.name:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    f.name:SetPoint("LEFT", 3, 0)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.class = f.nameBar:CreateFontString(nil, "OVERLAY")
    f.class:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    f.class:SetPoint("RIGHT", -3, 0)
    f.class:SetJustifyH("RIGHT")
    f.name:SetPoint("RIGHT", f.class, "LEFT", -4, 0)
    if F.PVP_UNITS[unit] then
        f.pvpIcon = f.nameBar:CreateTexture(nil, "OVERLAY")
        f.pvpIcon:SetPoint("LEFT", f.nameBar, "LEFT", 1, 0)
        f.pvpIcon:SetSize(14, 14)
        f.pvpIcon:Hide()
    end
    if unit == "player" then
        f.stateIcon = f.nameBar:CreateTexture(nil, "OVERLAY")
        f.stateIcon:SetPoint("RIGHT", f.nameBar, "RIGHT", -2, 0)
        f.stateIcon:SetSize(14, 14)
        f.stateIcon:Hide()
    end

    f.health = NewBar(f)
    f.heal = NewOverlay(f.health, false)
    f.healthLeft, f.healthRight = SideTexts(f.health, 11)
    -- The left text has only a LEFT anchor, so it is exactly as wide as what it shows,
    -- and the raid target icon (anchored to its right end in ApplyLayout) follows it.
    f.raidIcon = f.healthLeft:GetParent():CreateTexture(nil, "OVERLAY")
    -- SetTexture returns false when the file doesn't exist on this client
    f.raidIcon.sheet = f.raidIcon:SetTexture(RAID_ICONS) ~= false
    f.raidIcon:SetDrawLayer("OVERLAY", 7) -- over the bar texts' layer
    f.raidIcon:Hide()
    -- The outline behind it (see ShowRaidIcon): a normal copy for the shape, and a second
    -- one drawn additively on top of it so a light colour (white) comes out bright.
    f.raidOutline = {}
    for i, blend in ipairs({ "BLEND", "ADD" }) do
        local copy = f.healthLeft:GetParent():CreateTexture(nil, "OVERLAY")
        copy.sheet = copy:SetTexture(RAID_ICONS) ~= false
        copy:SetDrawLayer("OVERLAY", 4 + i) -- under the icon (7)
        copy:SetBlendMode(blend)
        copy:Hide()
        f.raidOutline[i] = copy
    end

    f.power = NewBar(f)
    f.cost = NewOverlay(f.power, true)
    f.powerLeft, f.powerRight = SideTexts(f.power, 9)

    f.dragHint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.dragHint:SetPoint("BOTTOM", f, "TOP", 0, 2)
    f.dragHint:SetText(F.LABELS[unit] .. " (drag)")
    f.dragHint:Hide()

    -- one box for debuffs, one for buffs: plain frames, they move and hide with the unit frame
    f.auras = {}
    for _, kind in ipairs(F.AURA_KINDS) do
        local box = CreateFrame("Frame", nil, f)
        box.kind, box.icons, box.count = kind, {}, 0
        f.auras[kind] = box
    end

    -- spiky border on elites (see ShowSpikes): outside the frame, made when first needed
    f.spikes = CreateFrame("Frame", nil, f)
    f.spikes:SetAllPoints()
    f.spikes:SetFrameLevel(f:GetFrameLevel())
    f.spikes.tex = {}
    f.spikes:Hide()

    -- combo points (target only): circles drawn over everything else of the frame; the
    -- circles themselves are made the first time they show (ShowCombo)
    if unit == "target" then
        f.combo = CreateFrame("Frame", nil, f)
        f.combo:SetAllPoints()
        f.combo:SetFrameLevel(f:GetFrameLevel() + 10)
        f.combo.slots = {}
        f.combo:Hide()
    end

    frames[unit] = f
    return f
end

-- Hide the game's own frames. They are moved under a hidden parent, so the game
-- can still update them without them showing. Done once at login, out of combat.
local function HideBlizzard()
    local hidden = CreateFrame("Frame")
    hidden:Hide()
    for _, name in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame", "TargetFrameToT", "PetFrame" }) do
        local frame = _G[name]
        if frame then
            pcall(frame.SetParent, frame, hidden)
            pcall(frame.Hide, frame)
        end
    end
end

---------------------------------------------------------------------------------------
-- Events: instant updates for the units the game reports, and a light timer for
-- the target of target (no events of its own) and the focus.
---------------------------------------------------------------------------------------

local UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT",
                      "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL",
                      "UNIT_CLASSIFICATION_CHANGED", "UNIT_CONNECTION", "UNIT_FACTION", "UNIT_TARGET", "UNIT_PET", "UNIT_AURA",
                      "UNIT_HEAL_PREDICTION",
                      "UNIT_COMBO_POINTS" } -- (older clients only; registering it is pcall'd)
local CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
                      "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_SUCCEEDED" }

-- Same cast? (castGUIDs may be hidden from addons: then assume it is.)
local function SameCast(guid)
    if IsSecret(guid) or IsSecret(F.castGUID) or guid == nil or F.castGUID == nil then return true end
    return guid == F.castGUID
end

local function OnEvent(_, event, unit, castGUID, spellID)
    if event == "UNIT_SPELLCAST_START" then
        if unit == "player" then
            F.castCost, F.castGUID = CastCost(spellID), castGUID
            F:Draw(frames.player)
        end
    elseif event:sub(1, 15) == "UNIT_SPELLCAST_" then
        -- the cast ended; a failed try at another spell during the cast doesn't count
        if unit == "player" and F.castCost ~= nil and SameCast(castGUID) then
            F.castCost, F.castGUID = nil, nil
            F:Draw(frames.player)
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        F.inCombat = false
        if layoutPending then F:Refresh() end
        -- aura containers can only be made out of combat (e.g. after a /reload in a fight)
        if ns.NativeAuras then ns.NativeAuras:BuildAll(frames); F:DrawAll() end
        F:Draw(frames.player)
    elseif event == "PLAYER_UPDATE_RESTING" then
        F:Draw(frames.player)
    elseif event == "PLAYER_REGEN_DISABLED" then
        F.inCombat = true
        F:Draw(frames.player)
        -- Combat starts: end test mode now, while the frames can still be changed.
        if F.testMode then
            F.testMode = false
            F:Refresh()
            ns.Print("test mode ended: combat started.")
        end
    elseif event == "PLAYER_TARGET_CHANGED" then
        -- a new unit behind the same unit token: the game's aura frames read it again
        if ns.NativeAuras then ns.NativeAuras:Reread(frames.target); ns.NativeAuras:Reread(frames.targettarget) end
        F:Draw(frames.target); F:Draw(frames.targettarget)
    elseif event == "PLAYER_FOCUS_CHANGED" then
        if ns.NativeAuras then ns.NativeAuras:Reread(frames.focus) end
        F:Draw(frames.focus)
    elseif event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
        F:Draw(frames.target); F:Draw(frames.focus) -- numbers may now be readable (or not)
    elseif event == "PLAYER_LEVEL_UP" or event == "PLAYER_ENTERING_WORLD" then
        F:DrawAll() -- the level colours depend on your level
    elseif event == "RAID_TARGET_UPDATE" then
        F:DrawAll() -- a raid target icon was put on or taken off someone (any unit)
    elseif event == "UNIT_COMBO_POINTS" or event == "UPDATE_SHAPESHIFT_FORM" then
        F:UpdateCombo() -- a form change: druid combo points show only in cat form
    elseif unit == "player" and (event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT"
                                 or event == "UNIT_MAXPOWER") then
        F:Draw(frames.player)
        F:UpdateCombo() -- combo points are your own power on this client
    elseif event == "UNIT_PET" then
        if unit == "player" then -- pet summoned, dismissed or mind control
            if ns.NativeAuras then ns.NativeAuras:Reread(frames.pet) end
            F:Draw(frames.pet)
        end
    elseif event == "UNIT_TARGET" then
        if unit == "target" then
            if ns.NativeAuras then ns.NativeAuras:Reread(frames.targettarget) end
            F:Draw(frames.targettarget)
        end
    elseif unit and frames[unit] then
        F:Draw(frames[unit])
    end
end

function F:Create()
    F.inCombat = InCombatLockdown() and true or false
    for _, unit in ipairs(F.UNITS) do CreateUnitFrame(unit) end
    if ns.db.hideBlizzard then HideBlizzard() end

    local ev = CreateFrame("Frame")
    for _, e in ipairs(UNIT_EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    local cast = CreateFrame("Frame") -- your own casts only
    for _, e in ipairs(CAST_EVENTS) do pcall(cast.RegisterUnitEvent, cast, e, "player") end
    cast:SetScript("OnEvent", ns.Safe("cast events", OnEvent))
    for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "PLAYER_LEVEL_UP",
                         "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
                         "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_UPDATE_RESTING",
                         "PLAYER_FLAGS_CHANGED", "RAID_TARGET_UPDATE", "UPDATE_SHAPESHIFT_FORM" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", ns.Safe("unit events", OnEvent))

    local elapsed = 0
    local Tick = ns.Safe("timer", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.2 then return end
        elapsed = 0
        if F.testMode then F:DrawAll(); return end -- the sample health moves
        -- focus too: when it is the same unit as the target, the game reports
        -- changes only for "target"
        if frames.targettarget:IsShown() then F:Draw(frames.targettarget) end
        if frames.focus:IsShown() then F:Draw(frames.focus) end
        if frames.pet:IsShown() then F:Draw(frames.pet) end -- catches mind control starting or ending
        if frames.target:IsShown() then F:UpdateCombo() end -- in case a combo point change sent no event
    end)
    ev:SetScript("OnUpdate", Tick)

    self:Refresh()
end
