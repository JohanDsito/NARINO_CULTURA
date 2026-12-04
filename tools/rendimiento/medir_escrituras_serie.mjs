// CP-012 y CP-013 en serie (concurrencia 1). Con concurrencia 5, SQLite devuelve «database is locked» (límite del
// entorno local, no de la API: producción usa PostgreSQL). SOLO contra 127.0.0.1.
// Uso: node medir_escrituras_serie.mjs <salida.json>
import fs from 'node:fs'

const API = 'http://127.0.0.1:8000/api/v1'
if (new URL(API).hostname !== '127.0.0.1') throw new Error('no es local')
const ahora = () => performance.now()
function percentil(xs, p) {
  const s = [...xs].sort((a, b) => a - b)
  const k = (s.length - 1) * p, i = Math.floor(k), f = k - i
  return +(s[i] + (s[Math.min(i + 1, s.length - 1)] - s[i]) * f).toFixed(1)
}
async function pedir(url, metodo, cuerpo, token) {
  const t0 = ahora()
  const r = await fetch(url, { method: metodo, body: JSON.stringify(cuerpo),
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) } })
  const texto = await r.text()
  return { estado: r.status, ms: ahora() - t0, texto }
}
function resumen(res, descripcion) {
  const ms = res.map((r) => r.ms)
  return { descripcion, n: ms.length, p50: percentil(ms, 0.5), p95: percentil(ms, 0.95), max: +Math.max(...ms).toFixed(1),
    estados: res.reduce((a, r) => ({ ...a, [r.estado]: (a[r.estado] || 0) + 1 }), {}),
    error_ejemplo: res.find((r) => r.estado !== 201)?.texto.slice(0, 200) ?? null }
}

const casos = {}
const sello = Date.now()
const reg = []
for (let i = 0; i < 100; i++) {
  reg.push(await pedir(`${API}/auth/register/`, 'POST', { email: `serie${sello}_${i}@demo.test`, password: `Clave-de-carga-${i}!`,
    first_name: 'Carga', last_name: `S${i}`, role: 'COMPRADOR', accept_privacy_policy: true }))
}
casos['CP-012'] = resumen(reg, 'POST /auth/register/ en serie, 100 registros (Argon2, correo en memoria)')

const login = await pedir(`${API}/auth/login/`, 'POST', { email: 'artista@demo.test', password: 'Demo1234!' })
const token = JSON.parse(login.texto).access
const cats = JSON.parse((await (await fetch(`${API}/artworks/categories/`)).text())).results
const obras = []
for (let i = 0; i < 60; i++) {
  obras.push(await pedir(`${API}/artworks/`, 'POST', { title: `Obra en serie ${i}`, description: 'Prueba de rendimiento CP-013.',
    technique: 'Óleo', dimensions: '40 x 60 cm', material: 'Lienzo', price: `${200000 + i * 1000}.00`,
    category: cats[i % cats.length].id }, token))
}
casos['CP-013'] = resumen(obras, 'POST /artworks/ en serie, 60 obras (sin imagen)')

fs.writeFileSync(process.argv[2], JSON.stringify({ fecha: new Date().toISOString(), casos }, null, 2))
for (const [k, v] of Object.entries(casos)) console.log(k, JSON.stringify({ ...v, descripcion: undefined }))
