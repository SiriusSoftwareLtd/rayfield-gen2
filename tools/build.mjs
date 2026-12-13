import { readFileSync, mkdirSync, writeFileSync } from 'node:fs'
import { getIconData, iconToSVG } from '@iconify/utils'
import { Resvg } from '@resvg/resvg-js'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../', import.meta.url))
const catalog = new Map()
const counts = {}
for (const [id, pack] of Object.entries({ lucide: 'lucide', phosphor: 'ph', tabler: 'tabler', fluent: 'fluent' })) {
  const data = JSON.parse(readFileSync(new URL('./node_modules/@iconify-json/'+pack+'/icons.json', import.meta.url)))
  const names = [...Object.keys(data.icons), ...Object.keys(data.aliases || {})]
  const license = readFileSync(join(root,'licenses',id+'.txt'),'utf8')
  if (!license.includes('Copyright')) throw Error(id+' missing license')
  let done = 0
  for (const name of names) {
    if (!/^[a-z0-9][a-z0-9-]*$/.test(name)) throw Error(name)
    const icon = getIconData(data, name)
    const { attributes,body } = iconToSVG(icon, {width:64,height:64})
    const svg = '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="64" height="64" viewBox="'+attributes.viewBox+'" color="white" fill="white">'+body.replaceAll('currentColor','#fff')+'</svg>'
    const render = new Resvg(svg,{font:{loadSystemFonts:false}}).render()
    const pixels = render.pixels
    let nonempty=false
    for (let i=3;i<pixels.length;i+=4) if (pixels[i]) { nonempty=true; break }
    if (!nonempty) throw Error(id+':'+name+' is empty')
    const bucket = name[0]
    const dir = join(root,'assets',id,bucket)
    mkdirSync(dir,{recursive:true})
    writeFileSync(join(dir,'i-'+name+'.png'),render.asPng())
    if (!catalog.has(bucket)) catalog.set(bucket,[])
    catalog.get(bucket).push(id[0]+name)
    done++
  }
  counts[id]=done
  console.log(id,done)
}
mkdirSync(join(root,'index'),{recursive:true})
for (const [bucket, rows] of catalog) {
  // Nearby spellings can only differ in length by one.
  const groups = Object.groupBy(rows, row => row.replaceAll('-', '').length - 1)
  const content = Object.entries(groups).map(([n, lines]) => '#'+n+'\n'+lines.join('\n')+'\n').join('')
  writeFileSync(join(root,'index',bucket+'.txt'),'RF2 '+bucket+' '+content.length+'\n'+content)
}
console.log('total',Object.values(counts).reduce((a,b)=>a+b))
await import('./names.mjs')
