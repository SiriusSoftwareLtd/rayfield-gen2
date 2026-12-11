--!strict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

-- Aurora: teal glass with a green-cyan shimmer, like light moving over ice. Partial theme.
return {
    WindowColor = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(10, 30, 38)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 44, 50)),
    }),
    ShadowColor = Color3.fromRGB(0, 10, 12),

    WindowTransparency = 0.22,
    GlassBlur = 14,
    GlassSheenTransparency = 0.9,
    GlassRimTransparency = 0.5,

    ElementStroke = Color3.fromRGB(200, 255, 240),
    ElementStrokeTransparency = 0.7,
    ElementStrokeHover = Color3.fromRGB(200, 255, 240),
    ElementStrokeHoverTransparency = 0.45,
    ElementGradient = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 62, 68)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(22, 50, 58)),
    }),
    ElementTransparency = 0.4,
    ElementStrokeGradient = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(170, 240, 225)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(100, 170, 160)),
    }),

    TabBackground = ColorSequence.new(Color3.fromRGB(40, 92, 98), Color3.fromRGB(26, 64, 72)),
    TabStroke = ColorSequence.new(Color3.fromRGB(180, 245, 230), Color3.fromRGB(90, 150, 145)),

    SliderBackground = Color3.fromRGB(26, 60, 66),
    SliderBackgroundHover = Color3.fromRGB(36, 80, 88),
    SliderProgress = ColorSequence.new(Color3.fromRGB(110, 240, 210), Color3.fromRGB(60, 200, 170)),
    SliderHandle = Color3.fromRGB(255, 255, 255),

    AccentColor = Color3.fromRGB(90, 235, 200),
    AccentStroke = Color3.fromRGB(190, 255, 235),
    AccentGlow = 0.5,
    DropdownHighlight = Color3.fromRGB(90, 235, 200),
    ToggleKnobOff = Color3.fromRGB(230, 250, 245),

    StatBackground = Color3.fromRGB(16, 40, 46),

    FieldBackground = Color3.fromRGB(255, 255, 255),
    FieldTransparency = 0.88,
    FieldGlow = Color3.fromRGB(180, 255, 235),

    NeutralButton = Color3.fromRGB(26, 60, 66),
    NeutralButtonHover = Color3.fromRGB(36, 80, 88),
    NeutralButtonStroke = Color3.fromRGB(190, 240, 230),

    SurfaceStroke = Color3.fromRGB(200, 255, 240),
    ContentColor = Color3.fromRGB(240, 252, 250),
    TitlingColor = Color3.fromRGB(255, 255, 255),
    ElementTextHoverColor = Color3.fromRGB(255, 255, 255),

    LiveAnimation = true,
}
