"""CP-015 con la 1.15.0: el checkout con la entrega, como lo hace la web (V-0039).

Desde la 1.15.0 el checkout exige la forma de entrega por artista, y el `{}` de `medir_casos.mjs` responde 400. Aquí se
mide el flujo de la web, en serie, sobre las obras que dejó `medir_casos.mjs` (las «Obras de carga» del artista de
demostración):
  1. POST /marketplace/cart/items/ (la obra al carrito);
  2. POST /marketplace/quote/ con la dirección del comprador y ENVIO (el servidor calcula la zona y el costo);
  3. POST /marketplace/checkout/ con la misma dirección y entrega y el total de la cotización (expected_total).
Solo habla con 127.0.0.1. Uso: python medir_checkout_entrega.py <salida.json> [n=40]
"""
import json
import statistics
import sys
import time
import urllib.error
import urllib.request

API = 'http://127.0.0.1:8000/api/v1'
assert API.startswith('http://127.0.0.1'), 'solo local'


def pedir(metodo, ruta, token=None, cuerpo=None):
    rq = urllib.request.Request(
        API + ruta, method=metodo, data=None if cuerpo is None else json.dumps(cuerpo).encode(),
        headers={'Content-Type': 'application/json', **({'Authorization': 'Bearer ' + token} if token else {})})
    ini = time.perf_counter()
    try:
        with urllib.request.urlopen(rq) as r:
            estado, datos = r.status, r.read()
    except urllib.error.HTTPError as e:
        estado, datos = e.code, e.read()
    ms = (time.perf_counter() - ini) * 1000
    return estado, (json.loads(datos) if datos else None), ms


def p(v, q):
    v = sorted(v)
    k = (len(v) - 1) * q / 100
    a = int(k)
    b = min(a + 1, len(v) - 1)
    return round(v[a] + (v[b] - v[a]) * (k - a), 1)


def resumen(ms, estados):
    cuenta = {}
    for e in estados:
        cuenta[str(e)] = cuenta.get(str(e), 0) + 1
    return {'n': len(ms), 'p50': p(ms, 50), 'p95': p(ms, 95), 'max': round(max(ms), 1),
            'media': round(statistics.mean(ms), 1), 'estados': cuenta}


salida = sys.argv[1]
n = int(sys.argv[2]) if len(sys.argv) > 2 else 40
_, tok, _ = pedir('POST', '/auth/login/', cuerpo={'email': 'comprador@demo.test', 'password': 'Demo1234!'})
t = tok['access']
_, carrito, _ = pedir('GET', '/marketplace/cart/', t)
obras = [i['artwork'] if isinstance(i['artwork'], str) else i['artwork']['id'] for i in carrito['items']]
for o in obras:  # el carrito queda vacío: cada compra es de una obra
    pedir('DELETE', '/marketplace/cart/items/', t, {'artwork_id': o})
_, direcciones, _ = pedir('GET', '/shipping/addresses/', t)
direccion = direcciones[0]['id']
assert len(obras) >= n, f'hay {len(obras)} obras de carga, se piden {n}'

ms_carrito, ms_cot, ms_chk, est_carrito, est_cot, est_chk = [], [], [], [], [], []
for o in obras[:n]:
    e, _, ms = pedir('POST', '/marketplace/cart/items/', t, {'artwork_id': o})
    ms_carrito.append(ms)
    est_carrito.append(e)
    _, previa, _ = pedir('POST', '/marketplace/quote/', t, {})  # el artista de la obra, como lo ve la web
    artista = previa['groups'][0]['artist_id']
    entrega = {'address_id': direccion, 'deliveries': [{'artist_id': artista, 'method': 'ENVIO'}]}
    e, cot, ms = pedir('POST', '/marketplace/quote/', t, entrega)
    ms_cot.append(ms)
    est_cot.append(e)
    e, _, ms = pedir('POST', '/marketplace/checkout/', t, {**entrega, 'expected_total': cot['total']})
    ms_chk.append(ms)
    est_chk.append(e)

res = {
    'fecha': time.strftime('%Y-%m-%dT%H:%M:%S%z'),
    'entorno': 'local: daphne :8000 (ajustes_medicion) + PostgreSQL 16 (Docker), Argon2, seed_demo',
    'casos': {
        'CP-015 checkout con entrega': {
            'descripcion': 'POST /marketplace/checkout/ en serie con dirección, ENVIO y expected_total; '
                           f'{n} compras de una obra (crea la orden, el envío y reserva la obra)',
            **resumen(ms_chk, est_chk)},
        'CP-015 cotización': {
            'descripcion': 'POST /marketplace/quote/ con la dirección y ENVIO (zona y costo del envío)',
            **resumen(ms_cot, est_cot)},
        'CP-015 agregar al carrito': {'descripcion': 'POST /marketplace/cart/items/', **resumen(ms_carrito, est_carrito)},
    },
}
json.dump(res, open(salida, 'w', encoding='utf8'), ensure_ascii=False, indent=1)
for k, v in res['casos'].items():
    print(k, json.dumps({x: v[x] for x in ('n', 'p50', 'p95', 'max', 'estados')}))
