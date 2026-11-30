import axiosInstance from '@/api/axiosInstance'

/** Elemento de «Fotos y videos», el portafolio multimedia del artista (#70). */
export interface PortfolioItem {
  id: string
  kind: 'IMAGEN' | 'VIDEO'
  title: string
  description: string
  position: number
  media_url: string
  created_at: string
  updated_at: string
}

export interface PortfolioItemPayload {
  title?: string
  description?: string
  file?: File
}

const MINE = '/api/v1/artists/me/portfolio/'

/** El cuerpo multipart de una subida: siempre lleva el archivo; el título y la descripción, si vienen. */
function toFormData(payload: PortfolioItemPayload & { file: File }): FormData {
  const form = new FormData()
  if (payload.title !== undefined) form.append('title', payload.title)
  if (payload.description !== undefined) form.append('description', payload.description)
  form.append('file', payload.file)
  return form
}

/** Fotos y videos públicos de un artista, en su orden. */
export async function getArtistPortfolio(slug: string): Promise<PortfolioItem[]> {
  const { data } = await axiosInstance.get<PortfolioItem[]>(`/api/v1/artists/${slug}/portfolio/`)
  return data
}

export async function listMyPortfolio(): Promise<PortfolioItem[]> {
  const { data } = await axiosInstance.get<PortfolioItem[]>(MINE)
  return data
}

export async function uploadPortfolioItem(payload: PortfolioItemPayload & { file: File }): Promise<PortfolioItem> {
  const { data } = await axiosInstance.post<PortfolioItem>(MINE, toFormData(payload), {
    headers: { 'Content-Type': 'multipart/form-data' },
  })
  return data
}

/** Cambia el título o la descripción (JSON), o reemplaza el archivo (multipart). */
export async function updatePortfolioItem(id: string, payload: PortfolioItemPayload): Promise<PortfolioItem> {
  const { file } = payload
  const { data } = file
    ? await axiosInstance.patch<PortfolioItem>(`${MINE}${id}/`, toFormData({ ...payload, file }), {
        headers: { 'Content-Type': 'multipart/form-data' },
      })
    : await axiosInstance.patch<PortfolioItem>(`${MINE}${id}/`, payload)
  return data
}

export async function deletePortfolioItem(id: string): Promise<void> {
  await axiosInstance.delete(`${MINE}${id}/`)
}

/** Guarda el orden nuevo: la lista completa de ids, cada uno una vez. */
export async function reorderPortfolio(ids: string[]): Promise<PortfolioItem[]> {
  const { data } = await axiosInstance.post<PortfolioItem[]>(`${MINE}reorder/`, { ids })
  return data
}
