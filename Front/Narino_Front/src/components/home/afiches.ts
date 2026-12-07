import type { Event } from '@/api/events.api'

/** Cuántos afiches pasan como máximo. */
const MAXIMO = 8
/** Cada cuánto pasa al siguiente, en milisegundos. */
export const INTERVALO_MS = 6000
/** Días hacia atrás desde los que se piden eventos: así entran los que empezaron antes y siguen en curso. */
export const DIAS_ATRAS = 60

export const FECHA = new Intl.DateTimeFormat('es-CO', { day: 'numeric', month: 'long', timeZone: 'America/Bogota' })

/** AAAA-MM-DD de hace `dias` días (sin date-fns: el inicio no carga esa librería). */
export function haceDias(dias: number, hoy: Date): string {
  const d = new Date(hoy.getTime() - dias * 24 * 60 * 60 * 1000)
  return d.toISOString().slice(0, 10)
}

/** Los eventos con afiche que aún no terminan, del más próximo al más lejano. */
export function afichesVigentes(eventos: Event[], ahora: Date): Event[] {
  return eventos
    .filter((e) => Boolean(e.image_url) && new Date(e.end_date).getTime() >= ahora.getTime())
    .sort((a, b) => new Date(a.start_date).getTime() - new Date(b.start_date).getTime())
    .slice(0, MAXIMO)
}
