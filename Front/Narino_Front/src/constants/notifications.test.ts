import { Bell } from 'lucide-react'
import { describe, expect, it } from 'vitest'

import { NOTIFICATION_TYPES, notificationType } from '@/constants/notifications'

describe('notificationType', () => {
  it('cubre los tipos de la bandeja del backend, sin ARTWORK_SOLD (solo va por correo)', () => {
    expect(Object.keys(NOTIFICATION_TYPES).sort()).toEqual(
      [
        'ARTWORK_APPROVED',
        'ARTWORK_PRICE_DROP',
        'ARTWORK_REJECTED',
        'AUCTION_BID',
        'AUCTION_CLOSED',
        'AUCTION_OPENED',
        'AUCTION_PAYMENT_EXPIRED',
        'AUCTION_PENDING',
        'AUCTION_REJECTED',
        'EVENT_PUBLISHED',
        'EVENT_REGISTRATION',
        'EVENT_REMINDER',
        'ORDER_RESERVATION_EXPIRED',
        'PAYMENT_WEBHOOK',
        'PROFILE_REMINDER',
      ].sort(),
    )
    expect(notificationType('ARTWORK_SOLD').label).toBe('Aviso')
  })

  it('devuelve etiqueta e ícono conocidos o uno genérico', () => {
    expect(notificationType('ARTWORK_PRICE_DROP').label).toBe('Bajada de precio')
    expect(notificationType('PROFILE_REMINDER').label).toBe('Recordatorio de perfil')
    expect(notificationType('ARTWORK_APPROVED').icon).toBe(NOTIFICATION_TYPES.ARTWORK_APPROVED.icon)
    expect(notificationType('INVENTADO')).toEqual({ label: 'Aviso', icon: Bell })
  })
})
