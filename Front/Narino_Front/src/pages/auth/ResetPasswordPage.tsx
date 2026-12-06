import { useEffect, useState } from 'react'
import { useLocation, useNavigate, useSearchParams } from 'react-router-dom'

import { AuthPageLayout } from '@/components/auth/auth-page-layout'
import { ResetPasswordForm } from '@/components/auth/reset-password-form'
import { VolverAlLogin } from '@/components/auth/volver-al-login'
import { TEXTOS_CUENTA } from '@/constants/textos-cuenta'

export default function ResetPasswordPage() {
  const [params] = useSearchParams()
  const { pathname } = useLocation()
  const navigate = useNavigate()
  // El código del enlace del correo se guarda al cargar y se quita de la dirección: no queda en el historial, a la
  // vista ni en el Referer de otros recursos
  const [codigoDelEnlace] = useState(() => params.get('token') ?? '')

  useEffect(() => {
    if (params.has('token')) navigate(pathname, { replace: true })
  }, [params, pathname, navigate])

  return (
    <AuthPageLayout
      kicker="Recupera tu acceso"
      title={codigoDelEnlace ? TEXTOS_CUENTA.tituloConEnlace : TEXTOS_CUENTA.tituloSinEnlace}
      subtitle={codigoDelEnlace ? undefined : TEXTOS_CUENTA.descripcionSinEnlace}
      footer={<VolverAlLogin />}
    >
      <ResetPasswordForm codigoDelEnlace={codigoDelEnlace || undefined} />
    </AuthPageLayout>
  )
}
