# MO-EXP-01: navegación libre por todos los módulos, sin guion (2026-12-01)

**Dispositivo:** ELI-NX9, Android 17, con la app 1.8.1 (código de `main`) y el backend local con `seed_demo`, por `adb reverse`. **Cuenta:** comprador de demostración.

**Cómo se exploró.** No hay un guion fijo, así que se usó una exploración al azar con semilla, repetible (`mo_exp_01_exploracion_test.dart`, semilla 20261201, 120 pasos). En cada paso la prueba:
- cambia de pestaña, toca un elemento tocable que esté a la vista (elegido al azar) o vuelve atrás;
- cada 20 pasos visita la siguiente pestaña de un orden al azar, para recorrer los seis módulos.

No toca lo que saca de la app (enlaces externos, cámara, galería, Wompi) ni lo que cierra la sesión o borra datos.

**Qué cuenta como problema** (después de cada paso):
- una excepción;
- la pantalla roja de error;
- una carga que sigue a los 15 s.

Hubo una captura de pantalla cada 15 s.

| Corrida | Pasos | Toques | Pestañas | Atrás | Módulos | Problemas |
|---|---|---|---|---|---|---|
| 1 (`corrida_1/`) | 120 | 86 | 23 | 11 | 5: no salió Tienda | 0 |
| 2 (`corrida_2/`) | 120 | 84 | 28 | 8 | **6**: Inicio, Catálogo, Tienda, Subastas, Eventos y Perfil | **1** |
| 3 (`corrida_3/`), con el arreglo (#347) | 120 | 84 | 28 | 8 | **6** | **0** |

La corrida 1 no visitó Tienda por azar. Por eso la prueba se corrigió para recorrer las seis pestañas, y se repitió.

**Problema encontrado (corrida 2, paso 115).** `Bad state: Cannot use "ref" after the widget was disposed.`
- **Cómo se llega:** Perfil → Mis favoritos → quitar una obra (aparece el aviso con «Deshacer») → volver a Perfil → tocar «Deshacer».
- **Causa:** el aviso sigue a la vista después de cerrar Favoritos, y su acción usaba el `ref` de esa pantalla.
- **El mismo error en otro lugar:** «Ver carrito», en el detalle de la obra, usaba el `context` de una barra ya cerrada.
- **Arreglo:** los dos se arreglaron con prueba en #347. Cada prueba reproduce el caso: sale de la pantalla y después toca la acción.

**Observación sobre la evidencia.** El registro de rutas muestra la pestaña base (`/profile`), no la pantalla abierta encima: el router informa la ruta de la pestaña. Las pantallas visitadas se ven en las etiquetas de lo tocado y en las capturas.

**Corrida 3 (con el arreglo).** Misma semilla y mismo recorrido: en el paso 115 se toca «Deshacer» después de salir de Favoritos, y ya no hay error. Hubo **0 problemas** en los seis módulos.

**Resultado: PASA.** No hubo crashes, pantallas en blanco prolongadas ni pantallas de error. El único hallazgo, una excepción al deshacer después de salir de la pantalla, se arregló con prueba (#347) y se comprobó en el teléfono.
