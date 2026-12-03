import { useSearchParams } from 'react-router-dom'

/**
 * Filtros que viven en la URL (V-0034): `?ciudad=Pasto&disciplina=Pintura`. Así se pueden compartir y «atrás»
 * vuelve a los filtros de antes. Un filtro vacío no aparece en la URL.
 */
export function useFiltrosUrl<K extends string>(claves: readonly K[]) {
  const [params, setParams] = useSearchParams()
  const valores = Object.fromEntries(claves.map((clave) => [clave, params.get(clave) ?? ''])) as Record<K, string>

  const poner = (clave: K, valor: string) =>
    setParams((antes) => {
      const nuevos = new URLSearchParams(antes)
      if (valor) nuevos.set(clave, valor)
      else nuevos.delete(clave)
      return nuevos
    })

  const limpiar = () =>
    setParams((antes) => {
      const nuevos = new URLSearchParams(antes)
      for (const clave of claves) nuevos.delete(clave)
      return nuevos
    })

  return { valores, poner, limpiar, hayFiltros: claves.some((clave) => valores[clave] !== '') }
}
