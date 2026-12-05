"""Cifras de la API de evidencias-v16: esquema de drf-spectacular, rutas WebSocket, aplicaciones y modelos propios."""
import json
import sys

import django

django.setup()
from django.apps import apps  # noqa: E402

from config.routing import websocket_urlpatterns  # noqa: E402

esquema = json.load(open(sys.argv[1]))
metodos = {"get", "post", "put", "patch", "delete", "head", "options", "trace"}
rutas = esquema["paths"]
v1 = {p: o for p, o in rutas.items() if p.startswith("/api/v1/")}
ops = lambda d: sum(1 for o in d.values() for m in o if m in metodos)  # noqa: E731
print(f"versión del esquema (info.version): {esquema['info']['version']}")
print(f"rutas en el esquema: {len(rutas)}")
print(f"rutas REST bajo /api/v1/: {len(v1)}")
print(f"rutas fuera de /api/v1/: {sorted(set(rutas) - set(v1))}")
print(f"operaciones HTTP en el esquema (todas): {ops(rutas)}")
print(f"operaciones HTTP sin /health/: {ops({p: o for p, o in rutas.items() if p != '/health/'})}")
print(f"operaciones HTTP bajo /api/v1/: {ops(v1)}")
por_metodo = {}
for o in rutas.values():
    for m in o:
        if m in metodos:
            por_metodo[m.upper()] = por_metodo.get(m.upper(), 0) + 1
print(f"operaciones por método: {dict(sorted(por_metodo.items()))}")
print()
print(f"rutas WebSocket (config/routing.py): {len(websocket_urlpatterns)}")
for p in websocket_urlpatterns:
    print(f"  {p.pattern}  ->  {getattr(p.callback, '__name__', p.callback)}")
print()
propias = [a for a in apps.get_app_configs() if a.name.startswith("apps.")]
print(f"aplicaciones de Django instaladas: {len(apps.get_app_configs())}; propias (apps.*): {len(propias)}")
total = 0
for a in sorted(propias, key=lambda a: a.label):
    modelos = [m.__name__ for m in a.get_models()]
    total += len(modelos)
    print(f"  {a.label:<16} {len(modelos):>2}  {', '.join(sorted(modelos))}")
print(f"modelos propios (entidades): {total}")
