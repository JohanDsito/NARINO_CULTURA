import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/connectivity_provider.dart';

void main() {
  test('connectivityProvider emite true con red, false sin ella y no repite',
      () async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    const canal = EventChannel('dev.fluttercommunity.plus/connectivity_status');
    binding.defaultBinaryMessenger.setMockStreamHandler(
      canal,
      MockStreamHandler.inline(onListen: (args, eventos) {
        eventos.success(['wifi']);
        eventos.success(['mobile']); // sigue habiendo red: no cambia
        eventos.success(['none']);
        eventos.success(['none']);
        eventos.success(['none', 'ethernet']);
      }),
    );
    addTearDown(() => binding.defaultBinaryMessenger.setMockStreamHandler(canal, null));

    final c = ProviderContainer();
    addTearDown(c.dispose);
    final vistos = <bool>[];
    c.listen<AsyncValue<bool>>(connectivityProvider, (_, n) {
      if (n.hasValue) vistos.add(n.value!);
    });

    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(vistos, [true, false, true]);
  });
}
