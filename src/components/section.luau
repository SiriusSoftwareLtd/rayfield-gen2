--!nonstrict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local Section = {}
Section.__index = Section
Section.__type = "Section"

local variables = require(script.Parent.Parent.utility.variables)
local motion = TweenInfo.new(0.32, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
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
        -- The list positions a fixed slot. Only the image inside it rotates.
        local slot = self.window:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(16, 16),
            LayoutOrder = 2,
            Parent = self.main,
        })
        self.chevron = self.window:Create("ImageLabel", {
            Size = UDim2.fromOffset(16, 16),
            BackgroundTransparency = 1,
            Image = "rbxassetid://" .. tostring(constants.icons.chevron),
            ImageTransparency = 1,
            Rotation = if self.collapsed then 0 else 180,
            Parent = slot,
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

-- Temporarily give the header and its rows one clipped layout slot. Keeping the
-- header in the slot accounts for the last list gap, even at zero body height.
function Section:_beginFold()
    local host = self.tab
    local padding = (host.tabPageLayout or host.layout).Padding
    local rows = { self.main }
    local closed = self.main.Size.Y.Offset
    local height = closed
    local function include(frame)
        if frame.Visible then
            table.insert(rows, frame)
            height += padding.Offset + frame.AbsoluteSize.Y
        end
    end

    local first = assert(table.find(host.elements, self), "Section is no longer in its container")
    for index = first + 1, #host.elements do
        local child = host.elements[index]
        if child.__type == "Section" then
            break
        end
        include(child.main)
        if child.descriptor then
            include(child.descriptor.main)
        end
    end

    local clip = Instance.new("Frame")
    clip.Name = "SectionFold"
    clip.BackgroundTransparency = 1
    clip.ClipsDescendants = true
    clip.LayoutOrder = self.main.LayoutOrder
    clip.Size = UDim2.new(1, 0, 0, if self.collapsed then height else closed)
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.Padding = padding
    layout.Parent = clip
    clip.Parent = host.tabPage
    for _, row in rows do
        row.Parent = clip
    end
    self._fold = { clip = clip, rows = rows, closed = closed, height = height }
    host._folding = self
end

function Section:_finishFold()
    local fold = self._fold
    if not fold then
        return
    end
    self._fold = nil
    self.tab._folding = nil
    fold.connection:Disconnect()
    fold.tween:Cancel()
    fold.arrow:Cancel()
    self.chevron.Rotation = if self.collapsed then 0 else 180
    for _, row in fold.rows do
        if row.Parent == fold.clip then
            row.Parent = self.tab.tabPage
        end
    end
    fold.clip:Destroy()
    self.tab:_refreshVisibility()
end

function Section:_animateFold()
    local host = self.tab
    if not self._fold then
        -- Expansion needs real rows for measurement. Collapse keeps the current
        -- rows visible until the clip has covered them.
        if not self.collapsed then
            host:_refreshVisibility()
        end
        self:_beginFold()
    else
        self._fold.connection:Disconnect()
        self._fold.tween:Cancel()
        self._fold.arrow:Cancel()
    end
    local fold = self._fold
    local target = if self.collapsed then fold.closed else fold.height
    local tween = variables.tweenService:Create(fold.clip, motion, { Size = UDim2.new(1, 0, 0, target) })
    fold.tween = tween
    fold.arrow = variables.tweenService:Create(self.chevron, motion, { Rotation = if self.collapsed then 0 else 180 })
    fold.connection = tween.Completed:Connect(function()
        if self._fold == fold and fold.tween == tween then
            self:_finishFold()
        end
    end)
    fold.arrow:Play()
    tween:Play()
end

function Section:SetCollapsed(collapsed)
    if self._destroyed or not self.collapsible or typeof(collapsed) ~= "boolean" or self.collapsed == collapsed then
        return
    end

    local active = self.tab._folding
    if active and active ~= self then
        active:_finishFold()
    end
    self.collapsed = collapsed
    self.value = collapsed
    if
        self.window.settings.reducedMotion
        or self.window.hidden
        or self.window._loading
        or self.window._searching
        or not self.main.Visible
    then
        self:_finishFold()
        self.chevron.Rotation = if collapsed then 0 else 180
        self.tab:_refreshVisibility()
    else
        self:_animateFold()
    end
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
