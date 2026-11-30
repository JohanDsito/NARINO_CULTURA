import { describe, it, expect } from 'vitest'

import { PORTFOLIO_ACCEPT, portfolioFileError } from './portfolio-file'

const MB = 1024 * 1024
function archivo(type: string, size: number) {
  const file = new File(['x'], 'a', { type })
  Object.defineProperty(file, 'size', { value: size })
  return file
}

describe('portfolioFileError', () => {
  it('acepta fotos de hasta 10 MB y videos de hasta 50 MB', () => {
    expect(portfolioFileError(archivo('image/jpeg', 10 * MB))).toBeNull()
    expect(portfolioFileError(archivo('video/quicktime', 50 * MB))).toBeNull()
  })

  it('rechaza lo que pesa más, con el mismo texto del servidor', () => {
    expect(portfolioFileError(archivo('image/png', 10 * MB + 1))).toBe('La imagen no puede pesar más de 10 MB.')
    expect(portfolioFileError(archivo('video/webm', 50 * MB + 1))).toBe('El video no puede pesar más de 50 MB.')
  })

  it('rechaza otros formatos', () => {
    expect(portfolioFileError(archivo('application/pdf', 1))).toBe(
      'El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).',
    )
  })

  it('el selector de archivos ofrece los mismos formatos', () => {
    expect(PORTFOLIO_ACCEPT).toBe('image/jpeg,image/png,image/webp,image/heic,video/mp4,video/quicktime,video/webm')
  })
})
