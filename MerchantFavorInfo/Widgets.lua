-- Merchant Favor Info: building blocks for the window (boxes, buttons, the scrolling list).
-- They use the Auction House's own textures where the client has them, so the window
-- reads as part of the AH; every one has a plain fallback.

local _, ns = ...
local W = {}
ns.Widgets = W

-- CreateFrame with the first template that exists. Unknown templates make CreateFrame
-- throw, so each try is wrapped in pcall. Returns the frame and the template used.
function W.TryCreate(kind, name, parent, ...)
    for i = 1, select("#", ...) do
        local tpl = select(i, ...)
        local ok, f = pcall(CreateFrame, kind, name, parent, tpl)
        if ok and f then return f, tpl end
    end
end

-- Put an atlas on a texture if the game has it; false if not (caller draws a fallback).
function W.Atlas(tex, name)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) then
        tex:SetAtlas(name)
        return true
    end
    return false
end

-- A dark inset box like the AH's lists. bgAtlas is the AH's background art for it.
function W.Inset(parent, bgAtlas)
    local box, tpl = W.TryCreate("Frame", nil, parent, "InsetFrameTemplate", "BackdropTemplate")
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
    if not W.Atlas(bg, bgAtlas) then bg:Hide() end
    return box
end

-- A button drawn like the AH's category buttons. b.sel (a texture) marks it as selected.
function W.NavButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(20)
    local normal = b:CreateTexture(nil, "BACKGROUND")
    normal:SetAllPoints()
    if not W.Atlas(normal, "auctionhouse-nav-button") then normal:SetColorTexture(1, 1, 1, 0.05) end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    if W.Atlas(hl, "auctionhouse-nav-button-highlight") then hl:SetBlendMode("ADD")
    else hl:SetColorTexture(1, 1, 1, 0.12) end
    b.sel = b:CreateTexture(nil, "ARTWORK")
    b.sel:SetAllPoints()
    if W.Atlas(b.sel, "auctionhouse-nav-button-select") then b.sel:SetBlendMode("ADD")
    else b.sel:SetColorTexture(1, 0.82, 0, 0.18) end
    b.sel:Hide()
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetPoint("RIGHT", -4, 0)
    b.text:SetJustifyH("LEFT")
    return b
end

-- A column of NavButtons. Returns the box; box:Set(items, selected, onPick) fills it,
-- items = { { key = any, text = string }, ... }, onPick(key) runs on a click.
function W.NavList(parent)
    local box = W.Inset(parent, "auctionhouse-background-categories")
    local buttons = {}
    function box:Set(items, selected, onPick)
        for i, item in ipairs(items) do
            local b = buttons[i]
            if not b then
                b = W.NavButton(box)
                b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 21)
                b:SetPoint("RIGHT", box, "RIGHT", -4, 0)
                buttons[i] = b
            end
            b.text:SetText(item.text)
            b.sel:SetShown(item.key == selected)
            b:SetScript("OnClick", ns.Safe("list button", function() onPick(item.key) end))
            b:Show()
        end
        for i = #items + 1, #buttons do buttons[i]:Hide() end
    end
    return box
end

---------------------------------------------------------------------------------------
-- The scrolling list
---------------------------------------------------------------------------------------

-- One list row. All parts exist on every row; Fill() shows the ones an entry uses.
local function NewRow(content)
    local r = CreateFrame("Button", nil, content)
    r:RegisterForClicks("LeftButtonUp")
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    if not W.Atlas(r.hl, "auctionhouse-ui-row-highlight") then r.hl:SetColorTexture(1, 1, 1, 0.08) end
    r.hl:SetBlendMode("ADD")
    r.check = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
    r.check:SetSize(20, 20)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.right:SetJustifyH("RIGHT")
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.text:SetJustifyH("LEFT")
    r.subRight = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.subRight:SetJustifyH("RIGHT")
    r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.sub:SetJustifyH("LEFT")
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end

