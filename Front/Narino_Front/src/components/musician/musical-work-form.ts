import type { CreateMusicalWorkPayload } from '@/api/musicians.api'
import { MUSICAL_WORK_TYPE_LABELS } from '@/constants/labels'
import type { MusicalWork } from '@/types'

export type WorkType = CreateMusicalWorkPayload['work_type']

/** Valores del formulario de una obra musical: siempre texto (vacío si no se llenó), nunca indefinido. */
export type WorkForm = Required<
  Pick<
    CreateMusicalWorkPayload,
    'title' | 'work_type' | 'youtube_url' | 'soundcloud_embed' | 'spotify_track_url' | 'description' | 'release_date'
  >
>

export const WORK_TYPE_OPTIONS = Object.entries(MUSICAL_WORK_TYPE_LABELS) as [WorkType, string][]

export const EMPTY_WORK_FORM: WorkForm = {
  title: '',
  work_type: 'STUDIO',
  youtube_url: '',
  soundcloud_embed: '',
  spotify_track_url: '',
  description: '',
  release_date: '',
}

/** El formulario a partir de una obra guardada. */
export function formFromWork(work: MusicalWork): WorkForm {
  return {
    title: work.title ?? '',
    work_type: work.work_type ?? 'STUDIO',
    youtube_url: work.youtube_url ?? '',
    soundcloud_embed: work.soundcloud_embed ?? '',
    spotify_track_url: work.spotify_track_url ?? '',
    description: work.description ?? '',
    release_date: work.release_date ?? '',
  }
}

/** Lanza el error que ve la persona si falta algo obligatorio. */
export function assertValidWork(form: WorkForm): void {
  if (!form.title.trim()) throw new Error('El título es obligatorio.')
}

/** Cuerpo para crear: los campos vacíos no se envían. */
export function toCreatePayload(form: WorkForm): CreateMusicalWorkPayload {
  assertValidWork(form)
  return {
    title: form.title.trim(),
    work_type: form.work_type,
    youtube_url: form.youtube_url.trim() || undefined,
    soundcloud_embed: form.soundcloud_embed.trim() || undefined,
    spotify_track_url: form.spotify_track_url.trim() || undefined,
    description: form.description.trim() || undefined,
    release_date: form.release_date || undefined,
  }
}

/** Cuerpo para editar: un enlace o una descripción vaciados viajan vacíos para borrarlos en el servidor. */
export function toUpdatePayload(form: WorkForm): Partial<CreateMusicalWorkPayload> {
  assertValidWork(form)
  return {
    title: form.title.trim(),
    work_type: form.work_type,
    youtube_url: form.youtube_url.trim(),
    soundcloud_embed: form.soundcloud_embed.trim(),
    spotify_track_url: form.spotify_track_url.trim(),
    description: form.description.trim(),
    release_date: form.release_date || undefined,
  }
}
