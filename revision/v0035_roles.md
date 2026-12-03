# Matriz de roles (V-0035)

La regla contra la que se revisa cada pantalla de la web y de la app. Para cada rol dice si tiene la pantalla o la
acción («sí») o no («no»). La razón va al lado. Cuando el rol no la tiene:
- el cliente no la muestra;
- si llega por la URL, el back responde 403 y el cliente lo saca con un mensaje.

Las filas marcadas **(decide Valery)** son decisiones de producto. Las opciones están en «Para Valery», al final, y hasta
que respondas valen como están hoy.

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
| Cambiar la contraseña, privacidad, eliminar la cuenta | no | sí | sí | sí | sí | sí | Derechos de la persona (Ley 1581). Sobre el último administrador, ver «Para Valery» 3 |
| Seguir artistas y músicos, «Siguiendo» | no | sí | sí | sí | sí | no | El administrador modera; seguir es de quien usa la plataforma **(decide Valery)** |

## Comprar

| Pantalla o acción | S | C | A | AM | G | Ad | Razón |
|---|---|---|---|---|---|---|---|
| Favoritos | no | sí | sí | sí | sí | no | **(decide Valery)** |
| Carrito, checkout, pagar, resultado del pago | no | sí | sí | sí | sí | no | El artista y el gestor también compran. El administrador no **(decide Valery)** |
| Mis compras (pedidos) | no | sí | sí | sí | sí | no | Va con comprar |
| Pujar | no | sí | sí | sí | sí | no | El artista no puja en sus propias subastas (el back ya lo impide). El administrador no **(decide Valery)** |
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
| Aprobar o rechazar eventos propuestos | no | no | no | no | sí | sí | Moderación de la agenda |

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

## Para Valery

1. **¿El administrador compra, puja, sigue y guarda favoritos?** Hoy puede hacer las cuatro cosas.
   - **(a)** No, ninguna: solo modera. Las quito en la web y en la app, y el back responde 403. **Lo recomiendo**, por
     lo mismo que con vender: es la cuenta de quien modera, no de quien usa la plataforma.
   - **(b)** Sí, como cualquiera. Así se deja.
2. **¿El gestor cultural compra y puja?** Hoy sí, y la tabla lo deja así.
   - **(a)** Sí. **Lo recomiendo**: el gestor es una persona del sector y no modera ventas.
   - **(b)** No.
3. **¿Puede borrarse el último administrador?** Hoy sí: «Eliminar cuenta» no lo revisa, y la plataforma quedaría sin
   quien modere.
   - **(a)** No. El back responde 409 con «Eres el único administrador: crea otro antes de eliminar tu cuenta.».
     **Lo recomiendo.**
   - **(b)** Sí, como hoy.
