import { AuthPageLayout } from '@/components/auth/auth-page-layout'
import { ForgotPasswordForm } from '@/components/auth/forgot-password-form'
import { VolverAlLogin } from '@/components/auth/volver-al-login'

export default function ForgotPasswordPage() {
  return (
    <AuthPageLayout
      kicker="Recupera tu acceso"
      title="¿Olvidaste tu contraseña?"
      subtitle="No pasa nada. Te enviamos un enlace para crear una nueva."
      cardTitle="Recuperar contraseña"
      description="Escribe el correo de tu cuenta y te enviaremos el enlace."
      footer={<VolverAlLogin />}
    >
      <ForgotPasswordForm />
    </AuthPageLayout>
  )
}
