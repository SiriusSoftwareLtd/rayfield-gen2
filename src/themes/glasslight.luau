--!strict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

-- Glass Light: frosted white glass with dark text and a blue accent. Partial theme.
return {
    WindowColor = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(248, 250, 253)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 235, 243)),
    }),
    ShadowColor = Color3.fromRGB(120, 128, 150),

    WindowTransparency = 0.2,
    GlassBlur = 12,
    GlassSheenTransparency = 0.9,
    GlassRimTransparency = 0.5,

    ElementStroke = Color3.fromRGB(120, 130, 150),
    ElementStrokeTransparency = 0.6,
    ElementStrokeHover = Color3.fromRGB(70, 90, 130),
    ElementStrokeHoverTransparency = 0.4,
    ElementGradient = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 243, 249)),
    }),
    ElementTransparency = 0.25,
    ElementStrokeGradient = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 160, 180)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 120, 140)),
    }),

    TabBackground = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(226, 232, 242)),
    TabStroke = ColorSequence.new(Color3.fromRGB(140, 150, 170), Color3.fromRGB(190, 198, 212)),

    SliderBackground = Color3.fromRGB(210, 216, 228),
    SliderBackgroundHover = Color3.fromRGB(196, 204, 220),
    SliderProgress = ColorSequence.new(Color3.fromRGB(90, 170, 255), Color3.fromRGB(40, 130, 230)),
    SliderHandle = Color3.fromRGB(255, 255, 255),

    AccentColor = Color3.fromRGB(40, 130, 230),
    AccentStroke = Color3.fromRGB(90, 170, 255),
    AccentGlow = 0.6,
    DropdownHighlight = Color3.fromRGB(40, 130, 230),
    ToggleKnobOff = Color3.fromRGB(255, 255, 255),

    StatBackground = Color3.fromRGB(236, 240, 246),

    FieldBackground = Color3.fromRGB(0, 0, 0),
    FieldTransparency = 0.92,
    FieldGlow = Color3.fromRGB(200, 210, 230),
    PlaceholderColor = Color3.fromRGB(110, 118, 135),

    NeutralButton = Color3.fromRGB(225, 230, 240),
    NeutralButtonHover = Color3.fromRGB(210, 216, 230),
    NeutralButtonStroke = Color3.fromRGB(120, 130, 150),

    SurfaceStroke = Color3.fromRGB(60, 70, 90),
    ContentColor = Color3.fromRGB(25, 28, 36),
    TitlingColor = Color3.fromRGB(20, 22, 30),
    ElementTextHoverColor = Color3.fromRGB(0, 0, 0),
    ActionColor = Color3.fromRGB(30, 34, 44),

    LiveAnimation = false,
}
