import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/marketplace_state.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/orders_provider.dart';

import '../support/mkt_factories.dart';
import 'package:narino_cultura/features/shipping/data/shipping_repository.dart';

class _MockRepo extends Mock implements MarketplaceRepository {}

void main() {
  late _MockRepo repo;

  setUp(() => repo = _MockRepo());

  group('CartNotifier', () {
    late CartNotifier cart;
    setUp(() => cart = CartNotifier(repo));

    test('V-0035: para el administrador el carrito no se pide al servidor', () async {
      final c = ProviderContainer(overrides: [
        marketplaceRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => 'admin'),
      ]);
      addTearDown(c.dispose);
      await c.read(currentUserRoleProvider.future);
      await c.read(cartProvider.notifier).loadCart();
      verifyNever(() => repo.getCart());
      expect(c.read(cartProvider).status, MarketplaceStatus.success);
      expect(c.read(cartProvider).items, isEmpty);
    });

    test('con otro rol sí se pide', () async {
      when(() => repo.getCart()).thenAnswer((_) async => []);
      final c = ProviderContainer(overrides: [
        marketplaceRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => 'comprador'),
      ]);
      addTearDown(c.dispose);
      await c.read(currentUserRoleProvider.future);
      await c.read(cartProvider.notifier).loadCart();
      verify(() => repo.getCart()).called(1);
    });

    test('arranca vacío y sin cargar', () {
      expect(cart.state.status, MarketplaceStatus.initial);
      expect(cart.state.items, isEmpty);
      expect(cart.state.itemCount, 0);
    });

    test('loadCart carga las obras y calcula total y total formateado',
        () async {
      when(() => repo.getCart()).thenAnswer((_) async => [
            mktCartItem(precio: 1250000),
            mktCartItem(id: 'c2', obraId: 'o2', precio: 350000),
          ]);

      await cart.loadCart();

      expect(cart.state.status, MarketplaceStatus.success);
      expect(cart.state.itemCount, 2);
      expect(cart.state.total, 1600000);
      expect(cart.state.totalFormateado, r'$1.600.000 COP');
      expect(cart.state.hasError, isFalse);
    });

    test('loadCart con error deja el mensaje y status error', () async {
      when(() => repo.getCart()).thenThrow('Sin conexión');

      await cart.loadCart();

      expect(cart.state.status, MarketplaceStatus.error);
      expect(cart.state.errorMessage, 'Sin conexión');
      expect(cart.state.hasError, isTrue);
    });

    test('loadCart limpia un error previo y marca loading mientras carga',
        () async {
      when(() => repo.getCart()).thenThrow('falló');
      await cart.loadCart();
      when(() => repo.getCart()).thenAnswer((_) async => [mktCartItem()]);

      final f = cart.loadCart();
      expect(cart.state.isLoading, isTrue);
      expect(cart.state.errorMessage, isNull);
      await f;

      expect(cart.state.isLoading, isFalse);
      expect(cart.state.itemCount, 1);
    });

    test('addToCart agrega y recarga el carrito', () async {
      when(() => repo.addToCart('o1')).thenAnswer((_) async {});
      when(() => repo.getCart()).thenAnswer((_) async => [mktCartItem()]);

      final ok = await cart.addToCart('o1');

      expect(ok, isTrue);
      verify(() => repo.addToCart('o1')).called(1);
      expect(cart.state.items.single.obraId, 'o1');
    });

    test('addToCart que falla devuelve false y guarda el error', () async {
      when(() => repo.addToCart('o1')).thenThrow('Esta obra no está disponible.');

      final ok = await cart.addToCart('o1');

      expect(ok, isFalse);
      expect(cart.state.errorMessage, 'Esta obra no está disponible.');
      verifyNever(() => repo.getCart());
    });

    test('removeFromCart quita solo esa obra de la lista', () async {
      when(() => repo.getCart()).thenAnswer((_) async => [
            mktCartItem(obraId: 'o1'),
            mktCartItem(id: 'c2', obraId: 'o2'),
          ]);
      await cart.loadCart();
      when(() => repo.removeFromCart('o1')).thenAnswer((_) async {});

      final ok = await cart.removeFromCart('o1');

      expect(ok, isTrue);
      expect(cart.state.items.map((i) => i.obraId), ['o2']);
    });

    test('removeFromCart que falla conserva las obras y guarda el error',
        () async {
      when(() => repo.getCart()).thenAnswer((_) async => [mktCartItem()]);
      await cart.loadCart();
      when(() => repo.removeFromCart('o1')).thenThrow('No se pudo quitar');

      final ok = await cart.removeFromCart('o1');

      expect(ok, isFalse);
      expect(cart.state.itemCount, 1);
      expect(cart.state.errorMessage, 'No se pudo quitar');
    });

    test('clearCart vacía la lista', () async {
      when(() => repo.getCart()).thenAnswer((_) async => [mktCartItem()]);
      await cart.loadCart();
      when(() => repo.clearCart()).thenAnswer((_) async {});

      expect(await cart.clearCart(), isTrue);
      expect(cart.state.items, isEmpty);
    });

    test('clearCart que falla conserva las obras', () async {
      when(() => repo.getCart()).thenAnswer((_) async => [mktCartItem()]);
      await cart.loadCart();
      when(() => repo.clearCart()).thenThrow('Falló');

      expect(await cart.clearCart(), isFalse);
      expect(cart.state.itemCount, 1);
      expect(cart.state.errorMessage, 'Falló');
    });
  });

  group('OrdersNotifier', () {
    late OrdersNotifier orders;
    setUp(() => orders = OrdersNotifier(repo));
    tearDown(() => orders.dispose());

    test('loadOrders carga las órdenes', () async {
      when(() => repo.getOrders())
          .thenAnswer((_) async => [mktOrder(), mktOrder(id: 'otra')]);

      await orders.loadOrders();

      expect(orders.state.status, MarketplaceStatus.success);
      expect(orders.state.orders, hasLength(2));
      expect(orders.state.hasError, isFalse);
    });

    test('loadOrders con error deja status error y mensaje', () async {
      when(() => repo.getOrders()).thenThrow('Sin conexión');

      await orders.loadOrders();

      expect(orders.state.status, MarketplaceStatus.error);
      expect(orders.state.errorMessage, 'Sin conexión');
      expect(orders.state.hasError, isTrue);
    });

    test('createOrder agrega la nueva orden al inicio y la devuelve',
        () async {
      when(() => repo.getOrders()).thenAnswer((_) async => [mktOrder(id: 'vieja')]);
      await orders.loadOrders();
      when(() => repo.createOrder(const {})).thenAnswer((_) async => mktOrder(id: 'nueva'));

      final o = await orders.createOrder(const {});

      expect(o!.id, 'nueva');
      expect(orders.state.orders.map((e) => e.id), ['nueva', 'vieja']);
    });

    test('createOrder que falla devuelve null y guarda el error', () async {
      when(() => repo.createOrder(const {})).thenThrow('Obra no disponible');

      expect(await orders.createOrder(const {}), isNull);
      expect(orders.state.errorMessage, 'Obra no disponible');
    });

    test('V-0037: si el total cambió lo deja pasar a la pantalla, sin guardarlo como error', () async {
      when(() => repo.createOrder(const {})).thenThrow(const TotalCambiado(100));

      await expectLater(orders.createOrder(const {}), throwsA(isA<TotalCambiado>()));
      expect(orders.state.errorMessage, isNull);
    });

    test('initiatePayment devuelve la URL de Wompi', () async {
      when(() => repo.initiatePayment('o1'))
          .thenAnswer((_) async => 'https://checkout.wompi.co/p/?x=1');
      expect(await orders.initiatePayment('o1'),
          'https://checkout.wompi.co/p/?x=1');
    });

    test('initiatePayment que falla devuelve null y guarda el error',
        () async {
      when(() => repo.initiatePayment('o1')).thenThrow('Pago no disponible');

      expect(await orders.initiatePayment('o1'), isNull);
      expect(orders.state.errorMessage, 'Pago no disponible');
    });

    testWidgets('el sondeo consulta el estado cada 5 s y avisa', (tester) async {
      var estado = 'pendiente';
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => estado);
      final avisos = <String>[];

      orders.startPaymentPolling(orderId: 'o1', onEstado: avisos.add);
      await tester.pump(const Duration(seconds: 4));
      expect(avisos, isEmpty);

      await tester.pump(const Duration(seconds: 1));
      estado = 'completado';
      await tester.pump(const Duration(seconds: 5));

      orders.stopPaymentPolling();
      expect(avisos, ['pendiente', 'completado']);
    });

    testWidgets('un error al consultar no corta el sondeo', (tester) async {
      var n = 0;
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async {
        n++;
        if (n == 1) throw 'timeout';
        return 'completado';
      });
      final avisos = <String>[];

      orders.startPaymentPolling(
        orderId: 'o1',
        onEstado: avisos.add,
        interval: const Duration(seconds: 1),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      orders.stopPaymentPolling();
      expect(avisos, ['completado']);
    });

    testWidgets('stopPaymentPolling detiene las consultas', (tester) async {
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => 'pendiente');
      final avisos = <String>[];

      orders.startPaymentPolling(
          orderId: 'o1',
          onEstado: avisos.add,
          interval: const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      orders.stopPaymentPolling();
      await tester.pump(const Duration(seconds: 5));

      expect(avisos, hasLength(1));
    });

    testWidgets('iniciar un sondeo nuevo cancela el anterior', (tester) async {
      when(() => repo.getPaymentStatus(any())).thenAnswer((_) async => 'x');
      final a = <String>[];
      final b = <String>[];

      orders.startPaymentPolling(
          orderId: 'o1', onEstado: a.add, interval: const Duration(seconds: 1));
      orders.startPaymentPolling(
          orderId: 'o2', onEstado: b.add, interval: const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 2));

      orders.stopPaymentPolling();
      expect(a, isEmpty);
      expect(b, hasLength(2));
    });

    testWidgets('dispose cancela el sondeo pendiente', (tester) async {
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => 'x');
      final local = OrdersNotifier(repo);
      final avisos = <String>[];
      local.startPaymentPolling(
          orderId: 'o1',
          onEstado: avisos.add,
          interval: const Duration(seconds: 1));

      local.dispose();
      await tester.pump(const Duration(seconds: 3));

      expect(avisos, isEmpty);
    });
  });

  group('providers', () {
    test('marketplaceRepositoryProvider crea el repositorio por defecto', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(marketplaceRepositoryProvider), isA<MarketplaceRepository>());
    });

    test('orderDetailProvider pide la orden por id', () async {
      when(() => repo.getOrderDetail('o7'))
          .thenAnswer((_) async => mktOrder(id: 'o7'));
      final c = ProviderContainer(
          overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);
      addTearDown(c.dispose);

      expect((await c.read(orderDetailProvider('o7').future)).id, 'o7');
    });

    test('cartProvider y ordersProvider se construyen con el repositorio',
        () {
      final c = ProviderContainer(
          overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);
      addTearDown(c.dispose);
      expect(c.read(cartProvider).status, MarketplaceStatus.initial);
      expect(c.read(ordersProvider).status, MarketplaceStatus.initial);
    });
  });
}
