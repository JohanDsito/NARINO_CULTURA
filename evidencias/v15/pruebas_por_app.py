"""Cuenta las pruebas que descubre `manage.py test apps`, por aplicación, según el archivo de cada una."""
import collections
import inspect
import os
import unittest

import django

django.setup()
from django.test.runner import DiscoverRunner  # noqa: E402

suite = DiscoverRunner(verbosity=0).build_suite(["apps"])


def hojas(s):
    for t in s:
        if isinstance(t, unittest.TestSuite):
            yield from hojas(t)
        else:
            yield t


pruebas = collections.Counter()
archivos = collections.defaultdict(set)
for t in hojas(suite):
    ruta = os.path.relpath(inspect.getfile(type(t)), "apps")
    app = ruta.split(os.sep)[0]
    pruebas[app] += 1
    archivos[app].add(ruta)
print(f"{'aplicación':<18}{'pruebas':>8}{'archivos':>10}")
for app in sorted(pruebas):
    print(f"{app:<18}{pruebas[app]:>8}{len(archivos[app]):>10}")
print(f"{'TOTAL':<18}{sum(pruebas.values()):>8}{sum(len(v) for v in archivos.values()):>10}")
