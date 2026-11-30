/** Une una lista como se dice en español: "a", "a y b", "a, b y c". */
export function enumerarEnEspanol(partes: string[]): string {
  if (partes.length < 2) return partes.join('')
  return `${partes.slice(0, -1).join(', ')} y ${partes[partes.length - 1]}`
}
