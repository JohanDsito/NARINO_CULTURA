import { API_URL, DEMO_PASSWORD } from './support/config'
import { compraDePrueba } from './support/escenarios'
import { enviarWebhook, eventoFirmado } from './support/wompi'

import { expect, iniciarSesion, test } from './fixtures'

interface IniciarPago {
  reference: string
  amount_in_cents: number
}

interface EstadoDelPiloto {
  tasks: { id: string; status: string }[]
}

test.describe('Compra de prueba del piloto (V-0037, I)', () => {
  test('sin dirección: se recoge en el punto de prueba y la T5 se cumple al pagar', async ({ page }) => {
    const escenario = compraDePrueba(DEMO_PASSWORD)
    await page.addInitScript((codigo) => {
      localStorage.setItem('nc-piloto', JSON.stringify({ state: { codigo }, version: 0 }))
    }, escenario.codigo)
    // En el piloto Wompi se abre en otra pestaña (V-0036): se simula en todo el contexto
    await page.context().route('https://checkout.wompi.co/**', (route) =>
      route.fulfill({ contentType: 'text/html', body: '<h1>Wompi simulado</h1>' }),
    )
    let pago: IniciarPago | undefined
    await page.route('**/api/v1/payments/initiate/', async (route) => {
      const respuesta = await route.fetch()
      expect(respuesta.status()).toBe(201)
      pago = (await respuesta.json()) as IniciarPago
      await route.fulfill({ response: respuesta })
    })

    await iniciarSesion(page, { email: escenario.participante, password: DEMO_PASSWORD })
    await page.goto(`/artworks/${escenario.obra.id}`)
    await page.getByRole('button', { name: 'Agregar al carrito' }).click()
    await expect(page.getByText('Obra agregada al carrito')).toBeVisible()

    // El paso de entrega: desde que se abre hasta que deja pagar, sin tocar nada. La cuenta es nueva y no tiene
    // direcciones, y no se le pide ninguna: recoger en persona es la única forma y queda elegida sola
    const inicio = performance.now()
    await page.goto('/checkout')
    const pagar = page.getByRole('button', { name: 'Pagar con Wompi' })
    await expect(pagar).toBeEnabled()
    const pasoDeEntrega = performance.now() - inicio
    test.info().annotations.push({ type: 'paso de entrega (ms)', description: pasoDeEntrega.toFixed(1) })
    console.log(`Paso de entrega de la T5: ${pasoDeEntrega.toFixed(1)} ms, sin ningún toque`)
    await expect(page.getByRole('radio', { name: /Recoger en persona/ })).toBeChecked()
    await expect(page.getByText('Las obras de prueba del piloto se recogen en persona.')).toBeVisible()
    await expect(page.getByText('Obra de prueba del piloto: no se entrega nada.')).toBeVisible()
    await expect(page.getByLabel('¿A dónde te la enviamos?')).toHaveCount(0)
    await expect(page.getByRole('button', { name: 'Agregar dirección' })).toHaveCount(0)

    const pestanaDeWompi = page.waitForEvent('popup')
    await pagar.click()
    await expect((await pestanaDeWompi).getByText('Wompi simulado')).toBeVisible()
    if (!pago) throw new Error('No se capturó la respuesta de payments/initiate')
    expect(pago.amount_in_cents).toBe(25000000)
    const aprobado = eventoFirmado({
      id: `e2e-tx-${pago.reference}`,
      reference: pago.reference,
      status: 'APPROVED',
      amount_in_cents: pago.amount_in_cents,
    })
    expect((await enviarWebhook(aprobado)).status).toBe(200)

    // La T5 se sigue detectando al pagar
    const estado = (await (await fetch(`${API_URL}/api/v1/pilot/${escenario.codigo}/`)).json()) as EstadoDelPiloto
    expect(estado.tasks.find((t) => t.id === 'T5')?.status).toBe('terminada')

    // La franja sigue en la pestaña de la plataforma, que ya está en la vuelta del pago. En el detalle, la entrega solo
    // dice que no se entrega nada: sin punto de entrega, código ni «Recibí mi obra»
    await expect(page).toHaveURL(new RegExp(`/payment/return/${pago.reference}`))
    await expect(page.getByRole('heading', { name: '¡Pago confirmado!' })).toBeVisible()
    await page.goto(`/orders/${pago.reference}`)
    const entrega = page.getByRole('region', { name: 'Entrega' })
    await expect(entrega.getByText('Obra de prueba del piloto: no se entrega nada.')).toBeVisible()
    await expect(entrega.getByText(/Punto de prueba/)).toHaveCount(0)
    await expect(entrega.getByRole('button')).toHaveCount(0)
  })
})
