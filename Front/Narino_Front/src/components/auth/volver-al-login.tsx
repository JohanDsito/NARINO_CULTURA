import { Link } from 'react-router-dom'

/** Enlace de abajo de la tarjeta en recuperar la contraseña: el nombre accesible es el texto visible (WCAG 2.5.3). */
export function VolverAlLogin() {
  return (
    <Link to="/login" className="inline-block text-sm font-medium text-azul hover:underline">
      Volver a iniciar sesión
    </Link>
  )
}
