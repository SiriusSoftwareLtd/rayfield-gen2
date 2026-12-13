--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local HUD = {}
HUD.__index = HUD
HUD.__type = "HUD"

local utility = script.Parent.Parent.utility
local constants = require(utility.constants)
local functions = require(utility.functions)
local events = require(utility.valueEvents)
local input = require(utility.variables).userInputService
local Toggle = require(script.Parent.toggle)

local width = 218
local layer = constants.zIndex.notification - 10

local function corner(window, parent, radius)
    window:Create("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end

local function flip(toggle)
    if not (toggle._destroyed or toggle.locked or toggle.tab.locked) then
        toggle:_performToggle()
    end
end

function HUD:_place(x, y)
    local screen = self.window.screenGui.AbsoluteSize
    self.main.Position = UDim2.fromOffset(
        math.clamp(x, 8, math.max(8, screen.X - width - 8)),
        math.clamp(y, 48, math.max(48, screen.Y - self.main.Size.Y.Offset - 10))
    )
end

function HUD:_wireDrag()
    local window = self.window
    local pointer, origin
    window:ConnectFor(self, self.handle.InputBegan, function(press)
        if
            pointer
            or (
                press.UserInputType ~= Enum.UserInputType.MouseButton1
                and press.UserInputType ~= Enum.UserInputType.Touch
            )
        then
            return
        end
        pointer = press
        local pos = self.main.Position
        origin = Vector2.new(pos.X.Offset - press.Position.X, pos.Y.Offset - press.Position.Y)
    end)
    window:ConnectFor(self, input.InputChanged, function(move)
        if not pointer then
            return
        end
        if pointer.UserInputType == Enum.UserInputType.Touch then
            if move ~= pointer then
                return
            end
        elseif move.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end
        self.moved = true
        self:_place(origin.X + move.Position.X, origin.Y + move.Position.Y)
    end)
    window:ConnectFor(self, input.InputEnded, function(release)
        if
            pointer == release
            or (
                pointer
                and pointer.UserInputType == Enum.UserInputType.MouseButton1
                and release.UserInputType == pointer.UserInputType
            )
        then
            pointer = nil
        end
    end)
    window:ConnectFor(self, input.WindowFocusReleased, function()
        pointer = nil
    end)
end

function HUD.new(window, properties)
    properties = properties or {}
    local self = setmetatable({
        window = window,
        flagPrefix = properties.flagPrefix or "HUD",
        bindings = {},
        settings = {},
        values = { show = true, pins = true, active = true, keys = true, brand = true, opacity = 92 },
    }, HUD)

    self.main = window:Create("Frame", {
        Name = "Rayfield HUD",
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        ZIndex = layer,
        Parent = window.screenGui,
    })
    corner(window, self.main, 15)
    window:Create(
        "UIGradient",
        { Rotation = 90, Parent = self.main },
        { Color = { "WindowColor", functions.toColorSequence } }
    )
    window:Create("UIStroke", { Transparency = 0.8, Parent = self.main }, { Color = "SurfaceStroke" })
    window:CreateGlow(self.main, "ShadowColor", 20, 0.6)

    self.handle = window:Create("TextButton", {
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -54, 0, 38),
        Position = UDim2.fromOffset(15, 0),
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = layer + 1,
        Parent = self.main,
    }, { TextColor3 = "ContentColor", FontFace = "TitleFont" })
    self.gear = window:Create("TextButton", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(38, 38),
        Position = UDim2.new(1, -38, 0, 0),
        Text = "",
        Visible = false,
        ZIndex = layer + 1,
        Parent = self.main,
    })
    window:Create("ImageLabel", {
        BackgroundTransparency = 1,
        Image = constants.icons.settings,
        Size = UDim2.fromOffset(18, 18),
        Position = UDim2.fromOffset(9, 10),
        ZIndex = layer + 2,
        Parent = self.gear,
    }, { ImageColor3 = "ContentColor" })
    self.divider = window:Create("Frame", {
        Size = UDim2.new(1, -30, 0, 1),
        BackgroundTransparency = 0.8,
        BorderSizePixel = 0,
        ZIndex = layer + 1,
        Parent = self.main,
    }, { BackgroundColor3 = "SurfaceStroke" })

    self:_wireDrag()
    window:ConnectFor(self, input.InputBegan, function(press, processed)
        if processed or window._recordingKeybind or (input.GetFocusedTextBox and input:GetFocusedTextBox()) then
            return
        end
        for _, binding in self.bindings do
            if binding.key and binding.key == press.KeyCode then
                flip(binding.toggle)
            end
        end
    end)
    window:ConnectFor(self, window.screenGui:GetPropertyChangedSignal("AbsoluteSize"), function()
        self:_refresh()
    end)
    for _, property in { "Size", "Visible" } do
        window:ConnectFor(self, window.main:GetPropertyChangedSignal(property), function()
            self:_visibility()
        end)
    end
    self:_refresh()
    return self
