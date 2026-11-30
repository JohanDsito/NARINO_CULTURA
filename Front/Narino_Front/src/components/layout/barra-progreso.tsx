import { useNavigation } from 'react-router-dom'

/**
 * Barra fina arriba mientras llega la página siguiente: la anterior sigue en pantalla, sin cargador a pantalla
 * completa. Solo se anima `transform` (scaleX), que no repinta ni mueve nada.
 */
export function BarraProgreso() {
  const { state } = useNavigation()
  if (state !== 'loading') return null
  return (
    <div
      role="progressbar"
      aria-label="Cargando la página"
      className="pointer-events-none fixed inset-x-0 top-0 z-[60] h-0.5 origin-left bg-azul animate-progreso"
    />
  )
}
