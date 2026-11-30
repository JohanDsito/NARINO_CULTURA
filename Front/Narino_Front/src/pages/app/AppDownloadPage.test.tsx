import { describe, it, expect } from 'vitest'
import { render, screen } from '@testing-library/react'

import AppDownloadPage from '@/pages/app/AppDownloadPage'
import pkg from '../../../package.json'

describe('AppDownloadPage (V-0010)', () => {
  it('ofrece el APK de la última release, para Android 7.0 o superior, con la versión vigente', () => {
    render(<AppDownloadPage />)
    expect(screen.getByRole('heading', { level: 1, name: 'Descarga la app' })).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Descargar APK' })).toHaveAttribute(
      'href',
      'https://github.com/JohanDsito/NARINO_CULTURA/releases/latest/download/narino-cultura.apk',
    )
    expect(screen.getByText(`Para Android 7.0 o superior · Versión ${pkg.version}`)).toBeInTheDocument()
  })

  it('explica cómo instalarla y aclara que no hay versión para iOS ni está en Google Play', () => {
    render(<AppDownloadPage />)
    const pasos = screen.getAllByRole('listitem').map((li) => li.textContent)
    expect(pasos).toHaveLength(3)
    expect(pasos[1]).toContain('instale apps de origen desconocido')
    expect(pasos[2]).toContain('Instalar')
    expect(
      screen.getByText(/No hay versión para iOS y la app no está en Google Play/),
    ).toBeInTheDocument()
  })
})
