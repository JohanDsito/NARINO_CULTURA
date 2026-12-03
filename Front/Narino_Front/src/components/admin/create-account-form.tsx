import { useState, type FormEvent } from 'react'

import type { CreateAdminUserPayload } from '@/api/admin.api'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Select } from '@/components/ui/select'
import { ROLE_LABELS } from '@/constants/labels'
import { LARGO } from '@/constants/limites'
import type { UserRole } from '@/types'

const EMPTY: CreateAdminUserPayload = { first_name: '', last_name: '', email: '', role: 'cultural_manager', phone: '' }
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/

function validate(values: CreateAdminUserPayload): Record<string, string> {
  const errors: Record<string, string> = {}
  if (!values.first_name.trim()) errors.first_name = 'Escribe el nombre.'
  if (!values.last_name.trim()) errors.last_name = 'Escribe el apellido.'
  if (!EMAIL.test(values.email.trim())) errors.email = 'Escribe un correo electrónico válido.'
  return errors
}

interface CreateAccountFormProps {
  pending: boolean
  /** Errores por campo que devolvió el servidor (por ejemplo, un correo ya registrado). */
  serverErrors: Record<string, string>
  onSubmit: (values: CreateAdminUserPayload) => void
  onCancel: () => void
}

/** RF34: el administrador crea una cuenta con cualquier rol. La contraseña temporal le llega a la persona por correo. */
export function CreateAccountForm({ pending, serverErrors, onSubmit, onCancel }: CreateAccountFormProps) {
  const [values, setValues] = useState<CreateAdminUserPayload>(EMPTY)
  const [errors, setErrors] = useState<Record<string, string>>({})
  const set = (field: keyof CreateAdminUserPayload) => (value: string) => setValues((v) => ({ ...v, [field]: value }))
  const error = (field: string) => errors[field] ?? serverErrors[field]

  const submit = (e: FormEvent) => {
    e.preventDefault()
    const found = validate(values)
    setErrors(found)
    if (Object.keys(found).length === 0) {
      onSubmit({ ...values, first_name: values.first_name.trim(), last_name: values.last_name.trim(), email: values.email.trim() })
    }
  }

  return (
    <Card className="mb-6 p-0 md:p-0">
      <form onSubmit={submit} noValidate aria-label="Crear cuenta" className="grid gap-4 sm:grid-cols-2">
        <FormField id="new-first-name" label="Nombre" error={error('first_name')}>
          <Input id="new-first-name" maxLength={LARGO.nombres} value={values.first_name} onChange={(e) => set('first_name')(e.target.value)} />
        </FormField>
        <FormField id="new-last-name" label="Apellido" error={error('last_name')}>
          <Input id="new-last-name" maxLength={LARGO.apellidos} value={values.last_name} onChange={(e) => set('last_name')(e.target.value)} />
        </FormField>
        <FormField id="new-email" label="Correo electrónico" error={error('email')}>
          <Input id="new-email" type="email" maxLength={LARGO.correo} value={values.email} onChange={(e) => set('email')(e.target.value)} />
        </FormField>
        <FormField id="new-role" label="Rol" error={error('role')}>
          <Select id="new-role" value={values.role} onChange={(e) => set('role')(e.target.value as UserRole)}>
            {(Object.keys(ROLE_LABELS) as UserRole[]).map((role) => (
              <option key={role} value={role}>
                {ROLE_LABELS[role]}
              </option>
            ))}
          </Select>
        </FormField>
        <FormField id="new-phone" label="Teléfono (opcional)" error={error('phone')}>
          <Input id="new-phone" type="tel" maxLength={LARGO.telefono} value={values.phone} onChange={(e) => set('phone')(e.target.value)} />
        </FormField>
        <p className="self-end text-xs text-text-secondary">
          La persona recibe por correo una contraseña temporal y puede cambiarla en su perfil.
        </p>
        <div className="flex gap-3 sm:col-span-2">
          <Button type="submit" disabled={pending}>
            {pending ? 'Creando…' : 'Crear cuenta'}
          </Button>
          <Button type="button" variant="outline" onClick={onCancel} disabled={pending}>
            Cancelar
          </Button>
        </div>
      </form>
    </Card>
  )
}
