// Casos del plan maestro que escriben datos: CP-003, CP-006, CP-009, CP-012, CP-013, CP-014 y CP-015.
// SOLO contra el backend local (127.0.0.1); se niega a correr contra cualquier otro host.
// Uso: node medir_casos.mjs <salida.json>  (o, con todo levantado, `medir_escrituras.sh <salida.json>`)
// Backend en :8000 con ajustes_medicion (Argon2, sin límite de tasa) y en :8001 con ajustes_tasas (límites de producción).
// ENTORNO describe dónde se midió (queda en el JSON).
import fs from 'node:fs'

const API = 'http://127.0.0.1:8000/api/v1'
const API_TASAS = 'http://127.0.0.1:8001/api/v1'
const WS = 'ws://127.0.0.1:8000/ws/auctions'
for (const u of [API, API_TASAS, WS]) if (new URL(u).hostname !== '127.0.0.1') throw new Error(`no es local: ${u}`)
const CLAVE = 'Demo1234!'
const salida = process.argv[2]
const resultado = {
  fecha: new Date().toISOString(),
  entorno: process.env.ENTORNO ?? 'local: daphne + SQLite, Argon2, seed_demo',
  casos: {},
}

const ahora = () => performance.now()
function percentil(xs, p) {
  const s = [...xs].sort((a, b) => a - b)
  if (!s.length) return null
  const k = (s.length - 1) * p, i = Math.floor(k), f = k - i
  return +(s[i] + (s[Math.min(i + 1, s.length - 1)] - s[i]) * f).toFixed(1)
}
function resumen(ms, extra = {}) {
  return { n: ms.length, p50: percentil(ms, 0.5), p95: percentil(ms, 0.95), max: +Math.max(...ms).toFixed(1), ...extra }
}
async function pedir(url, { metodo = 'GET', token, cuerpo } = {}) {
  const t0 = ahora()
  const r = await fetch(url, {
    method: metodo,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: cuerpo ? JSON.stringify(cuerpo) : undefined,
  })
  const texto = await r.text()
  const ms = ahora() - t0
  let json = null
  try { json = JSON.parse(texto) } catch { /* sin cuerpo JSON */ }
  return { estado: r.status, ms, json, texto }
}
async function login(email, base = API) {
  const r = await pedir(`${base}/auth/login/`, { metodo: 'POST', cuerpo: { email, password: CLAVE } })
  if (r.estado !== 200) throw new Error(`login ${email}: ${r.estado} ${r.texto.slice(0, 200)}`)
  return r.json.access
}
async function enParalelo(total, concurrencia, fn) {
  const res = []
  let siguiente = 0
  const t0 = ahora()
  await Promise.all(Array.from({ length: concurrencia }, async () => {
    while (siguiente < total) { const i = siguiente++; res[i] = await fn(i) }
  }))
  return { res, segundos: (ahora() - t0) / 1000 }
}
function cuentaEstados(res) {
  return res.reduce((a, r) => ({ ...a, [r.estado]: (a[r.estado] || 0) + 1 }), {})
}

// CP-003: latencia del login, en serie (la primera llamada pasa el hash de MD5 a Argon2: se descarta como calentamiento)
await login('comprador@demo.test')
{
  const ms = []
  for (let i = 0; i < 100; i++) {
    const r = await pedir(`${API}/auth/login/`, { metodo: 'POST', cuerpo: { email: 'comprador@demo.test', password: CLAVE } })
    if (r.estado !== 200) throw new Error(`CP-003 ${r.estado}`)
    ms.push(r.ms)
  }
  resultado.casos['CP-003'] = resumen(ms, { descripcion: 'POST /auth/login/ en serie, 100 solicitudes, Argon2' })
}

// CP-006: carga del login (equivalente a ab -n 300 -c 10)
{
  const { res, segundos } = await enParalelo(300, 10, () =>
    pedir(`${API}/auth/login/`, { metodo: 'POST', cuerpo: { email: 'comprador@demo.test', password: CLAVE } }))
  const ok = res.filter((r) => r.estado === 200)
  resultado.casos['CP-006'] = resumen(res.map((r) => r.ms), {
    descripcion: 'POST /auth/login/, 300 solicitudes con concurrencia 10', estados: cuentaEstados(res),
    exitosas: ok.length, solicitudes_por_segundo: +(res.length / segundos).toFixed(1),
  })
}

