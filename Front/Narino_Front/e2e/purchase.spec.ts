import { BUYER } from './support/config'
import { agregarAlCarrito, crearObraDisponible, vaciarCarrito } from './support/api'
import { eventoFirmado, enviarWebhook } from './support/wompi'
import { expect, iniciarSesion, test } from './fixtures'

interface IniciarPago {
  reference: string
  amount_in_cents: number
  public_key: string
  transaction_id: string
}

test.describe('Compra con Wompi simulado', () => {
  test('catálogo, carrito, pago y orden pagada tras el webhook firmado', async ({ page }) => {
    const obra = await crearObraDisponible(250000)
    // El correo de una cuenta nueva debe verificarse antes de entrar: se usa el comprador sembrado
    await vaciarCarrito(BUYER)

    // Wompi nunca se contacta: el Web Checkout se reemplaza por una página local
    let urlCheckout = ''
    await page.route('https://checkout.wompi.co/**', (route) => {
      urlCheckout = route.request().url()
      return route.fulfill({ contentType: 'text/html', body: '<h1>Wompi simulado</h1>' })
    })

    await iniciarSesion(page, BUYER)

    // Catálogo -> detalle
    await page.goto('/artworks')
    await page.getByPlaceholder('Buscar obras').fill(obra.title)
    await page.getByRole('link', { name: new RegExp(obra.title) }).click()
    await expect(page.getByRole('heading', { name: obra.title })).toBeVisible()

    // Detalle -> carrito
    await page.getByRole('button', { name: 'Agregar al carrito' }).click()
    await expect(page.getByText('Obra agregada al carrito')).toBeVisible()

    // Carrito -> entrega -> pago. El comprador sembrado vive en Pasto, como la artista: el envío es local ($8.000)
    await page.goto('/checkout')
    await expect(page.getByText(obra.title, { exact: true })).toBeVisible()
    await expect(page.getByLabel('¿A dónde te la enviamos?')).toHaveValue(/.+/)
    await page.getByRole('radio', { name: /Envío por transportadora/ }).check()
    await expect(page.getByText('Mismo municipio del artista')).toBeVisible()
    // El front navega a Wompi apenas responde initiate: el cuerpo se copia dentro de la ruta, antes de que se pierda
    let pago: IniciarPago | undefined
    await page.route('**/api/v1/payments/initiate/', async (route) => {
      const respuesta = await route.fetch()
      expect(respuesta.status()).toBe(201)
      pago = (await respuesta.json()) as IniciarPago
      await route.fulfill({ response: respuesta })
    })
    await page.getByRole('button', { name: 'Pagar con Wompi' }).click()

    await expect(page.getByText('Wompi simulado')).toBeVisible()
    if (!pago) throw new Error('No se capturó la respuesta de payments/initiate')
    expect(urlCheckout).toContain(`reference=${pago.reference}`)
    expect(urlCheckout).toContain('public-key=pub_test_e2e')
    expect(pago.amount_in_cents).toBe(25800000)

    // Un webhook con firma falsa se rechaza y la orden sigue pendiente
    const falso = eventoFirmado(
      { id: `e2e-tx-${pago.reference}`, reference: pago.reference, status: 'APPROVED', amount_in_cents: pago.amount_in_cents },
      'secreto_equivocado',
    )
    expect((await enviarWebhook(falso)).status).toBe(401)

    // El webhook firmado con el secreto de la prueba confirma el pago
    const aprobado = eventoFirmado({
      id: `e2e-tx-${pago.reference}`,
      reference: pago.reference,
      status: 'APPROVED',
      amount_in_cents: pago.amount_in_cents,
    })
    expect((await enviarWebhook(aprobado)).status).toBe(200)

    // Wompi devuelve a la persona a la URL de retorno que armó el front (/payment/return/<orden>), que consulta la
    // orden y, ya pagada, lo confirma
    const coincidencia = /redirect-url=([^&]+)/.exec(urlCheckout)
    expect(coincidencia).not.toBeNull()
    const retorno = new URL(decodeURIComponent(coincidencia![1])).pathname
    expect(retorno).toBe(`/payment/return/${pago.reference}`)
    await page.goto(retorno)
    await expect(page.getByRole('heading', { name: '¡Pago confirmado!' })).toBeVisible()
    await page.getByRole('link', { name: 'Ver mis pedidos' }).click()

    await expect(page.getByRole('heading', { name: 'Mis pedidos' })).toBeVisible()
    // La cuenta sembrada acumula pedidos de corridas anteriores: se mira solo la tarjeta de esta obra
    const pedido = page.locator('div.p-5').filter({ hasText: obra.title })
    await expect(pedido.getByText('Pagado', { exact: true })).toBeVisible()

    // En el detalle, la entrega: por despachar, con la dirección que se eligió
    await pedido.getByRole('link', { name: 'Ver detalle' }).click()
    const entrega = page.getByRole('region', { name: 'Entrega' })
    await expect(entrega.getByText('Por despachar')).toBeVisible()
    await expect(entrega.getByText(/Calle 18 # 25-30/)).toBeVisible()
  })

  test('un pago rechazado devuelve la obra al carrito y lo avisa', async ({ page }) => {
    const obra = await crearObraDisponible(180000)
    await vaciarCarrito(BUYER)
    await agregarAlCarrito(BUYER, obra.id)
    await page.route('https://checkout.wompi.co/**', (route) =>
      route.fulfill({ contentType: 'text/html', body: '<h1>Wompi simulado</h1>' }),
    )
    let pago: IniciarPago | undefined
    await page.route('**/api/v1/payments/initiate/', async (route) => {
      const respuesta = await route.fetch()
      pago = (await respuesta.json()) as IniciarPago
      await route.fulfill({ response: respuesta })
    })

    await iniciarSesion(page, BUYER)
    await page.goto('/checkout')
    await page.getByRole('radio', { name: /Recoger en persona/ }).check()
    await page.getByRole('button', { name: 'Pagar con Wompi' }).click()
    await expect(page.getByText('Wompi simulado')).toBeVisible()
    if (!pago) throw new Error('No se capturó la respuesta de payments/initiate')

    // El banco rechaza el PSE: la orden se cancela y la obra vuelve al carrito
    const rechazado = eventoFirmado({
      id: `e2e-tx-${pago.reference}`,
      reference: pago.reference,
      status: 'DECLINED',
      amount_in_cents: pago.amount_in_cents,
      payment_method_type: 'PSE',
    })
    expect((await enviarWebhook(rechazado)).status).toBe(200)

    await page.goto('/checkout')
    await expect(page.getByText(obra.title, { exact: true })).toBeVisible()
    await page.goto('/notifications')
    await expect(page.getByText('Tu pago no se completó').first()).toBeVisible()
    await expect(page.getByText(new RegExp(`Volvió a tu carrito «${obra.title}»`))).toBeVisible()
    await vaciarCarrito(BUYER)
  })
})
