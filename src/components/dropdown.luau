--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local OptionPanel = require(script.Parent.optionPanel)
local Dropdown = setmetatable({}, OptionPanel)
Dropdown.__index = Dropdown
Dropdown.__type = "Dropdown"

-- Utility
local utility = script.Parent.Parent.utility
local valueEvents = require(utility.valueEvents)

-- Variables
local variables = require(utility.variables)
local functions = require(utility.functions)
local locale = require(utility.locale)
local hapticEngine = require(utility.HapticEngine)
local lockable = require(utility.lockable)

local actionsHeight = 22
local hintTween = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local function dedupStrings(arr)
    local seen = {}
    local out = {}
    for _, v in arr do
        if typeof(v) == "string" and not seen[v] then
            seen[v] = true
            table.insert(out, v)
        end
    end
    return out
end

local function normalizeValue(value, multi)
    if value == nil then
        return {}
    end
    if typeof(value) == "string" then
        return { value }
    end
    if typeof(value) == "table" then
        local out = dedupStrings(value)
        if not multi and #out > 1 then
            return { out[1] }
        end
        return out
    end
    return {}
end

-- The visible selection is always the intent narrowed to options that currently exist.
local function intersectWithOptions(value, options)
    local out = {}
    for _, v in value do
        if table.find(options, v) then
            table.insert(out, v)
        end
    end
    return out
end

local function sameSelection(a, b)
    if #a ~= #b then
        return false
    end
    for _, v in a do
        if not table.find(b, v) then
            return false
        end
    end
    return true
end

function Dropdown.new(tab, properties)
    properties = if typeof(properties) == "table" then properties else {}

    local options = properties.options or properties.Options or {}
    local multiSelect = properties.multiSelect or properties.MultiSelect or properties.MultipleOptions or false

    local self = setmetatable({
        tab = assert(tab, "Missing argument #1 (Tab expected)"),
        window = tab.window,
        name = properties.name or properties.Name or "Dropdown",
        icon = properties.icon or properties.Icon,
        description = properties.description or properties.Description,
        forgetState = properties.forgetState or properties.ForgetState or tab.forgetState, -- dont save config for this element if true.

        flag = properties.flag
            or properties.Flag
            or (
                not (properties.forgetState or properties.ForgetState or tab.forgetState)
                    and functions.deriveFlagFromName(properties.name or properties.Name or "Dropdown")
                or nil
            ),

        callback = properties.callback or properties.Callback or function() end,

        options = dedupStrings(options),
        multiSelect = multiSelect,
        placeholderText = locale.resolve(properties.placeholder or properties.Placeholder or "None"),
        value = normalizeValue(
            properties.value or properties.Value or properties.currentOption or properties.CurrentOption,
            multiSelect
        ),

        _isOpen = false,
        _optionFrames = {},
    }, Dropdown)

    -- Remember the full intent so a selection survives options that only load later (via
    -- Refresh), while self.value stays narrowed to options that currently exist.
    self._desiredValue = self.value
    self.value = intersectWithOptions(self.value, self.options)

    -- Register as a saveable control if flagged
    self.window:_registerControl(self)

    self:_buildPanel()
    self:_ensureRows()
    self:_updateSelectedLabel()
    self:_updateCorners()
    return self
end

function Dropdown:_isSelected(data)
    return table.find(self.value, data.name) ~= nil
end

function Dropdown:_updateSelectedLabel()
    if self.multiSelect then
        local n = #self.value
        if n == 0 then
            self.selectedLabel.Text = self.placeholderText
        elseif n == 1 then
            self.selectedLabel.Text = self.value[1]
        else
            self.selectedLabel.Text = locale.resolve("Various")
        end
    else
        self.selectedLabel.Text = self.value[1] or self.placeholderText
    end
end

function Dropdown:_buildOption(optionName)
    local data = self:_newRow(optionName)
    table.insert(
        data.connections,
        self.window:ConnectFor(self, data.interact.MouseButton1Click, function()
            -- options stay visible through the close tween; a click mid-fade must not land
            if not self._isOpen then
                return
            end
            hapticEngine.click()
            local sel = self:_isSelected(data)

            if not self.multiSelect then
                if sel then
                    self:_close()
                    return
                end
                table.clear(self.value)
                table.insert(self.value, data.name)
            else
                if sel then
                    local idx = table.find(self.value, data.name)
                    if idx then
                        table.remove(self.value, idx)
                    end
                else
                    table.insert(self.value, data.name)
                end
            end

            -- the visible selection is now the player's intent; a later Refresh must build
            -- on this, not revert to whatever was restored before they touched it
            self._desiredValue = table.clone(self.value)

            for _, d in self._optionFrames do
                self:_renderRow(d, true)
            end

            self:_updateSelectedLabel()

            local position = table.find(self.options, data.name)
            self.window:_siaUsed(
                self,
                "pick",
                if position and #self.options > 1 then (position - 1) / (#self.options - 1) else 0
            )

            valueEvents.changed(self)
            self.window:_runGuarded(self, self.callback, self:_callbackValue())
            self.window:_persist(self)

            if not self.multiSelect then
                task.wait(0.1)
                self:_close()
            end
        end)
    )

    return data
