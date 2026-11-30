import { useEffect, useRef, useState, type ReactNode } from 'react'

interface RenderWhenVisibleProps {
  children: ReactNode
  /** Lo que ocupa el lugar mientras tanto: debe reservar el mismo alto para que la página no salte. */
  fallback: ReactNode
  /** Cuánto antes de llegar a la pantalla se dibuja (margen del IntersectionObserver). */
  rootMargin?: string
}

/**
 * Dibuja `children` solo cuando la sección se acerca a la pantalla. Sirve para lo que está bajo el pliegue y es
 * costoso de dibujar (el calendario del inicio): así no bloquea la carga de la página. Sin IntersectionObserver
 * (navegadores antiguos o pruebas) se dibuja de inmediato.
 */
export function RenderWhenVisible({ children, fallback, rootMargin = '300px' }: RenderWhenVisibleProps) {
  const ref = useRef<HTMLDivElement>(null)
  const [visible, setVisible] = useState(() => typeof IntersectionObserver === 'undefined')

  useEffect(() => {
    if (visible) return
    const observer = new IntersectionObserver(
      (entries) => {
        if (entries.some((e) => e.isIntersecting)) {
          setVisible(true)
          observer.disconnect()
        }
      },
      { rootMargin },
    )
    // El efecto corre después de montar el div: la referencia ya existe
    observer.observe(ref.current as HTMLDivElement)
    return () => observer.disconnect()
  }, [visible, rootMargin])

  return <div ref={ref}>{visible ? children : fallback}</div>
}
