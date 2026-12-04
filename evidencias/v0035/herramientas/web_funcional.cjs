// V-0035, B2: las comprobaciones de campos e interruptores con cada rol, incluido el artista con perfil musical (AM).
// Uso: node web_funcional.cjs <salida>
const fs = require('fs'), path = require('path')
const { chromium } = require('/home/abejandro/Documents/1/wt/piloto-plataforma/Front/Narino_Front/node_modules/@playwright/test')
const WEB = process.env.WEB_URL, OUT = process.argv[2]
const ROLES = {
  comprador: { correo: 'comprador@demo.test' },
  artista: { correo: 'artista@demo.test', artista: '/artists/ana-barniz-e2e' },
  artista_musical: { correo: 'musico@demo.test', artista: '/artists/mara-andina', musico: '/musicians/mara-andina-m' },
  gestora: { correo: 'gestora@demo.test' },
  admin: { correo: 'admin@demo.test' },
}
const filas = []
const anota = (rol, comprobacion, bien, detalle, captura) => {
  filas.push({ rol, comprobacion, bien, detalle, captura })
  console.log(bien ? 'OK ' : 'MAL', rol, comprobacion, detalle)
}

;(async () => {
  const browser = await chromium.launch({ executablePath: process.env.CHROME_PATH })
  for (const [rol, r] of Object.entries(ROLES)) {
    fs.mkdirSync(path.join(OUT, rol), { recursive: true })
    const ctx = await browser.newContext({ viewport: { width: 1366, height: 900 } })
    const p = await ctx.newPage()
    const foto = async (n) => { await p.screenshot({ path: path.join(OUT, rol, `${n}.png`), fullPage: true }); return `${rol}/${n}.png` }
    await p.goto(`${WEB}/login`)
    await p.getByLabel('Correo electrónico').fill(r.correo)
    await p.getByLabel('Contraseña', { exact: true }).fill('Demo1234!')
    await p.getByRole('button', { name: 'Iniciar sesión' }).click()
    await p.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 15000 })

    // 1 y 2: un solo teléfono, se guarda y se ve al recargar
    await p.goto(`${WEB}/profile`)
    await p.getByLabel('Teléfono (opcional)').waitFor()
    const telefonos = await p.locator('input[type="tel"]').count()
    anota(rol, 'un solo campo de teléfono en «Mi perfil»', telefonos === 1, `${telefonos} campo(s)`, await foto('mi_perfil'))
    await p.getByLabel('Teléfono (opcional)').fill('3001234567')
    await p.getByRole('button', { name: 'Guardar cambios' }).click()
    await p.waitForTimeout(1500)
    await p.reload()
    await p.getByLabel('Teléfono (opcional)').waitFor()
    const guardado = await p.getByLabel('Teléfono (opcional)').inputValue()
    anota(rol, 'el teléfono se guarda y se ve al recargar', guardado.replace(/\D/g, '') === '3001234567', guardado, await foto('mi_perfil_recargado'))

    // «Contacto y redes»: solo el artista, el AM y la gestora
    const seccion = await p.getByRole('heading', { name: 'Contacto y redes' }).count()
    const publica = ['artista', 'artista_musical', 'gestora'].includes(rol)
    anota(rol, '«Contacto y redes» solo para quien publica', (seccion > 0) === publica, seccion ? 'la ve' : 'no la ve', await foto('contacto_y_redes'))

    if (r.artista) {
      // 3 y 4: el interruptor tiene efecto en el perfil público
      const interruptor = p.getByRole('switch', { name: 'Mostrar mi contacto y mis enlaces en público' })
      await p.getByRole('textbox', { name: 'Instagram' }).fill('@prueba.v0035')
      if (await interruptor.isChecked()) await interruptor.click()
      await p.getByRole('button', { name: 'Guardar contacto y redes' }).click()
      await p.waitForTimeout(1500)
      await p.goto(`${WEB}${r.artista}`)
      await p.waitForTimeout(1500)
      let ig = await p.locator('a[href*="instagram.com/prueba.v0035"]').count()
      let tel = await p.locator('a[href^="tel:"]').count()
      anota(rol, 'interruptor apagado: el perfil público no muestra el contacto', ig === 0 && tel === 0, `instagram ${ig}, teléfono ${tel}`, await foto('publico_apagado'))
      await p.goto(`${WEB}/profile`)
      await interruptor.waitFor()
      await interruptor.click()
      await p.getByRole('button', { name: 'Guardar contacto y redes' }).click()
      await p.waitForTimeout(1500)
      await p.goto(`${WEB}${r.artista}`)
      await p.waitForTimeout(1500)
      ig = await p.locator('a[href*="instagram.com/prueba.v0035"]').count()
      tel = await p.locator('a[href^="tel:"]').count()
      const correos = await p.locator('a[href^="mailto:"]').count()
      anota(rol, 'interruptor encendido: el perfil público muestra el contacto y ningún correo', ig > 0 && tel > 0 && correos === 0, `instagram ${ig}, teléfono ${tel}, correos ${correos}`, await foto('publico_encendido'))

      // Sin duplicados: el perfil artístico ya no pide correo ni teléfono
      await p.goto(`${WEB}/dashboard/profile`)
      await p.waitForTimeout(1500)
      const repetidos = await p.getByRole('textbox', { name: /Correo de contacto|Teléfono de contacto/ }).count()
      anota(rol, 'el perfil artístico no repite el correo ni el teléfono', repetidos === 0, `${repetidos} campo(s)`, await foto('perfil_artistico'))
    }
    if (r.musico) {
      await p.goto(`${WEB}/dashboard/musician/profile`)
      await p.waitForTimeout(1500)
      const repetidos = await p.getByRole('textbox', { name: /Correo|Teléfono|Instagram|TikTok|Sitio web|YouTube/ }).count()
      const plataformas = await p.getByRole('textbox', { name: /Spotify|SoundCloud|Apple Music/ }).count()
      anota(rol, 'el perfil musical solo pide sus plataformas', repetidos === 0 && plataformas === 3, `repetidos ${repetidos}, plataformas ${plataformas}`, await foto('perfil_musical'))
      await p.goto(`${WEB}${r.musico}`)
      await p.waitForTimeout(1500)
      const ig = await p.locator('a[href*="instagram.com/prueba.v0035"]').count()
      const tel = await p.locator('a[href^="tel:"]').count()
      anota(rol, 'el perfil público de músico muestra el contacto publicado', ig > 0 && tel > 0, `instagram ${ig}, teléfono ${tel}`, await foto('publico_musico'))
      await p.goto(`${WEB}/dashboard/musician/works/new`)
      await p.waitForTimeout(1500)
      anota(rol, 'publicar un tema abre', new URL(p.url()).pathname === '/dashboard/musician/works/new', p.url(), await foto('publicar_tema'))
    }
    await ctx.close()
  }
  await browser.close()
  fs.writeFileSync(path.join(OUT, 'funcional.json'), JSON.stringify(filas, null, 1))
})().catch((e) => { console.error('FALLÓ', e.message.split('\n').slice(0, 8).join('\n')); fs.writeFileSync(path.join(OUT, 'funcional.json'), JSON.stringify(filas, null, 1)); process.exit(1) })
