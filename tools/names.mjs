// Generate the public reference from the same indexes the client reads.
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'

const index = new URL('../index/', import.meta.url)
const output = new URL('../names/', import.meta.url)
const packs = ['lucide', 'phosphor', 'tabler', 'fluent']
const lists = Object.fromEntries(packs.map(pack => [pack[0], []]))
for (const file of readdirSync(index)) {
  const [header, ...rows] = readFileSync(new URL(file, index), 'utf8').split('\n')
  if (header !== 'RF2 ' + file[0] + ' ' + rows.join('\n').length) throw Error(file)
  for (const row of rows) {
    if (row && !row.startsWith('#')) lists[row[0]].push(row.slice(1))
  }
}
mkdirSync(output, { recursive: true })
for (const pack of packs) {
  const names = lists[pack[0]].sort().map(name => pack + ':' + name)
  writeFileSync(new URL(pack + '.txt', output), names.join('\n') + '\n')
}
