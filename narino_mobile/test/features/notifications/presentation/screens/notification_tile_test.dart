import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/notifications/domain/notification_model.dart';
import 'package:narino_cultura/features/notifications/presentation/screens/notifications_screen/notification_filter_chip.dart';
import 'package:narino_cultura/features/notifications/presentation/screens/notifications_screen/notification_tile.dart';

import '../../../../support/test_helpers.dart';

NotificationModel _notif({
  String tipo = 'AUCTION_BID',
  Duration ago = Duration.zero,
  bool leida = false,
  String descripcion = 'Descripción',
}) =>
    NotificationModel(
      id: '1',
      tipo: tipo,
      titulo: 'Titulo',
      descripcion: descripcion,
      creadoEn: DateTime.now().subtract(ago),
      leida: leida,
    );

Future<void> _pump(WidgetTester tester, NotificationModel n,
    {VoidCallback? onTap}) async {
  await tester.pumpWidget(
      wrap(Scaffold(body: NotificationTile(n: n, onTap: onTap ?? () {}))));
}

void main() {
  group('NotificationTile: ícono según el tipo', () {
    final casos = <String, IconData>{
      'AUCTION_BID': Icons.gavel_rounded,
      'auction_closed': Icons.emoji_events_outlined,
      'AUCTION_OPENED': Icons.campaign_outlined,
      'AUCTION_PENDING': Icons.hourglass_top_rounded,
      'AUCTION_REJECTED': Icons.block_rounded,
      'AUCTION_PAYMENT_EXPIRED': Icons.timer_off_outlined,
      'PAYOUT_PAID': Icons.account_balance_wallet_outlined,
      // V-0037
      'SHIPMENT_SHIPPED': Icons.local_shipping_outlined,
      'SHIPMENT_READY': Icons.storefront_outlined,
      'SHIPMENT_LATE': Icons.schedule_rounded,
      'SHIPMENT_DELIVERED': Icons.inventory_2_outlined,
      'SHIPMENT_DISPATCH_REMINDER': Icons.alarm_rounded,
      'SHIPMENT_CONFIRM_REMINDER': Icons.inventory_2_outlined,
      'SHIPMENT_PICKUP_REMINDER': Icons.storefront_outlined,
      'SHIPMENT_PICKUP_STALE': Icons.schedule_rounded,
      'PAYOUT_RELEASED': Icons.account_balance_wallet_outlined,
      'DATOS_PARA_VENDER': Icons.storefront_outlined,
      'PAYMENT_AMOUNT_MISMATCH': Icons.warning_amber_rounded,
      'PAYMENT_TO_REFUND': Icons.warning_amber_rounded,
      'PAYMENT_REFUNDED': Icons.account_balance_wallet_outlined,
      'EVENT_REGISTRATION': Icons.event_available_rounded,
      'EVENT_REMINDER': Icons.event_rounded,
      'EVENT_CHANGED': Icons.edit_calendar_outlined,
      'EVENT_CANCELLED': Icons.event_busy_outlined,
      'ORDER_PAID': Icons.shopping_bag_outlined,
      'PAYMENT_OK': Icons.shopping_bag_outlined,
      'ARTWORK_APPROVED': Icons.new_releases_outlined,
      'ARTWORK_PRICE_DROP': Icons.trending_down_rounded,
      'ARTWORK_REJECTED': Icons.cancel_outlined,
      // ARTWORK_SOLD solo va por correo (la bandeja avisa la venta con PAYMENT_WEBHOOK).
      'ARTWORK_SOLD': Icons.palette_outlined,
      'ARTWORK_OTRA': Icons.palette_outlined,
      'AUCTION_OTRA': Icons.gavel_rounded,
      'DESCONOCIDO': Icons.notifications_none_rounded,
    };
    casos.forEach((tipo, icono) {
      testWidgets('$tipo usa su ícono', (tester) async {
        await _pump(tester, _notif(tipo: tipo));
        expect(find.byIcon(icono), findsOneWidget);
      });
    });
  });

  group('NotificationTile: tiempo relativo', () {
    final casos = <String, Duration>{
      'Ahora': const Duration(seconds: 10),
      'Hace 5 min': const Duration(minutes: 5, seconds: 5),
      'Hace 3 h': const Duration(hours: 3, minutes: 1),
      'Ayer': const Duration(hours: 30),
      'Hace 4 días': const Duration(days: 4, hours: 1),
    };
    casos.forEach((texto, ago) {
      testWidgets('muestra "$texto"', (tester) async {
        await _pump(tester, _notif(ago: ago));
        expect(find.text(texto), findsOneWidget);
      });
    });

    testWidgets('con más de una semana muestra día y mes abreviado',
        (tester) async {
      final fecha = DateTime(2024, 3, 9, 12);
      await tester.pumpWidget(wrap(Scaffold(
        body: NotificationTile(
          n: NotificationModel(
            id: '1',
            tipo: 'X',
            titulo: 'T',
            descripcion: '',
            creadoEn: fecha,
            leida: true,
          ),
          onTap: () {},
        ),
      )));
      expect(find.text('9 mar'), findsOneWidget);
    });
  });

  testWidgets('una notificación sin leer muestra el punto y la etiqueta '
      'semántica "Sin leer"', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _notif());

    expect(
      find.bySemanticsLabel(RegExp(r'^Sin leer\. Titulo\. Descripción\.')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('una leída no lleva la etiqueta "Sin leer"', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _notif(leida: true));

    expect(find.bySemanticsLabel(RegExp(r'^Sin leer')), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^Titulo\. Descripción\.')),
        findsOneWidget);
    handle.dispose();
  });

  testWidgets('sin descripción no se dibuja el cuerpo', (tester) async {
    await _pump(tester, _notif(descripcion: ''));
    expect(find.text('Descripción'), findsNothing);
    expect(find.text('Titulo'), findsOneWidget);
  });

  testWidgets('al tocar se invoca onTap', (tester) async {
    var taps = 0;
    await _pump(tester, _notif(), onTap: () => taps++);

    await tester.tap(find.text('Titulo'));
    await tester.pump();

    expect(taps, 1);
  });

  group('NotificationFilterChip', () {
    testWidgets('muestra la etiqueta y responde al toque', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(Scaffold(
        body: NotificationFilterChip(
            label: 'Todas', selected: false, onTap: () => taps++),
      )));

      await tester.tap(find.text('Todas'));
      await tester.pump();

      expect(taps, 1);
    });

    testWidgets('expone el estado seleccionado en semántica', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(Scaffold(
        body: NotificationFilterChip(
            label: 'Sin leer', selected: true, onTap: () {}),
      )));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Sin leer')),
        matchesSemantics(
          label: 'Sin leer',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasEnabledState: false,
          isFocusable: false,
        ),
      );
      handle.dispose();
    });
  });
}
