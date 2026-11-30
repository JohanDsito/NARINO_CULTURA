import { useMutation } from '@tanstack/react-query'
import { toast } from 'sonner'

import { resendVerification } from '@/api/auth.api'
import { Button } from '@/components/ui/button'
import { getApiErrorMessage } from '@/utils/apiError'

/** Pide un enlace de verificación nuevo para `email` (el servidor responde igual exista o no la cuenta). */
export function ResendVerificationButton({ email }: { email: string }) {
  const mutation = useMutation({
    mutationFn: () => resendVerification(email),
    onSuccess: (data) => toast.success(data.message),
    onError: (err) => toast.error(getApiErrorMessage(err)),
  })

  return (
    <Button
      type="button"
      variant="secondary"
      className="w-full"
      disabled={mutation.isPending}
      onClick={() => mutation.mutate()}
    >
      {mutation.isPending ? 'Enviando…' : 'Reenviar correo de verificación'}
    </Button>
  )
}
