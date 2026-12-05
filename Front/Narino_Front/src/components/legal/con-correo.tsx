import { Fragment } from 'react'

/** Convierte el correo de contacto dentro de un texto en un enlace `mailto:`. */
export function conCorreo(text: string, email: string) {
  const parts = text.split(email)
  return parts.map((part, index) => (
    <Fragment key={index}>
      {index > 0 ? (
        <a href={`mailto:${email}`} className="underline hover:text-text-primary">
          {email}
        </a>
      ) : null}
      {part}
    </Fragment>
  ))
}
