--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local OptionPanel = require(script.Parent.optionPanel)
local Priority = setmetatable({}, OptionPanel)
Priority.__index = Priority
Priority.__type = "Priority"

local utility = script.Parent.Parent.utility
local constants = require(utility.constants)
local variables = require(utility.variables)
local locale = require(utility.locale)
local valueEvents = require(utility.valueEvents)
local pointerDrag = require(utility.pointerDrag)
local field = require(script.Parent.field)

local function normalize(items)
    local out = {}
    for _, item in ipairs(items) do
        assert(type(item.Name) == "string" and item.Name ~= "", "Expected an item name")
        table.insert(out, table.freeze({ Name = item.Name, Value = item.Value, Id = item.Id }))
    end
    return out
end

function Priority.new(tab, properties)
    local p = properties or {}
    local name = p.name or p.Name or "Priority"
    local editable = p.allowAddRemove ~= false and p.AllowAddRemove ~= false
    local self = setmetatable({
        tab = tab,
        window = tab.window,
        name = name,
        icon = p.icon or p.Icon,
        description = p.description or p.Description or p.Info,
        flag = p.flag or p.Flag or name,
        forgetState = p.forgetState or p.ForgetState or tab.forgetState,
        callback = p.callback or p.Callback or function() end,
        allowAdd = editable and p.allowAdd ~= false and p.AllowAdd ~= false,
        allowRemove = editable and p.allowRemove ~= false and p.AllowRemove ~= false,
        placeholder = p.placeholder or p.Placeholder or "Add item",
        valuePlaceholder = p.valuePlaceholder or p.ValuePlaceholder or "Value",
        valueType = if p.showValue == false or p.ShowValue == false
            then "none"
            else p.valueType or p.ValueType or "text",
        valueOptions = table.clone(p.valueOptions or p.ValueOptions or {}),
        value = normalize(p.items or p.Items or {}),
        options = {},
        _optionFrames = {},
        _isOpen = false,
    }, Priority)
    self.window:_registerControl(self)
    self:_buildPanel()
    self:_syncRows()
    return self
end

function Priority:_editable()
    return self._isOpen and not self.locked and not self.tab.locked and not self._destroyed
end

function Priority:_field(parent, placeholder)
    local box, stroke, input = field(self.window, parent, "", placeholder, false)
    self.window.themeProperties[box].BackgroundTransparency = "FieldTransparency"
    box.BackgroundTransparency = self.window.theme.FieldTransparency
    box.ZIndex = 5
    stroke.Transparency = 0.85
    input.TextTransparency = 0.6
    input.ZIndex = 6
    return box, input
end

function Priority:_buildActions()
    if not self.allowAdd then
        return
    end
    local box, input = self:_field(self.panel, self.placeholder)
    self.actions = box
    box.LayoutOrder = 4
    box.Size = UDim2.new(1, -12, 0, 32)
    input.Position = UDim2.new(0, 14, 0.5, 0)
    input.AnchorPoint = Vector2.new(0, 0.5)
    input.Size = UDim2.new(1, -54, 1, 0)
    input.TextXAlignment = Enum.TextXAlignment.Left
    self.addInput = input
    self.addButton = self.window:Create("TextButton", {
        Text = "+",
        TextSize = 20,
        TextTransparency = 0.3,
        AutoButtonColor = false,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.fromOffset(38, 32),
        BackgroundTransparency = 1,
        ZIndex = 6,
        Parent = box,
    }, { TextColor3 = "ContentColor", FontFace = "Font" })
    local function add()
        local name = input.Text:match("^%s*(.-)%s*$")
        if not self:_editable() or name == "" then
            return
        end
        input.Text = ""
        self.searchInput.Text = ""
        self:Add(name, if self.valueType == "dropdown" then self.valueOptions[1] else nil)
        task.defer(function()
            if not self._destroyed and self.list.AbsoluteCanvasSize then
                self.list.CanvasPosition = Vector2.new(0, self.list.AbsoluteCanvasSize.Y)
            end
        end)
    end
    self.window:ConnectFor(self, self.addButton.MouseButton1Click, add)
    self.window:ConnectFor(self, input.FocusLost, function(enter)
        if enter then
            add()
        end
    end)
