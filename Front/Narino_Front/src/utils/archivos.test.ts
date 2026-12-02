import { describe, expect, it } from 'vitest'

import { AFICHE, errorDeArchivo, IMAGEN, VIDEO } from '@/utils/archivos'

const MB = 1024 * 1024

function archivo(type: string, size: number) {
  const file = new File(['x'], 'archivo', { type })
  Object.defineProperty(file, 'size', { value: size })
  return file
}

describe('errorDeArchivo', () => {
  it('acepta cada formato de imagen hasta su tope justo', () => {
    for (const type of IMAGEN.accept.split(',')) expect(errorDeArchivo(archivo(type, 10 * MB), [IMAGEN])).toBeNull()
  })

  it('con una sola regla, lo que pasa el tope se rechaza por el peso, sea lo que sea (como el backend)', () => {
    expect(errorDeArchivo(archivo('application/pdf', 5 * MB + 1), [AFICHE])).toBe('El afiche no puede pesar más de 5 MB.')
    expect(errorDeArchivo(archivo('application/pdf', 1), [AFICHE])).toBe(
      'El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.',
    )
  })

  it('con varias reglas, primero el tipo y luego su tope; sin mensaje propio, el de la primera regla', () => {
    expect(errorDeArchivo(archivo('video/mp4', 20 * MB), [IMAGEN, VIDEO])).toBeNull()
    expect(errorDeArchivo(archivo('image/png', 20 * MB), [IMAGEN, VIDEO])).toBe('La imagen no puede pesar más de 10 MB.')
    expect(errorDeArchivo(archivo('image/gif', 1), [IMAGEN, VIDEO])).toBe('La imagen debe ser JPEG, PNG, WebP o HEIC.')
    expect(errorDeArchivo(archivo('image/gif', 1), [IMAGEN, VIDEO], 'Otro mensaje.')).toBe('Otro mensaje.')
  })
})
