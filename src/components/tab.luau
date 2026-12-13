--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local Tab = {}
Tab.__index = Tab
Tab.__type = "Tab"

-- Utility
local utility = script.Parent.Parent.utility

-- Variables
local variables = require(utility.variables)
local assignOrder = require(utility.ordering)
local hapticEngine = require(utility.HapticEngine)
local search = require(script.Parent.search)
local tabSelector = require(script.Parent.tabSelector)

local lifecycle = require(script.Parent.element)
Tab._refreshVisibility = lifecycle.refreshVisibility

local selectTweenInfo = TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local hoverTweenInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

function Tab.new(window, properties)
    properties = if typeof(properties) == "table" then properties else {}

    local locked = properties.locked or properties.Locked
    local self = setmetatable({
        locked = not not locked,
        _manualLock = not not locked,
        _lockReason = if type(locked) == "string" then locked else nil,
        window = assert(window, "Missing argument #1 (Window expected)"),
        name = properties.name or properties.Name,
        icon = properties.icon or properties.Icon,
        neglectSelector = properties.neglectSelector or properties.NeglectSelector or false,
        customOrder = properties.customOrder or properties.CustomOrder or 0,
        -- when true, controls on this tab default to not persisting to config (the settings tab)
        forgetState = properties.forgetState or properties.ForgetState or false,

        elements = {},
        connections = {}, -- tracked so Remove can drop them without waiting for Unload
    }, Tab)

    -- a tab needs at least one of a name or an icon to show in the selector
    assert(self.name or self.icon, "A tab needs a name or an icon.")

    -- Allow for tabs to be hidden from the tab selector, for Rayfield Settings.
    if not self.neglectSelector then
        tabSelector.build(self, self.window.layout)
    end

    -- Tab Page
    self.tabPage = self.window:Create("ScrollingFrame", {
        Name = self.name,
        Size = UDim2.new(1, -20, 1, 0),
        Position = UDim2.new(0.5, 0, 0, 68),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BorderSizePixel = 0,
        BackgroundTransparency = 1,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarThickness = 0,
        ScrollingDirection = Enum.ScrollingDirection.Y,

        LayoutOrder = self.customOrder or 0,
        Visible = not self.locked and self.window.elementsLayout ~= nil,

        Parent = self.window.elements,
    })

    self.tabPageLayout = self.window:Create("UIListLayout", {
        Padding = UDim.new(0, 7),
        FillDirection = Enum.FillDirection.Vertical,
        VerticalAlignment = Enum.VerticalAlignment.Top,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,

        Parent = self.tabPage,
    })

    self.window:Create("UIPadding", {
        PaddingTop = UDim.new(0, 10),
        PaddingBottom = UDim.new(0, 33),

        Parent = self.tabPage,
    })

    if not self.neglectSelector then
        table.insert(
            self.connections,
            self.window:Connect(self.topbarItemInteract.MouseButton1Click, function()
                if self.locked then
                    if self._lockReason then
                        self.window:Toast({ title = self._lockReason })
                    end
                    return
                end
                hapticEngine.click()
                self:Select()
            end)
        )

        table.insert(
            self.connections,
            self.window:Connect(self.topbarItemInteract.MouseEnter, function()
                if not self.window:_interactive() then
                    return -- window still revealing/hiding: dont light up mid-animation
                end
                if self.window.selectedTab ~= self then
                    self:_applyVisual("hover", hoverTweenInfo)
                    self:_spinGradients() -- little gradient sweep, same as the intro flourish
                end
            end)
        )

        table.insert(
            self.connections,
            self.window:Connect(self.topbarItemInteract.MouseLeave, function()
                if self.window.selectedTab ~= self then
                    self:_applyVisual("unselected", hoverTweenInfo)
                end
            end)
        )
    end

    -- Auto-select is handled by Window:CreateTab after insertion

    return self
end

function Tab:_applyVisual(stateName, tweenInfo)
    if self.neglectSelector or not self.topbarItem then
        return
    end

    if self.locked and stateName ~= "hidden" then
        stateName = "locked"
    end
    local state = tabSelector.states[self.window.layout.mode][stateName]
    if not state then
        return
    end

    tabSelector.applyVisual(self, state, if self.window.settings.reducedMotion then nil else tweenInfo)
