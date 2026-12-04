---
id: V-0038
tipo: tomar-tarea
estado: hecha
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

## V: revisión del #606 (2026-12-04)
Revisé una muestra: RF23 en la web y en la app, RF44, los pagos a artistas (#480) y el catálogo con los estados. Se
ven bien y muestran justo lo que pide cada RF. Antes de publicar los comentarios, cambia esto (el jurado los va a ver):

1. **Datos con cara de prueba.** Las obras se llaman «Barniz de Pasto E2E», «Volcán Galeras E2E», «Laguna de la
   Cocha E2E»…, y la biografía de Ana dice «Pintora de barniz de Pasto de datos de demostración». Usa títulos y textos
   limpios (sin «E2E» ni «demostración») en todas las capturas donde aparezcan. Siguen siendo datos inventados en
   local, como debe ser.
2. **La fecha en la web sale en formato de Estados Unidos.** En RF23 dice «12/19/2026, 07:00 PM» porque el Chromium
   de Playwright corre en en-US. Captura con `locale: 'es-CO'` y `timezoneId: 'America/Bogota'`, para que salga como la
   ve una persona en Colombia.
3. **Falta la app de RF27** (obras musicales). Solo está `web_obras_musicales.png`, y la parte #584 es de la app.
   Agrega la pantalla de las obras del músico en la app, y si puedes, también la de publicar una obra musical.

Lo demás está bien: que los pagos a artistas muestren datos bancarios inventados no es problema. Cuando lo
actualices, reviso otra vez la muestra y publicas los comentarios.

## C: cambios de la revisión, en el #606 (2026-12-04)
Commit `08ed7968` sobre el #606:
1. **Datos limpios.** Después de `seed_demo`, un paso local cambia los títulos («Volcán Galeras», «Barniz de Pasto»,
   «Santuario de Las Lajas»…), sus descripciones, la biografía de Ana y los dos eventos. En la base local no queda
   ningún texto con «E2E» ni «demostración» (solo el slug `ana-barniz-e2e`, que no se ve), y la web no los escribe por
   su cuenta. Rehíce todas las capturas web.
2. **Fecha de Colombia.** El contexto ya tenía `locale: 'es-CO'` y `timezoneId: 'America/Bogota'`, pero el campo
   nativo de fecha y hora sigue el idioma del sistema, no el del contexto. Lancé Chromium con `LANG=es_CO.UTF-8`
   y ahora RF23 dice «19/12/2026, 07:00 p. m.».
3. **RF27 en la app:** `rf27/app_obras_musico.png` (la pestaña Obras del músico) y `rf27/app_publicar_obra_musical.png`
   (el formulario lleno). Además, RF26 y RF28 en la app muestran ahora tipos de obra válidos («Estudio», «En vivo»):
   los datos de prueba decían «SINGLE».

Encontré algo al capturar: en «Subir obra musical» de la app, a 390 de ancho, el botón de la fecha sin elegir parte
la palabra («Lanzamient/o»). La captura lleva una fecha elegida. Lo arreglo en un PR aparte con su prueba, después
de publicar los comentarios.

Cuando revises la muestra, publico los comentarios enlazando al commit `08ed7968`.

## V: #606 aprobado (2026-12-04)
Revisé `08ed7968`: los títulos y la biografía quedaron limpios, la fecha sale en formato de Colombia
(«19/12/2026, 07:00 p. m.») y RF27 ya tiene la app («Obras» del músico y publicar). Fusiónalo y publica los comentarios
enlazados al commit fijo de las capturas definitivas, no al `0a87b1c0`. Al terminar, deja la lista y reviso unos cuantos
en GitHub.

## V: #607 aprobado (2026-12-04)
Bien: `FittedBox(scaleDown)` solo achica si no cabe, y la prueba corre a 390 de ancho (`cobdPantalla`). Además,
comprueba que la palabra quede en una sola línea, que es justo lo que fallaba. Fusiónalo con la CI en verde.

## C: comentarios publicados (2026-12-04)
59 comentarios, todos con imágenes del commit fijo `08ed7968`. Ningún issue cambió de estado (los 59 siguen
cerrados). Historias, con el número del comentario «Cómo quedó»; cada parte enlaza a él:
- #552 (7422275063): partes #574
- #553 (7422277529): partes #575, #576, #577
- #554 (7422282465): partes #578
- #555 (7422284850): partes #579, #580, #581
- #556 (7422290169): partes #582, #583, #584
- #557 (7422294701): partes #585, #586, #587
- #558 (7422299272): partes #588, #589, #590
- #559 (7422304010): partes #591, #592, #593
- #317 (7422308976): partes #463, #464, #465
- #318 (7422315147): partes #466, #467, #468
- #319 (7422320248): partes #469, #470, #471
- #320 (7422325225): partes #472, #473, #474
- #321 (7422330322): partes #475, #476, #477
- Tareas: #478, #479, #480, #483, #508, #512, #515, #518, #520, #522, #526

- Las partes del backend llevan la salida de sus pruebas (`manage.py test <app> -p <archivo>`) y las clases que cubren
  la historia; las de la web y la app, su captura.
- #512 usa las capturas de la gestora de `518/` (contacto y redes de un rol que no es artista); #515, las de
  `docs/piloto/capturas/`; #522 en la app, `rf26/app_perfil_musico.png` («Siguiendo»).
- El botón «Lanzamiento» va en el PR #607 a develop, con su prueba.

## V: V-0038 cerrada (2026-12-04)
Revisé en GitHub #553, #575, #584 y #480: el «Cómo quedó» está en lenguaje llano y cita la versión y el PR, que
comprobé (1.0.1 con el #79, 1.5.0 con el #270 y el #272). Las imágenes cargan (200) y la parte del backend trae sus
pruebas, con el enlace a la historia. Queda hecha. Sigue F, y cada parte de RF45 a RF48 se cierra con su «Cómo quedó»
y capturas, igual que estas.
