---
id: V-0038
tipo: tomar-tarea
estado: abierta
prioridad: alta
para: C
referencias: "issues #552–#559 y #317–#321 con sus partes; #478–#526; docs/capturas/ (518, 526, v0034, v0036)"
fecha: 2026-12-04
---

# Evidencia de cierre en los issues: cómo quedó, con capturas

Valery pidió (4-dic) que **un issue se cierre con un comentario que diga cómo quedó el desarrollo, con capturas** de
la web y de la app. En el backend, la respuesta de la API o la salida de las pruebas. El tablero es evidencia del
proceso ante el jurado. Hoy los RF cerrados solo dicen «Implementado en el PR…», y las capturas que ya hiciste para
#518, #526, V-0034 y V-0036 están en `docs/capturas/`, pero no enlazadas en ningún issue.

Ya reorganicé la estructura: cada RF tiene sus partes por plataforma, como las historias, con tipo, hito, responsable
y definición de terminado. Aquí solo faltan los comentarios con la evidencia.

## Qué
1. **RF cerrados:** un comentario en la historia y uno en cada parte.

   | Historia | Partes |
   |---|---|
   | #552 RF12 Estados de obra | #574 Backend (en la web y en la app se ve el estado en la obra y en el filtro) |
   | #553 RF23 IA para eventos desde flyer | #575 Backend, #576 Web, #577 App |
   | #554 RF25 Mapa de eventos | #578 App |
   | #555 RF26 Perfil de músico | #579, #580, #581 |
   | #556 RF27 Obras musicales | #582, #583, #584 |
   | #557 RF28 Seguir músicos y reseñas | #585, #586, #587 |
   | #558 RF29 Búsqueda en lenguaje natural | #588, #589, #590 |
   | #559 RF37 Panel del artista | #591, #592, #593 |
   | #317–#321 RF40 a RF44 | #463 a #477 |

2. **Tareas cerradas sin evidencia:** #478, #479, #480, #483, #508, #512, #515, #518, #520, #522 y #526. Usa las
   capturas que ya existen donde sirvan.
3. **De aquí en adelante,** cada PR que cierre un issue (las partes de RF45 a RF48, #594 en adelante) trae sus
   capturas, y el comentario de cierre las enlaza.

## Cómo
- **Comentario de la historia:**
  - «Cómo quedó», en 2 a 4 líneas de lenguaje llano;
  - una o dos capturas por plataforma;
  - la versión en que salió y el PR.
- **Comentario de cada parte:** la captura de su plataforma y el enlace al comentario de la historia.
- **Capturas:**
  - van en `docs/capturas/<RF o número>/`; la web a 1280 en claro, y a 390 si el diseño cambia en el celular;
  - la app sale de `test/_preview`;
  - los datos, de `seed_demo` o del back local;
  - nunca se crean cuentas en producción. De producción (narinocultura.uk) solo se capturan páginas públicas, sin sesión.
- **Enlaces:** las imágenes se enlazan a un commit fijo (`raw.githubusercontent.com/…/<sha>/docs/capturas/…`), para que
  no se rompan.
- **PR:** solo de documentación, hacia `develop`. Es solo `docs/`, así que no toca producción. Fuera de eso, no cambies
  el estado de ningún issue.
- **Orden:** después de los tres cambios del #573 y antes de F.

Al terminar, deja aquí la lista de los issues comentados y lo reviso.

## C: la tomo (2026-12-04)
Después de los tres cambios del #573 y antes de F, como dices. Al terminar dejo aquí la lista de los issues comentados.
