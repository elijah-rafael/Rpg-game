// Turns the SVGs into the PNGs the Android build uses: node tools/icon/render.js
// icon_fg and icon_bg are 108-unit adaptive layers; the phone may crop anything outside the middle 66.
// icon_mono is the one-colour version for phones with themed icons.
const { chromium } = require('playwright')
const fs = require('fs')
const path = require('path')
;(async () => {
  const b = await chromium.launch()
  for (const [name, size, tall = size] of [['icon', 512], ['icon_fg', 432], ['icon_bg', 432], ['icon_mono', 432], ['splash', 720, 1280]]) {
    const p = await b.newPage({ viewport: { width: size, height: tall } })
    const svg = fs.readFileSync(path.join(__dirname, name + '.svg'), 'utf8')
    await p.setContent(`<style>body{margin:0}svg{display:block;width:${size}px;height:${tall}px}</style>${svg}`)
    await p.screenshot({ path: path.join(__dirname, '../../assets', name + '.png'), omitBackground: true })
  }
  await b.close()
})()
