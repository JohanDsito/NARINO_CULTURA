import { useRef } from 'react'

import { Button } from '@/components/ui/button'

const ANCHO = 600
const ALTO = 200

/**
 * La firma del consentimiento, dibujada con el dedo o el mouse. Al levantar el trazo entrega la imagen como PNG (data
 * URL); «Borrar la firma» la deja en blanco y entrega null.
 */
export function Firma({ etiqueta, error, onCambio }: { etiqueta: string; error?: string; onCambio: (png: string | null) => void }) {
  const lienzo = useRef<HTMLCanvasElement>(null)
  const trazando = useRef(false)
  const dibujo = useRef(false)

  const punto = (e: React.PointerEvent<HTMLCanvasElement>) => {
    const caja = e.currentTarget.getBoundingClientRect()
    // El lienzo mide 600 × 200; en pantalla puede verse más chico
    return { x: ((e.clientX - caja.left) * ANCHO) / (caja.width || ANCHO), y: ((e.clientY - caja.top) * ALTO) / (caja.height || ALTO) }
  }
  const contexto = () => lienzo.current?.getContext('2d') ?? null

  const empezar = (e: React.PointerEvent<HTMLCanvasElement>) => {
    const ctx = contexto()
    if (!ctx) return
    const { x, y } = punto(e)
    ctx.lineWidth = 2.5
    ctx.lineCap = 'round'
    ctx.lineJoin = 'round'
    ctx.strokeStyle = '#1f2937'
    ctx.beginPath()
    ctx.moveTo(x, y)
    trazando.current = true
  }
  const seguir = (e: React.PointerEvent<HTMLCanvasElement>) => {
    const ctx = contexto()
    if (!trazando.current || !ctx) return
    const { x, y } = punto(e)
    ctx.lineTo(x, y)
    ctx.stroke()
    dibujo.current = true
  }
  const terminar = () => {
    if (!trazando.current) return
    trazando.current = false
    if (dibujo.current) onCambio(lienzo.current!.toDataURL('image/png'))
  }
  const borrar = () => {
    contexto()?.clearRect(0, 0, ANCHO, ALTO)
    dibujo.current = false
    onCambio(null)
  }

  return (
    <div className="flex flex-col gap-1.5">
      <p className="text-sm font-medium text-text-primary">{etiqueta}</p>
      <canvas
        ref={lienzo}
        width={ANCHO}
        height={ALTO}
        aria-label="Espacio para firmar con el dedo o el mouse"
        role="img"
        className="w-full max-w-xl touch-none rounded-card border border-border-strong bg-white"
        onPointerDown={empezar}
        onPointerMove={seguir}
        onPointerUp={terminar}
        onPointerLeave={terminar}
      />
      <div>
        <Button type="button" variant="ghost" size="sm" onClick={borrar}>
          Borrar la firma
        </Button>
      </div>
      {error && <p className="text-xs text-error">{error}</p>}
    </div>
  )
}
