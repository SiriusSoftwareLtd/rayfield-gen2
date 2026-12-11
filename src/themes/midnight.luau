--!strict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

-- Midnight: near-black smoked glass with a silver accent and a crisp white rim. Partial theme.
return {
    WindowColor = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(8, 8, 14)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 16, 24)),
    }),
    ShadowColor = Color3.fromRGB(0, 0, 0),

    WindowTransparency = 0.3,
    GlassBlur = 18,
    GlassSheenTransparency = 0.94,
    GlassRimTransparency = 0.6,

    ElementStroke = Color3.fromRGB(255, 255, 255),
    ElementStrokeTransparency = 0.8,
    ElementStrokeHover = Color3.fromRGB(255, 255, 255),
    ElementStrokeHoverTransparency = 0.55,
    ElementGradient = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 26, 36)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 18, 26)),
    }),
    ElementTransparency = 0.35,
    ElementStrokeGradient = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 150, 170)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 70, 88)),
    }),

    TabBackground = ColorSequence.new(Color3.fromRGB(44, 44, 58), Color3.fromRGB(24, 24, 34)),
    TabStroke = ColorSequence.new(Color3.fromRGB(190, 190, 210), Color3.fromRGB(70, 70, 90)),

    SliderBackground = Color3.fromRGB(30, 30, 42),
    SliderBackgroundHover = Color3.fromRGB(42, 42, 58),
    SliderProgress = ColorSequence.new(Color3.fromRGB(225, 228, 240), Color3.fromRGB(160, 165, 185)),
    SliderHandle = Color3.fromRGB(255, 255, 255),

    AccentColor = Color3.fromRGB(210, 215, 235),
    AccentStroke = Color3.fromRGB(255, 255, 255),
    AccentGlow = 0.6,
    DropdownHighlight = Color3.fromRGB(210, 215, 235),
    ToggleKnobOff = Color3.fromRGB(200, 204, 220),

    StatBackground = Color3.fromRGB(14, 14, 22),

    FieldBackground = Color3.fromRGB(255, 255, 255),
    FieldTransparency = 0.92,
    FieldGlow = Color3.fromRGB(200, 205, 225),

    NeutralButton = Color3.fromRGB(30, 30, 42),
    NeutralButtonHover = Color3.fromRGB(44, 44, 60),
    NeutralButtonStroke = Color3.fromRGB(200, 204, 220),

    SurfaceStroke = Color3.fromRGB(255, 255, 255),
    ContentColor = Color3.fromRGB(240, 240, 248),
    TitlingColor = Color3.fromRGB(255, 255, 255),
    ElementTextHoverColor = Color3.fromRGB(255, 255, 255),

    LiveAnimation = false,
}
