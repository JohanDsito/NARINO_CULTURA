import { Music } from 'lucide-react'
import { Link } from 'react-router-dom'

import type { RecommendedMusic } from '@/api/recommendations.api'
import { MotivoRecomendacion } from '@/components/home/motivo-recomendacion'
import { SeguirMusicoButton } from '@/components/musician/seguir-musico-button'
import { Card } from '@/components/ui/card'
import { ROUTES } from '@/constants/routes'
import { youtubeId } from '@/utils/youtube'

/**
 * Un tema de «Música recomendada para ti» (V-0033): el video de YouTube (como en el perfil del músico) o la portada con
 * el audio, el músico (lleva a su perfil), sus géneros, el motivo y «Seguir» si hay sesión.
 */
export function MusicaRecomendadaCard({ tema, signedIn }: { tema: RecommendedMusic; signedIn: boolean }) {
  const video = youtubeId(tema.youtube_url)
  const portada = tema.thumbnail || tema.musician.avatar_url
  const enlaces = [
    ['Spotify', tema.spotify_track_url],
    ['SoundCloud', tema.soundcloud_embed?.startsWith('http') ? tema.soundcloud_embed : ''],
  ].filter(([, url]) => url)

  return (
    <Card className="flex h-full flex-col overflow-hidden p-0">
      {video ? (
        <iframe
          src={`https://www.youtube-nocookie.com/embed/${video}`}
          title={tema.title}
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
        <h3 className="font-display text-[15px] font-bold text-text-primary">{tema.title}</h3>
        <Link
          to={ROUTES.MUSICIAN_DETAIL(tema.musician.slug)}
          className="font-body text-sm font-semibold text-azul hover:underline"
        >
          {tema.musician.artistic_name}
        </Link>
        {tema.musician.genres.length > 0 && (
          <p className="font-body text-[12px] text-text-secondary">{tema.musician.genres.join(' · ')}</p>
        )}
        {!video && tema.audio_file && (
          <audio controls preload="none" src={tema.audio_file} aria-label={`Escuchar ${tema.title}`} className="mt-2 w-full" />
        )}
        {!video && !tema.audio_file && enlaces.length > 0 && (
          <p className="mt-1 flex gap-3 font-body text-sm">
            {enlaces.map(([nombre, url]) => (
              <a key={nombre} href={url} target="_blank" rel="noopener noreferrer" className="text-azul hover:underline">
                {nombre}
              </a>
            ))}
          </p>
        )}
        <div className="mt-auto flex items-center justify-between gap-2 pt-2">
          <MotivoRecomendacion code={tema.recommendation_reason} />
          {signedIn && <SeguirMusicoButton musico={tema.musician} />}
        </div>
      </div>
    </Card>
  )
}
