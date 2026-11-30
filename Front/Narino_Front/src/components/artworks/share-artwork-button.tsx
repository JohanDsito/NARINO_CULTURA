import { useEffect, useId, useRef, useState } from 'react'
import { Link2, Share2 } from 'lucide-react'
import { toast } from 'sonner'

import { Button } from '@/components/ui/button'
import { API_BASE_URL } from '@/config/env'
import { SHARE_LABELS } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'

interface ShareArtworkButtonProps {
  artworkId: string
  title: string
  /** Nombre artístico; si aún no se conoce, el texto se arma sin "por ...". */
  artistName?: string
}

/** Mismo texto que la hoja de compartir de la app móvil. */
function buildShareText(title: string, artistName: string | undefined, url: string) {
  const byline = artistName ? ` — por ${artistName}` : ''
  return `🎨 ${title}${byline}\n\n${SHARE_LABELS.invite}\n${url}`
}

const menuLinkClass =
  'flex items-center gap-2 rounded-md px-3 py-2 font-body text-sm text-text-primary no-underline transition-colors hover:bg-bg-subtle'

/**
 * Botón Compartir: usa el menú nativo (`navigator.share`) cuando existe y, si no
 * (p. ej. Firefox de escritorio), abre un menú con WhatsApp, Facebook y copiar enlace.
 */
export function ShareArtworkButton({ artworkId, title, artistName }: ShareArtworkButtonProps) {
  const [menuOpen, setMenuOpen] = useState(false)
  const panelId = useId()
  const containerRef = useRef<HTMLDivElement>(null)
  const triggerRef = useRef<HTMLButtonElement>(null)

  // Escape o clic fuera cierran el panel; Escape devuelve el foco al botón Compartir
  useEffect(() => {
    if (!menuOpen) return
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key !== 'Escape') return
      setMenuOpen(false)
      triggerRef.current?.focus()
    }
    const onPointerDown = (event: MouseEvent) => {
      if (containerRef.current?.contains(event.target as Node)) return
      setMenuOpen(false)
      triggerRef.current?.focus()
    }
    document.addEventListener('keydown', onKeyDown)
    document.addEventListener('mousedown', onPointerDown)
    return () => {
      document.removeEventListener('keydown', onKeyDown)
      document.removeEventListener('mousedown', onPointerDown)
    }
  }, [menuOpen])

  // La misma URL que la app: la página pública del backend, con Open Graph para que la vista previa traiga la obra
  const url = `${API_BASE_URL}${ROUTES.ARTWORK_SHARE_PATH(artworkId)}`
  const text = buildShareText(title, artistName, url)

  const handleShare = async () => {
    if (typeof navigator.share === 'function') {
      try {
        await navigator.share({ title, text })
        return
      } catch (error) {
        // Cerrar la hoja nativa no es un error: no se abre el menú de respaldo
        if (error instanceof DOMException && error.name === 'AbortError') return
      }
    }
    setMenuOpen((open) => !open)
  }

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(url)
      toast.success(SHARE_LABELS.copied)
      setMenuOpen(false)
    } catch {
      toast.error(SHARE_LABELS.copyFailed)
    }
  }

  return (
    <div ref={containerRef} className="relative">
      <Button
        ref={triggerRef}
        type="button"
        variant="secondary"
        className="w-full gap-2"
        aria-expanded={menuOpen}
        aria-controls={panelId}
        onClick={handleShare}
      >
        <Share2 size={16} />
        {SHARE_LABELS.button}
      </Button>

      {menuOpen && (
        <div
          id={panelId}
          role="group"
          aria-label={SHARE_LABELS.menuTitle}
          className="absolute left-0 right-0 z-10 mt-2 origin-top space-y-1 rounded-card border border-border bg-bg-card p-2 shadow-lg motion-safe:animate-escalar"
        >
          <a
            href={`https://wa.me/?text=${encodeURIComponent(text)}`}
            target="_blank"
            rel="noopener noreferrer"
            className={menuLinkClass}
            onClick={() => setMenuOpen(false)}
          >
            {SHARE_LABELS.whatsapp}
          </a>
          <a
            href={`https://www.facebook.com/sharer/sharer.php?u=${encodeURIComponent(url)}`}
            target="_blank"
            rel="noopener noreferrer"
            className={menuLinkClass}
            onClick={() => setMenuOpen(false)}
          >
            {SHARE_LABELS.facebook}
          </a>
          <button type="button" className={`${menuLinkClass} w-full text-left`} onClick={handleCopy}>
            <Link2 size={14} />
            {SHARE_LABELS.copyLink}
          </button>
        </div>
      )}
    </div>
  )
}