end

function HUD:_visibility()
    local w = self.window
    self.main.Visible = self.values.show and (w.screenGui.AbsoluteSize.X >= 990 or w.hidden or w.minimised)
end

function HUD:_refresh()
    local values = self.values
    self:_visibility()
    self.main.BackgroundTransparency = 1 - values.opacity / 100
    self.handle.Text = if values.brand then "Rayfield" else "· · ·"
    local y = 38
    for _, binding in self.bindings do
        local pinned = values.pins and binding.pinned
        binding.row.Visible = pinned or (values.active and binding.toggle.value)
        binding.switch.functionContainer.Visible = pinned
        binding.dot.Visible = not pinned
        binding.keyLabel.Visible = not pinned and values.keys and binding.key ~= nil
        binding.row.Text = (if pinned then "" else "     ") .. binding.toggle.title.Text
        if pinned then
            binding.row.Position = UDim2.fromOffset(15, y)
            y += 34
        end
    end
    self.divider.Visible = false
    local first = true
    for _, binding in self.bindings do
        if binding.row.Visible and binding.dot.Visible then
            if first and y > 38 then
                self.divider.Visible = true
                self.divider.Position = UDim2.fromOffset(15, y + 4)
                y += 9
            end
            first = false
            binding.row.Position = UDim2.fromOffset(15, y)
            y += 34
        end
    end
    self.main.Size = UDim2.fromOffset(width, y + 6)
    local pos = self.main.Position
    if self.moved then
        self:_place(pos.X.Offset, pos.Y.Offset)
    else
        self:_place(self.window.screenGui.AbsoluteSize.X - width - 18, 58)
    end
end

