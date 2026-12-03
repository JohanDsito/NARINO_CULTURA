"""RNF08: resumen de Lighthouse sobre la web publicada. Mediana por página de rendimiento, accesibilidad, CLS, LCP,
TBT y FCP, y la lista de cada corrida (número, hora y archivo) para poder citarla.
Uso: python3 resumen_publicada.py <carpeta con lhr-*.json>"""
import glob, json, os, statistics as st, sys
from urllib.parse import urlparse

def pagina(u):
    ruta = urlparse(u).path or '/'
    return '/artworks/<id>' if ruta.startswith('/artworks/') else ruta

datos = {}
for f in sorted(glob.glob(f'{sys.argv[1]}/lhr-*.json')):
    r = json.load(open(f)); a = r['audits']
    datos.setdefault(pagina(r['finalDisplayedUrl']), []).append(dict(
        archivo=os.path.basename(f), hora=r['fetchTime'], lighthouse=r['lighthouseVersion'],
        rendimiento=r['categories']['performance']['score'] * 100,
        accesibilidad=r['categories']['accessibility']['score'] * 100,
        cls=a['cumulative-layout-shift']['numericValue'], lcp=a['largest-contentful-paint']['numericValue'] / 1000,
        tbt=a['total-blocking-time']['numericValue'], fcp=a['first-contentful-paint']['numericValue'] / 1000))
for p in ['/', '/artworks', '/artworks/<id>']:
    v = datos.get(p, [])
    if not v: continue
    m = lambda k: st.median(x[k] for x in v)
    print(f"{p:15s} n={len(v)} rendimiento {m('rendimiento'):3.0f}  accesibilidad {m('accesibilidad'):3.0f}"
          f"  CLS {m('cls'):.3f}  LCP {m('lcp'):.2f} s  TBT {m('tbt'):.0f} ms  FCP {m('fcp'):.2f} s")
    for i, x in enumerate(sorted(v, key=lambda x: x['hora']), 1):
        print(f"    corrida {i}: {x['hora']}  rendimiento {x['rendimiento']:3.0f}  LCP {x['lcp']:.2f} s"
              f"  CLS {x['cls']:.3f}  TBT {x['tbt']:.0f} ms  ({x['archivo']}, Lighthouse {x['lighthouse']})")