end

function Priority:_isSelected(data)
    return data == self._dragRow or (data.choice and self._picker and self.value[self._picker].Value == data.name)
end

function Priority:_connect(data, signal, callback)
    table.insert(data.connections, self.window:ConnectFor(self, signal, callback))
end

function Priority:_buildOption(name, index)
    local data = self:_newRow(name)
    data.index = index
    data.checkIcon.Visible = false
    local hasGrip = type(getfenv().getcustomasset) == "function"
    local inset = if hasGrip then 68 else 50
    if hasGrip then
        self.window:Create("ImageLabel", {
            Image = "rayfield:priority-grip",
            Size = UDim2.fromOffset(16, 16),
            Position = UDim2.new(0, 10, 0.5, -8),
            BackgroundTransparency = 1,
            ImageTransparency = 0.5,
            ZIndex = 5,
            Parent = data.frame,
        }, { ImageColor3 = "ContentColor" })
    end
    local right = if self.allowRemove then 38 else 8
    local reserved = if self.valueType == "none" then right else right + 112
    data.container.Position = UDim2.new(0, inset, 0.5, 0)
    data.container.Size = UDim2.new(1, -inset - reserved, 0, 16)
    data.title.Size = UDim2.fromScale(1, 1)
    data.title.TextWrapped = false
    data.title.TextTruncate = Enum.TextTruncate.AtEnd
    -- The rank doubles as the drag target, including in Studio.
    data.interact.Size = UDim2.new(0, inset, 1, 0)
    data.rank = self.window:Create("TextLabel", {
        Text = "#" .. index,
        TextSize = 14,
        TextTransparency = 0.5,
        Size = UDim2.new(0, 46, 1, 0),
        Position = UDim2.fromOffset(inset - 46, 0),
        BackgroundTransparency = 1,
        ZIndex = 5,
        Parent = data.frame,
    }, { TextColor3 = "ContentColor", FontFace = "Font" })
    self:_connect(data, data.interact.InputBegan, function(input)
        self:_startDrag(data, input)
    end)
    if self.allowRemove then
        data.remove = self.window:Create("ImageButton", {
            Size = UDim2.new(0, 38, 1, 0),
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.fromScale(1, 0),
            BackgroundTransparency = 1,
            Image = "",
            ZIndex = 10,
            Parent = data.frame,
        })
        self.window:Create("ImageLabel", {
            Size = UDim2.fromOffset(16, 16),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Image = constants.icons.close,
            ImageTransparency = 0.5,
            BackgroundTransparency = 1,
            ZIndex = 11,
            Parent = data.remove,
        }, { ImageColor3 = "ContentColor" })
        self:_connect(data, data.remove.MouseButton1Click, function()
            if self:_editable() then
                self:_removeAt(index)
            end
        end)
    end
    if self.valueType == "dropdown" then
        data.editor = self.window:Create("TextLabel", {
            Size = UDim2.fromOffset(92, 38),
            Position = UDim2.new(1, -right - 20, 0.5, 0),
            AnchorPoint = Vector2.new(1, 0.5),
            Text = "",
            TextSize = 15,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextTransparency = 0.5,
            BackgroundTransparency = 1,
            ZIndex = 5,
            Parent = data.frame,
        }, { TextColor3 = "ContentColor", FontFace = "Font" })
        data.arrow = self.window:Create("ImageLabel", {
            Image = constants.icons.chevron,
            ImageTransparency = 0.5,
            Rotation = 180,
            Size = UDim2.fromOffset(16, 16),
            Position = UDim2.new(1, 4, 0.5, 0),
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            ZIndex = 6,
            Parent = data.editor,
        }, { ImageColor3 = "ContentColor" })
        data.pick = self.window:Create("TextButton", {
            Text = "",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -inset - right, 1, 0),
            Position = UDim2.fromOffset(inset, 0),
            ZIndex = 10,
            Parent = data.frame,
        })
        self:_connect(data, data.pick.MouseButton1Click, function()
            if self:_editable() then
                self:_pick(index)
            end
        end)
    elseif self.valueType == "text" then
        local box, input = self:_field(data.frame, self.valuePlaceholder)
        box.Position = UDim2.new(1, -right, 0.5, 0)
        data.editor = input
        self:_connect(data, input.Focused, function()
            self.window:_reveal(input, { TextTransparency = 0 }, true)
        end)
        self:_connect(data, input.FocusLost, function()
            self.window:_reveal(input, { TextTransparency = 0.6 }, true)
            if self:_editable() and input.Text ~= (self.value[index].Value or "") then
                self:_setAt(index, input.Text)
            end
        end)
    end
    self:_bindRow(data, index)
    return data
