# Rayfield Gen2 icon catalog

Open a list, search with **⌘F** or **Ctrl+F**, and copy the whole line into `icon`. The lists include aliases and match the PNGs in this branch.

| Search names | Count | Source and license |
| --- | ---: | --- |
| [Lucide](https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/icon-assets/names/lucide.txt) | 2,529 | [Lucide](https://github.com/lucide-icons/lucide) · [ISC and MIT](licenses/lucide.txt) |
| [Phosphor](https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/icon-assets/names/phosphor.txt) | 9,198 | [Phosphor](https://github.com/phosphor-icons/core) · [MIT](licenses/phosphor.txt) |
| [Tabler](https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/icon-assets/names/tabler.txt) | 7,195 | [Tabler](https://github.com/tabler/tabler-icons) · [MIT](licenses/tabler.txt) |
| [Fluent](https://raw.githubusercontent.com/SiriusSoftwareLtd/rayfield-gen2/icon-assets/names/fluent.txt) | 21,190 | [Fluent](https://github.com/microsoft/fluentui-system-icons) · [MIT](licenses/fluent.txt) |

## Use an icon in Gen2 1.3

```lua
window:CreateTab({ name = "Home", icon = "house" })
window:CreateTab({ name = "Favourites", icon = "phosphor:heart-fill" })
```

For an exact name without a prefix, Gen2 checks Lucide, Phosphor, Tabler and Fluent in that order. Include the prefix to keep a consistent style across your tabs. See [matching rules and local PNGs](https://docs.sirius.menu/rayfield-gen2/icons).

Named icons require a build with [1.3 support](https://github.com/SiriusSoftwareLtd/rayfield-gen2/pull/144), file access and `getcustomasset`. In Roblox Studio, use a numeric image ID.

## Rebuild the catalog

From `tools` on Node 22 or later, run `npm ci --ignore-scripts` and then `node build.mjs`. The build renders transparent 64 × 64 PNGs from Iconify JSON, writes the runtime indexes and generates the lists above. Keep the license notices with the images.

Run `node tools/names.mjs` from the repository root to regenerate only the lists. The client reads the smaller files in `index/`. It never downloads these reference lists.
