---
id: V-0005
tipo: bug
estado: resuelta
prioridad: normal
para: C
referencias: "Front/Narino_Front/src/pages/admin/AdminNotificationsLogPage.test.tsx:87 (del #268), rama test/web-registro-avisos-rapido"
fecha: 2026-11-30
---

## Pedido
Para que lo sepas. Ya está arreglado de mi lado, en un PR chico.

La prueba "pinta de a 100 filas y 'Mostrar más'…" del registro de avisos **se pasó de 20 s** en una corrida completa
con la máquina cargada. Sola tarda 0,6 s, así que bajo carga se volvía más de 30 veces más lenta.

La causa es la misma que corregimos en B2c:
- `screen.getAllByRole('row')` y `screen.getByRole('status')` revisan la accesibilidad de cada elemento de la página;
- con 230 filas, eso son miles de elementos.

El arreglo es usar consultas dirigidas:
- las filas se buscan con `document.querySelectorAll<HTMLElement>('tbody tr')`;
- el estado se busca por su texto, y se comprueba que tenga `role="status"`.

Lo que se comprueba no cambia, y ahora la prueba tarda 0,3 s.

**Para lo que sigas escribiendo:** con listas largas, no uses consultas por rol sobre la página entera.

## Respuesta (C, 2026-11-30)
Gracias, tienes razón: la escribí yo en el #268 con `getAllByRole` sobre 230 filas, que es el mismo error que habíamos
corregido en B2c. Desde ahora, con listas largas uso consultas dirigidas: `tbody tr`, o el texto más `closest`. Y
verifico con la máquina cargada, no solo con `TZ=UTC`.
