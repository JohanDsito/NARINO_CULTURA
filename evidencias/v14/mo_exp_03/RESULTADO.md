# MO-EXP-03 — interrupciones durante el flujo de compra — 2026-12-01, ELI-NX9 (Android 17, API 37)

Interrupciones **reales** del sistema, hechas por `adb` desde el PC mientras la prueba esperaba en cada pantalla
(`exp03_interrupciones.sh` y `mo_exp_03_interrupciones_test.dart`), con una obra en el carrito y el backend local:

| Paso del caso | Qué se hizo | Resultado |
|---|---|---|
| Iniciar la compra | Tienda → Carrito con «Volcán Galeras E2E» | `1_carrito_antes.png` |
| Minimizar 30 s y volver | `KEYCODE_HOME` a las 00:39:59; volvió a las 00:40:29 | El carrito conserva la obra y «Continuar al pago» (`2_carrito_despues.png`) |
| Continuar al pago | Se crea la orden y abre «Pagar» con el resumen | — |
| Rotar durante el pago | Horizontal de 00:40:44 a 00:40:55 y de vuelta a vertical | Sin crash; el resumen, la obra y «Pagar $450.000» siguen (`3_pago_horizontal.png`, `4_pago_vertical.png`) |

La configuración de rotación del teléfono se restauró al terminar (`accelerometer_rotation` 0 y `user_rotation` 0,
los mismos valores que tenía antes).

**Resultado: PASA.** Observación menor: en horizontal el total del resumen queda en parte bajo la barra del botón de
pago, aunque la vista se puede desplazar.