end

-- what the dev's callback receives. multiSelect hands out a copy: the live table is our
-- selection state, and a dev who keeps or mutates it would corrupt the dropdown.
function Dropdown:_callbackValue()
    if self.multiSelect then
        return table.clone(self.value)
    end
    return self.value[1]
end

function Dropdown:_buildActions()
    if not self.multiSelect then
        return -- one choice at a time has nothing to select all of
    end

    self.actions = self.window:Create("Frame", {
        Name = "Actions",
        Size = UDim2.new(1, -12, 0, actionsHeight),
        BackgroundTransparency = 1,
        LayoutOrder = 2,

        Parent = self.panel,
    })

    self.window:Create("UIListLayout", {
        Padding = UDim.new(0, 12),
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,

        Parent = self.actions,
    })

    local function action(label: string, order: number, apply: () -> ())
        local button = self.window:Create("TextButton", {
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromOffset(0, actionsHeight),
            BackgroundTransparency = 1,
            Text = locale.t(label),
            TextSize = 13,
            TextTransparency = 0.45, -- hovered = 0.15
            LayoutOrder = order,

            Parent = self.actions,
        }, { TextColor3 = "ContentColor", FontFace = "Font" })

        self.window:ConnectFor(self, button.MouseEnter, function()
            variables.tweenService:Create(button, hintTween, { TextTransparency = 0.15 }):Play()
        end)
        self.window:ConnectFor(self, button.MouseLeave, function()
            variables.tweenService:Create(button, hintTween, { TextTransparency = 0.45 }):Play()
        end)
        self.window:ConnectFor(self, button.MouseButton1Click, function()
            apply()
            self:_afterBulkChange()
        end)

        return button
    end

    -- Both act on what the search is showing and leave the rest of the selection alone. Taking
    -- the visible list wholesale would drop every hidden pick, so a filter would quietly unselect
    -- what it was hiding, which is worse than not being able to select at all.
    action("Select all", 1, function()
        local shown = self:_visibleOptions()
        for _, name in shown do
            if not table.find(self.value, name) then
                table.insert(self.value, name)
            end
        end
    end)
    action("Clear", 2, function()
        local shown = self:_visibleOptions()
        for index = #self.value, 1, -1 do
            if table.find(shown, self.value[index]) then
                table.remove(self.value, index)
            end
        end
    end)
end

-- The tail every bulk action shares: repaint the rows, say what is selected, tell the dev, save.
function Dropdown:_afterBulkChange()
    -- the selection the player just made is the intent now, the same as a click on a row. Without
    -- this a later Refresh rebuilds from the old intent and undoes the whole bulk change.
    self._desiredValue = table.clone(self.value)

    for _, data in self._optionFrames do
        self:_renderRow(data, true)
    end
    self:_updateSelectedLabel()
    self:_updateCorners()
    valueEvents.changed(self)
    self.window:_runGuarded(self, self.callback, self:_callbackValue())
    self.window:_persist(self)
    hapticEngine.click()
end

-- re-derive the visible selection from the full intent: an option that loads now (or
-- comes back) re-selects, one that's genuinely gone drops out. self.value only ever holds
-- real options, so the saved config never carries a stale selection across sessions.
function Dropdown:_deriveSelection()
    local previous = self.value
    self.value = intersectWithOptions(self._desiredValue or self.value, self.options)
    return not sameSelection(self.value, previous)
end

-- Put every row's LayoutOrder back in step with its index. Removing from the middle leaves
-- gaps, and a later Add takes its order from the row count, so without this a new option can
-- land in a gap rather than at the end.
function Dropdown:_reindexOptions()
    for index, data in self._optionFrames do
        data.frame.LayoutOrder = index
    end
end

-- Point an existing row at a different option. Everything that reads the option reads
-- data.name, so this is the whole of it; the row keeps its instances and its connections.
function Dropdown:_rebindOption(data, name, index)
    data.name = name
    data.title.Text = name
    data.frame.LayoutOrder = index
end

