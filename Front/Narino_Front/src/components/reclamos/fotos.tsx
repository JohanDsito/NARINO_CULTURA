import { isHttpUrl } from '@/utils/safeUrl'

/** Las fotos de un reclamo, en miniatura; cada una se abre completa en otra pestaña. Solo enlaces http. */
export function FotosDelReclamo({ fotos, nombre }: { fotos: string[] | undefined; nombre: string }) {
  const validas = (fotos ?? []).filter(isHttpUrl)
  if (validas.length === 0) return null
  return (
    <ul className="flex flex-wrap gap-2" aria-label={nombre}>
      {validas.map((url, i) => (
        <li key={url}>
          <a href={url} target="_blank" rel="noopener noreferrer" aria-label={`${nombre}: foto ${i + 1}`}>
            <img src={url} alt="" className="h-16 w-16 rounded-input border border-border object-cover" />
          </a>
        </li>
      ))}
    </ul>
  )
}