// CP-009: fuerza bruta contra el backend con los límites de producción (auth_anon: 20/minute por IP)
{
  const estados = []
  for (let i = 0; i < 30; i++) {
    const r = await pedir(`${API_TASAS}/auth/login/`, { metodo: 'POST', cuerpo: { email: 'comprador@demo.test', password: `mala-${i}` } })
    estados.push(r.estado)
  }
  const correcta = await pedir(`${API_TASAS}/auth/login/`, { metodo: 'POST', cuerpo: { email: 'comprador@demo.test', password: CLAVE } })
  const primero429 = estados.indexOf(429) + 1
  resultado.casos['CP-009'] = {
    descripcion: '30 intentos con clave incorrecta desde la misma IP en menos de un minuto, y luego la clave correcta',
    estados, primer_429_en_intento: primero429 || null, conteo: cuentaEstados(estados.map((e) => ({ estado: e }))),
    clave_correcta_despues: correcta.estado,
  }
}

// CP-012: registro de usuario (100 registros, concurrencia 5)
{
  const sello = Date.now()
  const { res, segundos } = await enParalelo(100, 5, (i) => pedir(`${API}/auth/register/`, {
    metodo: 'POST',
    cuerpo: { email: `carga${sello}_${i}@demo.test`, password: `Clave-de-carga-${i}!`, first_name: 'Carga', last_name: `N${i}`,
      role: 'COMPRADOR', accept_privacy_policy: true },
  }))
  const malos = res.filter((r) => r.estado !== 201)
  resultado.casos['CP-012'] = resumen(res.map((r) => r.ms), {
    descripcion: 'POST /auth/register/, 100 registros con concurrencia 5 (Argon2, correo en memoria)',
    estados: cuentaEstados(res), solicitudes_por_segundo: +(res.length / segundos).toFixed(1),
    error_ejemplo: malos[0]?.texto.slice(0, 200) ?? null,
  })
}

// CP-013: creación de obra (60 obras, concurrencia 5) por el artista de demostración
const tArtista = await login('artista@demo.test')
const categorias = (await pedir(`${API}/artworks/categories/`)).json.results
const creadas = []
{
  const { res, segundos } = await enParalelo(60, 5, (i) => pedir(`${API}/artworks/`, {
    metodo: 'POST', token: tArtista,
    cuerpo: { title: `Obra de carga ${i}`, description: 'Obra creada por la prueba de rendimiento CP-013.', technique: 'Óleo',
      dimensions: '40 x 60 cm', material: 'Lienzo', price: `${150000 + i * 1000}.00`, category: categorias[i % categorias.length].id },
  }))
  for (const r of res) if (r.estado === 201) creadas.push(r.json.id)
  resultado.casos['CP-013'] = resumen(res.map((r) => r.ms), {
    descripcion: 'POST /artworks/, 60 obras con concurrencia 5 (sin imagen)', estados: cuentaEstados(res),
    solicitudes_por_segundo: +(res.length / segundos).toFixed(1),
    error_ejemplo: res.find((r) => r.estado !== 201)?.texto.slice(0, 200) ?? null,
  })
}

// Moderación: el administrador publica las obras para poder comprarlas
const tAdmin = await login('admin@demo.test')
for (const id of creadas) {
  const r = await pedir(`${API}/admin/artworks/${id}/moderate/`, { metodo: 'PATCH', token: tAdmin, cuerpo: { status: 'DISPONIBLE' } })
  if (r.estado >= 300) {
    const r2 = await pedir(`${API}/admin/artworks/${id}/moderate/`, { metodo: 'POST', token: tAdmin, cuerpo: { status: 'DISPONIBLE' } })
    if (r2.estado >= 300) throw new Error(`moderar ${id}: ${r.estado}/${r2.estado} ${r2.texto.slice(0, 150)}`)
  }
}