end

function Priority:_bindRow(data, index)
    local item = self.value[index]
    data.name = item.Name
    data.title.Text = item.Name
    data.searchText = item.Name .. " " .. tostring(item.Value or "")
    if data.editor then
        data.editor.Text = tostring(item.Value or (if self.valueType == "dropdown" then self.valuePlaceholder else ""))
    end
    self:_renderRow(data, false)
end

-- Choice rows live at the end of the registry. LayoutOrder puts them immediately
-- below their owner without changing the indices of the ranked items.
function Priority:_dismissPicker()
    if not self._picker then
        return
    end
    self._optionFrames[self._picker].arrow.Rotation = 180
    self._picker = nil
    self:_destroyOptionsFrom(#self.value + 1)
    for index, row in self._optionFrames do
        row.frame.LayoutOrder = index
    end
end

function Priority:_pick(index)
    local previous = self._picker
    self:_dismissPicker()
    if previous ~= index and #self.valueOptions > 0 then
        self._picker = index
        self._optionFrames[index].arrow.Rotation = 0
        for n, row in self._optionFrames do
            if n > index then
                row.frame.LayoutOrder = n + #self.valueOptions
            end
        end
        for n, value in self.valueOptions do
            local choice = self:_newRow(value)
            choice.choice = true
            choice.frame.LayoutOrder = index + n
            choice.frame.Size = UDim2.new(1, -32, 0, 38)
            self:_connect(choice, choice.interact.MouseButton1Click, function()
                if self:_editable() then
                    self:_setAt(index, value)
                end
            end)
            table.insert(self._optionFrames, choice)
            self:_renderRow(choice, true)
        end
    end
    self:_updateCorners()
    self:_resizeToOptions()
    if self._picker then
        local y = self._optionFrames[index].frame.AbsolutePosition.Y - self.list.AbsolutePosition.Y
        self.list.CanvasPosition = Vector2.new(0, math.max(0, (self.list.CanvasPosition or Vector2.zero).Y + y))
    end
end

function Priority:_applyFilter(query)
    self:_dismissPicker()
    OptionPanel._applyFilter(self, query)
end

function Priority:_close()
    self:_endDrag(true)
    self:_dismissPicker()
    OptionPanel._close(self)
end

-- Reorder the existing layout slots while dragging. Commit once on release.
function Priority:_startDrag(row, input)
    local kind = input.UserInputType
    if
        self._dragRow
        or not self:_editable()
        or (kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1)
    then
        return
    end
    self:_dismissPicker()
    local rows = {}
    for _, data in self._optionFrames do
        if data.frame.Visible then
            table.insert(rows, data)
        end
    end
    local from = table.find(rows, row)
    if not from then
        return
    end
    self._dragRow = row
    self._target = row.index
    self.list.ScrollingEnabled = false
    self:_renderRow(row, true)
    local start = if kind == Enum.UserInputType.Touch
        then input.Position.Y
        else variables.userInputService:GetMouseLocation().Y
    local scroll = (self.list.CanvasPosition or Vector2.zero).Y
    local step = row.frame.AbsoluteSize.Y + self.listLayout.Padding.Offset
    pointerDrag(self, input, function(_, touch)
        local y = if touch then touch.Y else variables.userInputService:GetMouseLocation().Y
        local delta = y - start
        local top = row.frame.AbsolutePosition.Y - self.list.AbsolutePosition.Y
        if self.list.AbsoluteCanvasSize and math.abs(delta) > step / 2 then
            local pos = (self.list.CanvasPosition or Vector2.zero).Y
            local max = math.max(0, self.list.AbsoluteCanvasSize.Y - self.list.AbsoluteWindowSize.Y)
            if delta > 0 and top + step >= self.list.AbsoluteWindowSize.Y then
                pos += 4
            elseif delta < 0 and top <= 0 then
                pos -= 4
            end
            self.list.CanvasPosition = Vector2.new(0, math.clamp(pos, 0, max))
        end
        local offset = delta + (self.list.CanvasPosition or Vector2.zero).Y - scroll
        local to = math.clamp(from + math.round(offset / math.max(1, step)), 1, #rows)
        if self._target == rows[to].index then
            return
        end
        self._target = rows[to].index
        local ordered = table.clone(rows)
        table.insert(ordered, to, table.remove(ordered, from))
        for n, data in ordered do
            data.frame.LayoutOrder = rows[n].index
        end
    end, true)
end

function Priority:_endDrag(cancel)
    local row = self._dragRow
    if not row then
        return
    end
    self._dragConnection:Disconnect()
    self._dragConnection = nil
    self._dragRow = nil
    self.list.ScrollingEnabled = true
    for n, data in self._optionFrames do
        data.frame.LayoutOrder = n
    end
    self:_renderRow(row, false)
    if not cancel and self:_editable() and row.index ~= self._target then
        local items = self:Get()
        table.insert(items, self._target, table.remove(items, row.index))
        self:Set(items)
    end
end

function Priority:_syncRows()
    local n = #self.value
    self.selectedLabel.Text = tostring(n) .. " " .. locale.resolve(if n == 1 then "item" else "items")
    table.clear(self.options)
    for index, item in self.value do
        self.options[index] = item.Name
    end
    if #self._optionFrames > n then
        self:_destroyOptionsFrom(n + 1)
    end
    for index, data in self._optionFrames do
        self:_bindRow(data, index)
    end
    self:_ensureRows()
    self:_applyFilter(self._filter)
end

function Priority:Get()
    local items = {}
    for _, item in self.value do
        table.insert(items, table.clone(item))
    end
    return items
end

function Priority:Set(items, silent)
    if self._destroyed then
        return
    end
    local nextItems = normalize(items)
    self:_endDrag(true)
    self:_dismissPicker()
    self.value = nextItems
    self:_syncRows()
    valueEvents.changed(self, silent)
    if not silent then
        self.window:_runGuarded(self, self.callback, self:Get())
        self.window:_persist(self)
    end
end

function Priority:Add(name, value)
    local items = self:Get()
    table.insert(items, { Name = name, Value = value })
    self:Set(items)
end

function Priority:_removeAt(index)
    local items = self:Get()
    table.remove(items, index)
    self:Set(items)
end

function Priority:Remove(name)
    local index = table.find(self.options, name)
    if index then
        self:_removeAt(index)
    end
end

function Priority:_setAt(index, value)
    local items = self:Get()
    items[index].Value = value
    self:Set(items)
end

function Priority:SetValue(name, value)
    local index = table.find(self.options, name)
    if index then
        self:_setAt(index, value)
    end
end

function Priority:UpdateValueOptions(options)
    self:_dismissPicker()
    self.valueOptions = table.clone(options)
    self:_resizeToOptions()
end

function Priority:Visible(visible)
    self:SetVisible(visible)
end

require(utility.lockable)(Priority)
require(utility.moveable)(Priority)

return Priority
