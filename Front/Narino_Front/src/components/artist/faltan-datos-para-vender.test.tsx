import { describe, expect, it } from 'vitest'
import { screen } from '@testing-library/react'

import { FaltanDatosParaVender } from '@/components/artist/faltan-datos-para-vender'
import { renderWithProviders } from '@/test/render'

const error = (missing: string[]) => ({
  isAxiosError: true,
  response: { status: 400, data: { detail: 'Para vender, primero completa tus datos.', missing } },
})

describe('FaltanDatosParaVender', () => {
  it('muestra el mensaje del backend y lleva a la sección que falta', () => {
    const { unmount } = renderWithProviders(<FaltanDatosParaVender error={error(['payout_account', 'shipping'])} />)
    expect(screen.getByRole('alert')).toHaveTextContent('Para vender, primero completa tus datos.')
    expect(screen.getByRole('link', { name: 'Completa tus datos para vender' })).toHaveAttribute('href', '/dashboard/profile#datos-de-pago')
    unmount()
    renderWithProviders(<FaltanDatosParaVender error={error(['shipping'])} />)
    expect(screen.getByRole('link', { name: 'Completa tus datos para vender' })).toHaveAttribute('href', '/dashboard/profile#envios')
  })

  it('otro error o ninguno: no muestra nada', () => {
    renderWithProviders(
      <>
        <FaltanDatosParaVender error={new Error('red')} />
        <FaltanDatosParaVender error={null} />
      </>,
    )
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
  })
})