// CP-015: checkout del marketplace con la entrega (40 compras en serie de una obra), como lo hace la web desde la
// 1.15.0: agregar al carrito, cotizar la entrega con la dirección del comprador y ENVIO, y pagar con el total cotizado.
// Sin la entrega, el checkout responde 400.
const tComprador = await login('comprador@demo.test')
{
  const carrito = (await pedir(`${API}/marketplace/cart/`, { token: tComprador })).json
  for (const item of carrito.items ?? []) { // el carrito empieza vacío: cada compra es de una sola obra
    const artwork_id = typeof item.artwork === 'string' ? item.artwork : item.artwork.id
    await pedir(`${API}/marketplace/cart/items/`, { metodo: 'DELETE', token: tComprador, cuerpo: { artwork_id } })
  }
  const direcciones = (await pedir(`${API}/shipping/addresses/`, { token: tComprador })).json
  const address_id = (direcciones.results ?? direcciones)[0]?.id
  if (!address_id) throw new Error('el comprador de seed_demo no tiene una dirección en «Mis direcciones»')
  const ms = [], msCarrito = [], msCotizacion = [], estados = [], estadosCotizacion = []
  for (const id of creadas.slice(0, 40)) {
    const c = await pedir(`${API}/marketplace/cart/items/`, { metodo: 'POST', token: tComprador, cuerpo: { artwork_id: id } })
    msCarrito.push(c.ms)
    const previa = await pedir(`${API}/marketplace/quote/`, { metodo: 'POST', token: tComprador, cuerpo: {} })
    const entrega = { address_id, deliveries: [{ artist_id: previa.json.groups[0].artist_id, method: 'ENVIO' }] }
    const q = await pedir(`${API}/marketplace/quote/`, { metodo: 'POST', token: tComprador, cuerpo: entrega })
    msCotizacion.push(q.ms)
    estadosCotizacion.push({ estado: q.estado })
    const r = await pedir(`${API}/marketplace/checkout/`, {
      metodo: 'POST', token: tComprador, cuerpo: { ...entrega, expected_total: q.json?.total },
    })
    estados.push({ estado: r.estado })
    ms.push(r.ms)
  }
  resultado.casos['CP-015'] = resumen(ms, {
    descripcion: 'POST /marketplace/checkout/ en serie con la dirección, ENVIO y expected_total; 40 compras de una obra '
      + '(crea la orden y el envío y reserva la obra)',
    estados: cuentaEstados(estados), carrito_agregar: resumen(msCarrito),
    cotizacion: resumen(msCotizacion, { estados: cuentaEstados(estadosCotizacion) }),
  })
}

// CP-014: puja en subasta y aviso por WebSocket (40 pujas en serie del comprador)
{
  const subastas = (await pedir(`${API}/auctions/?status=ACTIVA`)).json
  const subasta = (subastas.results ?? subastas)[0]
  const ws = new WebSocket(`${WS}/${subasta.id}/`)
  const mensajes = []
  await new Promise((ok, mal) => { ws.onopen = ok; ws.onerror = mal })
  ws.onmessage = (e) => mensajes.push({ t: ahora(), datos: JSON.parse(e.data) })
  await new Promise((r) => setTimeout(r, 300))
  let precio = Number((await pedir(`${API}/auctions/${subasta.id}/`)).json.current_price)
  const msPost = [], msAviso = [], estados = []
  for (let i = 0; i < 40; i++) {
    precio += 5000
    const desde = mensajes.length
    const t0 = ahora()
    const r = await pedir(`${API}/auctions/${subasta.id}/bid/`, { metodo: 'POST', token: tComprador, cuerpo: { amount: precio.toFixed(2) } })
    estados.push({ estado: r.estado })
    msPost.push(r.ms)
    const limite = ahora() + 3000
    while (ahora() < limite) {
      const m = mensajes.slice(desde).find((x) => x.datos.type === 'bid_placed')
      if (m) { msAviso.push(m.t - t0); break }
      await new Promise((r2) => setTimeout(r2, 5))
    }
  }
  ws.close()
  resultado.casos['CP-014'] = resumen(msPost, {
    descripcion: 'POST /auctions/{id}/bid/ en serie, 40 pujas; además, tiempo hasta que el aviso bid_placed llega por WebSocket',
    estados: cuentaEstados(estados), aviso_websocket: msAviso.length ? resumen(msAviso) : null, avisos_recibidos: msAviso.length,
  })
}

fs.writeFileSync(salida, JSON.stringify(resultado, null, 2))
for (const [k, v] of Object.entries(resultado.casos)) {
  console.log(k, JSON.stringify({ ...v, estados: v.estados, descripcion: undefined }).slice(0, 400))
}
