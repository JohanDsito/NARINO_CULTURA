import { Link } from 'react-router-dom'

import { AuthPageLayout } from '@/components/auth/auth-page-layout'
import { LoginForm } from '@/components/auth/login-form'
import { PilotJoin } from '@/components/pilot/pilot-join'

export default function LoginPage() {
  return (
    <AuthPageLayout
      intro="Nariño Cultura es la plataforma para impulsar el ecosistema artístico como artista en la ciudad de Pasto."
      cta={{ label: 'Explorar obras', to: '/artworks' }}
      title="Iniciar sesión"
      footer={
        <>
          <p className="text-sm text-text-secondary">
            ¿No tienes cuenta?{' '}
            <Link to="/register" className="text-azul font-semibold hover:underline">
              Crear una aquí
            </Link>
          </p>
          <Link to="/forgot-password" className="inline-block text-sm text-azul hover:underline font-medium">
            ¿Olvidaste tu contraseña?
          </Link>
          <div>
            <PilotJoin />
          </div>
        </>
      }
    >
      <LoginForm />
    </AuthPageLayout>
  )
}
