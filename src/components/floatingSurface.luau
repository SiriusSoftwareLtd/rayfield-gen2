--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local functions = require(script.Parent.Parent.utility.functions)

-- The floating surface used by notifications and the HUD.
return function(window, body)
    window:Create("UIGradient", {
        Rotation = 270,
        Offset = Vector2.new(0, -0.1),

        Parent = body,
    }, { Color = { "WindowColor", functions.toColorSequence } })

    window:Create("UICorner", {
        Parent = body,
    }, { CornerRadius = "CornerRoundness" })

    local stroke = window:Create("UIStroke", {
        Transparency = 1, -- In = 0.95

        Parent = body,
    }, { Color = "SurfaceStroke" })

    local shadow = window:CreateGlow(body, "ShadowColor", 20, 1) -- In = 0.6

    return stroke, shadow
end
