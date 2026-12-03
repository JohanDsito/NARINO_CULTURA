import { avisosDe } from './support/api'
import { DEMO_PASSWORD } from './support/config'
import { subastaSinPagar } from './support/escenarios'
import { enviarWebhook, eventoFirmado } from './support/wompi'
import { expect, iniciarSesion, test } from './fixtures'

interface IniciarPago {
  reference: string
  amount_in_cents: number
}

test.describe('Pago de subastas (#508)', () => {
  test('el ganador no paga y paga el segundo', async ({ page }) => {
    const escenario = subastaSinPagar(DEMO_PASSWORD)

    // A la artista se le avisó que el ganador no pagó
    const avisosArtista = await avisosDe({ email: escenario.artista, password: DEMO_PASSWORD })
    expect(avisosArtista.map((a) => a.type)).toContain('AUCTION_NOT_PAID')

    await page.route('https://checkout.wompi.co/**', (route) =>
      route.fulfill({ contentType: 'text/html', body: '<h1>Wompi simulado</h1>' }),
    )
    let pago: IniciarPago | undefined
    await page.route('**/api/v1/payments/initiate/', async (route) => {
      const respuesta = await route.fetch()
      expect(respuesta.status()).toBe(201)
      pago = (await respuesta.json()) as IniciarPago
      await route.fulfill({ response: respuesta })
    })

    // Quien hizo la segunda mejor puja recibe la oferta…
    await iniciarSesion(page, { email: escenario.segundo, password: DEMO_PASSWORD })
    await page.goto('/notifications')
    await expect(page.getByText('Te ofrecemos una obra').first()).toBeVisible()
    await expect(page.getByText(new RegExp(`«${escenario.obra}»`)).first()).toBeVisible()

    // …y la ve en sus pedidos, con la opción de rechazarla, por el monto de su puja
    await page.goto('/orders')
    const pedido = page.locator('div.p-5').filter({ hasText: escenario.obra })
    await expect(pedido.getByText('Oferta por tu puja')).toBeVisible()
    await expect(pedido.getByRole('button', { name: 'No me interesa' })).toBeVisible()
    await pedido.getByRole('button', { name: 'Pagar ahora' }).click()
    await expect(page.getByText('Wompi simulado')).toBeVisible()
    if (!pago) throw new Error('No se capturó la respuesta de payments/initiate')
    expect(pago.amount_in_cents).toBe(15000000)

    const aprobado = eventoFirmado({
      id: `e2e-segundo-${pago.reference}`,
      reference: pago.reference,
      status: 'APPROVED',
      amount_in_cents: pago.amount_in_cents,
    })
    expect((await enviarWebhook(aprobado)).status).toBe(200)

    // Pagada, deja de ser una oferta
    await page.goto('/orders')
    await expect(pedido.getByText('Pagado', { exact: true })).toBeVisible()
    await expect(pedido.getByText('Oferta por tu puja')).toHaveCount(0)
    await expect(pedido.getByRole('button', { name: 'No me interesa' })).toHaveCount(0)
  })
})
