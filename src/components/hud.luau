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

local hoverInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local growInfo = TweenInfo.new(0.6, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
local fadeInfo = TweenInfo.new(0.3, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
local width = 246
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
    self.main.Size = UDim2.fromOffset(width, 0)
    self.main.BackgroundTransparency = 1
    self.stroke, self.shadow = require(script.Parent.floatingSurface)(window, self.main)
    window:_reveal(self.stroke, { Transparency = 0.95 }, true, fadeInfo)
    window:_reveal(self.shadow, { Transparency = 0.6 }, true, fadeInfo)

    self.handle = window:Create("TextButton", {
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -62, 0, 42),
        Position = UDim2.fromOffset(20, 0),
        TextTransparency = 1,
        TextSize = 16,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = layer + 1,
        Parent = self.main,
    }, { TextColor3 = "ContentColor", FontFace = "Font" })
    self.gear = window:Create("TextButton", {
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(38, 38),
        Position = UDim2.new(1, -47, 0, 2),
        Text = "",
        Visible = false,
        ZIndex = layer + 1,
        Parent = self.main,
    })
    self.gearIcon = window:Create("ImageLabel", {
        BackgroundTransparency = 1,
        ImageTransparency = 1,
        Image = constants.icons.settings,
        Size = UDim2.fromOffset(18, 18),
        Position = UDim2.fromOffset(10, 10),
        ZIndex = layer + 2,
        Parent = self.gear,
    }, { ImageColor3 = "ContentColor" })
    self.divider = window:Create("Frame", {
        Size = UDim2.new(1, -40, 0, 1),
        BackgroundTransparency = 0.8,
        BorderSizePixel = 0,
        ZIndex = layer + 1,
        Parent = self.main,
    }, { BackgroundColor3 = "SurfaceStroke" })

    window:_reveal(self.handle, { TextTransparency = 0 }, true, fadeInfo)
    window:ConnectFor(self, self.gear.MouseEnter, function()
        window:_reveal(self.gearIcon, { ImageTransparency = 0.2 }, true, hoverInfo)
    end)
    window:ConnectFor(self, self.gear.MouseLeave, function()
        window:_reveal(self.gearIcon, { ImageTransparency = 0.6 }, true, hoverInfo)
    end)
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

-- Keep the outgoing row alive until the fade finishes. Reversing the change
-- mid-fade invalidates the old completion without rebuilding either switch.
function HUD:_placeRow(binding, y)
    local w, row = self.window, binding.row
    local entering = not binding.shown or binding.wasPinned ~= binding.showPin
    if not y and not binding.shown then
        return
    end
    if y and not entering and binding.y == y and binding.hasKey == binding.showKey then
        return
    end
    binding.y = y
    binding.shown = y ~= nil
    binding.wasPinned = binding.showPin
    binding.hasKey = binding.showKey
    binding.hit.Interactable = binding.shown and binding.showPin

    if not y then
        w:_reveal(row, { TextTransparency = 1 }, true, hoverInfo)
        w:_reveal(binding.dot, { BackgroundTransparency = 1 }, true, hoverInfo)
        w:_reveal(binding.keyBox, { BackgroundTransparency = 1 }, true, hoverInfo)
        w:_reveal(binding.keyLabel, { TextTransparency = 1 }, true, hoverInfo)
        w:_reveal(binding.keyStroke, { Transparency = 1 }, true, hoverInfo)
        Toggle._showSwitch(binding.switch, false, true)
        if w.settings.reducedMotion then
            row.Visible = false
        else
            task.delay(hoverInfo.Time, function()
                if not binding.shown and not self.destroyed and row.Parent then
                    row.Visible = false
                end
            end)
        end
        return
    end

    local inset = if binding.showPin then 0 else 16
    local reserve = if binding.showPin then 59 elseif binding.showKey then binding.keyWidth + 9 else 0
    row.Size = UDim2.new(1, -40 - reserve - inset, 0, 39)
    binding.keyBox.Position = UDim2.new(1, reserve, 0.5, 0)
    row.Visible = true
    binding.dot.Visible = not binding.showPin
    binding.keyBox.Visible = binding.showKey
    binding.keyLabel.Visible = binding.showKey
    binding.switch.functionContainer.Visible = binding.showPin
    if entering then
        if row.TextTransparency == 1 then
            row.Position = UDim2.fromOffset(20 + inset, y + 6)
        end
        if binding.showPin then
            Toggle._showSwitch(binding.switch, false, false)
            Toggle._showSwitch(binding.switch, true, true)
        end
    end
    w:_reveal(binding.dot, { BackgroundTransparency = 0 }, true, fadeInfo)
    w:_reveal(binding.keyBox, { BackgroundTransparency = w.theme.FieldTransparency }, true, fadeInfo)
    w:_reveal(binding.keyStroke, { Transparency = 0.85 }, true, fadeInfo)
    w:_reveal(binding.keyLabel, { TextTransparency = 0.6 }, true, fadeInfo)
    w:_reveal(row, { Position = UDim2.fromOffset(20 + inset, y), TextTransparency = 0 }, true, fadeInfo)
end

function HUD:_refresh()
    local values = self.values
    self:_visibility()
    self.window:_reveal(self.main, { BackgroundTransparency = 1 - values.opacity / 100 }, true, fadeInfo)
    self.handle.Text = if values.brand then "Rayfield" else ""
    local y = 42
    for _, binding in self.bindings do
        binding.showPin = values.pins and binding.pinned
        binding.showKey = not binding.showPin and values.keys and binding.key ~= nil
        binding.row.Text = binding.toggle.title.Text
        if binding.showPin then
            self:_placeRow(binding, y)
            y += 39
        elseif not values.active or not binding.toggle.value then
            self:_placeRow(binding, nil)
        end
    end
    self.divider.Visible = false
    local first = true
    for _, binding in self.bindings do
        if not binding.showPin and values.active and binding.toggle.value then
            if first and y > 42 then
                self.divider.Visible = true
                self.divider.Position = UDim2.fromOffset(20, y + 4)
                y += 9
            end
            first = false
            self:_placeRow(binding, y)
            y += 39
        end
    end
    self.window:_reveal(self.main, { Size = UDim2.fromOffset(width, y + 10) }, true, growInfo)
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
    for _, existing in self.bindings do
        assert(existing.toggle ~= toggle, "Toggle already bound to HUD")
    end
    options = options or {}
    local w = self.window
    local binding: { [string]: any } = {
        toggle = toggle,
        pinned = options.pinned == true,
        key = options.key,
    }
    table.insert(self.bindings, binding)
    local function changePin()
        if toggle.locked or toggle.tab.locked or not w:_interactive() then
            return
        end
        binding.pinned = not binding.pinned
        if binding.paint then
            binding.paint(binding.hovered == true)
        end
        self:_refresh()
    end

    w:ConnectFor(binding, toggle.interact.MouseButton2Click, changePin)
    if input.TouchEnabled then
        w:ConnectFor(binding, toggle.interact.InputBegan, function(press)
            if
                press.UserInputType == Enum.UserInputType.Touch
                or press.UserInputType == Enum.UserInputType.MouseButton1
            then
                toggle._pinHeld = nil
            end
        end)
        w:ConnectFor(binding, toggle.interact.TouchLongPress, function(_, state)
            if state == Enum.UserInputState.Begin then
                toggle._pinHeld = true
                changePin()
            end
        end)
    end

    -- A hidden or unresolved image must never take clicks away from the switch.
    if not toggle.compact and type(getfenv().getcustomasset) == "function" then
        local pin = w:Create("ImageButton", {
            Name = "Pin",
            Image = "rayfield:hud-pin",
            ImageTransparency = 1,
            AutoButtonColor = false,
            Interactable = false,
            Active = false,
            Selectable = false,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(16, 16),
            Position = UDim2.new(1, -87, 0.5, 0),
            ZIndex = 11,
            Parent = toggle.main,
        }, { ImageColor3 = "ContentColor" })
        binding.pin = pin
        local function paint(hovered, animate)
            binding.hovered = hovered
            local visible = hovered
                and w:_interactive()
                and not toggle.locked
                and not toggle.tab.locked
                and pin.Image ~= ""
                and toggle.main.Visible
            pin.Interactable = visible
            pin.Active = visible
            local color = if binding.pinned then "AccentColor" else "ContentColor"
            w.themeProperties[pin].ImageColor3 = color
            w:_reveal(pin, {
                ImageColor3 = w.theme[color],
                ImageTransparency = if visible then (if binding.pinned then 0 else 0.45) else 1,
            }, animate ~= false, hoverInfo)
        end
        binding.paint = paint
        toggle._pinHover = paint
        w:ConnectFor(binding, pin.MouseButton1Click, changePin)
        w:ConnectFor(binding, pin.MouseButton2Click, changePin)
        w:ConnectFor(binding, pin:GetPropertyChangedSignal("Image"), function()
            if binding.hovered then
                paint(true)
            end
        end)
        w:ConnectFor(binding, toggle.main:GetPropertyChangedSignal("Visible"), function()
            paint(false, false)
        end)
    end

    local row = w:Create("TextLabel", {
        TextTransparency = 1,
        Visible = false,
        BackgroundTransparency = 1,
        TextSize = 16,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, -99, 0, 39),
        ZIndex = layer + 1,
        Parent = self.main,
    }, { FontFace = "Font", TextColor3 = "ContentColor" })
    binding.row = row
    binding.dot = w:Create("Frame", {
        Size = UDim2.fromOffset(6, 6),
        Position = UDim2.fromOffset(-16, 17),
        BackgroundTransparency = 1,
        ZIndex = layer + 2,
        Parent = row,
    }, { BackgroundColor3 = "AccentColor" })
    corner(w, binding.dot, 3)
    local key = if binding.key then binding.key.Name else ""
    local box, stroke, glow, label = require(script.Parent.keyPill)(w, row, key)
    binding.keyBox, binding.keyLabel, binding.keyStroke = box, label, stroke
    local keyWidth = math.clamp(functions.textWidth(w.theme.Font, 15, key) + 28, 40, 100)
    box.Size = UDim2.fromOffset(keyWidth, 30)
    binding.keyWidth = keyWidth
    box.ZIndex = layer + 2
    box.Interactable = false
    label.ZIndex = layer + 3
    label.TextTruncate = Enum.TextTruncate.AtEnd
    w.themeProperties[box].BackgroundTransparency = "FieldTransparency"
    w:_reveal(glow, { Transparency = 0.9 }, true, fadeInfo)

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
    track.BackgroundTransparency = 1
    local function sync()
        switch.value = toggle.value
        w.themeProperties[switch.indicator] = {
            BackgroundColor3 = if toggle.value then "AccentColor" else "ToggleKnobOff",
        }
        w.themeProperties[switch.indicatorStroke] = if toggle.value then { Color = "AccentStroke" } else nil
        if w.settings.reducedMotion then
            switch.indicator.Position = UDim2.new(1, if switch.value then -28 else -47, 0.5, 0)
            Toggle._showSwitch(switch, true, false)
        else
            Toggle._animateIndicator(switch)
        end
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
    binding.toggle._pinHover = nil
    binding.toggle._pinHeld = nil
    if binding.pin and not binding.toggle._destroyed then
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
    self.window:_reveal(self.gearIcon, { ImageTransparency = 0.6 }, true, fadeInfo)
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
