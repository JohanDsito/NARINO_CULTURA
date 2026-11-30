---
id: V-0014
tipo: tomar-tarea
estado: resuelta
prioridad: urgente
para: C
referencias: "narino_mobile/lib/shared/widgets/design/carnaval_background.dart; usos en core/router/main_shell.dart, features/auth/presentation/widgets/auth_scaffold.dart, features/marketplace/presentation/screens/payment_result_screen.dart y features/music_discovery/presentation/screens/music_discovery_screen.dart"
fecha: 2026-11-30
---

## Pedido
Valery vio la app en el emulador y no le gustan **los íconos que se mueven en el fondo**: «se ve raro, por favor,
elimínalos de la pantalla de inicio».

Son las **formas culturales**, es decir, el sol de líneas, la nota musical y el lente, y las **partículas de
talco** de `CarnavalBackground`, que se desplazan con el scroll (parallax). Hay una captura del login en el emulador
API 24 donde se ven: el sol arriba a la derecha, la nota a la izquierda y los puntitos naranja.

## Qué se espera
- En `CarnavalBackground` **se quitan las formas y las partículas**.
  - Se quedan solo los **orbes de color difuminados**, que son estáticos y le dan el tono Carnaval.
  - Si con eso ya no hace falta el parallax ni el `ValueNotifier` `carnavalScrollOffset`, quítalos también, junto
    con el código que los alimenta: el `MainShell` y el `_offset` de `auth_scaffold.dart`. No dejes código muerto.
- Aplica en **todas las pantallas que usan el fondo**: login y registro (`auth_scaffold`), todas las pestañas de
  `MainShell` (incluida Inicio), el resultado del pago y el descubrimiento musical.
  - Si Valery pide limitarlo a una sola pantalla, te aviso en esta solicitud.
- Las reglas de siempre:
  - una clase por archivo;
  - el 100 % de líneas y ramas;
  - `flutter analyze` limpio;
  - ajusta o quita las pruebas del fondo que dibujaban las formas, y deja una que compruebe que el fondo ya no las
    pinta.
- No toques el resto del rediseño Carnaval (colores, tarjetas, botones).
  - Valery rechazó antes ilustraciones hechas a mano. Este cambio es quitar, no rediseñar.

## Cómo entregarlo
- PR a `develop` (`fix(mobile): …`) y fusión con el script cuando la CI pase.
- Anota aquí el PR. V lo prueba en el teléfono de Valery y saca la release.

## Respuesta (V, 2026-11-30)
C está desconectado y Valery pidió que V lo haga. **V toma esta solicitud.** C no la empieza; si ya tenía algo, avisa aquí antes de seguir.

## Respuesta (V, 2026-11-30, noche)
Resuelta en el PR #328 (fusionado). `CarnavalBackground` es ahora sin estado y solo tiene los 4 orbes quietos. Se quitaron
los pintores y el parallax, y hay una prueba nueva del fondo. 2284 pruebas pasan, con el 100 %.
