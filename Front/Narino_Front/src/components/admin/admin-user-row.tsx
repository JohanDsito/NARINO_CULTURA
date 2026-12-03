import { Ban, Gavel, RotateCcw, Trash2 } from 'lucide-react'

import type { AdminUserListItem } from '@/api/admin.api'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Select } from '@/components/ui/select'
import { ROLE_LABELS } from '@/constants/labels'
import { TEXTOS_SUBASTA } from '@/constants/textos-subasta'
import type { UserRole } from '@/types'

const ROLES = Object.keys(ROLE_LABELS) as UserRole[]

interface AdminUserRowProps {
  user: AdminUserListItem
  /** Es la cuenta de quien está administrando: no puede cambiarse el rol ni suspenderse. */
  isSelf: boolean
  busy: boolean
  onRoleChange: (user: AdminUserListItem, role: UserRole) => void
  onToggleActive: (user: AdminUserListItem) => void
  onDelete: (user: AdminUserListItem) => void
  /** «Habilitar pujas» de una cuenta bloqueada por subastas ganadas sin pagar (#508). */
  onEnableBids: (user: AdminUserListItem) => void
}

export function AdminUserRow({
  user,
  isSelf,
  busy,
  onRoleChange,
  onToggleActive,
  onDelete,
  onEnableBids,
}: AdminUserRowProps) {
  const fullName = `${user.first_name} ${user.last_name}`.trim()

  return (
    // En el celular cada fila es una tarjeta (nombre y correo arriba, rol y estado al medio, acciones abajo); desde
    // md vuelve a ser una fila de la tabla
    <tr className="grid grid-cols-2 items-center gap-x-3 gap-y-2 px-4 py-4 transition-colors hover:bg-bg-subtle/30 md:table-row md:p-0">
      <td className="col-span-2 md:table-cell md:px-4 md:py-3">
        <div className="flex items-center gap-3">
          <div className="flex h-8 w-8 flex-none items-center justify-center rounded-full bg-azul-tint text-sm font-bold text-azul">
            {(user.first_name || user.email).charAt(0).toUpperCase()}
          </div>
          <span className="text-sm font-medium text-text-primary">
            {fullName}
            {isSelf && <span className="ml-2 text-xs font-normal text-text-secondary">(tú)</span>}
          </span>
        </div>
      </td>
      <td className="col-span-2 -mt-1 break-all pl-11 text-xs text-text-secondary md:table-cell md:mt-0 md:px-4 md:py-3 md:pl-4 md:text-sm">
        {user.email}
      </td>
      <td className="md:table-cell md:px-4 md:py-3">
        <Select
          aria-label={`Rol de ${user.email}`}
          className="h-9 w-full text-[13px] md:w-44"
          value={user.role}
          disabled={isSelf || busy}
          title={isSelf ? 'No puedes cambiar tu propio rol' : undefined}
          onChange={(e) => onRoleChange(user, e.target.value as UserRole)}
        >
          {ROLES.map((role) => (
            <option key={role} value={role}>
              {ROLE_LABELS[role]}
            </option>
          ))}
        </Select>
      </td>
      <td className="justify-self-end md:table-cell md:px-4 md:py-3">
        <div className="flex flex-wrap justify-end gap-1 md:justify-start">
          {!user.is_active ? (
            <Badge variant="tomate">Suspendida</Badge>
          ) : user.is_verified ? (
            <Badge variant="verde">Verificado</Badge>
          ) : (
            <Badge variant="secondary">Sin verificar</Badge>
          )}
          {user.bids_blocked && <Badge variant="tomate">{TEXTOS_SUBASTA.etiquetaPujasBloqueadas}</Badge>}
        </div>
      </td>
      <td className="col-span-2 md:table-cell md:px-4 md:py-3">
        <div className="flex flex-wrap gap-1">
          {user.bids_blocked && (
            <Button variant="ghost" size="sm" className="gap-1.5" disabled={busy} onClick={() => onEnableBids(user)}>
              <Gavel size={13} />
              {TEXTOS_SUBASTA.habilitarPujas}
            </Button>
          )}
          {!isSelf && (
            <Button variant="ghost" size="sm" className="gap-1.5" disabled={busy} onClick={() => onToggleActive(user)}>
              {user.is_active ? <Ban size={13} /> : <RotateCcw size={13} />}
              {user.is_active ? 'Suspender' : 'Restaurar'}
            </Button>
          )}
          {user.role !== 'admin' && (
            <Button
              variant="ghost"
              size="sm"
              className="gap-1.5 text-tomate hover:bg-tomate-tint hover:text-tomate"
              onClick={() => onDelete(user)}
              disabled={busy}
            >
              <Trash2 size={13} />
              Eliminar
            </Button>
          )}
        </div>
      </td>
    </tr>
  )
}
