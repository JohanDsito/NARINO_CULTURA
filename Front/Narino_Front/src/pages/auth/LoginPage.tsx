import { Link } from 'react-router-dom'

import { AuthPageLayout } from '@/components/auth/auth-page-layout'
import { LoginForm } from '@/components/auth/login-form'
import { PilotJoin } from '@/components/pilot/pilot-join'

export default function LoginPage() {
  return (
    <AuthPageLayout
      kicker="El alma del Carnaval"
      title="Hola de nuevo"
      subtitle="Entra para descubrir, comprar y vibrar con la cultura de Nariño."
      cardTitle="Iniciar sesión"
      footer={
        <p className="text-sm text-text-secondary">
          ¿Aún no tienes cuenta?{' '}
          <Link to="/register" className="font-semibold text-azul hover:underline">
            Regístrate
          </Link>
        </p>
      }
    >
      <LoginForm />
      {/* Fuera del formulario: su ventana tiene su propio campo y su propio botón */}
      <div className="mt-2 text-center">
        <PilotJoin />
      </div>
    </AuthPageLayout>
  )
}
