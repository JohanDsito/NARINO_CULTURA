import { useEffect, useRef, useState, type ReactNode } from 'react'

import { cn } from '@/utils'
import { huboInteraccion } from '@/utils/primeraInteraccion'

type Fase = 'quieta' | 'esperando' | 'entrando'

/**
 * Lista cuyos elementos entran escalonados (opacidad y desplazamiento corto, ver `.nc-escalonado` en index.css) cuando
 * la lista llega a la pantalla. En la primera carga, lo que ya está en pantalla no se anima (LCP); sin
 * IntersectionObserver se muestra tal cual.
 */
export function Escalonado({ className, children }: { className?: string; children: ReactNode }) {
  const ref = useRef<HTMLDivElement>(null)
  const [fase, setFase] = useState<Fase>(() =>
    typeof IntersectionObserver !== 'undefined' && huboInteraccion() ? 'esperando' : 'quieta',
  )

  useEffect(() => {
    if (typeof IntersectionObserver === 'undefined') return
    let primera = true
    const observer = new IntersectionObserver((entries) => {
      const visible = entries.some((e) => e.isIntersecting)
      if (visible) {
        observer.disconnect()
        // Ya estaba en pantalla en la primera carga: se queda quieta
        setFase((actual) => (actual === 'quieta' ? 'quieta' : 'entrando'))
      } else if (primera) {
        setFase('esperando')
      }
      primera = false
    })
    // El efecto corre después de montar el div: la referencia ya existe
    observer.observe(ref.current as HTMLDivElement)
    return () => observer.disconnect()
  }, [])

  return (
    <div
      ref={ref}
      className={cn(className, fase === 'esperando' && 'nc-por-entrar', fase === 'entrando' && 'nc-escalonado')}
    >
      {children}
    </div>
  )
}
