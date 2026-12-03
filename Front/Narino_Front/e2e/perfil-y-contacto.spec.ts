import { BUYER, EVENTO_GESTORA, GESTORA } from './support/config'
import { actualizarMiCuenta, eventosPublicos } from './support/api'
import { expect, iniciarSesion, nuevaSesion, test } from './fixtures'

// #512: el menú de la foto lleva a «Mi perfil» y el contacto que publica la gestora se ve en su evento
test.describe('Perfil y contacto de todos los roles', () => {
  test('el comprador abre el menú de su foto, va a «Mi perfil», cambia el teléfono y queda guardado', async ({ page }) => {
    // Siete dígitos distintos en cada corrida
    const telefono = `300 ${String(Date.now() % 10_000_000).padStart(7, '0')}`

    await iniciarSesion(page, BUYER)
    const menu = page.getByRole('button', { name: 'Menú de tu cuenta, Carlos' })
    await menu.click()
    await expect(menu).toHaveAttribute('aria-expanded', 'true')
    await page.getByRole('link', { name: 'Mi perfil' }).click()
    await expect(page).toHaveURL(/\/profile$/)
    await expect(menu).toHaveAttribute('aria-expanded', 'false')

    await page.getByLabel('Teléfono (opcional)').fill(telefono)
    await page.getByRole('button', { name: 'Guardar cambios' }).click()
    await expect(page.getByText('Perfil actualizado correctamente')).toBeVisible()

    await page.reload()
    await expect(page.getByLabel('Teléfono (opcional)')).toHaveValue(telefono)
  })

  test('la gestora agrega su Instagram, lo publica y se ve en su evento', async ({ browser, page }) => {
    await actualizarMiCuenta(GESTORA, { instagram_url: '', show_public_contact: false })
    const [evento] = await eventosPublicos(EVENTO_GESTORA)
    const publico = await nuevaSesion(browser)
    try {
      // Mientras no lo publica, su evento no muestra el contacto
      await publico.page.goto(`/events/${evento.id}`)
      await expect(publico.page.getByText('Organiza:')).toBeVisible()
      // (el pie de página tiene su propio enlace a Instagram: se mira solo el contacto del organizador)
      const contacto = publico.page.getByRole('list', { name: 'Contacto de Lucía Paz' })
      await expect(contacto).toHaveCount(0)

      await iniciarSesion(page, GESTORA)
      await page.getByRole('button', { name: 'Menú de tu cuenta, Lucía' }).click()
      await page.getByRole('link', { name: 'Mi perfil' }).click()
      await page.getByRole('textbox', { name: 'Instagram' }).fill('@gestora.e2e')
      const interruptor = page.getByRole('switch', { name: 'Mostrar mi contacto y mis enlaces en público' })
      await expect(interruptor).not.toBeChecked()
      await interruptor.check()
      await page.getByRole('button', { name: 'Guardar contacto y redes' }).click()
      await expect(page.getByText('Contacto y redes guardados.')).toBeVisible()
      await expect(page.getByRole('textbox', { name: 'Instagram' })).toHaveValue('https://instagram.com/gestora.e2e')

      await publico.page.reload()
      await expect(contacto.getByRole('link', { name: 'Instagram' })).toHaveAttribute(
        'href',
        'https://instagram.com/gestora.e2e',
      )
    } finally {
      await publico.context.close()
    }
  })
})
