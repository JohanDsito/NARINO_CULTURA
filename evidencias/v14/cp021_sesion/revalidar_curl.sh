#!/usr/bin/env bash
# Valida con curl el HTML ya renderizado (carpeta html/) en el Nu HTML Checker del W3C: el validador público rechazó
# las solicitudes del fetch de Node durante la corrida, pero acepta las de curl. Una solicitud cada 3 s.
# Uso: revalidar_curl.sh <carpeta de cp021_sesion>
set -u
D="$1"
mkdir -p "$D/nu"
for f in "$D"/html/*.html; do
  n=$(basename "$f" .html)
  curl -s --max-time 60 -X POST -H "Content-Type: text/html; charset=utf-8" \
    -H "User-Agent: Mozilla/5.0 (validacion academica)" --data-binary @"$f" \
    "https://validator.w3.org/nu/?out=json" > "$D/nu/$n.json"
  sleep 3
done
python3 - "$D" <<'PY'
import json, os, sys, collections
d = sys.argv[1]; res = []; mensajes = collections.Counter()
for f in sorted(os.listdir(f'{d}/nu')):
    rol, *resto = f[:-5].split('_'); ruta = '/' + '/'.join(resto)
    try:
        j = json.load(open(f'{d}/nu/{f}'))
    except Exception:
        res.append({'rol': rol, 'ruta': ruta, 'errores': None, 'detalle': ['sin respuesta JSON']}); continue
    err = [m for m in j['messages'] if m['type'] == 'error']
    det = [f"{m['message']} [{(m.get('extract') or '')[:80]}]".replace('\n', ' ') for m in err]
    mensajes.update(det)
    res.append({'rol': rol, 'ruta': ruta, 'errores': len(err), 'detalle': det})
json.dump({'resultados': res}, open(f'{d}/cp021_con_sesion.json', 'w'), indent=2, ensure_ascii=False)
for x in res: print(x['rol'].ljust(13), x['ruta'].ljust(26), 'errores', x['errores'])
print('Errores distintos:')
for m, n in mensajes.most_common(): print(f'  {n}× {m[:220]}')
PY
