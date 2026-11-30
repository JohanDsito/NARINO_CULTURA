import { isRouteErrorResponse, useRouteError } from 'react-router-dom'

import { ErrorFallback } from '@/components/layout/error-fallback'

/**
 * Error del router de datos (por ejemplo, el chunk de una página no se pudo descargar tras un despliegue): se muestra
 * dentro de AppLayout, como los errores que atrapa ErrorBoundary, en vez de la pantalla por defecto del router.
 */
export function ErrorRuta() {
  const error = useRouteError()
  console.error('[ErrorRuta]', error)
  const message = isRouteErrorResponse(error)
    ? `${error.status} ${error.statusText}`
    : error instanceof Error
      ? error.message
      : String(error)
  return <ErrorFallback message={message} onReload={() => window.location.reload()} />
}
