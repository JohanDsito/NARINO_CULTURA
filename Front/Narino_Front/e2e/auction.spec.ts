import { ADMIN, BUYER } from './support/config'
import { precioActual, pujaMinima, subastaActiva } from './support/api'
import { expect, iniciarSesion, nuevaSesion, test } from './fixtures'

test.describe('Subasta en tiempo real', () => {
  test('una puja de una persona se ve en vivo en otra sesión por WebSocket', async ({ browser }) => {
    const subasta = await subastaActiva()
    const sala = `/auctions/${subasta.id}`

    const observadora = await nuevaSesion(browser)
    const postora = await nuevaSesion(browser)
    try {
      // Sesión B (admin) solo mira la sala
      await iniciarSesion(observadora.page, ADMIN)
      await observadora.page.goto(sala)
      await expect(observadora.page.getByText('En tiempo real')).toBeVisible()

      // Sesión A (comprador) puja
      await iniciarSesion(postora.page, BUYER)
      await postora.page.goto(sala)
      await expect(postora.page.getByText('En tiempo real')).toBeVisible()

      // Por encima de la puja mínima (el precio actual más el 5 %), redondeada a miles como la escribiría alguien
      const monto = Math.ceil((await pujaMinima(subasta.id)) / 1000) * 1000 + 10000
      await postora.page.locator('input[type="number"]').fill(String(monto))
      await postora.page.getByRole('button', { name: 'Pujar' }).click()
      await expect(postora.page.getByText('Puja registrada exitosamente')).toBeVisible()

      // B ve la puja sin recargar: llega por el WebSocket
      await expect(observadora.page.getByText('Pujas recientes')).toBeVisible({ timeout: 15_000 })
      // La puja queda en la lista (el aviso "Nueva puja" es un toast que desaparece solo a los pocos
      // segundos: en un navegador lento ya no está cuando la prueba llega a mirarlo).
      const montoConSeparadores = String(monto).replace(/\B(?=(\d{3})+(?!\d))/g, '[.,\\s]?')
      await expect(
        observadora.page.locator('h3', { hasText: 'Pujas recientes' }).locator('xpath=following-sibling::div[1]/div[1]'),
      ).toContainText(new RegExp(montoConSeparadores))
      expect(await precioActual(subasta.id)).toBe(monto)
    } finally {
      await observadora.context.close()
      await postora.context.close()
    }
  })
})
