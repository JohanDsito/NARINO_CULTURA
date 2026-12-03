import { useEffect, useRef } from 'react'
import { createPortal } from 'react-dom'
import { X } from 'lucide-react'

/**
 * La foto de perfil en grande (V-0034): un modal que se cierra con Esc, con la X o tocando fuera. Mientras está abierto
 * el foco queda en él, y al cerrarlo vuelve a la foto que lo abrió.
 *
 * Va en un portal sobre `body`: dentro de un contenedor con `transform` (las tarjetas animadas), un `fixed` queda
 * atrapado en esa capa y la barra superior lo tapaba, con la X incluida.
 */
export function VisorFoto({ src, nombre, onClose }: { src: string; nombre: string; onClose: () => void }) {
  const cerrar = useRef<HTMLButtonElement>(null)

  useEffect(() => {
    const opener = document.activeElement as HTMLElement | null
    cerrar.current?.focus()
    const alTeclear = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose()
      // El único elemento enfocable es «Cerrar»: Tab no sale del modal
      if (e.key === 'Tab') {
        e.preventDefault()
        cerrar.current?.focus()
      }
    }
    document.addEventListener('keydown', alTeclear)
    return () => {
      document.removeEventListener('keydown', alTeclear)
      opener?.focus()
    }
  }, [onClose])

  return createPortal(
    <div
      role="dialog"
      aria-modal="true"
      aria-label={`Foto de perfil de ${nombre}`}
      className="fixed inset-0 z-[100] flex items-center justify-center bg-black/90 p-4"
      onClick={onClose}
    >
      <button
        ref={cerrar}
        type="button"
        aria-label="Cerrar"
        onClick={onClose}
        className="absolute right-4 top-4 rounded-full p-2 text-white hover:bg-white/10 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-white"
      >
        <X size={28} aria-hidden />
      </button>
      <img
        src={src}
        alt={`Foto de perfil de ${nombre}`}
        className="max-h-full max-w-full rounded-card object-contain"
        onClick={(e) => e.stopPropagation()}
      />
    </div>,
    document.body,
  )
}
