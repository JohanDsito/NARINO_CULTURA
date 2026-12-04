import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'

import { getDivipola } from '@/api/shipping.api'
import { FormField } from '@/components/forms'
import { Select } from '@/components/ui/select'
import { DIVIPOLA_QUERY_KEY } from '@/utils/entrega'

/** Nariño: la plataforma es de aquí, así que es el departamento que se propone. */
const NARINO = '52'

/**
 * Departamento y municipio de la DIVIPOLA (DANE). Devuelve el código del municipio: el que valida el backend. El
 * departamento sale del municipio elegido; sin municipio, del que la persona eligió (o Nariño).
 */
export function LugarSelect({
  id,
  value,
  onChange,
  error,
  label = 'Municipio',
}: {
  id: string
  value: string
  onChange: (codigo: string) => void
  error?: string
  label?: string
}) {
  const { data, isLoading } = useQuery({ queryKey: DIVIPOLA_QUERY_KEY, queryFn: getDivipola, staleTime: Infinity })
  const [elegido, setElegido] = useState(NARINO)
  const departamentos = data?.departments ?? []
  const delMunicipio = departamentos.find((d) => d.municipalities.some((m) => m.code === value))?.code
  const departamento = departamentos.find((d) => d.code === (delMunicipio ?? elegido))

  return (
    <>
      <FormField id={`${id}-departamento`} label="Departamento">
        <Select
          id={`${id}-departamento`}
          value={departamento?.code ?? ''}
          disabled={isLoading}
          onChange={(e) => {
            setElegido(e.target.value)
            onChange('')
          }}
        >
          <option value="">Elige uno</option>
          {departamentos.map((d) => (
            <option key={d.code} value={d.code}>
              {d.name}
            </option>
          ))}
        </Select>
      </FormField>
      <FormField id={id} label={label} error={error}>
        <Select id={id} value={delMunicipio ? value : ''} disabled={isLoading || !departamento} onChange={(e) => onChange(e.target.value)}>
          <option value="">Elige uno</option>
          {departamento?.municipalities.map((m) => (
            <option key={m.code} value={m.code}>
              {m.name}
            </option>
          ))}
        </Select>
      </FormField>
    </>
  )
}
