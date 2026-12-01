import { useEffect, useState } from 'react'

/**
 * Pasa a `true` cuando `listo` ya es verdadero y el navegador pintó ese estado (un cuadro y luego una tarea). Sirve
 * para pedir lo secundario de una página después de mostrar lo principal: así esa petición no compite con el LCP
 * (Lighthouse cuenta en el LCP todo lo que empezó antes de pintarlo).
 */
export function useTrasPintar(listo: boolean) {
  const [pintado, setPintado] = useState(false)

  useEffect(() => {
    if (!listo || pintado) return
    let tarea: ReturnType<typeof setTimeout> | undefined
    const cuadro = requestAnimationFrame(() => {
      tarea = setTimeout(() => setPintado(true), 0)
    })
    return () => {
      cancelAnimationFrame(cuadro)
      clearTimeout(tarea)
    }
  }, [listo, pintado])

  return pintado
}
