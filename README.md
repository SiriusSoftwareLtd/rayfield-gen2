# Rayfield icons

Transparent 64 px PNGs for Rayfield Gen2, rendered from the Iconify JSON packages. The index files group names by length without hyphens (# lines) and list one name per line, prefixed with the first letter of its provider. Each header includes the initial and the byte length of the list.

| Provider | Names including aliases | Source and license |
| --- | ---: | --- |
| lucide | 2,529 | [Lucide](https://github.com/lucide-icons/lucide) · [ISC and MIT](licenses/lucide.txt) |
| phosphor | 9,198 | [Phosphor](https://github.com/phosphor-icons/core) · [MIT](licenses/phosphor.txt) |
| tabler | 7,195 | [Tabler](https://github.com/tabler/tabler-icons) · [MIT](licenses/tabler.txt) |
| fluent | 21,190 | [Fluent](https://github.com/microsoft/fluentui-system-icons) · [MIT](licenses/fluent.txt) |

To reproduce the set, use Node 22 or newer and run `npm ci --ignore-scripts` in `tools`, then `node build.mjs`. Keep the license notices with the icons.
