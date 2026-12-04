import { Link } from 'react-router-dom'

import type { DatoTarea, DatosTarea } from '@/pilot/guia'
import { isHttpUrl } from '@/utils/safeUrl'

function Pares({ items }: { items: DatoTarea[] }) {
  if (items.length === 0) return null
  return (
    <dl className="flex flex-wrap gap-x-4 gap-y-1">
      {items.map((dato) => (
        <div key={dato.label} className="flex gap-1">
          <dt className="text-text-secondary">{dato.label}:</dt>
          <dd className="font-medium text-text-primary">{dato.value}</dd>
        </div>
      ))}
    </dl>
  )
}

/**
 * «Datos para esta tarea» (V-0036), debajo de la instrucción: lo que el participante necesita sin que nadie se lo
 * dicte. La instrucción sigue nombrando solo el objetivo.
 */
export function DatosDeLaTarea({ datos }: { datos: DatosTarea }) {
  // Los enlaces los arma el backend; aun así, solo se abren los http(s)
  const enlaces = datos.links.filter((enlace) => isHttpUrl(enlace.url))
  // La pantalla es una ruta de esta misma web: nada que empiece por `//`, que sería otro sitio
  const pagina = datos.page && datos.page.path.startsWith('/') && !datos.page.path.startsWith('//') ? datos.page : null
  return (
    <section aria-label="Datos para esta tarea" className="flex flex-col gap-2 rounded-md bg-azul-tint p-3 text-sm">
      <p className="font-medium text-text-primary">Datos para esta tarea</p>
      <Pares items={datos.items} />
      {pagina && (
        <Link to={pagina.path} className="self-start font-medium text-azul hover:underline">
          {pagina.label}
        </Link>
      )}
      {datos.payment && (
        <div aria-label={datos.payment.title} role="group" className="flex flex-col gap-1 rounded-md bg-oro-tint p-2">
          <p className="font-medium text-text-primary">{datos.payment.title}</p>
          <Pares items={datos.payment.items} />
          {datos.payment.notes.map((nota) => (
            <p key={nota} className="text-text-primary">
              {nota}
            </p>
          ))}
        </div>
      )}
      {datos.notes.map((nota) => (
        <p key={nota} className="text-text-primary">
          {nota}
        </p>
      ))}
      {enlaces.length > 0 && (
        <ul className="flex flex-wrap gap-x-4 gap-y-1">
          {enlaces.map((enlace) => (
            <li key={enlace.url}>
              <a
                href={enlace.url}
                target="_blank"
                rel="noopener noreferrer"
                download
                className="font-medium text-azul hover:underline"
              >
                {enlace.label}
              </a>
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}