function HUD:Bind(toggle, options)
    assert(
        not self.destroyed and toggle.window == self.window and toggle.__type == "Toggle" and not toggle._destroyed,
        "Expected a live toggle from this window"
    )
    options = options or {}
    local w = self.window
    local binding = { toggle = toggle, pinned = options.pinned == true, key = options.key }
    table.insert(self.bindings, binding)
    local icon = type(getfenv().getcustomasset) == "function"
    local pin = w:Create("TextButton", {
        Name = "Pin",
        Text = "",
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(56, 41),
        Position = UDim2.new(1, -125, 0.5, -20),
        TextSize = 13,
        ZIndex = 11,
        Parent = toggle.main,
    }, { FontFace = "Font", TextColor3 = "ContentColor" })
    binding.pin = pin
    local glyph = if icon
        then w:Create("ImageLabel", {
            BackgroundTransparency = 1,
            Image = "rayfield:hud-pin",
            Position = UDim2.fromOffset(22, 12),
            Size = UDim2.fromOffset(17, 17),
            ZIndex = 12,
            Parent = pin,
        }, { ImageColor3 = "AccentColor" })
        else nil
    local function paintPin()
        if glyph then
            glyph.ImageTransparency = if binding.pinned then 0 else 0.6
        else
            pin.Text = if binding.pinned then "Pinned" else "Pin"
            pin.TextTransparency = if binding.pinned then 0 else 0.3
        end
    end
    paintPin()
    w:ConnectFor(binding, pin.MouseButton1Click, function()
        binding.pinned = not binding.pinned
        paintPin()
        self:_refresh()
    end)

    local row = w:Create("TextButton", {
        BackgroundTransparency = 1,
        TextSize = 14,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, -89, 0, 34),
        ZIndex = layer + 1,
        Parent = self.main,
    }, { FontFace = "Font", TextColor3 = "ContentColor" })
    binding.row = row
    binding.dot = w:Create("Frame", {
        Size = UDim2.fromOffset(6, 6),
        Position = UDim2.fromOffset(0, 14),
        ZIndex = layer + 2,
        Parent = row,
    }, { BackgroundColor3 = "AccentColor" })
    corner(w, binding.dot, 3)
    binding.keyLabel = w:Create("TextLabel", {
        Text = if binding.key then binding.key.Name else "",
        TextSize = 12,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.new(1, 8, 0, 7),
        Size = UDim2.fromOffset(50, 20),
        ZIndex = layer + 2,
        Parent = row,
    }, { FontFace = "Font", TextColor3 = "ContentColor", BackgroundColor3 = "StatBackground" })
    corner(w, binding.keyLabel, 6)

    -- Only the switch visuals are shared. The source owns callbacks, locks and config.
    local switch: { [string]: any } = { window = w, value = toggle.value }
    binding.switch = switch
    local track = Toggle._buildSwitch(switch, row)
    track.Position = UDim2.new(1, 9, 0.5, -10)
    track.ZIndex = layer + 2
    switch.overlay.ZIndex = layer + 3
    switch.indicator.ZIndex = layer + 4
    switch.overlay.BackgroundTransparency = 0
    switch.containerStroke.Transparency = 0.85
    w.themeProperties[track].BackgroundTransparency = "ToggleTrackTransparency"
    track.BackgroundTransparency = w.theme.ToggleTrackTransparency
    local function sync()
        switch.value = toggle.value
        w.themeProperties[switch.indicator] = {
            BackgroundColor3 = if toggle.value then "AccentColor" else "ToggleKnobOff",
        }
        w.themeProperties[switch.indicatorStroke] = if toggle.value then { Color = "AccentStroke" } else nil
        Toggle._animateIndicator(switch)
        self:_refresh()
    end
    local hit = w:Create("TextButton", {
        Text = "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 59, 1, 0),
        ZIndex = layer + 5,
        Parent = row,
    })
    binding.hit = hit
    w:ConnectFor(binding, hit.MouseButton1Click, function()
        if self.values.pins and binding.pinned then
            flip(toggle)
        end
    end)
    w:ConnectFor(binding, toggle.title:GetPropertyChangedSignal("Text"), function()
        self:_refresh()
    end)
    binding.observer = events.observe(toggle, sync)
    w:ConnectFor(binding, toggle.main.Destroying, function()
        self:_remove(binding)
        self:_refresh()
    end)
    sync()
end

function HUD:_remove(binding)
    local w = self.window
    w:DisconnectMany(binding, binding.connections)
    binding.observer:Disconnect()
    if not binding.toggle._destroyed then
        w:DestroySubtree(binding.pin)
    end
    w:DestroySubtree(binding.row)
    table.remove(self.bindings, table.find(self.bindings, binding))
end

function HUD:CreateSettings(tab)
    assert(
        not self.destroyed and tab.window == self.window and not self.settingsTab,
        "Expected one HUD settings tab from this window"
    )
    self.settingsTab = tab
    self.settings.section = tab:CreateSection({ name = "Display" })
    local function option(key, name)
        local properties = { name = name, flag = self.flagPrefix .. name, value = self.values[key] }
        local control
        if key == "opacity" then
            properties.range = { 35, 100 }
            properties.increment = 1
            properties.suffix = "%"
            control = tab:CreateSlider(properties)
        else
            control = tab:CreateToggle(properties)
        end
        self.settings[key] = control
        events.observe(control, function(value)
            self.values[key] = value
            self:_refresh()
        end)
    end
    option("show", "Show HUD")
    option("pins", "Pinned controls")
    option("active", "Active features")
    option("keys", "Keybinds")
    option("brand", "Rayfield branding")
    option("opacity", "Opacity")
    self.gear.Visible = true
    local w = self.window
    w:ConnectFor(self, self.gear.MouseButton1Click, function()
        if w.hidden then
            w:Show()
        elseif w.minimised then
            w:ToggleMinimise()
        end
        w:Navigate(tab)
    end)
    w:ConnectFor(self, tab.tabPage.Destroying, function()
        self.gear.Visible = false
    end)
end

function HUD:Destroy()
    if self.destroyed then
        return
    end
    self.destroyed = true
    self.window:DisconnectMany(self, self.connections)
    while #self.bindings > 0 do
        self:_remove(self.bindings[#self.bindings])
    end
    for _, control in self.settings do
        control:Destroy()
    end
    self.window:DestroySubtree(self.main)
end

return HUD