end

-- Flourish: spin the pill's fill + stroke gradients one full turn back to their resting 90deg.
-- Used staggered per tab on the first reveal, and again when hovering an unselected tab.
function Tab:_spinGradients()
    if self.neglectSelector or self.locked or self.window.settings.reducedMotion then
        return
    end

    local spinInfo = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    for _, gradient in { self.topbarItemGradient, self.topbarItemStrokeGradient } do
        gradient.Rotation = 90 - 360 -- one full turn shy of rest, so the tween lands clockwise on 90
        variables.tweenService:Create(gradient, spinInfo, { Rotation = 90 }):Play()
    end
end

local function selectReplacement(window)
    window.selectedTab = nil
    for _, tab in window.tabs do
        if not tab.neglectSelector and not tab.locked then
            tab:Select()
            return
        end
    end
    -- With no selectable pages the empty search page keeps UIPageLayout off Settings.
    window:_jumpTo(window.searchPage)
end

function Tab:_refreshLock()
    local locked = self._manualLock or self._enabled == false
    if self.locked == locked or not self.tabPage then
        return
    end
    self.locked = locked
    local window = self.window
    self.tabPage.Visible = not locked and window.elementsLayout ~= nil
    local recording = window._recordingKeybind
    if locked and recording and recording.tab == self then
        recording:_stopRecording()
    end
    if locked and window.selectedTab == self then
        selectReplacement(window)
    elseif not locked and not window.selectedTab and not self.neglectSelector then
        self:Select()
    end
    search.regroup(window)
    if window:_interactive() and not (window._searching and window.layout.mode == "top") then
        self:_applyVisual(if window.selectedTab == self then "selected" else "unselected", selectTweenInfo)
    end
end

function Tab:Lock(reason)
    self._manualLock = true
    self._lockReason = reason
    self:_refreshLock()
end

function Tab:Unlock()
    self._manualLock = false
    self._lockReason = nil
    self:_refreshLock()
end

function Tab:SetEnabled(enabled)
    self._enabled = enabled
    self:_refreshLock()
end

function Tab:IsLocked()
    return self.locked
end

function Tab:Select(noAnimation)
    if self.locked or not self.tabPage then
        return
    end
    if self.window._sia then
        self.window._sia:tab(table.find(self.window.tabs, self) or 0)
    end
    -- selecting a tab (e.g. via the settings action) leaves search: bring the strip back,
    -- but let the navigation below pick the page.
    if self.window._searching then
        search.close(self.window, { showTabs = true, jumpTo = false })
    end

    self.window.selectedTab = self
    self.window:_jumpTo(self.tabPage)

    -- noAnimation = initial selection, the pill is still hidden and the window reveal shows it.
    -- a dev calling Navigate/Select before the first Show() hits the same case even without
    -- passing it explicitly - a tween played now would resolve while main is invisible, so the
    -- icon it targets would just pop straight to its end state the moment the window appears
    local skipAnimation = noAnimation or not self.window:_interactive()

    if not self.neglectSelector and not skipAnimation then
        self:_applyVisual("selected", selectTweenInfo)
    end

    for _, tab in self.window.tabs do
        if tab ~= self.window.selectedTab then
            tab:Deselect(skipAnimation)
        end
    end

    if self ~= self.window.rfSettings and self.window.settingsAction and not skipAnimation then
        variables.tweenService
            :Create(
                self.window.settingsAction.iconLabel,
                TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                { ImageTransparency = 0.6 }
            )
            :Play()
    end
end

function Tab:Deselect(noAnimation)
    if not self.neglectSelector and not noAnimation then
        self:_applyVisual("unselected", selectTweenInfo)
    end
end

