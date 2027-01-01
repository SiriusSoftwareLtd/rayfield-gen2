--!nonstrict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local utility = script.Parent.Parent.utility
local events = require(utility.valueEvents)
local lifecycle = require(script.Parent.element)

local Custom = {}
Custom.__index = Custom
Custom.__type = "Custom"

-- The frame belongs to the tab. The renderer owns its contents and may return
-- a cleanup function for resources outside that subtree.
function Custom.new(tab, props)
    assert(type(props.render) == "function", "Custom.render is required")
    local valueType = type(props.value)
    assert(
        valueType == "boolean" or valueType == "number" or valueType == "string",
        "Expected a boolean, number or string"
    )
    local self = setmetatable({
        tab = tab,
        window = tab.window,
        name = props.name or "Custom",
        flag = props.flag,
        forgetState = props.forgetState or tab.forgetState,
        value = props.value,
        callback = props.callback,
        update = props.update,
        _customShown = not tab.window.hidden,
    }, Custom)
    self.main = self.window:Create("Frame", {
        Name = self.name,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -20, 0, props.height or 40),
        Visible = not self.window.hidden,
        Parent = tab.tabPage,
    })
    local ok, err = pcall(function()
        local cleanup = props.render(self.main, self, self.window.theme)
        assert(cleanup == nil or type(cleanup) == "function", "Expected a cleanup function or nil")
        self._cleanup = cleanup
        self:_refreshTheme()
    end)
    if not ok then
        lifecycle.teardown(self.window, { self })
        self.window:DestroySubtree(self.main)
        error(err, 2)
    end
    self.window:_registerControl(self)
    return self
end

function Custom:Connect(signal, callback)
    return self.window:ConnectFor(self, signal, function(...)
        if not self.locked and not self.tab.locked and not self._destroyed then
            callback(...)
        end
    end)
end

function Custom:_refreshTheme()
    if self.update then
        self.update(self.main, self.value, self.window.theme)
    end
end

function Custom:Set(value, silent)
    if self._destroyed or type(value) ~= type(self.value) or value == self.value then
        return
    end
    self.value = value
    self:_refreshTheme()
    events.changed(self, silent)
    if not silent and self.callback then
        self.window:_runGuarded(self, self.callback, value)
    end
    if not silent then
        self.window:_persist(self)
    end
end

function Custom:_setShown(shown)
    self._customShown = shown
    self.main.Visible = shown and self._effectiveVisible ~= false
end

require(utility.lockable)(Custom)
require(utility.moveable)(Custom)
return Custom
