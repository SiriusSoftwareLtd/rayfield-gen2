# Rayfield Gen2

Build Roblox interfaces in Luau with tabs, controls, saved configurations and themes.

[Getting started](https://docs.sirius.menu/rayfield-gen2/getting-started) · [Element reference](https://docs.sirius.menu/rayfield-gen2/elements/overview) · [Icon catalog](https://github.com/SiriusSoftwareLtd/rayfield-gen2/tree/icon-assets) · [Example script](example.client.luau)

## Create a window

This example uses the stable loader. In a Studio project synced with this repository’s Rojo project, replace the first line with `local Rayfield = require(game:GetService("ReplicatedStorage").Rayfield)`.

```lua
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()
local window = Rayfield:CreateWindow({ name = "Preferences", sidebarLayout = true })
local tab = window:CreateTab({ name = "Home", icon = 93364949241311 })

tab:CreateToggle({
    name = "Music",
    value = true,
    callback = function(enabled)
        print("Music", enabled)
    end,
})
```

Use [stable](https://docs.sirius.menu/rayfield-gen2/getting-started) for published scripts. [Preview](https://docs.sirius.menu/rayfield-gen2/preview) follows successful builds of `dev`. The first line of each bundle identifies its version and commit.

## Named icons in 1.3

Named icons require a build containing [the 1.3 changes](https://github.com/SiriusSoftwareLtd/rayfield-gen2/pull/144), file access and `getcustomasset`. Use numeric IDs in Studio and on 1.2.

```lua
window:CreateTab({ name = "Files", icon = "folder" })
window:CreateTab({ name = "Favourites", icon = "phosphor:heart-fill" })
```

An unprefixed name checks the providers below in order. To choose a particular style, open a list and copy the full name.

| Search names | Example |
| --- | --- |
| [Lucide](https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/icon-assets/names/lucide.txt) | `lucide:house` |
| [Phosphor](https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/icon-assets/names/phosphor.txt) | `phosphor:heart-fill` |
| [Tabler](https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/icon-assets/names/tabler.txt) | `tabler:brand-discord` |
| [Fluent](https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/icon-assets/names/fluent.txt) | `fluent:settings-20-filled` |

Gen2 fetches names and PNGs on demand. See [Icons](https://docs.sirius.menu/rayfield-gen2/icons) for typo matching, local PNG registration and troubleshooting.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, Studio testing and pull request guidance. Run `make ci` before opening a pull request against `dev`.

## License

[Mozilla Public License 2.0](LICENSE). The [icon catalog](https://github.com/SiriusSoftwareLtd/rayfield-gen2/tree/icon-assets) lists each provider’s license.

Copyright (c) 2026 Corridon Capital.
