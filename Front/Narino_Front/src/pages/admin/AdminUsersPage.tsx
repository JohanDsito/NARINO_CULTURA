import { useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Users } from 'lucide-react'
import { toast } from 'sonner'

import {
  createAdminUser,
  deleteAdminUser,
  enableUserBids,
  listAdminUsers,
  updateAdminUser,
  type AdminUserListItem,
} from '@/api/admin.api'
import { AdminUserFilters, type StatusFilter } from '@/components/admin/admin-user-filters'
import { CreateAccountForm } from '@/components/admin/create-account-form'
import { AdminUserRow } from '@/components/admin/admin-user-row'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { Button } from '@/components/ui/button'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { Label } from '@/components/ui/label'
import { Textarea } from '@/components/ui/textarea'
import { ROLE_LABELS } from '@/constants/labels'
import { TEXTOS_SUBASTA } from '@/constants/textos-subasta'
import { useAuthStore } from '@/store/authStore'
import type { UserRole } from '@/types'
import { getApiErrorMessage, getApiFieldErrors } from '@/utils/apiError'
import { useDebouncedValue } from '@/hooks/useDebouncedValue'
import { Pager, TableHeaderCells } from '@/components/data'

type PendingChange =
  | { kind: 'role'; user: AdminUserListItem; role: UserRole }
  | { kind: 'active'; user: AdminUserListItem; active: boolean }
  | { kind: 'delete'; user: AdminUserListItem }
  | { kind: 'bids'; user: AdminUserListItem }

function userName(user: AdminUserListItem) {
  return `${user.first_name} ${user.last_name}`.trim() || user.email
}

/** Texto y tono del diálogo que confirma cada cambio: suspender y eliminar van en tomate. */
function dialogFor(change: PendingChange) {
  const name = <strong>{userName(change.user)}</strong>
  switch (change.kind) {
    case 'role':
      return {
        title: 'Cambiar rol',
        confirmLabel: 'Cambiar rol',
        tone: 'primary' as const,
        description: (
          <p>
            ¿Cambiar el rol de {name} de {ROLE_LABELS[change.user.role]} a <strong>{ROLE_LABELS[change.role]}</strong>?
            Sus permisos cambiarán de inmediato.
          </p>
        ),
      }
    case 'bids':
      return {
        title: TEXTOS_SUBASTA.habilitarPujas,
        confirmLabel: TEXTOS_SUBASTA.habilitarPujas,
        tone: 'primary' as const,
        description: (
          <p>
            ¿Habilitar las pujas de {name}? Tiene {change.user.unpaid_auction_wins} subastas ganadas sin pagar; el
            conteo vuelve a cero.
          </p>
        ),
      }
    case 'delete':
      return {
        title: 'Eliminar usuario',
        confirmLabel: 'Eliminar',
        tone: 'danger' as const,
        description: (
          <p>
            ¿Eliminar permanentemente a {name} ({change.user.email})? Se borrará su perfil y no se puede deshacer.
          </p>
        ),
      }
    default:
      return change.active
        ? {
            title: 'Restaurar cuenta',
            confirmLabel: 'Restaurar',
            tone: 'primary' as const,
            description: <p>¿Restaurar la cuenta de {name}? Podrá volver a iniciar sesión.</p>,
          }
        : {
            title: 'Suspender cuenta',
            confirmLabel: 'Suspender',
            tone: 'danger' as const,
            description: (
              <p>
                ¿Suspender la cuenta de {name}? No podrá iniciar sesión hasta que la restaures. Sus datos y compras se
                conservan. Le enviamos por correo esta razón y a dónde escribir:
              </p>
            ),
          }
  }
}

