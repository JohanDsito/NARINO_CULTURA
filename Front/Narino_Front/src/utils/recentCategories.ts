// Categorías de obra que la persona consultó hace poco (RF31). Se recuerdan solo en este navegador y se mandan a las
// recomendaciones; el servidor no guarda lo que cada persona mira, como dice la política de privacidad.
const KEY = 'nc_categorias_recientes'
const MAX = 5

export function getRecentCategories(): number[] {
  try {
    const parsed: unknown = JSON.parse(localStorage.getItem(KEY) ?? '[]')
    return Array.isArray(parsed) ? parsed.filter((id): id is number => Number.isInteger(id)).slice(0, MAX) : []
  } catch {
    return []
  }
}

/** La categoría más reciente va primero; sin repetir y con un máximo de 5. */
export function rememberCategory(id: number | string | null | undefined) {
  const value = Number(id)
  if (id === null || id === undefined || id === '' || !Number.isInteger(value)) return
  const next = [value, ...getRecentCategories().filter((c) => c !== value)].slice(0, MAX)
  localStorage.setItem(KEY, JSON.stringify(next))
}
