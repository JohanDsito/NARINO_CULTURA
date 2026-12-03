import { Link } from 'react-router-dom'

import { Button } from '@/components/ui/button'

/** El marco de las páginas del participante: consentimiento, cuestionario y entrada con el enlace. */
export function PaginaPiloto({ titulo, children }: { titulo: string; children: React.ReactNode }) {
  return (
    <div className="mx-auto flex w-full max-w-2xl flex-col gap-5 px-4 py-8">
      <h1 className="text-2xl font-extrabold tracking-tight text-text-primary">{titulo}</h1>
      {children}
    </div>
  )
}

/** Fuera del modo piloto, estas páginas no tienen nada que mostrar. */
export function SinPrueba() {
  return (
    <PaginaPiloto titulo="Prueba piloto">
      <p className="text-sm text-text-primary">
        Esta página es de la prueba piloto. Entra con el QR o con el código que te da quien te acompaña.
      </p>
      <div>
        <Button asChild variant="outline">
          <Link to="/login">Ir al inicio de sesión</Link>
        </Button>
      </div>
    </PaginaPiloto>
  )
}
