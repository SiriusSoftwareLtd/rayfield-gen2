--!nonstrict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

local locale = require(script.Parent.Parent.utility.locale)

-- The standard value pill, also used for editing a priority row.
return function(window, parent, value, placeholder, clearOnFocus)
    local box = window:Create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -7, 0, 20),
        Size = UDim2.fromOffset(85, 30),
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

    local input = window:Create("TextBox", {
        Text = value,
        PlaceholderText = locale.t(placeholder),
        Size = UDim2.new(1, -15, 0, 15),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ClearTextOnFocus = clearOnFocus,

        TextTransparency = 1, -- In = 0.6

        Parent = box,
    }, { TextColor3 = "ContentColor", FontFace = "Font", PlaceholderColor3 = "PlaceholderColor" })

    return box, stroke, input
end
