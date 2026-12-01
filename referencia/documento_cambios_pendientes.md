Copia de la lista de V (memoria del equipo de Valery, 30-nov) para la sección F de V-0017. El documento maestro es el
.docx de Drive `1RFhDQ8KHXn9P5GuB9_zOn3wzpTc3Qe6k`. Los índices de párrafo son de la versión de las 21:49.

# Cambios pendientes del documento (índices de párrafo en la versión de las 21:49)
1. **Versión en producción 1.7.1 → 1.8.0** en el resumen (párr. 22), el abstract (25), la app «1.7.1+10» → «1.8.0+11»
   (1258 y 1462), la celda de productos (2078), la versión vigente (2218) y el tercer objetivo (2341).
   - Hay que agregar v1.8.0 al párr. 583 («once» → «doce» versiones etiquetadas) y una fila en la Tabla 37.
   - **No tocar** los pies de figura con fecha (Figs. 41 y 52, párrs. 1315, 1457, 1756, 1759 y 1771): son evidencia
     de la 1.7.1.
2. **Tabla 28** (estado del plan maestro) **y Tabla 43** (columna Estado):
   - pasan a ejecutados CP-003, 005, 006, 009 y 012 a 015 (local; el 009 también por prueba automática), CP-W3C-021 a
     023, CP-ACC-027, CP-COMP-028 y CP-EXP-029, 030, 032 y 033;
   - CP-W3C-024 queda «ejecutado, no concluyente» (el validador no soporta `color-mix()`);
   - MO-IN y MO-PE quedan según lo que reporte C;
   - los 12 casos de Johan siguen pendientes.
   - Recalcular la nota de la Tabla 28 y el párr. 1825. Antes: 33 de 84 ejecutados o cubiertos y 30 pendientes.
     Sin MO-IN, ahora serían unos 51 de 84 y 12 pendientes; confirmar contando.
3. **Párrafo nuevo después de la Tabla 28** con los resultados. Las cifras están en V-0016, sección 2:
   - latencias locales del login, la carga y las escrituras;
   - el 429 desde el intento 21;
   - la puja con aviso por WebSocket en p95 de 34 ms;
   - SQLite bloquea con concurrencia 5: es el entorno, no la API, y producción usa PostgreSQL;
   - los hallazgos del W3C, axe y la exploración, corregidos en la 1.8.0 (#329 y #330).
4. **Tabla 30 (RNF):**
   - RNF01, RNF04 y RNF16 pasan de Configurado a Verificado (#329 y Cloudinary con 200 en producción);
   - RNF03 pasa de Parcial a Verificado (auditoría de 129 combinaciones, 29 públicas);
   - RNF12 sigue Parcial, con las cifras del monitor que dé C;
   - RNF08 depende del LCP de C;
   - RNF09 sigue Parcial (TalkBack lo hace Johan).
   - Recalcular la nota. Antes: 9 verificados, 3 configurados y 5 parciales.
5. **Párr. 2349 (recomendación) y 2368 (limitaciones):** quitar «faltan las validaciones del W3C y la mayor parte de
   las exploratorias», y dejar lo que de verdad falta: los casos móviles en dispositivo y el CSS no concluyente.
6. El guion de la sustentación (`DOCUMENTO_GRADO_MATERIAL/sustentacion/guion_sustentacion.md`) tiene que decir lo mismo.

## Piloto (actualizado el 30-nov, noche)
El kit al día con la 1.8.0 y con la Tabla 38 está en `DOCUMENTO_GRADO_MATERIAL/piloto/`: `LEEME.md` (guía completa),
`Protocolo_piloto_Narino_Cultura_v2.docx`, `Formato_participante_v2.docx` y `Resultados_piloto_v2.xlsx`. El xlsx tiene la
hoja nueva «Cliente y comparativa» para las Tablas 39, 40 y 41. Cuando Valery traiga el xlsx lleno, el párrafo, las
fotos y las frases, se llenan los [PENDIENTE] del piloto en el documento y en el guion (sección 5 del LEEME). **Wompi de producción está en modo de pruebas.** Valery lo confirmó el 30-nov: `WOMPI_PUBLIC_KEY` empieza con `pub_test_`,
así que la T5 se hace completa, con pago de prueba. **Para el documento:** cambiar donde dice que no se verificó si
producción usa llaves de prueba. Hay que buscar «llaves de prueba» y «sandbox», sobre todo en Pagos, Limitaciones y
la nota de la T5.

Para Johan, que conduce el piloto, el mismo kit está en la rama **`docs/kit-prueba-piloto`**, en la carpeta `docs/piloto/`
(commit `d62c34c3`, sin PR). Su README es la guía y le dice que le entregue los resultados a Valery; el xlsx lleno no se sube.

