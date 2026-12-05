import { avisosDe } from './support/api'
import { DEMO_PASSWORD } from './support/config'
import { subastaSinPagar } from './support/escenarios'
import { enviarWebhook, eventoFirmado } from './support/wompi'
import type { Page } from '@playwright/test'

import { expect, iniciarSesion, test } from './fixtures'

interface IniciarPago {
  reference: string
  amount_in_cents: number
}

/** Simula Wompi y guarda la respuesta del último `payments/initiate/`. */
async function capturarPagos(page: Page): Promise<() => IniciarPago> {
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
  return () => {
    if (!pago) throw new Error('No se capturó la respuesta de payments/initiate')
    return pago
  }
}

test.describe('Pago de subastas (#508)', () => {
  test('el ganador no paga y paga el segundo', async ({ page }) => {
    const escenario = subastaSinPagar(DEMO_PASSWORD)

    // A la artista se le avisó que el ganador no pagó
    const avisosArtista = await avisosDe({ email: escenario.artista, password: DEMO_PASSWORD })
    expect(avisosArtista.map((a) => a.type)).toContain('AUCTION_NOT_PAID')

    const ultimoPago = await capturarPagos(page)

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

    // V-0037: antes de pagar elige cómo recibirla. La artista solo deja recogerla: queda elegida sola y no suma envío
    await pedido.getByRole('link', { name: 'Elige cómo recibir tu obra' }).click()
    await expect(page.getByRole('radio', { name: /Recoger en persona/ })).toBeChecked()
    await page.getByRole('button', { name: 'Guardar la entrega' }).click()
    await expect(page.getByText('Guardamos la entrega. Ya puedes pagar.')).toBeVisible()
    await page.getByRole('button', { name: 'Pagar ahora' }).click()
    await expect(page.getByText('Wompi simulado')).toBeVisible()
    const pago = ultimoPago()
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

  test('revisión de #511: al ganador le rechazan el pago, la obra sigue reservada y reintenta', async ({ page }) => {
    const escenario = subastaSinPagar(DEMO_PASSWORD, { sinVencer: true })
    const ultimoPago = await capturarPagos(page)

    await iniciarSesion(page, { email: escenario.ganador, password: DEMO_PASSWORD })
    await page.goto('/orders')
    const pedido = page.locator('div.p-5').filter({ hasText: escenario.obra })
    await expect(pedido.getByText(/^Paga antes del /)).toBeVisible()
    const plazo = await pedido.getByText(/^Paga antes del /).textContent()

    // V-0037: elige la entrega antes de pagar
    await pedido.getByRole('link', { name: 'Elige cómo recibir tu obra' }).click()
    await page.getByRole('button', { name: 'Guardar la entrega' }).click()
    await expect(page.getByText('Guardamos la entrega. Ya puedes pagar.')).toBeVisible()
    await page.getByRole('button', { name: 'Pagar ahora' }).click()
    await expect(page.getByText('Wompi simulado')).toBeVisible()
    const primero = ultimoPago()
    expect(primero.amount_in_cents).toBe(20000000)

    const rechazado = eventoFirmado({
      id: `e2e-rechazo-${primero.reference}`,
      reference: primero.reference,
      status: 'DECLINED',
      amount_in_cents: primero.amount_in_cents,
    })
    expect((await enviarWebhook(rechazado)).status).toBe(200)

    // Le avisan que puede intentarlo de nuevo…
    await page.goto('/notifications')
    await expect(page.getByText('Tu pago fue rechazado. Puedes intentarlo de nuevo antes del').first()).toBeVisible()

    // …y en sus pedidos hay una orden nueva, por el mismo monto, con el mismo plazo y la entrega que ya eligió
    await page.goto('/orders')
    const porPagar = page
      .locator('div.p-5')
      .filter({ hasText: escenario.obra })
      .filter({ has: page.getByRole('button', { name: 'Pagar ahora' }) })
    await expect(porPagar).toHaveCount(1)
    await expect(porPagar.getByText(/^Paga antes del /)).toHaveText(plazo ?? '')
    await porPagar.getByRole('button', { name: 'Pagar ahora' }).click()
    await expect(page.getByText('Wompi simulado')).toBeVisible()
    const segundo = ultimoPago()
    expect(segundo.reference).not.toBe(primero.reference)
    expect(segundo.amount_in_cents).toBe(20000000)

    const aprobado = eventoFirmado({
      id: `e2e-reintento-${segundo.reference}`,
      reference: segundo.reference,
      status: 'APPROVED',
      amount_in_cents: segundo.amount_in_cents,
    })
    expect((await enviarWebhook(aprobado)).status).toBe(200)

    await page.goto('/orders')
    await expect(porPagar).toHaveCount(0)
    await expect(
      page.locator('div.p-5').filter({ hasText: escenario.obra }).getByText('Pagado', { exact: true }),
    ).toBeVisible()
  })
})
