import type { PaginatedResponse } from '@/types'

/** Lo que puede responder un listado del backend: la lista sola, o paginada (`{results, count…}`). */
export type ListResponse<T> = T[] | Partial<PaginatedResponse<T>> | null | undefined

/** Los elementos de un listado, venga como lista o paginado; si no hay nada, una lista vacía. */
export function listFrom<T>(data: ListResponse<T>): T[] {
  if (Array.isArray(data)) return data
  return data?.results ?? []
}

/** El listado siempre como respuesta paginada: una lista sola se envuelve como una página única. */
export function toPaginated<T>(data: T[] | PaginatedResponse<T>): PaginatedResponse<T> {
  if (Array.isArray(data)) return { count: data.length, next: null, previous: null, results: data }
  return data
}
