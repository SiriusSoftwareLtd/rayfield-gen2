--!nonstrict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local variables = require(script.Parent.variables)
local inputService = variables.userInputService

-- Only the active control needs release and focus listeners. Element removal
-- disconnects the group through the same _dragConnection as a normal release.
return function(owner, input, update, checkMouseButton)
    local touch = input.UserInputType == Enum.UserInputType.Touch
    local connections = {}
    local drag = {}
    function drag:Disconnect()
        for _, connection in connections do
            connection:Disconnect()
        end
        table.clear(connections)
    end

    owner._dragConnection = drag
    local function finish()
        if owner._dragConnection ~= drag then
            return
        end
        if owner.window.unloaded then
            drag:Disconnect()
            owner._dragConnection = nil
            return
        end
        owner:_endDrag()
    end

    connections[1] = inputService.InputEnded:Connect(function(ended)
        if ended == input or (not touch and ended.UserInputType == Enum.UserInputType.MouseButton1) then
            finish()
        end
    end)
    connections[2] = inputService.WindowFocusReleased:Connect(finish)
    connections[3] = variables.runService.RenderStepped:Connect(function()
        if
            owner.window.unloaded
            or input.UserInputState == Enum.UserInputState.Cancel
            or input.UserInputState == Enum.UserInputState.End
            or (
                checkMouseButton
                and not touch
                and not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
            )
        then
            finish()
            return
        end
        update(owner, if touch then input.Position else nil)
    end)
    update(owner, if touch then input.Position else nil)
end
