import { describe, it, expect } from 'vitest'

import { ACEPTA_PARA_CONTINUAR } from '@/components/legal/textos-legales'
import { getApiErrorMessage, getApiFieldErrors, getServerDetail, isEmailNotVerifiedError } from '@/utils/apiError'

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

describe('V-0037 (G): con legal_pending', () => {
  const porAceptar = axiosError({
    detail: 'Actualizamos los Términos y condiciones y la Política de privacidad. Acéptalos para continuar: si no ves cómo, entra en la web o actualiza la app.',
    code: 'legal_pending',
  })

  it('no repite el texto para las apps anteriores: la web ya abrió su ventana para aceptar', () => {
    expect(getApiErrorMessage(porAceptar)).toBe(ACEPTA_PARA_CONTINUAR)
    expect(getServerDetail(porAceptar)).toBe(ACEPTA_PARA_CONTINUAR)
    expect(ACEPTA_PARA_CONTINUAR).toBe('Acepta los términos y la política para continuar.')
  })

  it('otro código sigue con el detail del servidor', () => {
    const otro = axiosError({ detail: 'Elige cómo recibir tu obra antes de pagar.', code: 'delivery_required' })
    expect(getApiErrorMessage(otro)).toBe('Elige cómo recibir tu obra antes de pagar.')
    expect(getServerDetail(otro)).toBe('Elige cómo recibir tu obra antes de pagar.')
  })
})

describe('isEmailNotVerifiedError', () => {
  it('reconoce el rechazo del inicio de sesión por correo sin verificar', () => {
    expect(
      isEmailNotVerifiedError(axiosError({ non_field_errors: ['Debe verificar su email antes de iniciar sesión.'] })),
    ).toBe(true)
    expect(isEmailNotVerifiedError(axiosError({ detail: 'Debe verificar su correo antes de iniciar sesión.' }))).toBe(true)
  })

  it('usa primero el code estable del servidor, aunque el texto cambie', () => {
    expect(isEmailNotVerifiedError(axiosError({ code: 'email_not_verified', detail: 'Cuenta pendiente.' }))).toBe(true)
    expect(isEmailNotVerifiedError(axiosError({ code: 'otro', detail: 'Cuenta pendiente.' }))).toBe(false)
  })

  it('no confunde otros errores', () => {
    expect(isEmailNotVerifiedError(axiosError({ non_field_errors: ['Credenciales inválidas.'] }))).toBe(false)
    expect(isEmailNotVerifiedError(new Error('Debe verificar su email'))).toBe(false)
  })
})

describe('getApiFieldErrors', () => {
  it('toma el primer mensaje de cada campo y acepta textos sueltos', () => {
    expect(getApiFieldErrors(axiosError({ email: ['Ya existe un usuario con este correo.', 'otro'], phone: 'Teléfono inválido.', n: [3] }))).toEqual({
      email: 'Ya existe un usuario con este correo.',
      phone: 'Teléfono inválido.',
    })
  })

  it('sin errores por campo devuelve un objeto vacío', () => {
    expect(getApiFieldErrors(new Error('x'))).toEqual({})
    expect(getApiFieldErrors(axiosError('texto plano'))).toEqual({})
    expect(getApiFieldErrors(axiosError(['lista']))).toEqual({})
    expect(getApiFieldErrors(axiosError(null))).toEqual({})
  })
})
