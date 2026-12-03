import { useEffect, type ReactNode } from 'react'
import { useLocation, Navigate } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'

import { me } from '@/api/auth.api'
import type { Role } from '@/types'
import { useAuthStore } from '@/store/authStore'
import { PageLoader } from '@/components/layout/page-loader'
import { toast } from 'sonner'

/** Lo que se le dice a quien llega por la URL a una página que su rol no tiene (V-0035). */
export const SIN_PERMISO = 'Esa página no está disponible para tu cuenta.'

/** Avisa y lleva al inicio. */
function SinPermiso() {
  useEffect(() => {
    toast.error(SIN_PERMISO)
  }, [])
  return <Navigate to="/" replace />
}

export function ProtectedRoute({
  allowedRoles,
  children,
}: {
  allowedRoles?: readonly Role[]
  children: ReactNode
}) {
  const location = useLocation()
  const accessToken = useAuthStore((s) => s.accessToken)
  const user = useAuthStore((s) => s.user)
  const updateUser = useAuthStore((s) => s.updateUser)
  const logout = useAuthStore((s) => s.logout)

  const meQuery = useQuery({
    queryKey: ['auth', 'me'],
    queryFn: () => me(),
    enabled: !!accessToken && !user,
    retry: false,
  })

  useEffect(() => {
    if (meQuery.data) updateUser(meQuery.data)
  }, [meQuery.data, updateUser])

  // Una sesión que el servidor no pudo verificar se cierra (en un efecto, no durante el render)
  const verificationFailed = !user && meQuery.isError
  useEffect(() => {
    if (verificationFailed) logout()
  }, [verificationFailed, logout])

  if (!accessToken) {
    return <Navigate to="/login" replace state={{ from: location.pathname }} />
  }

  if (!user && meQuery.isLoading) {
    return <PageLoader fullPage label="Verificando sesión…" />
  }

  if (verificationFailed) {
    return <Navigate to="/login" replace state={{ from: location.pathname }} />
  }

  const resolvedUser = user ?? meQuery.data ?? null
  if (!resolvedUser) {
    return <PageLoader fullPage label="Cargando perfil…" />
  }

  if (allowedRoles && !allowedRoles.includes(resolvedUser.role)) {
    return <SinPermiso />
  }

  return <>{children}</>
}
