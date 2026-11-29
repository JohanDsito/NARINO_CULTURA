import { describe, it, expect } from 'vitest'

import { getApiErrorMessage, getServerDetail } from '@/utils/apiError'

function axiosError(data: unknown) {
  return {
    isAxiosError: true,
    response: {
      data,
    },
  }
}

describe('getApiErrorMessage', () => {
  it('returns plain string API errors', () => {
    expect(
      getApiErrorMessage(
        axiosError('Error directo'),
      ),
    ).toBe('Error directo')
  })

  it('returns detail from API error objects', () => {
    expect(
      getApiErrorMessage(
        axiosError({
          detail: 'Token inválido',
        }),
      ),
    ).toBe('Token inválido')
  })

  it('returns first string field from API error objects', () => {
    expect(
      getApiErrorMessage(
        axiosError({
          email: 'Email inválido',
        }),
      ),
    ).toBe('Email inválido')
  })

  it('returns first string from array field errors', () => {
    expect(
      getApiErrorMessage(
        axiosError({
          password: ['Muy corta'],
        }),
      ),
    ).toBe('Muy corta')
  })

  it('returns Error messages and generic fallback', () => {
    expect(
      getApiErrorMessage(
        new Error('Falló'),
      ),
    ).toBe('Falló')

    expect(
      getApiErrorMessage(null),
    ).toBe(
      'Ocurrió un error inesperado.',
    )
  })
})

describe('getServerDetail', () => {
  it('devuelve el detail del servidor', () => {
    expect(getServerDetail(axiosError({ detail: 'Hay un pago en curso.' }))).toBe('Hay un pago en curso.')
  })

  it('devuelve null si no hay detail de texto o no es un error de la API', () => {
    expect(getServerDetail(axiosError({ detail: 5 }))).toBeNull()
    expect(getServerDetail(axiosError('texto'))).toBeNull()
    expect(getServerDetail({ isAxiosError: true })).toBeNull()
    expect(getServerDetail(new Error('x'))).toBeNull()
  })
})
