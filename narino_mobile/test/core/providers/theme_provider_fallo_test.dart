import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/theme_provider.dart';

import '../../support/cobd_almacen_roto.dart';

// Este archivo no usa setMockInitialValues: el llavero responde con error.
void main() {
  test('si el llavero falla al leer, se queda el tema por defecto', () async {
    cobdRomperAlmacen();
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(themeModeProvider);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(themeModeProvider), ThemeMode.system);
  });

  test('si el llavero falla al guardar, el cambio aplica igual en la sesión',
      () async {
    cobdRomperAlmacen();
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(themeModeProvider.notifier).setMode(ThemeMode.light);
    expect(c.read(themeModeProvider), ThemeMode.light);
  });
}
