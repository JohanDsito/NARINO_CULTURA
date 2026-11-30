// CP-W3C-021 y CP-W3C-022 sobre la web publicada: renderiza las páginas públicas con Playwright (solo GET),
// valida el HTML renderizado en el Nu HTML Checker del W3C y comprueba cada enlace que aparece en ellas.
// Uso: node w3c_rendered.cjs <node_modules> <carpeta_salida>
const path = require('path')
const fs = require('fs')
const { chromium } = require(path.join(process.argv[2], 'playwright'))
const OUT = process.argv[3]
const WEB = 'https://narinocultura.up.railway.app'
const API = 'https://narinocultura-production.up.railway.app/api/v1'
const espera = (ms) => new Promise((r) => setTimeout(r, ms))

async function primero(ruta, campo) {
  const r = await fetch(`${API}/${ruta}`)
  const j = await r.json()
  const lista = j.results ?? j
  return lista.length ? lista[0][campo] : null
}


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
  const obra = await primero('artworks/', 'id')
  const artista = await primero('artists/', 'slug')
  const evento = await primero('events/', 'id')
  const rutas = ['/', '/artworks', '/artists', '/musicians', '/music-discovery', '/marketplace', '/auctions', '/events',
    '/login', '/register', '/forgot-password', '/privacidad', '/app']
  if (obra) rutas.push(`/artworks/${obra}`)
  if (artista) rutas.push(`/artists/${artista}`)
  if (evento) rutas.push(`/events/${evento}`)

  const navegador = await chromium.launch()
  const pagina = await navegador.newPage({ locale: 'es-CO' })
  const enlaces = new Map() // href -> páginas donde aparece
  const html = []
  for (const ruta of rutas) {
    await irA(pagina, WEB + ruta, { waitUntil: 'networkidle', timeout: 60000 })
    await espera(800)
    const contenido = await pagina.content()
    const titulo = await pagina.title()
    html.push({ ruta, titulo, contenido })
    for (const href of await pagina.$$eval('a[href]', (as) => as.map((a) => a.href))) {
      if (!enlaces.has(href)) enlaces.set(href, new Set())
      enlaces.get(href).add(ruta)
    }
  }

  // 022: cada enlace. Internos: se abre la ruta y se comprueba que no muestre la página de «no encontrada».
  const resultadosEnlaces = []
  for (const [href, desde] of enlaces) {
    const u = new URL(href)
    let estado, ok, detalle = ''
    if (u.origin === WEB) {
      const resp = await irA(pagina, href, { waitUntil: 'networkidle', timeout: 60000 })
      await espera(500)
      const texto = (await pagina.textContent('main').catch(() => '')) || ''
      const noEncontrada = /no encontr|no existe|404/i.test(texto.slice(0, 400))
      estado = resp ? resp.status() : 0
      ok = estado === 200 && !noEncontrada
      if (noEncontrada) detalle = 'muestra «no encontrada»'
    } else if (u.protocol.startsWith('http')) {
      try {
        let r = await fetch(href, { method: 'HEAD', redirect: 'follow' })
        if (r.status === 405 || r.status === 403) r = await fetch(href, { method: 'GET', redirect: 'follow' })
        estado = r.status
        ok = r.status < 400
      } catch (e) { estado = 0; ok = false; detalle = String(e.message || e) }
      await espera(300)
    } else { estado = '-'; ok = true; detalle = u.protocol }
    resultadosEnlaces.push({ href, estado, ok, detalle, desde: [...desde] })
  }
  await navegador.close()

  // 021: Nu HTML Checker con el HTML renderizado (una solicitud cada 2 s)
  const resultadosHtml = []
  for (const { ruta, titulo, contenido } of html) {
    const r = await fetch('https://validator.w3.org/nu/?out=json', {
      method: 'POST', body: contenido,
      headers: { 'Content-Type': 'text/html; charset=utf-8', 'User-Agent': 'Mozilla/5.0 (validacion academica)' },
    })
    const j = await r.json()
    const errores = j.messages.filter((m) => m.type === 'error')
    const avisos = j.messages.filter((m) => m.type === 'info' && m.subType === 'warning')
    resultadosHtml.push({ ruta, titulo, errores: errores.length, avisos: avisos.length,
      detalle: errores.map((m) => m.message).slice(0, 20) })
    await espera(2000)
  }
  fs.writeFileSync(path.join(OUT, 'cp021_html_renderizado.json'), JSON.stringify(resultadosHtml, null, 2))
  fs.writeFileSync(path.join(OUT, 'cp022_enlaces.json'), JSON.stringify(resultadosEnlaces, null, 2))
  console.log('HTML:', resultadosHtml.map((x) => `${x.ruta} e=${x.errores} w=${x.avisos}`).join(' | '))
  const malos = resultadosEnlaces.filter((x) => !x.ok)
  console.log(`Enlaces: ${resultadosEnlaces.length}, con problema: ${malos.length}`)
  for (const m of malos) console.log('  ', m.estado, m.href, m.detalle, '<-', m.desde.join(','))
})().catch((e) => { console.error(e); process.exit(1) })