-- shared tail for every CreateX: track it, order it, and reveal it if the window is
-- already open. without this, elements added after Window:Show stay fully transparent.
function Tab:_register(element, properties, kind)
    table.insert(self.elements, element)
    if kind then
        self.window:_siaElement(element, kind)
    end
    assignOrder(element, #self.elements * 10)
    lifecycle.attach(element, properties)
    self.window:_restoreLate(element)

    if not self.window.hidden then
        element:_setShown(true, not self.window.settings.reducedMotion)
    end

    return element
end

-- Button
function Tab:CreateButton(properties)
    return self:_register(require(script.Parent.button).new(self, properties), properties, "button")
end

-- Switch/Toggle
function Tab:CreateToggle(properties)
    return self:_register(require(script.Parent.toggle).new(self, properties), properties, "toggle")
end

function Tab:CreateSwitch(properties)
    return self:CreateToggle(properties)
end

-- Section
function Tab:CreateSection(properties)
    local section = self:_register(require(script.Parent.section).new(self, properties), properties)
    if self.window._sia then
        self.window._sia:section(self.window:_siaTab(self), properties and (properties.name or properties.Name))
    end
    return section
end

-- Text (a title, a body, or both)
function Tab:CreateText(properties)
    return self:_register(require(script.Parent.text).new(self, properties), properties)
end

-- Divider
function Tab:CreateDivider(properties)
    return self:_register(require(script.Parent.divider).new(self, properties), properties)
end

-- Stat
-- Progress bar
function Tab:CreateProgress(properties)
    return self:_register(require(script.Parent.progress).new(self, properties), properties)
end

-- Console / code block
function Tab:CreateConsole(properties)
    return self:_register(require(script.Parent.console).new(self, properties), properties)
end

function Tab:CreateStat(properties)
    return self:_register(require(script.Parent.stat).new(self, properties), properties)
end

-- Slider
function Tab:CreateSlider(properties)
    return self:_register(require(script.Parent.slider).new(self, properties), properties, "slider")
end

-- Dropdown
function Tab:CreatePriority(properties)
    return self:_register(require(script.Parent.priority).new(self, properties), properties)
end

function Tab:CreateDropdown(properties)
    return self:_register(require(script.Parent.dropdown).new(self, properties), properties, "dropdown")
end

-- Input
function Tab:CreateInput(properties)
    return self:_register(require(script.Parent.input).new(self, properties), properties, "input")
end

-- Keybind
function Tab:CreateKeybind(properties)
    return self:_register(require(script.Parent.keybind).new(self, properties), properties, "keybind")
end

-- Color picker
function Tab:CreateColorPicker(properties)
    return self:_register(require(script.Parent.colorpicker).new(self, properties), properties, "colorpicker")
end

-- Group (layout container). A row that wraps by default; pass direction="column" for a
-- column. Nest a row of columns for a grid. Add elements via group:CreateX.
function Tab:CreateGroup(properties)
    return self:_register(require(script.Parent.group).new(self, properties), properties)
end

function Tab:CreateCustom(properties)
    return self:_register(require(script.Parent.custom).new(self, properties), properties)
end

function Tab:_moveElement(element, targetIndex)
    if self.window._searching then
        search.close(self.window)
    end
    local idx = table.find(self.elements, element)
    if not idx then
        return
    end
    table.remove(self.elements, idx)
    targetIndex = math.clamp(targetIndex, 1, #self.elements + 1)
    table.insert(self.elements, targetIndex, element)
    for i, el in self.elements do
        assignOrder(el, i * 10)
    end
    self:_refreshVisibility()
end

function Tab:Remove()
    local window = self.window

    -- search reparents elements into its results page; close it first so this tabs
    -- units go home before their page is destroyed under them
    if window._searching then
        search.close(window, { showTabs = true, jumpTo = window.selectedTab and window.selectedTab.tabPage })
    end

    local idx = table.find(window.tabs, self)
    if idx then
        table.remove(window.tabs, idx)
    end

    -- If this was the active tab, hand selection to the next visible tab
    if window.selectedTab == self then
        selectReplacement(window)
    end

    -- Tear every element down (flags + connections) so nothing points at, or fires on, what
    -- we're about to destroy. Groups nest, so walk their children too.
    lifecycle.teardown(window, self.elements)

    -- Tear down the UI; nil the refs so _applyVisual (which guards on self.topbarItem)
    -- no-ops instead of touching a destroyed instance.
    for _, connection in self.connections do
        window:Disconnect(connection)
    end
    self.connections = {}

    if self.topbarItem then
        window:DestroySubtree(self.topbarItem)
    end
    if self.tabPage then
        window:DestroySubtree(self.tabPage)
    end
    self.topbarItem = nil
    self.tabPage = nil
    self.elements = {}
end

return Tab
