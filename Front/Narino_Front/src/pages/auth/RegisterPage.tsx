import { Link } from 'react-router-dom'

import { AuthPageLayout } from '@/components/auth/auth-page-layout'
import { RegisterForm } from '@/components/auth/register-form'

export default function RegisterPage() {
  return (
    <AuthPageLayout
      kicker="Únete a la fiesta"
      title="Crea tu cuenta"
      subtitle="Toma menos de un minuto. Luego te enviaremos un correo para verificarla."
      footer={
        <p className="text-sm text-text-secondary">
          ¿Ya tienes cuenta?{' '}
          <Link to="/login" className="font-semibold text-azul hover:underline">
            Iniciar sesión
          </Link>
        </p>
      }
    >
      <RegisterForm />
    </AuthPageLayout>
  )
}
