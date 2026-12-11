# Rayfield Gen2: Liquid Glass fork

This is a fork of [Rayfield Gen2](https://github.com/SiriusSoftwareLtd/rayfield-gen2). It keeps the original library and adds a `liquidglass` theme:

- see-through window body over a blurred 3D scene (`GlassBlur`, `WindowTransparency`)
- translucent element panels with a light edge
- a bright rim along the top of the window and a soft sheen across its upper half
- an icy cyan accent and a slowly drifting gradient (`LiveAnimation`)

Use it with `theme = "liquidglass"` in `CreateWindow`. Players can switch between the glass look and the original one in Settings > Appearance; their choice is saved and overrides the developer theme. The new theme keys default to off in `themes/default.luau`.

Note: the blur is Roblox's `BlurEffect`, which softens the whole 3D scene behind the screen. It cannot blur only the area behind the window.

# Rayfield Gen2

Get Started
[Sirius Developer Suite - Rayfield Gen2](https://docs.sirius.menu/rayfield-gen2)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for local setup, required checks, and pull-request guidance.

Run `make ci` before opening a pull request. The gate runs formatting, linting, type analysis, tests, and the enforced coverage threshold.

## License

Mozilla Public License 2.0. See [LICENSE](LICENSE).

Copyright (c) 2026 Corridon Capital.
