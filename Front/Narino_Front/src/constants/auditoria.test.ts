import { describe, expect, it } from 'vitest'

import { cambiosDeAuditoria, valorDeAuditoria } from '@/constants/auditoria'

describe('registro de auditoría: cómo se leen los cambios', () => {
  it('roles, estados, sí/no y lo que no había', () => {
    expect(valorDeAuditoria('role', 'GESTOR_CULTURAL')).toBe('Gestor cultural')
    expect(valorDeAuditoria('status', 'DISPONIBLE')).toBe('Disponible')
    expect(valorDeAuditoria('status', 'POR_REEMBOLSAR')).toBe('Por reembolsar')
    expect(valorDeAuditoria('status', 'OTRO')).toBe('OTRO')
    expect(valorDeAuditoria('is_active', false)).toBe('No')
    expect(valorDeAuditoria('is_verified', true)).toBe('Sí')
    expect(valorDeAuditoria('role', null)).toBe('—')
    expect(valorDeAuditoria('phone', '')).toBe('—')
    expect(valorDeAuditoria('first_name', 'Rosa')).toBe('Rosa')
  })

  it('una línea por campo, con el nombre del campo', () => {
    expect(cambiosDeAuditoria({ role: ['COMPRADOR', 'ARTISTA'], is_active: [true, false], otro: [1, 2] })).toEqual([
      'Rol: Comprador → Artista',
      'Cuenta activa: Sí → No',
      'otro: 1 → 2',
    ])
  })
})
