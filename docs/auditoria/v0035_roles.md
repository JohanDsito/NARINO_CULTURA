# Matriz de roles (V-0035)

La regla contra la que se revisa cada pantalla de la web y de la app. Para cada rol dice si tiene la pantalla o la
acción («sí») o no («no»). La razón va al lado. Cuando el rol no la tiene:
- el cliente no la muestra;
- si llega por la URL, el back responde 403 y el cliente lo saca con un mensaje.

Las decisiones de producto ya están tomadas: las resolvió Valery y van al final, en «Decisiones de Valery».

**Roles:**
- **S:** sin sesión.
- **C:** comprador.
- **A:** artista.
- **AM:** artista con perfil musical.
- **G:** gestor cultural.
- **Ad:** administrador.

## Explorar (público)

| Pantalla o acción | S | C | A | AM | G | Ad | Razón |
|---|---|---|---|---|---|---|---|
| Inicio, catálogo, detalle de obra | sí | sí | sí | sí | sí | sí | Es la vitrina pública |
| Artistas, Músicos, perfiles públicos y filtros | sí | sí | sí | sí | sí | sí | Directorios públicos |
| Descubre tu sonido (búsqueda con IA) | sí | sí | sí | sí | sí | sí | Público |
| Eventos y su detalle | sí | sí | sí | sí | sí | sí | Agenda pública |
| Subastas y su sala (ver) | sí | sí | sí | sí | sí | sí | Público |
| Política de privacidad, descargar la app | sí | sí | sí | sí | sí | sí | Público |
| Asistente (chatbot) | sí | sí | sí | sí | sí | sí | Ayuda general |

## Cuenta

| Pantalla o acción | S | C | A | AM | G | Ad | Razón |
|---|---|---|---|---|---|---|---|
| Iniciar sesión, registrarse, recuperar la contraseña | sí | no | no | no | no | no | Solo tiene sentido sin sesión |
| Mi perfil y Editar perfil (nombre, foto, teléfono) | no | sí | sí | sí | sí | sí | Todo el que tiene cuenta |
| Enlaces e interruptor «Mostrar mi contacto y mis enlaces en público» | no | no | sí | sí | sí | no | Solo publica quien tiene perfil público u organiza eventos (#518) |
| Notificaciones | no | sí | sí | sí | sí | sí | Todo el que tiene cuenta |
| Cambiar la contraseña, privacidad, eliminar la cuenta | no | sí | sí | sí | sí | sí | Derechos de la persona (Ley 1581). El único administrador no puede eliminar la suya (decisión 4) |
| Seguir artistas y músicos, «Siguiendo» | no | sí | sí | sí | sí | no | El administrador modera; seguir es de quien usa la plataforma |

## Comprar

| Pantalla o acción | S | C | A | AM | G | Ad | Razón |
|---|---|---|---|---|---|---|---|
| Favoritos | no | sí | sí | sí | sí | no | Es de quien usa la plataforma; el administrador modera (decisión 1) |
| Carrito, checkout, pagar, resultado del pago | no | sí | sí | sí | sí | no | El artista y el gestor también compran. El administrador no |
| Mis compras (pedidos) | no | sí | sí | sí | sí | no | Va con comprar |
| Pujar | no | sí | sí | sí | sí | no | El artista no puja en sus propias subastas (el back ya lo impide). El administrador no |
| Historial de subastas | no | sí | sí | sí | sí | no | Lo de quien puja o subasta |

## Vender y perfil artístico

| Pantalla o acción | S | C | A | AM | G | Ad | Razón |
|---|---|---|---|---|---|---|---|
| Panel del artista, perfil artístico | no | no | sí | sí | no | no | Es de quien vende |
| Publicar, editar y retirar obras propias | no | no | sí | sí | no | no | Vende el artista (V-0035) |
| Abrir y editar subastas propias | no | no | sí | sí | no | no | Vende el artista (V-0035) |
| Mis ventas, Mis pagos, datos de pago, estadísticas | no | no | sí | sí | no | no | Vende el artista (V-0035) |
| Portafolio | no | no | sí | sí | no | no | Perfil artístico |
| Perfil musical, mis temas, publicar un tema | no | no | no* | sí | no | no | *El artista lo crea al elegir una disciplina musical; desde entonces es AM. Ya no lo crea otro rol (V-0035) |

## Eventos

| Pantalla o acción | S | C | A | AM | G | Ad | Razón |
|---|---|---|---|---|---|---|---|
| Proponer un evento (queda pendiente de aprobación) | no | no | sí | sí | no | no | El artista propone; lo aprueba la gestión |
| Crear y publicar eventos sin aprobación | no | no | no | no | sí | sí | Gestión cultural; el administrador crea los institucionales (V-0035, decisión 1) |
| Aprobar o rechazar eventos propuestos | no | no | no | no | no | sí | Moderación de la agenda: solo el administrador (decisión 3). El gestor publica los suyos sin aprobación |

## Administración

| Pantalla o acción | S | C | A | AM | G | Ad | Razón |
|---|---|---|---|---|---|---|---|
| Panel de administración (resumen, usuarios, obras, eventos, subastas, transacciones, notificaciones) | no | no | no | no | no | sí | Moderación |
| Moderar obras ajenas (editar, retirar, eliminar) | no | no | no | no | no | sí | Moderación |
| Aprobar o rechazar subastas | no | no | no | no | no | sí | Moderación |
| Pagos a artistas (liquidaciones) | no | no | no | no | no | sí | Lo hace la administración |
| Monitoreo del piloto | no | no | no | no | no | sí | Coordinación del piloto |

## Piloto

| Pantalla o acción | S | C | A | AM | G | Ad | Razón |
|---|---|---|---|---|---|---|---|
| Consentimiento, tareas y cuestionario del piloto (con su enlace) | sí | sí | sí | sí | sí | no | Lo hace cada participante; el administrador lo coordina |

## Decisiones de Valery (2026-12-03)

1. **El administrador no compra, no puja, no sigue ni guarda favoritos.** Solo modera y crea eventos institucionales,
   publicados sin aprobación (#542).
2. **El gestor cultural compra y puja**, como cualquiera que usa la plataforma.
3. **Aprobar o rechazar los eventos que proponen los artistas es solo del administrador.** El gestor publica los suyos,
   pero no modera los ajenos (#541).
4. **El único administrador no puede eliminar su cuenta:** 409 con «Eres el único administrador: crea otro antes de
   eliminar tu cuenta.» (#541). Quitarle el rol o suspenderlo desde el panel ya estaba impedido (#210).
5. **El contacto se publica solo con permiso:** el teléfono y los enlaces viven en la cuenta y salen con «Mostrar mi
   contacto y mis enlaces en público», apagado por defecto. No se publica ningún correo (#540).
