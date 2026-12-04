import { expect, type Page } from '@playwright/test'

import { iniciarSesion } from '../fixtures'
import { crearObraDisponible, vaciarCarrito } from './api'
import { BUYER } from './config'
import { enviarWebhook, eventoFirmado } from './wompi'

interface IniciarPago {
  reference: string
  amount_in_cents: number
}

/**
 * Compra una obra con el checkout local, para recoger en persona, y confirma el pago con el webhook firmado de las
 * pruebas. Devuelve la obra y la orden.
 */
export async function comprarObraYConfirmarPago(page: Page) {
  const obra = await crearObraDisponible()
  await vaciarCarrito(BUYER)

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

  await iniciarSesion(page, BUYER)
  await page.goto(`/artworks/${obra.id}`)
  await page.getByRole('button', { name: 'Agregar al carrito' }).click()
  await expect(page.getByText('Obra agregada al carrito')).toBeVisible()
  await page.goto('/checkout')
  await expect(page.getByText(obra.title, { exact: true })).toBeVisible()
  await page.getByRole('radio', { name: /Recoger en persona/ }).check()
  await page.getByRole('button', { name: 'Pagar con Wompi' }).click()
  await expect(page.getByRole('heading', { name: 'Wompi simulado' })).toBeVisible()

  if (!pago) throw new Error('No se capturó la respuesta de payments/initiate')
  const aprobado = eventoFirmado({
    id: `e2e-liquidacion-${pago.reference}`,
    reference: pago.reference,
    status: 'APPROVED',
    amount_in_cents: pago.amount_in_cents,
  })
  expect((await enviarWebhook(aprobado)).status).toBe(200)

  return { ...obra, orden: pago.reference }
}
