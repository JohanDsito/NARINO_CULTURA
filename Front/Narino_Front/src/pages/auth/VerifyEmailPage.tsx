import { useEffect, useState } from 'react'
import { Link, useSearchParams } from 'react-router-dom'

import { verifyEmail } from '@/api/auth.api'
import { AuthPageLayout } from '@/components/auth/auth-page-layout'
import { Button } from '@/components/ui/button'
import { TEXTOS_CUENTA } from '@/constants/textos-cuenta'
import { getApiErrorMessage } from '@/utils/apiError'

type VerificationStatus = 'loading' | 'success' | 'error'

export default function VerifyEmailPage() {
  const [params] = useSearchParams()
  const token = params.get('token')

  const [status, setStatus] = useState<VerificationStatus>(() => {
    return token ? 'loading' : 'error'
  })
  const [message, setMessage] = useState<string>(() => {
    return token
      ? TEXTOS_CUENTA.verificandoCorreo
      : TEXTOS_CUENTA.sinEnlaceDeVerificacion
  })

  useEffect(() => {
    if (!token) return

    let mounted = true

    void verifyEmail(token)
      .then((data) => {
        if (!mounted) return
        setStatus('success')
        setMessage(data.message)
      })
      .catch((error: unknown) => {
        if (!mounted) return
        setStatus('error')
        setMessage(getApiErrorMessage(error))
      })

    return () => {
      mounted = false
    }
  }, [token])

  const title =
    status === 'loading'
      ? 'Verificando correo'
      : status === 'success'
        ? 'Correo verificado'
        : 'No fue posible verificar el correo'

  return (
    <AuthPageLayout
      kicker="Verificación del correo"
      title={title}
      footer={
        <Link to="/" className="inline-block text-sm font-medium text-azul hover:underline">
          Volver al inicio
        </Link>
      }
    >
      <div className="space-y-6">
        <p className="text-center text-text-secondary">{message}</p>
        {status === 'success' ? (
          // El enlace se abre en el navegador si el celular no tiene la app (o la tiene en una versión anterior)
          <p className="text-center text-sm text-text-secondary">
            Si te registraste en la app del celular, ábrela e inicia sesión allí con tu correo y contraseña.
          </p>
        ) : null}
        <Button asChild className="w-full">
          <Link to="/login">Ir a iniciar sesión</Link>
        </Button>
      </div>
    </AuthPageLayout>
  )
}
