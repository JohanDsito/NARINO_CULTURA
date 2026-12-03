import { AuthPageLayout } from '@/components/auth/auth-page-layout'
import { ForgotPasswordForm } from '@/components/auth/forgot-password-form'
import { VolverAlLogin } from '@/components/auth/volver-al-login'

export default function ForgotPasswordPage() {
  return (
    <AuthPageLayout
      title="Recuperar contraseña"
      description="Solicita un enlace de recuperación si olvidaste tu contraseña."
      footer={<VolverAlLogin />}
    >
      <ForgotPasswordForm />
    </AuthPageLayout>
  )
}
