import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/theme_provider.dart';

Future<void> _esperar() => Future<void>.delayed(Duration.zero);

void main() {
  const clave = 'app_theme_mode';

  ProviderContainer crear() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  test('sin nada guardado sigue el tema del sistema', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final c = crear();
    expect(c.read(themeModeProvider), ThemeMode.system);
    await _esperar();
    expect(c.read(themeModeProvider), ThemeMode.system);
  });

  test('respeta el modo oscuro guardado', () async {
    FlutterSecureStorage.setMockInitialValues({clave: 'dark'});
    final c = crear();
    c.read(themeModeProvider);
    await _esperar();
    expect(c.read(themeModeProvider), ThemeMode.dark);
  });

  test('si el provider se destruye antes de leer el llavero, no falla',
      () async {
    FlutterSecureStorage.setMockInitialValues({clave: 'light'});
    final c = ProviderContainer();
    c.read(themeModeProvider);
    c.dispose();
    await _esperar();
    await _esperar();
  });

  test('recupera el modo claro y el del sistema guardados', () async {
    FlutterSecureStorage.setMockInitialValues({clave: 'light'});
    final c = crear();
    c.read(themeModeProvider);
    await _esperar();
    expect(c.read(themeModeProvider), ThemeMode.light);

    FlutterSecureStorage.setMockInitialValues({clave: 'system'});
    final d = crear();
    d.read(themeModeProvider);
    await _esperar();
    expect(d.read(themeModeProvider), ThemeMode.system);
  });

  test('un valor desconocido deja el tema del sistema', () async {
    FlutterSecureStorage.setMockInitialValues({clave: 'raro'});
    final c = crear();
    c.read(themeModeProvider);
    await _esperar();
    expect(c.read(themeModeProvider), ThemeMode.system);
  });

  test('setMode cambia el modo y lo guarda', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final c = crear();
    final n = c.read(themeModeProvider.notifier);
    await _esperar(); // termina la lectura inicial del llavero
    await n.setMode(ThemeMode.light);
    expect(c.read(themeModeProvider), ThemeMode.light);
    expect(await const FlutterSecureStorage().read(key: clave), 'light');

    await n.setMode(ThemeMode.system);
    expect(await const FlutterSecureStorage().read(key: clave), 'system');
    await n.setMode(ThemeMode.dark);
    expect(await const FlutterSecureStorage().read(key: clave), 'dark');
  });

  test('toggle alterna según el brillo actual', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final c = crear();
    final n = c.read(themeModeProvider.notifier);
    await _esperar(); // termina la lectura inicial del llavero
    await n.toggle(Brightness.dark);
    expect(c.read(themeModeProvider), ThemeMode.light);
    await n.toggle(Brightness.light);
    expect(c.read(themeModeProvider), ThemeMode.dark);
  });
}
