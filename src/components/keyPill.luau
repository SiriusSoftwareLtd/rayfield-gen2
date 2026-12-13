--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

-- The key display is shared between editable keybinds and the HUD.
return function(window, parent, text)
    local box = window:Create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -7, 0, 20),
        Size = UDim2.fromOffset(40, 30),
        AutoButtonColor = false,
        Text = "",
        BorderSizePixel = 0,

        BackgroundTransparency = 1, -- In = FieldTransparency

        Parent = parent,
    }, { BackgroundColor3 = "FieldBackground" })

    window:Create("UICorner", {
        CornerRadius = UDim.new(1, 0),
        Parent = box,
    })

    local stroke = window:Create("UIStroke", {
        Transparency = 1, -- In = 0.85

        Parent = box,
    }, { Color = "SurfaceStroke" })

    -- soft white glow behind the box: 0.9 idle, 0.7 while recording
    local glow = window:CreateGlow(box, "FieldGlow", 20, 1)

    local label = window:Create("TextLabel", {
        Text = text,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Center,
        ZIndex = 2,

        TextTransparency = 1, -- In = 0.6

        Parent = box,
    }, { TextColor3 = "ContentColor", FontFace = "Font" })

    return box, stroke, glow, label
end
