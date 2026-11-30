// CP-EXP-029, 030, 032 y 033: exploración de la web con Playwright contra la pila local (vite preview :4173 y daphne
// :8000 con seed_demo). Registra errores de consola y excepciones de página. SOLO local.
// Uso: node cp_exp_web.cjs <node_modules con playwright> <carpeta de salida>
const path = require('path')
const fs = require('fs')
const { chromium } = require(path.join(process.argv[2], 'playwright'))
const OUT = process.argv[3]
const WEB = 'http://127.0.0.1:4173'
if (new URL(WEB).hostname !== '127.0.0.1') throw new Error('no es local')

;(async () => {
  const b = await chromium.launch()
  const ctx = await b.newContext({ locale: 'es-CO', viewport: { width: 1366, height: 900 } })
  const p = await ctx.newPage()
  const errores = []
  p.on('pageerror', (e) => errores.push({ url: p.url(), tipo: 'excepción', texto: String(e.message).slice(0, 200) }))
  p.on('console', (m) => { if (m.type() === 'error') errores.push({ url: p.url(), tipo: 'consola', texto: m.text().slice(0, 200) }) })
  const casos = {}

  // CP-EXP-029: navegación por las secciones públicas desde los enlaces de la barra y del pie
  await p.goto(WEB + '/', { waitUntil: 'networkidle' })
  const hrefs = [...new Set(await p.$$eval('nav a[href^="/"], footer a[href^="/"]', (as) => as.map((a) => a.getAttribute('href'))))]
  const visitas = []
  for (const h of hrefs) {
    const antes = errores.length
    await p.goto(WEB + h, { waitUntil: 'networkidle' })
    const h1 = (await p.locator('h1').first().textContent().catch(() => null))?.trim() ?? null
    visitas.push({ ruta: h, url_final: p.url().replace(WEB, ''), h1, errores: errores.length - antes })
  }
  casos['CP-EXP-029'] = { descripcion: 'Recorrer cada enlace público de la barra y el pie de página', visitas,
    ok: visitas.every((v) => v.h1 && v.errores === 0) }

  // CP-EXP-030: registro con un correo que ya existe
  await p.goto(WEB + '/register', { waitUntil: 'networkidle' })
  await p.getByLabel(/nombre$/i).fill('Prueba')
  await p.getByLabel(/apellido/i).fill('Exploratoria')
  await p.getByLabel('Correo electrónico').fill('comprador@demo.test')
  await p.getByLabel(/^contraseña$/i).fill('Clave-exploratoria-1!')
  await p.getByLabel(/confirmar contraseña/i).fill('Clave-exploratoria-1!')
  await p.getByLabel(/tipo de usuario/i).selectOption('buyer')
  await p.getByLabel(/acepto los términos/i).check()
  const respReg = p.waitForResponse((r) => r.url().includes('/auth/register/'))
  await p.getByRole('button', { name: 'Crear cuenta' }).click()
  const r030 = await respReg
  await p.waitForTimeout(800)
  const alerta = await p.locator('[role="alert"], .text-error, [aria-live]').allTextContents()
  await p.screenshot({ path: path.join(OUT, 'cp030_registro_correo_existente.png') })
  casos['CP-EXP-030'] = { descripcion: 'Registro con un correo ya registrado (comprador@demo.test)', estado_api: r030.status(),
    mensaje_en_pantalla: alerta.map((t) => t.trim()).filter(Boolean), sigue_en_registro: p.url().endsWith('/register') }

  // CP-EXP-032: login y gestión del perfil (cambia teléfono y nombre, recarga y comprueba; luego restaura)
  await p.goto(WEB + '/login', { waitUntil: 'networkidle' })
  await p.getByLabel('Correo electrónico').fill('comprador@demo.test')
  await p.getByLabel('Contraseña', { exact: true }).fill('Demo1234!')
  await p.getByRole('button', { name: 'Iniciar sesión' }).click()
  await p.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 15000 })
  const tras_login = p.url().replace(WEB, '')
  await p.goto(WEB + '/profile', { waitUntil: 'networkidle' })
  const nombre0 = await p.getByLabel('Nombre', { exact: true }).inputValue()
  const tel0 = await p.getByLabel('Teléfono').inputValue()
  await p.getByLabel('Nombre', { exact: true }).fill('Compradora Exploratoria')
  await p.getByLabel('Teléfono').fill('+57 300 555 0101')
  const respPerfil = p.waitForResponse((r) => /\/(users\/me|auth\/me|profile)/.test(r.url()) && r.request().method() !== 'GET')
  await p.getByRole('button', { name: 'Guardar cambios' }).click()
  const r032 = await respPerfil
  await p.waitForTimeout(600)
  await p.reload({ waitUntil: 'networkidle' })
  const nombre1 = await p.getByLabel('Nombre', { exact: true }).inputValue()
  const tel1 = await p.getByLabel('Teléfono').inputValue()
  await p.screenshot({ path: path.join(OUT, 'cp032_perfil_guardado.png') })
  await p.getByLabel('Nombre', { exact: true }).fill(nombre0)
  await p.getByLabel('Teléfono').fill(tel0)
  await p.getByRole('button', { name: 'Guardar cambios' }).click()
  await p.waitForTimeout(600)
  casos['CP-EXP-032'] = { descripcion: 'Login del comprador, edición de nombre y teléfono, recarga y verificación',
    tras_login, estado_api: r032.status(), nombre_guardado: nombre1, telefono_guardado: tel1,
    ok: nombre1 === 'Compradora Exploratoria' && tel1.replace(/\s/g, '') === '+573005550101' }

  // CP-EXP-033: cambio de tema claro/oscuro y persistencia tras recargar
  await p.goto(WEB + '/', { waitUntil: 'networkidle' })
  const oscuro = () => p.evaluate(() => document.documentElement.classList.contains('dark'))
  const t0 = await oscuro()
  await p.getByRole('button', { name: 'Cambiar modo de color' }).click()
  const t1 = await oscuro()
  await p.reload({ waitUntil: 'networkidle' })
  const t2 = await oscuro()
  await p.screenshot({ path: path.join(OUT, 'cp033_tema_cambiado.png') })
  await p.getByRole('button', { name: 'Cambiar modo de color' }).click()
  const t3 = await oscuro()
  casos['CP-EXP-033'] = { descripcion: 'Botón «Cambiar modo de color», recarga y vuelta al tema inicial',
    inicial: t0 ? 'oscuro' : 'claro', tras_clic: t1 ? 'oscuro' : 'claro', tras_recargar: t2 ? 'oscuro' : 'claro',
    tras_segundo_clic: t3 ? 'oscuro' : 'claro', ok: t1 !== t0 && t2 === t1 && t3 === t0 }

  await b.close()
  fs.writeFileSync(path.join(OUT, 'cp_exp_web.json'), JSON.stringify({ fecha: new Date().toISOString(), casos, errores }, null, 2))
  console.log(JSON.stringify(casos, null, 1).slice(0, 4000))
  console.log('errores de consola/excepciones:', errores.length, errores.slice(0, 8))
})().catch((e) => { console.error(e); process.exit(1) })
