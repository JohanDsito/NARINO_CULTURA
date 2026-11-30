import { Link } from 'react-router-dom'

import { AuthPageLayout } from '@/components/auth/auth-page-layout'
import { RegisterForm } from '@/components/auth/register-form'

export default function RegisterPage() {
  return (
    <AuthPageLayout
      intro="Únete a nuestra comunidad de artistas, visitantes y gestores culturales para transformar el ecosistema artístico de Nariño."
      cta={{ label: 'Conocer artistas', to: '/artists', ariaLabel: 'Explorar artistas' }}
      title="Crear cuenta"
      scrollable
      footer={
        <p className="text-sm text-text-secondary">
          ¿Ya tienes cuenta?{' '}
          <Link to="/login" className="text-azul font-semibold hover:underline">
            Inicia sesión aquí
          </Link>
        </p>
      }
    >
      <RegisterForm />
    </AuthPageLayout>
  )
}