function Dropdown:Refresh(newOptions)
    self.options = dedupStrings(newOptions or {})

    local selectionChanged = self:_deriveSelection()

    -- Rows are reused rather than torn down and rebuilt. Rebuilding a long list is the
    -- expensive part by a wide margin, and it is pure waste when the row that would be
    -- destroyed is identical to the one about to take its place.
    local existing = #self._optionFrames
    local wanted = #self.options

    for index = 1, math.min(existing, wanted) do
        self:_rebindOption(self._optionFrames[index], self.options[index], index)
    end

    if wanted < existing then
        self:_destroyOptionsFrom(wanted + 1)
    else
        self:_ensureRows()
    end

    -- every row, reused or new: its selection may have moved, and a reused one may have been
    -- left mid-hover. Closed paints exactly what a freshly built row starts at, so this is
    -- right either way round.
    for _, data in self._optionFrames do
        self:_renderRow(data, false)
    end

    self:_updateSelectedLabel()
    -- reconcile with any active search (also refreshes corners); empty query shows all
    self:_applyFilter(if self._searchOpen then self.searchInput.Text else self._filter)

    -- the visible selection changed (options arrived or dropped): tell the dev and save it
    if selectionChanged then
        valueEvents.changed(self)
        self.window:_runGuarded(self, self.callback, self:_callbackValue())
        self.window:_persist(self)
    end
end

function Dropdown:Add(option)
    if typeof(option) ~= "string" or option == "" then
        return
    end
    if table.find(self.options, option) then
        return
    end

    table.insert(self.options, option)
    self:_ensureRows()

    -- the new option may satisfy pending intent from an earlier Set or config load
    local selectionChanged = self:_deriveSelection()

    if self._isOpen then
        self:_renderRow(self._optionFrames[#self.options], true)
    end

    -- reconcile with any active search rather than showing an option the query excludes,
    -- and resize for the new row (also refreshes corners)
    self:_applyFilter(if self._searchOpen then self.searchInput.Text else self._filter)

    -- the visible selection changed (the pending option arrived): tell the dev and save it
    if selectionChanged then
        self:_updateSelectedLabel()
        valueEvents.changed(self)
        self.window:_runGuarded(self, self.callback, self:_callbackValue())
        self.window:_persist(self)
    end
end

function Dropdown:Remove(option)
    local idx = table.find(self.options, option)
    if not idx then
        return
    end

    table.remove(self.options, idx)

    for i, data in self._optionFrames do
        if data.name == option then
            self:_destroyOption(data)
            table.remove(self._optionFrames, i)
            self:_reindexOptions()
            break
        end
    end

    -- drop the removed option from the pending intent too, but leave intent for options
    -- that just aren't present right now so they can still restore later
    if self._desiredValue then
        local desiredIdx = table.find(self._desiredValue, option)
        if desiredIdx then
            table.remove(self._desiredValue, desiredIdx)
        end
    end

    local valueIdx = table.find(self.value, option)
    if valueIdx then
        table.remove(self.value, valueIdx)
        self:_updateSelectedLabel()
        -- removing a selected option changes the selection; surface and save that
        valueEvents.changed(self)
        self.window:_runGuarded(self, self.callback, self:_callbackValue())
        self.window:_persist(self)
    end

    -- one row shorter; resize and re-corner around whats left
    self:_applyFilter(if self._searchOpen then self.searchInput.Text else self._filter)
end

function Dropdown:Set(value, skipCallback)
    local newValue = normalizeValue(value, self.multiSelect)
    -- keep the full request so options that arrive later can restore it (see Refresh)
    self._desiredValue = newValue
    self.value = intersectWithOptions(newValue, self.options)

    for _, data in self._optionFrames do
        self:_renderRow(data, true)
    end
    self:_updateSelectedLabel()

    valueEvents.changed(self, skipCallback)
    if not skipCallback then
        self.window:_runGuarded(self, self.callback, self:_callbackValue())
        self.window:_persist(self) -- skipCallback means apply quietly, so dont autosave either
    end
end

function Dropdown:MoveTo(index)
    self.tab:_moveElement(self, index)
end

function Dropdown:MoveToTop()
    self.tab:_moveElement(self, 1)
end

function Dropdown:MoveToBottom()
    self.tab:_moveElement(self, #self.tab.elements)
end

function Dropdown:MoveUp()
    local idx = table.find(self.tab.elements, self)
    if idx then
        self.tab:_moveElement(self, idx - 1)
    end
end

function Dropdown:MoveDown()
    local idx = table.find(self.tab.elements, self)
    if idx then
        self.tab:_moveElement(self, idx + 1)
    end
end

lockable(Dropdown)

return Dropdown
