--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local Section = {}
Section.__index = Section
Section.__type = "Section"

local constants = require(script.Parent.Parent.utility.constants)
local flagNames = require(script.Parent.Parent.utility.flagNames)
local moveable = require(script.Parent.Parent.utility.moveable)
local locale = require(script.Parent.Parent.utility.locale)

function Section.new(tab, properties)
    properties = if typeof(properties) == "table" then properties else {}

    local collapsed = (properties.collapsed or properties.Collapsed) == true
    local self = setmetatable({
        tab = assert(tab, "Missing argument #1 (Tab expected)"),
        window = tab.window,
        collapsed = collapsed,
        collapsible = collapsed or (properties.collapsible or properties.Collapsible) == true,
        name = properties.name or properties.Name or "Section",
        icon = properties.icon or properties.Icon,
    }, Section)

    -- first element in a tab shouldn't get extra space above it, only sections that
    -- follow something. this section isn't registered yet so an empty list means first.
    local topSpace = if #self.tab.elements == 0 then 0 else 13

    self.main = self.window:Create(if self.collapsible then "TextButton" else "Frame", {
        Size = UDim2.new(1, -40, 0, 20 + topSpace),
        BorderSizePixel = 0,
        Name = self.name,
        BackgroundTransparency = 1,
        Parent = self.tab.tabPage,
    })

    if self.collapsible then
        self.main.Text = ""
        self.main.AutoButtonColor = false
        self._defaultCollapsed = self.collapsed
        self.value = self.collapsed
        self.forgetState = properties.forgetState or properties.ForgetState or tab.forgetState
        self.flag = properties.flag or properties.Flag or ("section_" .. flagNames.deriveFlagFromName(self.name))
        self.window:_registerControl(self)
        self.chevron = self.window:Create("ImageLabel", {
            Size = UDim2.fromOffset(16, 16),
            BackgroundTransparency = 1,
            Image = "rbxassetid://" .. tostring(constants.icons.chevron),
            ImageTransparency = 1,
            Rotation = if self.collapsed then 90 else 180,
            LayoutOrder = 2,
            Parent = self.main,
        }, { ImageColor3 = "ContentColor" })
        self.window:ConnectFor(self, self.main.MouseButton1Click, function()
            self:Toggle()
        end)
    end

    if topSpace > 0 then
        self.window:Create("UIPadding", {
            PaddingTop = UDim.new(0, topSpace),
            Parent = self.main,
        })
    end

    self.window:Create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Top,
        Parent = self.main,
    })

    if self.icon then
        self.iconLabel = self.window:Create("ImageLabel", {
            Image = self.icon,
            Size = UDim2.fromOffset(16, 16),
            BorderSizePixel = 0,
            BackgroundTransparency = 1,

            -- Animation
            ImageTransparency = 1, -- In = 0.65

            Parent = self.main,
        }, { ImageColor3 = "ContentColor" })
    end

    self.title = self.window:Create("TextLabel", {
        -- Configurables
        Text = locale.t(self.name),

        Size = UDim2.fromOffset(0, 16),
        BorderSizePixel = 0,
        BackgroundTransparency = 1,
        TextSize = 15,
        AutomaticSize = Enum.AutomaticSize.X,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        LayoutOrder = 1,

        -- Animation
        TextTransparency = 1, -- In = 0.6

        Parent = self.main,
    }, { TextColor3 = "ContentColor", FontFace = "Font" })

    return self
end

function Section:SetCollapsed(collapsed)
    if self._destroyed or not self.collapsible or typeof(collapsed) ~= "boolean" or self.collapsed == collapsed then
        return
    end

    self.collapsed = collapsed
    self.value = collapsed
    self.chevron.Rotation = if collapsed then 90 else 180
    self.tab:_refreshVisibility()
    self.window:_persist(self)
end

Section.Set = Section.SetCollapsed

function Section:IsCollapsed()
    return self.collapsed
end

function Section:Collapse()
    self:SetCollapsed(true)
end

function Section:Expand()
    self:SetCollapsed(false)
end

function Section:Toggle()
    self:SetCollapsed(not self.collapsed)
end

function Section:_setShown(shown, animate)
    local w = self.window
    w:_reveal(self.title, { TextTransparency = if shown then 0.6 else 1 }, animate)
    if self.chevron then
        w:_reveal(self.chevron, { ImageTransparency = if shown then 0.6 else 1 }, animate)
    end
    if self.iconLabel then
        w:_reveal(self.iconLabel, { ImageTransparency = if shown then 0.65 else 1 }, animate)
    end
end

moveable(Section)

return Section
