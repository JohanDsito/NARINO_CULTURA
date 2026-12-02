import { useEffect, useState } from 'react'
import { Link, useLocation, useNavigate, useSearchParams } from 'react-router-dom'

import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { PageShell } from '@/components/layout/page-shell'
import { Button } from '@/components/ui/button'
import { ResetPasswordForm } from '@/components/auth/reset-password-form'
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
    <PageShell
      title={codigoDelEnlace ? TEXTOS_CUENTA.tituloConEnlace : TEXTOS_CUENTA.tituloSinEnlace}
      description={codigoDelEnlace ? undefined : TEXTOS_CUENTA.descripcionSinEnlace}
    >
      <Card className="mx-auto max-w-xl">
        <CardHeader>
          <CardTitle>Nueva contraseña</CardTitle>
        </CardHeader>
        <CardContent className="space-y-4">
          <ResetPasswordForm codigoDelEnlace={codigoDelEnlace || undefined} />
          <div className="flex flex-wrap gap-3">
            <Button variant="outline" asChild aria-label="Volver a login">
              <Link to="/login">Volver</Link>
            </Button>
          </div>
        </CardContent>
      </Card>
    </PageShell>
  )
}
