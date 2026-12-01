// Valida en el Nu HTML Checker del W3C el HTML ya renderizado por w3c_sesion.cjs (carpeta html/), sin volver a
// renderizar. Una solicitud cada 3 s; si el validador no responde con JSON, se reintenta con más espera.
// Uso: node revalidar.cjs <carpeta de cp021_sesion>
const fs = require('fs')
const path = require('path')
const DIR = process.argv[2]
const espera = (ms) => new Promise((r) => setTimeout(r, ms))
;(async () => {
  const resultados = []
  for (const archivo of fs.readdirSync(path.join(DIR, 'html')).sort()) {
    const contenido = fs.readFileSync(path.join(DIR, 'html', archivo), 'utf-8')
    let j = null
    for (let intento = 1; intento <= 4 && !j; intento++) {
      const r = await fetch('https://validator.w3.org/nu/?out=json', { method: 'POST', body: contenido,
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'User-Agent': 'Mozilla/5.0 (validacion academica)' } })
      const texto = await r.text()
      try { j = JSON.parse(texto) } catch { await espera(15000 * intento) }
    }
    const [rol, ...resto] = archivo.replace(/\.html$/, '').split('_')
    const ruta = '/' + resto.join('/')
    if (!j) { resultados.push({ rol, ruta, errores: null, detalle: ['el validador no respondió con JSON'] }); continue }
    const errores = j.messages.filter((m) => m.type === 'error')
    resultados.push({ rol, ruta, errores: errores.length,
      avisos: j.messages.filter((m) => m.type === 'info' && m.subType === 'warning').length,
      detalle: errores.map((m) => `${m.message} [${(m.extract || '').slice(0, 80).replace(/\s+/g, ' ')}]`) })
    await espera(3000)
  }
  fs.writeFileSync(path.join(DIR, 'cp021_con_sesion.json'), JSON.stringify({ fecha: new Date().toISOString(), resultados }, null, 2))
  for (const x of resultados) console.log(x.rol.padEnd(13), x.ruta.padEnd(26), 'errores', x.errores, 'avisos', x.avisos)
  const mensajes = new Map()
  for (const x of resultados) for (const m of x.detalle) mensajes.set(m, (mensajes.get(m) || 0) + 1)
  console.log('Errores distintos:'); for (const [m, n] of mensajes) console.log(`  ${n}× ${m.slice(0, 220)}`)
})().catch((e) => { console.error(e); process.exit(1) })
