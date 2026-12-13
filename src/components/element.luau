--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local utility = script.Parent.Parent.utility
local events = require(utility.valueEvents)
local image = require(utility.image)
local assignOrder = require(utility.ordering)
local search = require(script.Parent.search)
local Descriptor = require(script.Parent.descriptor)

local element = {}

local function settle(host)
    if host._folding then
        host._folding:_finishFold()
    end
end

local function refresh(control, folded)
    control._folded = folded
    local visible = not folded and control._visible ~= false and control._conditionVisible ~= false
    control._effectiveVisible = visible
    control.main.Visible = visible and control._customShown ~= false
    if control.descriptor then
        control.descriptor.main.Visible = visible
    end
end

-- Membership follows the current order, including after moves and section removal.
function element.refreshVisibility(host)
    settle(host)
    local folded = false
    for _, child in host.elements do
        if child.__type == "Section" then
            refresh(child, false)
            folded = child.collapsed == true
        else
            refresh(child, folded)
        end
    end
    host._foldedTail = folded
    search.refresh(host.window)
end

local function setVisible(self, visible)
    settle(self.tab)
    self._visible = visible
    refresh(self, self._folded)
    search.refresh(self.window)
end

local function setEnabled(self, enabled)
    self._enabled = enabled
    self.window:_setElementLocked(
        self,
        self._manualLock or enabled == false or self._conditionEnabled == false,
        self._lockReason
    )
end

local function bind(control, condition, field)
    if condition == nil then
        return
    end
    local source = condition.source or condition
    local function update()
        local result = source.value
        if source.__type == "Dropdown" then
            result = if source.multiSelect then table.clone(result) else result[1]
        end
        if condition.test then
            local ok, value = pcall(condition.test, result)
            result = ok and value
        end
        control[field] = not not result
        if field == "_conditionEnabled" then
            setEnabled(control, control._enabled)
        else
            setVisible(control, control._visible)
        end
    end
    control._dependencies = control._dependencies or {}
    table.insert(control._dependencies, events.observe(source, update))
    update()
end

local function remeasure(self)
    if self.tab.compact and self._minWidth then
        self.tab:_wrapChild(self)
    end
end

local function setName(self, name)
    if self.SetTitle then
        self:SetTitle(name)
    else
        self.name = name
        if self.title then
            self.window:_bindLocale(self.title, "Text", name)
        end
    end
    remeasure(self)
    search.refresh(self.window)
end

local function setIcon(self, icon)
    self.icon = icon
    if not self.title then
        return
    end
    if not self.iconLabel and icon then
        self.iconLabel = self.window:Create("ImageLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(16, 16),
            LayoutOrder = self.title.LayoutOrder - 1,
            ImageTransparency = if self.window.hidden then 1 elseif self.__type == "Section" then 0.65 else 0,
            Parent = self.title.Parent,
        }, { ImageColor3 = "ContentColor" })
    end
    if self.iconLabel then
        self.iconLabel.Visible = icon ~= nil
        image.assign(self.iconLabel, "Image", icon or "")
    end
    if self.__type == "Text" then
        self.title.Size = UDim2.new(1, if icon then -22 else 0, 0, 0)
        self:_applyPresence()
    end
    remeasure(self)
end

local function setDescription(self, text)
    settle(self.tab)
    self.description = text
    local w = self.window
    search.refresh(w)
    if self.tab.compact or self.minimal then
        return
    end
    if not text or text == "" then
        if self.descriptor then
            w:DestroySubtree(self.descriptor.main)
            self.descriptor = nil
            self._descriptionBefore = nil
        end
        return
    end
    if not self.descriptor then
        self.descriptor = Descriptor.new(self.tab, { description = text })
        self.descriptor.main.Parent = self.main.Parent
        self.descriptor.main.LayoutOrder = self.main.LayoutOrder + 1
        self.descriptor.main.Visible = self.main.Visible
        self.descriptor.titleLabel.TextTransparency = if w.hidden then 1 else 0.7
    end
    local label = self.descriptor.titleLabel
    self.descriptor.description = text
    w:_bindLocale(label, "Text", text)
    if self.locked then
        self._descriptionBefore = label.Text
        w:_setElementLocked(self, true, self._lockReason or "This element is locked.")
    end
end

function element.teardown(window, elements)
    for _, child in elements do
        if child._destroyed then
            continue
        end
        if child._fold then
            child:_finishFold()
        end
        child._destroyed = true
        if child.__type == "Group" then
            element.teardown(window, child.elements)
            table.clear(child.elements)
        else
            window:_unregisterControl(child)
        end
        if child._stopSweep then
            child:_stopSweep()
        end
        if child._cleanup then
            local ok, err = pcall(child._cleanup)
            if not ok then
                warn(err)
            end
            child._cleanup = nil
        end
        for _, connection in child._dependencies or {} do
            connection:Disconnect()
        end
        events.detach(child)
        child._holdPress = nil
        if child.connections then
            for _, connection in child.connections do
                window:Disconnect(connection)
            end
            child.connections = nil
        end
        if child._dragConnection then
            child._dragConnection:Disconnect()
            child._dragConnection = nil
        end
        if window._recordingKeybind == child then
            window._recordingKeybind = nil
        end
        if child._outsideClickConn then
            window:Disconnect(child._outsideClickConn)
            child._outsideClickConn = nil
        end
    end
end

local function destroy(self)
    if self._destroyed then
        return
    end
    local host, window = self.tab, self.window
    local index = table.find(host.elements, self)
    if not index then
        return
    end
    if window._searching then
        search.close(window)
    end
    settle(host)
    table.remove(host.elements, index)
    element.teardown(window, { self })
    if self.descriptor then
        window:DestroySubtree(self.descriptor.main)
    end
    window:DestroySubtree(self.main)
    for i = index, #host.elements do
        assignOrder(host.elements[i], i * 10)
    end
    if host._reflowRow then
        host:_reflowRow()
    end
    host:_refreshVisibility()
end

function element.attach(control, props)
    settle(control.tab)
    props = if type(props) == "table" then props else {}
    control.aliases = props.aliases or props.Aliases
    control.Destroy = destroy
    control.SetVisible = setVisible
    if control.title or control.__type == "Slider" then
        control.SetName = setName
        control.SetIcon = setIcon
    end
    if control.Lock or control.__type == "Statistic" or control.__type == "Progress" or control.__type == "Console" then
        control.SetDescription = setDescription
    end
    events.attach(control)
    local host = control.tab
    if control.__type == "Section" then
        host._foldedTail = control.collapsed == true
    end
    if host._foldedTail and control.__type ~= "Section" then
        refresh(control, true)
    end
    bind(control, props.visibleWhen, "_conditionVisible")
    if control.Lock then
        control.SetEnabled = setEnabled
        local locked = props.locked or props.Locked
        if locked then
            control:Lock(if type(locked) == "string" then locked else nil)
        end
        bind(control, props.enabledWhen, "_conditionEnabled")
    end
end

return element
