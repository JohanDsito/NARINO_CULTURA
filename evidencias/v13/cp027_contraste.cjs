// CP-ACC-027: contraste de colores (WCAG 2 AA, regla color-contrast de axe-core) en las páginas públicas de la web
// publicada, en tema claro y oscuro. Solo GET.
// Uso: node cp027_contraste.cjs <node_modules con playwright> <axe.min.js> <salida.json>
const path = require('path')
const fs = require('fs')
const { chromium } = require(path.join(process.argv[2], 'playwright'))
const AXE = process.argv[3]
const WEB = 'https://narinocultura.up.railway.app'
const API = 'https://narinocultura-production.up.railway.app/api/v1'


// v13: Chromium aborta la navegación con ERR_NETWORK_CHANGED cuando cambia cualquier interfaz de red del equipo
// (puentes de Docker, el celular por USB). Solo ese error se reintenta, hasta 3 veces; cualquier otro falla igual.
async function irA(pagina, url, opciones) {
  for (let intento = 1; ; intento++) {
    try {
      return await pagina.goto(url, opciones)
    } catch (e) {
      if (!String(e.message).includes('ERR_NETWORK_CHANGED') || intento >= 3) throw e
      await new Promise((r) => setTimeout(r, 2000))
    }
  }
}

;(async () => {
  const primero = async (ruta, campo) => { const j = await (await fetch(`${API}/${ruta}`)).json(); return (j.results ?? j)[0]?.[campo] }
  const rutas = ['/', '/artworks', '/artists', '/musicians', '/music-discovery', '/marketplace', '/auctions', '/events',
    '/login', '/register', '/forgot-password', '/privacidad', '/app',
    `/artworks/${await primero('artworks/', 'id')}`, `/artists/${await primero('artists/', 'slug')}`, `/events/${await primero('events/', 'id')}`]
  const navegador = await chromium.launch()
  const res = []
  for (const tema of ['light', 'dark']) {
    const ctx = await navegador.newContext({ locale: 'es-CO', colorScheme: tema })
    await ctx.addInitScript((t) => localStorage.setItem('nc-theme-store', JSON.stringify({ state: { theme: t }, version: 0 })), tema)
    const p = await ctx.newPage()
    for (const ruta of rutas) {
      await irA(p, WEB + ruta, { waitUntil: 'networkidle', timeout: 60000 })
      await p.waitForTimeout(800)
      await p.addScriptTag({ path: AXE })
      const r = await p.evaluate(async () => {
        const out = await window.axe.run(document, { runOnly: { type: 'rule', values: ['color-contrast'] } })
        return {
          violaciones: out.violations.flatMap((v) => v.nodes.map((n) => ({ selector: n.target.join(' '), resumen: n.failureSummary.split('\n').slice(1, 2).join(' ').trim() }))),
          aprobados: out.passes.reduce((a, v) => a + v.nodes.length, 0),
          incompletos: out.incomplete.reduce((a, v) => a + v.nodes.length, 0),
        }
      })
      const oscuro = await p.evaluate(() => document.documentElement.classList.contains('dark'))
      res.push({ tema, tema_aplicado: oscuro ? 'dark' : 'light', ruta, ...r })
    }
    await ctx.close()
  }
  await navegador.close()
  fs.writeFileSync(process.argv[4], JSON.stringify({ fecha: new Date().toISOString(), axe: '4.14.1', regla: 'color-contrast (WCAG 2 AA)', resultados: res }, null, 2))
  for (const x of res) console.log(x.tema, x.tema_aplicado, x.ruta.slice(0, 30).padEnd(30), 'violaciones', x.violaciones.length, 'ok', x.aprobados, 'revisar', x.incompletos)
  const v = res.flatMap((x) => x.violaciones.map((y) => `${x.tema} ${x.ruta}: ${y.selector} — ${y.resumen}`))
  console.log('TOTAL violaciones', v.length); v.slice(0, 25).forEach((l) => console.log('  ', l.slice(0, 220)))
})().catch((e) => { console.error(e); process.exit(1) })
