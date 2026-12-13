--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local valueEvents = {}

local supported = {
    Toggle = true,
    Slider = true,
    Dropdown = true,
    Priority = true,
    Input = true,
    Keybind = true,
    ColorPicker = true,
    Custom = true,
}

local function copy(value)
    return if typeof(value) == "table" then table.clone(value) else value
end

local function same(a, b)
    if typeof(a) ~= "table" or typeof(b) ~= "table" then
        return a == b
    end
    if #a ~= #b then
        return false
    end
    for index, item in a do
        local other = b[index]
        if type(item) == "table" and type(other) == "table" then
            if item.Name ~= other.Name or item.Id ~= other.Id or item.Value ~= other.Value then
                return false
            end
        elseif other ~= item then
            return false
        end
    end
    return true
end

local function connect(listeners, callback)
    assert(type(callback) == "function", "Expected a change callback")
    local connection = { Connected = listeners ~= nil }
    function connection:Disconnect()
        if self.Connected then
            self.Connected = false
            table.remove(listeners, table.find(listeners, self))
            self.callback = nil
            listeners = nil
        end
    end
    if listeners then
        connection.callback = callback
        table.insert(listeners, connection)
    end
    return connection
end

local function onChanged(element, callback)
    local state = element._valueEvents
    return connect(state and state.listeners, callback)
end

-- Dependencies must follow silent changes too, including changes to locked controls.
function valueEvents.observe(element, callback)
    local state = element._valueEvents
    return connect(state and state.observers, callback)
end

function valueEvents.isDefault(element)
    local state = element._valueEvents
    return state and state.defaultAlpha == element.alpha and same(state.default, element._desiredValue or element.value)
end

local function reset(element, silent)
    local state = element._valueEvents
    if not state then
        return
    end
    if element.__type == "ColorPicker" then
        element.alpha = state.defaultAlpha
    end
    local setter = element._resetValue or element.Set
    setter(element, copy(state.default), silent)
end

function valueEvents.attach(element)
    if not supported[element.__type] or element._valueEvents then
        return
    end
    element._valueEvents = {
        default = copy(element._desiredValue or element.value),
        defaultAlpha = element.alpha,
        previous = copy(element.value),
        alpha = element.alpha,
        listeners = {},
        observers = {},
    }
    element.Reset = reset
    element.OnChanged = onChanged
end

function valueEvents.changed(element, silent)
    local state = element._valueEvents
    if not state or (state.alpha == element.alpha and same(state.previous, element.value)) then
        return
    end
    state.previous = copy(element.value)
    state.alpha = element.alpha

    local value = state.previous
    if element.__type == "Dropdown" and not element.multiSelect then
        value = value[1]
    end
    local alpha = state.alpha
    -- A listener can disconnect itself or another listener during dispatch.
    if #state.observers > 0 then
        for _, connection in table.clone(state.observers) do
            if connection.Connected then
                connection.callback(copy(value), alpha)
            end
        end
    end
    if not silent and #state.listeners > 0 then
        for _, connection in table.clone(state.listeners) do
            if connection.Connected then
                if element.__type == "ColorPicker" then
                    element.window:_runGuarded(element, connection.callback, value, alpha)
                else
                    element.window:_runGuarded(element, connection.callback, copy(value))
                end
            end
        end
    end
end

function valueEvents.detach(element)
    local state = element._valueEvents
    if not state then
        return
    end
    element._valueEvents = nil
    for _, listeners in { state.observers, state.listeners } do
        while #listeners > 0 do
            listeners[#listeners]:Disconnect()
        end
    end
end

return valueEvents
