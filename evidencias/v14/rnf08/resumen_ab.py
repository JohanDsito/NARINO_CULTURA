"""RNF08: resumen de un A/B intercalado de Lighthouse (ab_detalle.sh). Mediana por página y versión de rendimiento,
LCP, TBT, CLS y FCP, con los valores de cada corrida. Uso: python3 resumen_ab.py <carpeta>"""
import glob, json, re, statistics as st, sys
from urllib.parse import urlparse

datos = {}
for f in sorted(glob.glob(f'{sys.argv[1]}/[AB]-*.json')):
    v, i = re.match(r'.*/([AB])-(\d+)', f).groups()
    r = json.load(open(f)); a = r['audits']
    ruta = urlparse(r['finalDisplayedUrl']).path
    pagina = '/artworks/<id>' if ruta.startswith('/artworks/') else ruta
    datos.setdefault((pagina, v), []).append(dict(
        corrida=int(i), rendimiento=r['categories']['performance']['score'] * 100,
        lcp=a['largest-contentful-paint']['numericValue'] / 1000, tbt=a['total-blocking-time']['numericValue'],
        cls=a['cumulative-layout-shift']['numericValue'], fcp=a['first-contentful-paint']['numericValue'] / 1000))
for p in ['/', '/artworks', '/artworks/<id>']:
    for v in 'AB':
        x = sorted(datos.get((p, v), []), key=lambda d: d['corrida'])
        if not x: continue
        m = lambda k: st.median(d[k] for d in x)
        print(f"{p:15s} {v} n={len(x)}  rendimiento {m('rendimiento'):3.0f}  LCP {m('lcp'):.2f} s  TBT {m('tbt'):.0f} ms"
              f"  CLS {m('cls'):.3f}  FCP {m('fcp'):.2f} s   LCP por corrida {[round(d['lcp'], 2) for d in x]}")
