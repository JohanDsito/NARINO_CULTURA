import { useId } from 'react'

/** Una pregunta de opción única del piloto (radio), con su error debajo. */
export function Opciones<T extends string | number | boolean>({
  pregunta,
  opciones,
  valor,
  onCambio,
  error,
  horizontal = false,
}: {
  pregunta: string
  /** El valor y lo que se lee de cada opción. */
  opciones: { valor: T; texto: string }[]
  valor: T | null
  onCambio: (valor: T) => void
  error?: string
  horizontal?: boolean
}) {
  const nombre = useId()
  return (
    <fieldset className="flex flex-col gap-1.5">
      <legend className="mb-1 text-sm font-medium text-text-primary">{pregunta}</legend>
      <div className={horizontal ? 'flex flex-wrap gap-x-5 gap-y-1' : 'flex flex-col gap-1'}>
        {opciones.map((o) => (
          <label key={String(o.valor)} className="flex items-center gap-2 text-sm text-text-primary">
            <input type="radio" name={nombre} checked={valor === o.valor} onChange={() => onCambio(o.valor)} className="h-4 w-4 accent-azul" />
            {o.texto}
          </label>
        ))}
      </div>
      {error && <p className="text-xs text-error">{error}</p>}
    </fieldset>
  )
}
