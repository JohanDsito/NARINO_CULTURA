import { z } from 'zod'

// Una cuenta para transferir: los datos de pago del artista (#480) y la cuenta del reembolso por transferencia
// (V-0037, F). Las mismas reglas del backend (PayoutAccountSerializer), con sus mismos mensajes.
export const esquemaDeCuenta = z
  .object({
    holder_name: z.string().trim().min(1, 'Escribe el nombre del titular.').max(120),
    document_type: z.enum(['CC', 'CE', 'NIT', 'PASAPORTE']),
    document_number: z
      .string()
      .trim()
      .regex(/^[0-9A-Za-z-]{5,20}$/, 'Escribe el número de documento sin espacios ni puntos (5 a 20 caracteres).'),
    method: z.enum(['BANCO', 'NEQUI']),
    bank_name: z.string().trim(),
    account_type: z.enum(['', 'AHORROS', 'CORRIENTE']),
    account_number: z.string().trim(),
    nequi_phone: z.string().trim(),
  })
  .superRefine((v, ctx) => {
    const falta = (path: keyof typeof v, message: string) => ctx.addIssue({ code: 'custom', path: [path], message })
    if (v.method === 'NEQUI') {
      if (!/^3\d{9}$/.test(v.nequi_phone)) falta('nequi_phone', 'Escribe el celular de Nequi: 10 dígitos, empieza por 3.')
      return
    }
    if (!v.bank_name) falta('bank_name', 'Escribe el banco.')
    if (!v.account_type) falta('account_type', 'Elige si la cuenta es de ahorros o corriente.')
    if (!/^\d{6,20}$/.test(v.account_number)) falta('account_number', 'Escribe el número de cuenta, solo dígitos (6 a 20).')
  })

export type ValoresDeCuenta = z.infer<typeof esquemaDeCuenta>

export const CUENTA_VACIA: ValoresDeCuenta = {
  holder_name: '',
  document_type: 'CC',
  document_number: '',
  method: 'BANCO',
  bank_name: '',
  account_type: '',
  account_number: '',
  nequi_phone: '',
}
