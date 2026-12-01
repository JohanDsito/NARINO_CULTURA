# MO-CONN-01 — ruta de red del teléfono al backend de producción — 2026-11-30 23:51Z

Dispositivo: ELI-NX9 (Android 17, API 37) por Wi-Fi. Destino: `narinocultura-production.up.railway.app` (153.52.255.97).
Salida completa: `mo_conn_01.txt`.

| Criterio del caso | Medido | Cumple |
|---|---|---|
| Saltos ≤ 20 | 9 (red local → proveedor → AS6453 Miami → Dallas → Chicago → Railway) | Sí |
| RTT promedio ≤ 200 ms | 128 ms (mín. 116, máx. 149, desviación 10,8) en 10 pings | Sí |
| Pérdida 0 % | 0 % (10 de 10) | Sí |

`traceroute` no existe en Android 17 (`/system/bin/sh: traceroute: inaccessible or not found`); la ruta se reconstruyó con
`ping -c 1 -t N` subiendo el TTL salto por salto, que es lo que hace traceroute. El salto 7 no respondió (un router que
no devuelve «Time to live exceeded»); no afecta la llegada.

**Resultado: PASA.**
