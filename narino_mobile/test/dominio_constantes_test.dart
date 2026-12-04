import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/catalogo_narino.dart';
import 'package:narino_cultura/features/events/domain/event_types.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/cart_header_action.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/home_header_actions.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/notifications_header_action.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/theme_header_action.dart';
import 'package:narino_cultura/features/marketplace/domain/marketplace_status.dart';
import 'package:narino_cultura/features/profile/domain/artistic_disciplines.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

void main() {
  test('el catálogo de Nariño ofrece categorías y técnicas sin repetir', () {
    expect(kCategoriasNarino, contains('Pintura'));
    expect(kCategoriasNarino.last, 'Otro');
    expect(kCategoriasNarino.toSet(), hasLength(kCategoriasNarino.length));
    expect(kTecnicasNarino, contains('Barniz de Pasto'));
    expect(kTecnicasNarino.last, 'Otra');
    expect(kTecnicasNarino.toSet(), hasLength(kTecnicasNarino.length));
  });

  test('cada tipo de evento tiene su etiqueta', () {
    expect(EventTypes.all, hasLength(6));
    for (final tipo in EventTypes.all) {
      expect(EventTypes.labels[tipo], isNotNull, reason: tipo);
    }
    expect(EventTypes.labels.keys.toSet(), EventTypes.all.toSet());
    expect(EventTypes.labels['concierto'], '🎵 Concierto');
  });

  test('las disciplinas artísticas incluyen la música y terminan en Otro', () {
    expect(ArtisticDisciplines.all, contains('Música'));
    expect(ArtisticDisciplines.all.last, 'Otro');
    expect(ArtisticDisciplines.all.toSet(),
        hasLength(ArtisticDisciplines.all.length));
  });

  test('los estados de carga de la tienda van en orden', () {
    expect(MarketplaceStatus.values, [
      MarketplaceStatus.initial,
      MarketplaceStatus.loading,
      MarketplaceStatus.success,
      MarketplaceStatus.error,
    ]);
  });

  test('el header de Inicio trae carrito, notificaciones y tema', () {
    expect(homeHeaderActions.map((w) => w.runtimeType).toList(), [
      CartHeaderAction,
      NotificationsHeaderAction,
      ThemeHeaderAction,
    ]);
  });

  test('la rejilla de obras se adapta al ancho con tarjetas de 240 px máx', () {
    const delegate = ncArtworkGridDelegate;
    expect(delegate, isA<SliverGridDelegateWithMaxCrossAxisExtent>());
    expect(delegate.maxCrossAxisExtent, 240);
    expect(delegate.childAspectRatio, 0.64);
    expect(delegate.crossAxisSpacing, 12);
    expect(delegate.mainAxisSpacing, 14);
  });
}