export default function AdminUsersPage() {
  const queryClient = useQueryClient()
  const currentUserId = useAuthStore((s) => s.user?.id)
  const [search, setSearch] = useState('')
  const [role, setRole] = useState<UserRole | ''>('')
  const [status, setStatus] = useState<StatusFilter>('all')
  // 20 usuarios por página (#152); cambiar un filtro vuelve a la primera
  const [page, setPage] = useState(1)
  const [pending, setPending] = useState<PendingChange | null>(null)
  // V-0037 (G): los Términos prometen que al suspender una cuenta se le avisa la razón
  const [razon, setRazon] = useState('')
  const [creating, setCreating] = useState(false)
  const [createErrors, setCreateErrors] = useState<Record<string, string>>({})

  // La búsqueda va al servidor (correo, nombre o apellido), sin una petición por cada tecla
  const debouncedSearch = useDebouncedValue(search.trim(), 300)
  const filters = {
    role: role || undefined,
    is_active: status === 'active' ? true : status === 'suspended' ? false : undefined,
    bids_blocked: status === 'bids_blocked' || undefined,
    search: debouncedSearch || undefined,
    page,
  }

  const { data, isLoading, isError } = useQuery({
    queryKey: ['admin-users', filters],
    queryFn: () => listAdminUsers(filters),
    staleTime: 30_000,
    refetchInterval: 30_000,
    retry: 1,
  })

  const users = data?.results ?? []
  const total = data?.count ?? 0

  const refresh = async () => {
    await queryClient.invalidateQueries({ queryKey: ['admin-users'] })
    await queryClient.invalidateQueries({ queryKey: ['admin-metrics'] })
  }

  // RF34: crear cuentas con cualquier rol (por ejemplo, gestores culturales y administradores)
  const createMutation = useMutation({
    mutationFn: createAdminUser,
    onMutate: () => setCreateErrors({}),
    onSuccess: async (user) => {
      setCreating(false)
      await refresh()
      toast.success(`Cuenta creada. Enviamos la contraseña temporal a ${user.email}.`)
    },
    onError: (error) => {
      const fields = getApiFieldErrors(error)
      setCreateErrors(fields)
      if (Object.keys(fields).length === 0) toast.error(getApiErrorMessage(error))
    },
  })

  const deleteMutation = useMutation({
    mutationFn: deleteAdminUser,
    onSuccess: async () => {
      await refresh()
      toast.success('Usuario eliminado.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
    onSettled: () => setPending(null),
  })

  const updateMutation = useMutation({
    mutationFn: ({
      id,
      payload,
    }: {
      id: string
      payload: { role?: UserRole; is_active?: boolean; suspension_reason?: string }
    }) => updateAdminUser(id, payload),
    onSuccess: async (_data, { payload }) => {
      await refresh()
      toast.success(
        payload.role
          ? 'Rol actualizado.'
          : payload.is_active
            ? 'Cuenta restaurada.'
            : 'Cuenta suspendida. Le enviamos la razón por correo.',
      )
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
    onSettled: () => {
      setPending(null)
      setRazon('')
    },
  })

  const enableBidsMutation = useMutation({
    mutationFn: (id: string) => enableUserBids(id),
    onSuccess: async () => {
      await refresh()
      toast.success(TEXTOS_SUBASTA.pujasHabilitadas)
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
    onSettled: () => setPending(null),
  })

  const askRoleChange = (user: AdminUserListItem, next: UserRole) => {
    // Un admin no puede quitarse su propio rol (el backend no lo impide, se valida aquí)
    if (user.id === currentUserId) {
      toast.error('No puedes cambiar tu propio rol de administrador.')
      return
    }
    if (next !== user.role) setPending({ kind: 'role', user, role: next })
  }

  const askToggleActive = (user: AdminUserListItem) => {
    if (user.id === currentUserId) {
      toast.error('No puedes suspender tu propia cuenta.')
      return
    }
    setPending({ kind: 'active', user, active: !user.is_active })
  }

  const handleDelete = (user: AdminUserListItem) => setPending({ kind: 'delete', user })

  const confirmPending = (change: PendingChange) => {
    if (change.kind === 'delete') {
      deleteMutation.mutate(change.user.id)
      return
    }
    if (change.kind === 'bids') {
      enableBidsMutation.mutate(change.user.id)
      return
    }
    updateMutation.mutate({
      id: change.user.id,
      payload:
        change.kind === 'role'
          ? { role: change.role }
          : change.active
            ? { is_active: true }
            : { is_active: false, suspension_reason: razon.trim() },
    })
  }

  const hasFilters = Boolean(debouncedSearch || role || status !== 'all')
  const busy = updateMutation.isPending || deleteMutation.isPending || enableBidsMutation.isPending
  const dialog = pending ? dialogFor(pending) : null
  const suspende = pending?.kind === 'active' && !pending.active

  return (
    <>
      <AdminPageHeader
        title="Usuarios"
        subtitle={`${total} usuario${total === 1 ? '' : 's'} ${hasFilters ? 'encontrado' : 'registrado'}${total === 1 ? '' : 's'}`}
        actions={creating ? undefined : <Button onClick={() => setCreating(true)}>Crear cuenta</Button>}
      />

      <div>
        {creating && (
          <CreateAccountForm
            pending={createMutation.isPending}
            serverErrors={createErrors}
            onSubmit={(values) => createMutation.mutate(values)}
            onCancel={() => {
              setCreating(false)
              setCreateErrors({})
            }}
          />
        )}

        <AdminUserFilters
          search={search}
          role={role}
          status={status}
          onSearchChange={(value) => {
            setSearch(value)
            setPage(1)
          }}
          onRoleChange={(value) => {
            setRole(value)
            setPage(1)
          }}
          onStatusChange={(value) => {
            setStatus(value)
            setPage(1)
          }}
        />

        {isLoading ? (
          <div className="space-y-3">
            {Array.from({ length: 6 }).map((_, i) => (
              <div key={i} className="h-14 animate-pulse rounded-lg border border-border bg-bg-subtle" />
            ))}
          </div>
        ) : isError ? (
          <div className="rounded-card border border-error/30 bg-error/5 p-6 text-sm text-error">
            No se pudo cargar el listado de usuarios. Intenta de nuevo más tarde.
          </div>
        ) : users.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-secondary">
            <Users size={40} className="opacity-30" />
            <p className="text-sm">
              {hasFilters ? 'Sin resultados para tu búsqueda.' : 'No hay usuarios registrados.'}
            </p>
          </div>
        ) : (
          <div className="overflow-hidden rounded-xl border border-border">
            <table className="block w-full text-left md:table">
              <thead className="hidden border-b border-border bg-bg-subtle/40 md:table-header-group">
                <tr>
                  <TableHeaderCells columns={['Usuario', 'Correo', 'Rol', 'Estado', 'Acciones']} />
                </tr>
              </thead>
              <tbody className="block divide-y divide-border md:table-row-group">
                {users.map((user) => (
                  <AdminUserRow
                    key={user.id}
                    user={user}
                    isSelf={user.id === currentUserId}
                    busy={busy}
                    onRoleChange={askRoleChange}
                    onToggleActive={askToggleActive}
                    onDelete={handleDelete}
                    onEnableBids={(user) => setPending({ kind: 'bids', user })}
                  />
                ))}
              </tbody>
            </table>
          </div>
        )}

        {/* data.page puede ser menor que page si la página pedida quedó vacía */}
        <Pager
          page={data?.page ?? page}
          hasPrev={Boolean(data?.previous)}
          hasNext={Boolean(data?.next)}
          onChange={setPage}
        />
      </div>

      <ConfirmDialog
        open={dialog !== null}
        title={dialog?.title ?? ''}
        description={dialog?.description}
        confirmLabel={busy ? 'Guardando…' : (dialog?.confirmLabel ?? '')}
        tone={dialog?.tone}
        isPending={busy}
        confirmDisabled={suspende && !razon.trim()}
        // El diálogo solo se abre (y por lo tanto solo confirma) cuando hay un cambio pendiente
        onConfirm={() => confirmPending(pending!)}
        onCancel={() => {
          setPending(null)
          setRazon('')
        }}
      >
        {suspende && (
          <div className="space-y-1.5">
            <Label htmlFor="razon-suspension">Razón de la suspensión</Label>
            <Textarea
              id="razon-suspension"
              rows={3}
              maxLength={500}
              value={razon}
              onChange={(e) => setRazon(e.target.value)}
            />
          </div>
        )}
      </ConfirmDialog>
    </>
  )
}
