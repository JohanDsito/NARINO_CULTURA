import { Link } from 'react-router-dom'
import type { UseFormRegisterReturn } from 'react-hook-form'

interface CasillaProps {
  campo: UseFormRegisterReturn
  error?: string
  antes: string
  enlace: string
  ruta: string
}

/** Una casilla con el enlace al documento, que se abre en otra pestaña para no perder lo escrito. */
function Casilla({ campo, error, antes, enlace, ruta }: CasillaProps) {
  return (
    <div className="space-y-1">
      <label className="flex items-start gap-2 text-xs leading-5 text-text-secondary">
        <input
          type="checkbox"
          className="mt-1 h-4 w-4 rounded border-border text-tierra focus:ring-tierra"
          aria-invalid={error ? true : undefined}
          {...campo}
        />
        <span>
          {antes}
          <Link to={ruta} target="_blank" rel="noreferrer" className="underline hover:text-text-primary">
            {enlace}
            <span className="sr-only"> (se abre en otra pestaña)</span>
          </Link>
        </span>
      </label>
      {error ? <p className="text-xs text-error">{error}</p> : null}
    </div>
  )
}

/**
 * V-0037 (G): las dos casillas, aparte. La autorización de datos de la Ley 1581 tiene que ser expresa, así que no va
 * junto con los Términos. Las usan el registro y «Actualizamos los términos y la política».
 */
export function CasillasLegales({
  privacidad,
  terminos,
  errorPrivacidad,
  errorTerminos,
}: {
  privacidad: UseFormRegisterReturn
  terminos: UseFormRegisterReturn
  errorPrivacidad?: string
  errorTerminos?: string
}) {
  return (
    <div className="space-y-2">
      <Casilla
        campo={privacidad}
        error={errorPrivacidad}
        antes="Autorizo el tratamiento de mis datos según la "
        enlace="Política de privacidad"
        ruta="/privacidad"
      />
      <Casilla
        campo={terminos}
        error={errorTerminos}
        antes="Acepto los "
        enlace="Términos y condiciones"
        ruta="/terminos"
      />
    </div>
  )
}
