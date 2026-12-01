// CP-W3C-021 con sesión iniciada: renderiza con Playwright las páginas que piden sesión (comprador, artista y
// administrador de seed_demo) contra la web y el backend LOCALES, y valida el HTML renderizado en el Nu HTML Checker
// del W3C. Solo navega: no crea, ni edita, ni borra nada.
// Uso: WEB=http://127.0.0.1:4173 node w3c_sesion.cjs <node_modules con playwright> <carpeta de salida>
const path = require('path')
const fs = require('fs')
const { chromium } = require(path.join(process.argv[2], 'playwright'))
const OUT = process.argv[3]
const WEB = process.env.WEB
if (!WEB || new URL(WEB).hostname !== '127.0.0.1') throw new Error('Solo contra la web local (WEB=http://127.0.0.1:…)')
const CLAVE = 'Demo1234!'
const espera = (ms) => new Promise((r) => setTimeout(r, ms))

const ROLES = {
  comprador: ['comprador@demo.test', ['/orders', '/favorites', '/notifications', '/profile', '/auctions/history']],
  artista: ['artista@demo.test', ['/dashboard', '/dashboard/profile', '/dashboard/artworks', '/dashboard/artworks/new',
    '/dashboard/sales', '/dashboard/analytics', '/dashboard/events/new', '/dashboard/portfolio', '/auctions/new']],
  administrador: ['admin@demo.test', ['/admin/dashboard', '/admin/users', '/admin/artworks', '/admin/notifications',
    '/admin/events', '/admin/auctions', '/admin/transactions']],
}

;(async () => {
  const navegador = await chromium.launch()
  const html = []
  for (const [rol, [correo, rutas]] of Object.entries(ROLES)) {
    const ctx = await navegador.newContext({ locale: 'es-CO' })
    const p = await ctx.newPage()
    await p.goto(`${WEB}/login`, { waitUntil: 'networkidle' })
    await p.getByLabel('Correo electrónico').fill(correo)
    await p.getByLabel('Contraseña', { exact: true }).fill(CLAVE)
    await p.getByRole('button', { name: 'Iniciar sesión' }).click()
    await p.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 20000 })
    for (const ruta of rutas) {
      await p.goto(WEB + ruta, { waitUntil: 'networkidle', timeout: 60000 })
      await espera(800)
      html.push({ rol, ruta, url_final: new URL(p.url()).pathname, titulo: await p.title(), contenido: await p.content() })
    }
    await ctx.close()
  }
  await navegador.close()

  // El HTML renderizado queda guardado: si el validador falla, se puede volver a validar sin renderizar
  fs.mkdirSync(path.join(OUT, 'html'), { recursive: true })
  for (const h of html) fs.writeFileSync(path.join(OUT, 'html', `${h.rol}${h.ruta.replaceAll('/', '_')}.html`), h.contenido)

  // SOLO_RENDERIZAR=1: deja el HTML en html/ y no valida (se valida con revalidar_curl.sh)
  if (process.env.SOLO_RENDERIZAR) return

  // El validador público a veces responde con una página HTML (límite de uso): se reintenta con más espera
  async function validar(contenido) {
    for (let intento = 1; intento <= 4; intento++) {
      const r = await fetch('https://validator.w3.org/nu/?out=json', {
        method: 'POST', body: contenido,
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'User-Agent': 'Mozilla/5.0 (validacion academica)' },
      })
      const texto = await r.text()
      try { return JSON.parse(texto) } catch { await espera(15000 * intento) }
    }
    return null
  }

  const resultados = []
  for (const { rol, ruta, url_final, titulo, contenido } of html) {
    const j = await validar(contenido)
    if (!j) {
      resultados.push({ rol, ruta, url_final, titulo, errores: null, avisos: null, detalle: ['el validador no respondió con JSON'] })
      continue
    }
    const errores = j.messages.filter((m) => m.type === 'error')
    resultados.push({ rol, ruta, url_final, titulo, errores: errores.length,
      avisos: j.messages.filter((m) => m.type === 'info' && m.subType === 'warning').length,
      detalle: errores.map((m) => `${m.message} [${(m.extract || '').slice(0, 80).replace(/\s+/g, ' ')}]`).slice(0, 20) })
    await espera(3000)
  }
  fs.writeFileSync(path.join(OUT, 'cp021_con_sesion.json'), JSON.stringify({ fecha: new Date().toISOString(), resultados }, null, 2))
  for (const x of resultados) console.log(x.rol.padEnd(13), x.ruta.padEnd(24), '→', x.url_final.padEnd(24), 'errores', x.errores, 'avisos', x.avisos)
  const mensajes = new Map()
  for (const x of resultados) for (const m of x.detalle) mensajes.set(m, (mensajes.get(m) || 0) + 1)
  console.log('Errores distintos:'); for (const [m, n] of mensajes) console.log(`  ${n}× ${m.slice(0, 200)}`)
})().catch((e) => { console.error(e); process.exit(1) })
