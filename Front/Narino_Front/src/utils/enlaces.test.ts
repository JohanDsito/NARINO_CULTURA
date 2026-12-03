import { describe, expect, it } from 'vitest'

import { enlaceValido, normalizarEnlace } from '@/utils/enlaces'

describe('enlaces de contacto y redes (#512)', () => {
  it('convierte @usuario en el enlace del perfil en cada red que lo admite', () => {
    expect(normalizarEnlace('instagram', ' @gestora.pasto ')).toBe('https://instagram.com/gestora.pasto')
    expect(normalizarEnlace('tiktok', '@gestora')).toBe('https://www.tiktok.com/@gestora')
    expect(normalizarEnlace('facebook', '@gestora')).toBe('https://facebook.com/gestora')
    expect(normalizarEnlace('youtube', '@canal')).toBe('https://www.youtube.com/@canal')
  })

  it('en el sitio web una @ no es un usuario: se trata como dirección', () => {
    expect(normalizarEnlace('website', '@algo')).toBe('https://@algo')
  })

  it('agrega https:// si falta y deja igual http y https', () => {
    expect(normalizarEnlace('website', 'narino.co')).toBe('https://narino.co')
    expect(normalizarEnlace('website', 'HTTP://narino.co')).toBe('HTTP://narino.co')
    expect(normalizarEnlace('instagram', 'https://instagram.com/x')).toBe('https://instagram.com/x')
  })

  it('vacío sigue vacío para poder quitar la red', () => {
    expect(normalizarEnlace('instagram', '   ')).toBe('')
  })

  it('valida enlaces http(s) con dominio y sin espacios', () => {
    expect(enlaceValido('')).toBe(true)
    expect(enlaceValido('https://narino.co/a')).toBe(true)
    expect(enlaceValido('https://no es')).toBe(false)
    expect(enlaceValido('https://localhost')).toBe(false)
    expect(enlaceValido('javascript:alert(1)')).toBe(false)
  })
})
