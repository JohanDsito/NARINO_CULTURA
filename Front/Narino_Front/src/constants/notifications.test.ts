import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

import { Bell } from 'lucide-react'
import { describe, expect, it } from 'vitest'

import { NOTIFICATION_TYPES, notificationType } from '@/constants/notifications'

// Los tipos que el backend guarda en la bandeja: las llaves de BUILDERS y los TIPOS_SIN_BUILDER (los que crea una
// migración) en services/notification_inbox.py
const inbox = readFileSync(resolve(__dirname, '../../../../Backend/narinocultura_backend/services/notification_inbox.py'), 'utf-8')
const tiposDelBackend = [
  ...inbox.slice(inbox.indexOf('BUILDERS = {'), inbox.indexOf('def build_inbox_items')).matchAll(/^ {4}"([A-Z_]+)"[:,]/gm),
].map(([, tipo]) => tipo)

describe('notificationType', () => {
  it('cubre exactamente los tipos de la bandeja del backend (ARTWORK_SOLD solo va por correo)', () => {
    expect(tiposDelBackend).toContain('PAYOUT_PAID')
    expect(tiposDelBackend).toContain('CONTACTO_PUBLICO')
    expect(Object.keys(NOTIFICATION_TYPES).sort()).toEqual(tiposDelBackend.sort())
    expect(notificationType('ARTWORK_SOLD').label).toBe('Aviso')
  })

  it('devuelve etiqueta e ícono conocidos o uno genérico', () => {
    expect(notificationType('ARTWORK_PRICE_DROP').label).toBe('Bajada de precio')
    expect(notificationType('PROFILE_REMINDER').label).toBe('Recordatorio de perfil')
    expect(notificationType('PAYOUT_PAID').label).toBe('Pago recibido')
    expect(notificationType('EVENT_CHANGED').label).toBe('Cambio en un evento')
    expect(notificationType('EVENT_CANCELLED').label).toBe('Evento cancelado')
    expect(notificationType('ARTWORK_APPROVED').icon).toBe(NOTIFICATION_TYPES.ARTWORK_APPROVED.icon)
    expect(notificationType('INVENTADO')).toEqual({ label: 'Aviso', icon: Bell })
  })
})

describe('avisos del pago de subastas (#508)', () => {
  it('se llaman como en docs/GLOSARIO.md', () => {
    const glosario = readFileSync(resolve(__dirname, '../../../../docs/GLOSARIO.md'), 'utf-8')
    for (const tipo of ['AUCTION_PAYMENT_REMINDER', 'AUCTION_SECOND_OFFER', 'AUCTION_NOT_PAID', 'AUCTION_PAYMENT_DECLINED', 'BIDS_BLOCKED'] as const) {
      expect(glosario).toContain(`\`${tipo}\` «${NOTIFICATION_TYPES[tipo].label}»`)
    }
  })
})
