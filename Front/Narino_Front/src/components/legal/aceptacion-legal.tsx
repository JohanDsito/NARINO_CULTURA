import { useRef } from 'react'
import { useMutation } from '@tanstack/react-query'
import { useForm } from 'react-hook-form'
import { z } from 'zod'
import { zodResolver } from '@hookform/resolvers/zod'
import { toast } from 'sonner'

import { aceptarLegal } from '@/api/legal.api'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { CasillasLegales } from '@/components/legal/casillas-legales'
import { ACEPTAR_PRIVACIDAD, ACEPTAR_TERMINOS } from '@/components/legal/textos-legales'
import { useAuthStore } from '@/store/authStore'
import { useLegalStore } from '@/store/legalStore'
import { getApiErrorMessage } from '@/utils/apiError'

export const TITULO_ACEPTACION = 'Actualizamos los términos y la política'
export const ACEPTADOS = 'Listo: ya puedes comprar, pujar y vender.'

const schema = z.object({
  privacidad: z.boolean().refine((v) => v, { message: ACEPTAR_PRIVACIDAD }),
  terminos: z.boolean().refine((v) => v, { message: ACEPTAR_TERMINOS }),
})

type Valores = z.infer<typeof schema>

/**
 * V-0037 (G): «Actualizamos los términos y la política». Aparece al entrar con una cuenta que no tiene aceptadas las
 * versiones vigentes, y cuando una acción responde `legal_pending`. «Ahora no» deja seguir navegando.
 */
export function AceptacionLegal() {
  const user = useAuthStore((s) => s.user)
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated)
  const updateUser = useAuthStore((s) => s.updateUser)
  const pedida = useLegalStore((s) => s.pedida)
  const cerradaPor = useLegalStore((s) => s.cerradaPor)
  const cerrar = useLegalStore((s) => s.cerrar)
  // Dos toques seguidos al botón mandan una sola aceptación
  const enviando = useRef(false)

  const form = useForm<Valores>({
    resolver: zodResolver(schema),
    defaultValues: { privacidad: false, terminos: false },
  })

  const mutation = useMutation({
    mutationFn: aceptarLegal,
    onSuccess: (cuenta) => {
      updateUser(cuenta)
      cerrar(cuenta.id)
      form.reset()
      toast.success(ACEPTADOS)
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const enviar = form.handleSubmit(async () => {
    if (enviando.current) return
    enviando.current = true
    try {
      await mutation.mutateAsync()
    } catch {
      // onError ya avisó con el mensaje del backend; la pantalla sigue abierta para intentar de nuevo
    } finally {
      enviando.current = false
    }
  })

  if (!isAuthenticated || !user) return null
  const abierta = pedida || (user.legal_pending === true && cerradaPor !== user.id)
  const { errors } = form.formState

  return (
    <ConfirmDialog
      open={abierta}
      title={TITULO_ACEPTACION}
      description={
        <p>
          Para comprar, pujar, publicar obras y entregar tus ventas, acepta las versiones nuevas. Puedes leerlas antes:
          se abren en otra pestaña.
        </p>
      }
      confirmLabel={mutation.isPending ? 'Guardando…' : 'Aceptar y continuar'}
      cancelLabel="Ahora no"
      isPending={mutation.isPending}
      onConfirm={() => void enviar()}
      onCancel={() => cerrar(user.id)}
    >
      <CasillasLegales
        privacidad={form.register('privacidad')}
        terminos={form.register('terminos')}
        errorPrivacidad={errors.privacidad?.message}
        errorTerminos={errors.terminos?.message}
      />
    </ConfirmDialog>
  )
}
