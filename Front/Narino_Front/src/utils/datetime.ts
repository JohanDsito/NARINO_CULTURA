/** Fecha en el formato del campo `datetime-local` (hora local, sin segundos). */
export function toLocalInput(date: Date): string {
  const pad = (n: number) => String(n).padStart(2, '0')
  return (
    `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}` +
    `T${pad(date.getHours())}:${pad(date.getMinutes())}`
  )
}

/**
 * Valor de un campo `datetime-local` (hora local de quien lo escribe) en ISO con zona (UTC, termina en Z).
 * Sin esto el backend lo leería en su propia zona (America/Bogota) y la hora cambiaría fuera de Colombia.
 */
export function localInputToIso(value: string): string {
  return new Date(value).toISOString()
}

/**
 * Hoy en Colombia (`AAAA-MM-DD`), la zona del backend (America/Bogota). Una fecha que el backend compara con su «hoy»
 * debe salir de aquí: con la fecha del navegador, desde las 7 p. m. de Colombia un equipo en UTC (o más al este) ya
 * propone mañana y el backend la rechaza.
 */
export function hoyEnColombia(ahora: Date = new Date()): string {
  // en-CA da la fecha como AAAA-MM-DD
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Bogota', year: 'numeric', month: '2-digit', day: '2-digit' }).format(ahora)
}
