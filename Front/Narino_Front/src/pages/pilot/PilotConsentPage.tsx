import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Link, useNavigate } from 'react-router-dom'

import { getPilotQuestionnaire, sendPilotConsent } from '@/api/pilot.api'
import { Firma } from '@/components/pilot/firma'
import { Opciones } from '@/components/pilot/opciones'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { SIN_CONEXION_PILOTO, clavePiloto, usePilotSession } from '@/hooks/usePilot'
import { CLAVE_CUESTIONARIO, consentimientoVacio, mensajeGeneral } from '@/pilot/cuestionario'
import { getApiFieldErrors } from '@/utils/apiError'

import { PaginaPiloto, SinPrueba } from './pilot-comun'

/**
 * El consentimiento informado, antes de la T1 (#515): el mismo texto del formato, la autorización, el nombre, el
 * documento, las dos preguntas y la firma dibujada en la pantalla. Lo que se escribe aquí solo lo ve el
 * administrador, y se borra al terminar el estudio.
 */
export default function PilotConsentPage() {
  const { codigo, sesion } = usePilotSession()
  if (!codigo) return <SinPrueba />
  if (!sesion) return <PaginaPiloto titulo="Consentimiento informado"><p className="text-sm text-text-secondary">Cargando…</p></PaginaPiloto>
  if (sesion.consented) {
    return (
      <PaginaPiloto titulo="Consentimiento informado">
        <p className="text-sm text-text-primary">Ya firmó el consentimiento. Siga con la tarea que indica la franja de abajo.</p>
        <div>
          <Button asChild>
            <Link to="/">Ir al inicio</Link>
          </Button>
        </div>
      </PaginaPiloto>
    )
  }
  return <Formulario codigo={codigo} />
}

function Formulario({ codigo }: { codigo: string }) {
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const textos = useQuery({ queryKey: CLAVE_CUESTIONARIO, queryFn: getPilotQuestionnaire, staleTime: Infinity })
  const [datos, setDatos] = useState(consentimientoVacio)
  const firmar = useMutation({
    mutationFn: () => sendPilotConsent(codigo, { ...datos, nombre: datos.nombre.trim(), documento: datos.documento.trim() }),
    onSuccess: (nueva) => {
      queryClient.setQueryData(clavePiloto(codigo), nueva)
      navigate('/', { replace: true })
    },
  })

  if (textos.isError) {
    return (
      <PaginaPiloto titulo="Consentimiento informado">
        <p role="alert" className="text-sm text-error">{SIN_CONEXION_PILOTO}</p>
      </PaginaPiloto>
    )
  }
  if (!textos.data) return <PaginaPiloto titulo="Consentimiento informado"><p className="text-sm text-text-secondary">Cargando…</p></PaginaPiloto>

  const { questions: p, consent_text: texto, photos: fotos } = textos.data
  const errores = getApiFieldErrors(firmar.error)
  const general = mensajeGeneral(firmar.error, errores)

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    firmar.mutate()
  }

  return (
    <PaginaPiloto titulo={p.consentimiento}>
      <p className="whitespace-pre-line text-sm leading-relaxed text-text-primary">{texto}</p>
      <form className="flex flex-col gap-5" onSubmit={enviar} noValidate>
        <div className="flex flex-col gap-1">
          <label className="flex items-start gap-2 text-sm font-medium text-text-primary">
            <input
              type="checkbox"
              className="mt-0.5 h-4 w-4 accent-azul"
              checked={datos.autorizo}
              onChange={(e) => setDatos({ ...datos, autorizo: e.target.checked })}
            />
            {p.autorizo}
          </label>
          {errores.autorizo && <p className="text-xs text-error">{errores.autorizo}</p>}
        </div>
        <FormField id="nombre" label={p.nombre} error={errores.nombre}>
          <Input id="nombre" value={datos.nombre} maxLength={150} autoComplete="name" onChange={(e) => setDatos({ ...datos, nombre: e.target.value })} />
        </FormField>
        <FormField id="documento" label={p.documento} error={errores.documento}>
          <Input id="documento" value={datos.documento} maxLength={20} inputMode="numeric" autoComplete="off" onChange={(e) => setDatos({ ...datos, documento: e.target.value })} />
        </FormField>
        <Opciones
          pregunta={p.nombreEnDocumento}
          opciones={[
            { valor: true, texto: 'Sí' },
            { valor: false, texto: 'No' },
          ]}
          valor={datos.nombreEnDocumento}
          onCambio={(v) => setDatos({ ...datos, nombreEnDocumento: v })}
          error={errores.nombreEnDocumento}
          horizontal
        />
        <Opciones
          pregunta={p.fotos}
          opciones={fotos.map((f) => ({ valor: f, texto: f }))}
          valor={datos.fotos || null}
          onCambio={(v) => setDatos({ ...datos, fotos: v })}
          error={errores.fotos}
        />
        <Firma etiqueta={p.firma} error={errores.firma} onCambio={(firma) => setDatos((d) => ({ ...d, firma }))} />
        <div className="flex flex-wrap items-center gap-3">
          <Button type="submit" disabled={firmar.isPending}>
            {firmar.isPending ? 'Guardando…' : 'Firmar y empezar'}
          </Button>
          {general && (
            <p role="alert" className="text-sm text-error">
              {general}
            </p>
          )}
        </div>
      </form>
    </PaginaPiloto>
  )
}
