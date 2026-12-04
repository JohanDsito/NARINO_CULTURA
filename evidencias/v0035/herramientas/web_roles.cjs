// V-0035, B2: recorre cada ruta de la web con cada rol del seed_demo y registra adónde llega, si avisa que no tiene
// permiso y qué acciones de la tienda ve en la barra. Deja una captura por ruta y rol. Uso: node web_roles.cjs <salida>
const fs = require('fs'), path = require('path')
const { chromium } = require('/home/abejandro/Documents/1/wt/piloto-plataforma/Front/Narino_Front/node_modules/@playwright/test')
const WEB = process.env.WEB_URL, API = process.env.API_URL, OUT = process.argv[2]
const ROLES = { sin_sesion: null, comprador: 'comprador@demo.test', artista: 'artista@demo.test', artista_musical: 'musico@demo.test', gestora: 'gestora@demo.test', admin: 'admin@demo.test' }
const QUIEN_USA = ['comprador', 'artista', 'artista_musical', 'gestora']
const TODOS = ['comprador', 'artista', 'artista_musical', 'gestora', 'admin']
const PUBLICA = ['sin_sesion', ...TODOS]
const ARTISTAS = ['artista', 'artista_musical']

async function ids() {
  const j = (u) => fetch(`${API}${u}`).then((r) => r.json())
  const obras = await j('/api/v1/artworks/?page_size=1')
  const artistas = await j('/api/v1/artists/?page_size=1')
  const subastas = await j('/api/v1/auctions/')
  const eventos = await j('/api/v1/events/')
  const lista = (d) => (Array.isArray(d) ? d : d.results)
  return {
    obra: lista(obras)[0].id,
    artista: lista(artistas)[0].slug,
    subasta: lista(subastas)[0]?.id,
    evento: lista(eventos)[0]?.id,
  }
}

;(async () => {
  const id = await ids()
  // Ruta, quién la abre según la matriz B1
  const RUTAS = [
    ['/', PUBLICA], ['/artworks', PUBLICA], [`/artworks/${id.obra}`, PUBLICA], ['/artists', PUBLICA],
    [`/artists/${id.artista}`, PUBLICA], ['/musicians', PUBLICA], ['/music-discovery', PUBLICA], ['/marketplace', PUBLICA],
    ['/auctions', PUBLICA], [`/auctions/${id.subasta}`, PUBLICA], ['/events', PUBLICA], [`/events/${id.evento}`, PUBLICA],
    ['/privacidad', PUBLICA],
    ['/profile', TODOS], ['/notifications', TODOS],
    ['/checkout', QUIEN_USA], ['/orders', QUIEN_USA], ['/favorites', QUIEN_USA], ['/auctions/history', QUIEN_USA],
    ['/auctions/new', ARTISTAS], ['/dashboard/profile', ARTISTAS], ['/dashboard/artworks', ARTISTAS],
    ['/dashboard/artworks/new', ARTISTAS], ['/dashboard/sales', ARTISTAS], ['/dashboard/payouts', ARTISTAS],
    ['/dashboard/analytics', ARTISTAS], ['/dashboard/portfolio', ARTISTAS], ['/dashboard/musician/profile', ARTISTAS],
    ['/admin/dashboard', ['admin']], ['/admin/users', ['admin']], ['/admin/artworks', ['admin']], ['/admin/events', ['admin']],
    ['/admin/auctions', ['admin']], ['/admin/transactions', ['admin']], ['/admin/payouts', ['admin']], ['/admin/pilot', ['admin']],
  ]
  const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH })
  const filas = []
  for (const [rol, correo] of Object.entries(ROLES)) {
    const ctx = await browser.newContext({ viewport: { width: 1366, height: 900 } })
    const p = await ctx.newPage()
    if (correo) {
      await p.goto(`${WEB}/login`)
      await p.getByLabel('Correo electrónico').fill(correo)
      await p.getByLabel('Contraseña', { exact: true }).fill('Demo1234!')
      await p.getByRole('button', { name: 'Iniciar sesión' }).click()
      await p.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 15000 })
    }
    fs.mkdirSync(path.join(OUT, rol), { recursive: true })
    for (const [ruta, quienes] of RUTAS) {
      await p.goto(`${WEB}${ruta}`)
      await p.waitForTimeout(1200)
      const final = new URL(p.url()).pathname
      const aviso = await p.getByText('Esa página no está disponible para tu cuenta.').count()
      const carrito = await p.getByRole('link', { name: /Carrito de compras/ }).count()
      const favoritos = await p.getByRole('link', { name: 'Mis favoritos' }).count()
      const espera = quienes.includes(rol)
      // Sin sesión, una ruta privada lleva al login; con sesión y sin el rol, al inicio con el aviso
      const abrio = final === ruta || (ruta !== '/' && final.startsWith(ruta))
      const bien = espera ? abrio : rol === 'sin_sesion' ? final === '/login' : final === '/' && aviso > 0
      const archivo = `${rol}/${ruta.replace(/\//g, '_').replace(/^_/, '') || 'inicio'}.png`
      await p.screenshot({ path: path.join(OUT, archivo) })
      filas.push({ rol, ruta, espera, final, aviso: aviso > 0, carrito: carrito > 0, favoritos: favoritos > 0, bien, captura: archivo })
      console.log(bien ? 'OK ' : 'MAL', rol, ruta, '->', final, aviso ? '(aviso)' : '')
    }
    await ctx.close()
  }
  await browser.close()
  fs.writeFileSync(path.join(OUT, 'resultado.json'), JSON.stringify(filas, null, 1))
})().catch((e) => { console.error('FALLÓ', e.message.split('\n').slice(0, 6).join('\n')); process.exit(1) })
