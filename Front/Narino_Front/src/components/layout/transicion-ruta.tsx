import { useState, type ReactNode } from 'react'
import { useLocation } from 'react-router-dom'

/**
 * La página entra con un fundido corto al cambiar de ruta. La primera carga no se anima: su imagen principal es el
 * LCP y un elemento transparente no cuenta como pintado. Para reiniciar la animación sin volver a montar la página
 * se alterna entre dos keyframes idénticos.
 */
export function TransicionRuta({ children }: { children: ReactNode }) {
  const { pathname } = useLocation()
  const [entrada, setEntrada] = useState({ pathname, vez: 0 })
  if (entrada.pathname !== pathname) setEntrada({ pathname, vez: entrada.vez + 1 })

  const animacion =
    entrada.vez === 0 ? undefined : entrada.vez % 2 ? 'motion-safe:animate-aparecer' : 'motion-safe:animate-aparecer-otra'
  return <div className={animacion}>{children}</div>
}
