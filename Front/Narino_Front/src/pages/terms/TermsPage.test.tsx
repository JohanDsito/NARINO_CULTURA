import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

import { screen, within } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import { renderWithProviders } from '@/test/render'
import { PRIVACY_VERSION } from '@/pages/privacy/privacy-policy-content'

const getLegalInfo = vi.hoisted(() => vi.fn())
vi.mock('@/api/legal.api', () => ({ getLegalInfo }))

import TermsPage, { SIN_COMISION } from './TermsPage'
import { conComision, TERMS } from './terms-content'

const info = (commission_percent: string) => ({ terms_version: '1.0', privacy_policy_version: '1.7', commission_percent })

describe('Términos y condiciones (V-0037, G)', () => {
  beforeEach(() => vi.clearAllMocks())

  it('muestra la versión, la fecha y las 15 secciones numeradas', async () => {
    getLegalInfo.mockResolvedValueOnce(info('0'))
    renderWithProviders(<TermsPage />)
    expect(screen.getByRole('heading', { level: 1, name: 'Términos y condiciones' })).toBeInTheDocument()
    expect(screen.getByText(/Versión 1\.0 · 4 de diciembre de 2026/)).toBeInTheDocument()
    expect(TERMS.sections).toHaveLength(15)
    TERMS.sections.forEach((s, i) => {
      expect(screen.getByRole('heading', { level: 2, name: `${i + 1}. ${s.title}` })).toBeInTheDocument()
    })
    expect(screen.getByText(TERMS.intro)).toBeInTheDocument()
  })

  it('dice la comisión de hoy que manda el backend, en el §2 y en el §11', async () => {
    getLegalInfo.mockResolvedValueOnce(info('2.5'))
    renderWithProviders(<TermsPage />)
    const quienVende = screen.getByRole('region', { name: '2. Quién vende y qué hace la plataforma' })
    expect(
      await within(quienVende).findByText(/^Hoy la comisión es de 2,5 % del precio de la obra; el envío no paga comisión\./),
    ).toBeInTheDocument()
    const siVendes = screen.getByRole('region', { name: '11. Si vendes' })
    expect(within(siVendes).getByText(/^Hoy la comisión es de 2,5 %/)).toBeInTheDocument()
    expect(screen.queryByText(/\{comision\}/)).not.toBeInTheDocument()
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
  })

  it('con una comisión de 0 no habla de descontarla, en el §2 ni en el §11', async () => {
    getLegalInfo.mockResolvedValueOnce(info('0'))
    renderWithProviders(<TermsPage />)
    const quienVende = screen.getByRole('region', { name: '2. Quién vende y qué hace la plataforma' })
    expect(await within(quienVende).findByText(TERMS.commission_zero)).toBeInTheDocument()
    const siVendes = screen.getByRole('region', { name: '11. Si vendes' })
    expect(within(siVendes).getByText(TERMS.commission_zero)).toBeInTheDocument()
    expect(TERMS.commission_zero).toMatch(/^Hoy no cobramos comisión: el artista recibe el precio completo de la obra/)
    expect(screen.queryByText(/0 %/)).not.toBeInTheDocument()
    expect(screen.queryByText(/Se descuenta/)).not.toBeInTheDocument()
  })

  it('una comisión que no es un número no se toma por 0', () => {
    expect(conComision('Hoy la comisión es de {comision} %.', 'x')).toBe('Hoy la comisión es de x %.')
    expect(conComision('Sin cifra.', '0')).toBe('Sin cifra.')
  })

  it('mientras la consulta, no inventa un número; si falla, lo dice', async () => {
    getLegalInfo.mockRejectedValueOnce(new Error('sin red'))
    renderWithProviders(<TermsPage />)
    expect(screen.getAllByText(/^Hoy la comisión es de … %/)).toHaveLength(2)
    expect(await screen.findByRole('alert')).toHaveTextContent(SIN_COMISION)
  })

  it('el correo de contacto es un enlace', async () => {
    getLegalInfo.mockResolvedValueOnce(info('0'))
    renderWithProviders(<TermsPage />)
    const enlaces = screen.getAllByRole('link', { name: 'narinocultura@gmail.com' })
    expect(enlaces.length).toBeGreaterThanOrEqual(2)
    enlaces.forEach((a) => expect(a).toHaveAttribute('href', 'mailto:narinocultura@gmail.com'))
  })

  it('las versiones son las vigentes del backend', () => {
    const settings = readFileSync(
      resolve(__dirname, '../../../../../Backend/narinocultura_backend/config/settings/base.py'),
      'utf8',
    )
    expect(settings).toContain(`TERMS_VERSION = "${TERMS.version}"`)
    expect(settings).toContain(`PRIVACY_POLICY_VERSION = "${PRIVACY_VERSION}"`)
  })
})
