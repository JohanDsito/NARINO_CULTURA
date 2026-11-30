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
