import { ADMIN, ARTIST, unico } from './support/config'
import { expect, iniciarSesion, nuevaSesion, test } from './fixtures'
import { venceLaRetencion } from './support/escenarios'
import { comprarObraYConfirmarPago } from './support/liquidaciones'

test.describe('Liquidaciones a artistas', () => {
  test('una compra pagada se liquida y el artista recibe el aviso de la transferencia', async ({ browser }) => {
    const artista = await nuevaSesion(browser)
    const comprador = await nuevaSesion(browser)
    const administrador = await nuevaSesion(browser)
    const referenciaTransferencia = unico('Transferencia E2E')

    try {
      // El artista registra la cuenta a la que la plataforma le transferirá sus ventas.
      await iniciarSesion(artista.page, ARTIST)
      await artista.page.goto('/dashboard/profile')
      const datosDePago = artista.page.getByRole('form', { name: 'Datos de pago' })
      await expect(datosDePago).toBeVisible()
      await datosDePago.getByLabel('Titular').fill('Artista E2E')
      await datosDePago.getByLabel('Tipo de documento').selectOption('CC')
      await datosDePago.getByLabel('Número de documento').fill('1085001234')
      await datosDePago.getByLabel('¿Dónde recibes el pago?').selectOption('BANCO')
      await datosDePago.getByLabel('Banco').fill('Bancolombia')
      await datosDePago.getByLabel('Tipo de cuenta').selectOption('AHORROS')
      await datosDePago.getByLabel('Número de cuenta').fill('00001234')
      await datosDePago.getByRole('button', { name: 'Guardar datos de pago' }).click()
      await expect(artista.page.getByText('Guardamos tus datos de pago.')).toBeVisible()

      // El comprador paga una obra del artista, para recogerla, con el webhook Wompi firmado del entorno e2e.
      const obra = await comprarObraYConfirmarPago(comprador.page)

      // Mientras no se entrega, el pago queda retenido; la cuenta nunca se muestra completa en este resumen.
      await artista.page.goto('/dashboard/payouts')
      await expect(artista.page.getByRole('heading', { name: 'Mis pagos' })).toBeVisible()
      await expect(artista.page.getByText(/Te transferimos a Bancolombia •••• 1234/)).toBeVisible()
      const liquidacionArtista = artista.page
        .getByRole('list', { name: 'Liquidaciones' })
        .getByRole('listitem')
        .filter({ hasText: obra.title })
      await expect(liquidacionArtista.getByText('Retenida', { exact: true })).toBeVisible()

      // El artista la tiene lista; el comprador la recoge y le muestra su código de entrega.
      await artista.page.goto('/dashboard/sales')
      const pedido = artista.page.getByRole('listitem').filter({ hasText: obra.title })
      await pedido.getByRole('button', { name: 'Marcar como «Lista para recoger»' }).click()
      await expect(artista.page.getByText('Le avisamos al comprador que puede recoger su obra.')).toBeVisible()
      await comprador.page.goto(`/orders/${obra.orden}`)
      const codigo = await comprador.page
        .getByRole('region', { name: 'Entrega' })
        .locator('p', { hasText: 'Código de entrega' })
        .locator('strong')
        .textContent()
      expect(codigo).toMatch(/^[A-Z0-9]{6}$/)
      await pedido.getByLabel(/Código de entrega/).fill(codigo!)
      await pedido.getByRole('button', { name: 'Confirmar entrega' }).click()
      await expect(artista.page.getByText('Listo: registramos la entrega.')).toBeVisible()

      // Pasan los días del retracto (la tarea programada lo libera) y queda por pagar.
      expect(venceLaRetencion(obra.orden)).toBe(1)
      await artista.page.goto('/dashboard/payouts')
      await expect(liquidacionArtista.getByText('Por pagar', { exact: true })).toBeVisible()

      // El administrador registra la transferencia de esa liquidación.
      await iniciarSesion(administrador.page, ADMIN)
      await administrador.page.goto('/admin/payouts')
      await expect(administrador.page.getByRole('heading', { name: 'Pagos a artistas' })).toBeVisible()
      const liquidacionAdmin = administrador.page
        .getByRole('list', { name: 'Liquidaciones' })
        .getByRole('listitem')
        .filter({ hasText: obra.title })
      await expect(liquidacionAdmin.getByText('Por pagar', { exact: true })).toBeVisible()
      await liquidacionAdmin.getByRole('button', { name: 'Marcar pagada' }).click()
      const formulario = liquidacionAdmin.getByRole('form')
      await formulario.getByLabel('Referencia de la transferencia').fill(referenciaTransferencia)
      await formulario.getByRole('button', { name: 'Guardar', exact: true }).click()
      await expect(administrador.page.getByText(/Registramos el pago a/)).toBeVisible()
      await administrador.page.getByRole('button', { name: 'Pagadas' }).click()
      const liquidacionPagadaAdmin = administrador.page
        .getByRole('list', { name: 'Liquidaciones' })
        .getByRole('listitem')
        .filter({ hasText: obra.title })
      await expect(liquidacionPagadaAdmin).toContainText(referenciaTransferencia)

      // El artista ve la fecha, la referencia y el aviso que deja la transferencia.
      await artista.page.reload()
      const liquidacionPagadaArtista = artista.page
        .getByRole('list', { name: 'Liquidaciones' })
        .getByRole('listitem')
        .filter({ hasText: obra.title })
      await expect(liquidacionPagadaArtista.getByText('Pagada', { exact: true })).toBeVisible()
      await expect(liquidacionPagadaArtista).toContainText(/Te pagamos el \d{1,2} de [a-z]+ de \d{4}/)
      await expect(liquidacionPagadaArtista).toContainText(referenciaTransferencia)

      await artista.page.goto('/notifications')
      const aviso = artista.page
        .getByRole('listitem')
        .filter({ hasText: 'Te pagamos una venta' })
        .filter({ hasText: referenciaTransferencia })
      await expect(aviso).toBeVisible()
    } finally {
      await artista.context.close()
      await comprador.context.close()
      await administrador.context.close()
    }
  })
})