-- Shows an entry on a row, at height y in the list. Returns the row's height.
local function Fill(r, e, y, width)
    local x = 4 + (e.indent or 0)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -y)
    r:SetWidth(width)

    r.check:SetShown(e.checked ~= nil)
    if e.checked ~= nil then
        r.check:ClearAllPoints()
        r.check:SetPoint("LEFT", x - 2, 0)
        r.check:SetChecked(e.checked)
        r.check:SetScript("OnClick", ns.Safe("tick", function(self) e.onCheck(self:GetChecked() and true or false) end))
        x = x + 20
    end
    r.icon:SetShown(e.icon ~= nil)
    if e.icon then
        local size = e.sub and 28 or 16
        r.icon:ClearAllPoints()
        r.icon:SetPoint("LEFT", x, 0)
        r.icon:SetSize(size, size)
        r.icon:SetTexture(e.icon)
        x = x + size + 5
    end

    r.text:SetFontObject(e.header and GameFontNormal or GameFontHighlightSmall)
    r.text:SetText(e.text or "")
    r.right:SetText(e.right or "")
    r.sub:SetText(e.sub or "")
    r.subRight:SetText(e.subRight or "")
    for _, part in ipairs({ r.text, r.right, r.sub, r.subRight }) do part:ClearAllPoints() end

    local height
    if e.wrap then
        -- a paragraph: as tall as its text
        r.text:SetWordWrap(true)
        r.text:SetWidth(width - x - 6)
        r.text:SetPoint("TOPLEFT", x, -3)
        height = math.ceil(r.text:GetStringHeight() or 12) + 6
    else
        r.text:SetWordWrap(false)
        r.sub:SetWordWrap(false)
        r.text:SetWidth(0)
        height = e.header and 24 or (e.sub and 34 or 20)
        local dy = e.sub and 8 or 0 -- two lines: one above, one below the middle
        r.right:SetPoint("RIGHT", -6, dy)
        r.text:SetPoint("LEFT", x, dy)
        r.text:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
        r.subRight:SetPoint("RIGHT", -6, -dy)
        r.sub:SetPoint("LEFT", x, -dy)
        r.sub:SetPoint("RIGHT", r.subRight, "LEFT", -6, 0)
    end
    r:SetHeight(height)

    r.hl:SetAlpha((e.onClick or e.tooltip) and 1 or 0)
    r:SetScript("OnClick", e.onClick and ns.Safe("row click", function() e.onClick() end) or nil)
    r:SetScript("OnEnter", e.tooltip and ns.Safe("row tooltip", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        e.tooltip(GameTooltip)
        GameTooltip:Show()
    end) or nil)
    r:Show()
    return height
end

-- A scrolling list in an inset box. box:SetEntries(entries, toTop) shows a list of
-- entries, each a table with any of:
--   text, right             first line, left and right side
--   sub, subRight           second line (makes the row taller)
--   icon, indent            icon texture, extra space on the left
--   header = true           a heading; wrap = true: a paragraph of text
--   checked, onCheck(on)    a checkbox (checked must be true or false)
--   onClick(), tooltip(tip) click handler; fills the tooltip on hover
function W.List(parent)
    local box = W.Inset(parent, "auctionhouse-background-index")
    local scroll = W.TryCreate("ScrollFrame", nil, box, "ScrollFrameTemplate", "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -24, 4)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(10, 10)
    scroll:SetScrollChild(content)
    local rows = {}
    function box:SetEntries(entries, toTop)
        local width = math.max(100, (box:GetWidth() or 0) - 28)
        local y = 0
        for i, e in ipairs(entries) do
            rows[i] = rows[i] or NewRow(content)
            y = y + Fill(rows[i], e, y, width)
        end
        for i = #entries + 1, #rows do rows[i]:Hide() end
        content:SetSize(width, math.max(10, y))
        if toTop then scroll:SetVerticalScroll(0) end
    end
    return box
end

-- A normal red game button.
function W.Button(parent, text, width, onClick, tooltip)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetText(text)
    b:SetScript("OnClick", ns.Safe("button", function() onClick() end))
    if tooltip then
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self:GetText())
            GameTooltip:AddLine(tooltip, 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
    end
    return b
end
