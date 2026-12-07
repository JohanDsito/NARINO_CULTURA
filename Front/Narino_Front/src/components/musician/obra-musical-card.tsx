import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { Music } from 'lucide-react'
import { Link } from 'react-router-dom'

import { Badge } from '@/components/ui/badge'
import { Card } from '@/components/ui/card'
import { MUSICAL_WORK_TYPE_LABELS } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import type { MusicalWorkCatalogItem } from '@/types'
import { youtubeId } from '@/utils/youtube'

/**
 * Una obra del catálogo de música: el video de YouTube o la portada con el audio (como «Música recomendada»), el
 * título, el tipo, el músico (lleva a su perfil) y la fecha en que llegó a la plataforma.
 */
export function ObraMusicalCard({ obra }: { obra: MusicalWorkCatalogItem }) {
  const video = youtubeId(obra.youtube_url)
  const portada = obra.thumbnail || obra.musician_image_url
  const enlaces = [
    ['Spotify', obra.spotify_track_url],
    ['SoundCloud', obra.soundcloud_embed?.startsWith('http') ? obra.soundcloud_embed : ''],
  ].filter(([, url]) => url)

  return (
    <Card className="flex h-full flex-col overflow-hidden p-0">
      {video ? (
        <iframe
          src={`https://www.youtube-nocookie.com/embed/${video}`}
          title={obra.title}
          loading="lazy"
          allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
          allowFullScreen
          className="aspect-video w-full"
        />
      ) : portada ? (
        <img src={portada} alt="" loading="lazy" width={640} height={360} className="aspect-video w-full object-cover" />
      ) : (
        <div className="flex aspect-video w-full items-center justify-center bg-azul-tint text-azul" aria-hidden>
          <Music size={32} />
        </div>
      )}
      <div className="flex flex-1 flex-col gap-1 p-4">
        <div className="flex items-start justify-between gap-2">
          <h3 className="font-display text-[15px] font-bold text-text-primary">{obra.title}</h3>
          <Badge variant="azul">{MUSICAL_WORK_TYPE_LABELS[obra.work_type] ?? obra.work_type}</Badge>
        </div>
        <Link
          to={ROUTES.MUSICIAN_DETAIL(obra.musician_slug)}
          className="font-body text-sm font-semibold text-azul hover:underline"
        >
          {obra.musician_name}
        </Link>
        {!video && obra.audio_file && (
          <audio controls preload="none" src={obra.audio_file} aria-label={`Escuchar ${obra.title}`} className="mt-2 w-full" />
        )}
        {!video && !obra.audio_file && enlaces.length > 0 && (
          <p className="mt-1 flex gap-3 font-body text-sm">
            {enlaces.map(([nombre, url]) => (
              <a key={nombre} href={url} target="_blank" rel="noopener noreferrer" className="text-azul hover:underline">
                {nombre}
              </a>
            ))}
          </p>
        )}
        <p className="mt-auto pt-2 font-body text-[12px] text-text-muted">
          Publicada el {format(new Date(obra.created_at), "d 'de' MMMM 'de' yyyy", { locale: es })}
        </p>
      </div>
    </Card>
  )
}
