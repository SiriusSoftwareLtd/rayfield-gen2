--!strict

-- Copyright (c) 2026 Corridon Capital
-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.

-- Liquid glass: see-through cool-tinted surfaces over a blurred scene, a bright rim that catches
-- light along the top edge, and a soft sheen across the upper half. Partial theme: anything it
-- leaves out (corners, fonts, toggle behaviour) is inherited from default.
return {
    WindowColor = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 34, 46)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 18, 26)),
    }),
    ShadowColor = Color3.fromRGB(0, 0, 0),

    -- The body is see-through: the blurred scene shows through, so it reads as glass.
    WindowTransparency = 0.22,
    GlassBlur = 14,
    GlassSheenTransparency = 0.9,
    GlassRimTransparency = 0.5,

    -- Elements are translucent tinted panels with a light edge.
    ElementStroke = Color3.fromRGB(255, 255, 255),
    ElementStrokeTransparency = 0.7,
    ElementStrokeHover = Color3.fromRGB(255, 255, 255),
    ElementStrokeHoverTransparency = 0.45,
    ElementGradient = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 76, 96)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(52, 57, 74)),
    }),
    ElementTransparency = 0.4,
    ElementStrokeGradient = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(190, 200, 225)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 130, 155)),
    }),

    TabBackground = ColorSequence.new(Color3.fromRGB(90, 98, 126), Color3.fromRGB(58, 64, 88)),
    TabStroke = ColorSequence.new(Color3.fromRGB(210, 220, 240), Color3.fromRGB(120, 130, 160)),

    SliderBackground = Color3.fromRGB(70, 76, 98),
    SliderBackgroundHover = Color3.fromRGB(88, 96, 120),
    SliderProgress = ColorSequence.new(Color3.fromRGB(140, 214, 255), Color3.fromRGB(70, 160, 240)),
    SliderHandle = Color3.fromRGB(255, 255, 255),

    -- Icy cyan accent for toggles, glows and the primary popup button.
    AccentColor = Color3.fromRGB(110, 200, 255),
    AccentStroke = Color3.fromRGB(200, 240, 255),
    AccentGlow = 0.5,
    DropdownHighlight = Color3.fromRGB(110, 200, 255),
    ToggleKnobOff = Color3.fromRGB(235, 240, 250),

    StatBackground = Color3.fromRGB(44, 50, 68),

    FieldBackground = Color3.fromRGB(255, 255, 255),
    FieldTransparency = 0.88,
    FieldGlow = Color3.fromRGB(200, 230, 255),

    NeutralButton = Color3.fromRGB(70, 76, 98),
    NeutralButtonHover = Color3.fromRGB(92, 100, 126),
    NeutralButtonStroke = Color3.fromRGB(230, 236, 250),

    SurfaceStroke = Color3.fromRGB(255, 255, 255),
    ContentColor = Color3.fromRGB(245, 247, 252),
    TitlingColor = Color3.fromRGB(255, 255, 255),
    ElementTextHoverColor = Color3.fromRGB(255, 255, 255),

    -- The window's colour drifts slightly, so the glass looks like it is moving.
    LiveAnimation = true,
}
