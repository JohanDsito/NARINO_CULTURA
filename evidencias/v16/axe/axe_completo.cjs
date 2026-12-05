// RNF09 (c): axe-core completo (todas las reglas WCAG 2.0 y 2.1, niveles A y AA) en las 17 páginas públicas (desde la 1.15.0, con /terminos) de la
// web, en tema claro y oscuro. Solo GET.
// Uso: WEB=<url de la web> API=<url de la API> node axe_completo.cjs <node_modules con playwright> <axe.min.js> <salida.json>
const path = require('path')
const fs = require('fs')
const { chromium } = require(path.join(process.argv[2], 'playwright'))
const AXE = process.argv[3]
const WEB = process.env.WEB
const API = `${process.env.API}/api/v1`
if (!WEB || !process.env.API) throw new Error('Faltan WEB y API')

// Chromium aborta la navegación con ERR_NETWORK_CHANGED si cambia una interfaz de red del equipo: solo ese error se
// reintenta, hasta 3 veces.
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
    '/login', '/register', '/forgot-password', '/privacidad', '/terminos', '/app',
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
        const out = await window.axe.run(document, { runOnly: { type: 'tag', values: ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa'] } })
        const nodos = (lista) => lista.flatMap((v) => v.nodes.map((n) => ({ regla: v.id, impacto: v.impact, selector: n.target.join(' '), resumen: (n.failureSummary || '').split('\n').slice(1, 2).join(' ').trim() })))
        return {
          violaciones: nodos(out.violations),
          revisar: nodos(out.incomplete).map(({ regla, selector }) => ({ regla, selector })),
          reglas_aprobadas: out.passes.length,
        }
      })
      const oscuro = await p.evaluate(() => document.documentElement.classList.contains('dark'))
      res.push({ tema, tema_aplicado: oscuro ? 'dark' : 'light', ruta, ...r })
    }
    await ctx.close()
  }
  await navegador.close()
  fs.writeFileSync(process.argv[4], JSON.stringify({ fecha: new Date().toISOString(), web: WEB, axe: '4.14.1', etiquetas: 'wcag2a, wcag2aa, wcag21a, wcag21aa', resultados: res }, null, 2))
  for (const x of res) console.log(x.tema, x.tema_aplicado, x.ruta.slice(0, 30).padEnd(30), 'violaciones', x.violaciones.length, 'revisar', x.revisar.length, 'reglas ok', x.reglas_aprobadas)
  const v = res.flatMap((x) => x.violaciones.map((y) => `${x.tema} ${x.ruta}: [${y.regla}] ${y.selector} — ${y.resumen}`))
  console.log('TOTAL violaciones', v.length); v.slice(0, 40).forEach((l) => console.log('  ', l.slice(0, 240)))
})().catch((e) => { console.error(e); process.exit(1) })
