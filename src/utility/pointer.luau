--!nonstrict

-- Copyright (c) 2026 Sirius International Limited
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local variables = require(script.Parent.variables)
local inputService = variables.userInputService

-- The window and the collapsed pill keep their own drag connections, and share these to follow
-- the one pointer that grabbed them.
local pointer = {}

-- where the grabbing pointer is: a finger reports its own position, the mouse the cursor's
function pointer.position(input): Vector2
    if input.UserInputType.Name == "Touch" then
        return Vector2.new(input.Position.X, input.Position.Y)
    end
    return inputService:GetMouseLocation()
end

-- whether this ended input is the one holding the drag; a second finger isn't
function pointer.releases(grab, ended): boolean
    return ended == grab or (grab.UserInputType.Name == "MouseButton1" and ended.UserInputType.Name == "MouseButton1")
end

-- false once there's no grab, or the client cancelled it without ever ending it
function pointer.held(grab): boolean
    return grab ~= nil and grab.UserInputState ~= Enum.UserInputState.Cancel
end

return pointer
