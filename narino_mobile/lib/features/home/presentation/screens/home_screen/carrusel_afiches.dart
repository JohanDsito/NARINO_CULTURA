import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../../../events/domain/event_model.dart';
import '../home_screen.dart';
import 'afiche_carrusel.dart';
import 'agenda_section.dart';
import 'hero_image.dart';

/// Cuántos afiches pasan como máximo.
const kMaximoAfiches = 8;

/// Cada cuánto pasa al siguiente afiche.
const kIntervaloAfiches = Duration(seconds: 6);

/// Los eventos vigentes con afiche, del más próximo al más lejano, hasta [kMaximoAfiches].
List<EventModel> afichesVigentes(List<EventModel> eventos) => eventos
    .where((e) => (e.flyerUrl ?? '').isNotEmpty)
    .take(kMaximoAfiches)
    .toList();

/// Carrusel del inicio con los afiches de los eventos vigentes (7-dic, como en la web). Cada afiche se ve completo y
/// abre su evento; pasa solo cada 6 s, salvo que el teléfono pida menos movimiento. Sin afiches vigentes queda la obra
/// destacada ([HeroImage]).
class CarruselAfiches extends ConsumerStatefulWidget {
  const CarruselAfiches({super.key});

  @override
  ConsumerState<CarruselAfiches> createState() => _CarruselAfichesState();
}

class _CarruselAfichesState extends ConsumerState<CarruselAfiches> {
  final _controlador = PageController();
  Timer? _reloj;
  int _actual = 0;
  int _total = 0;

  @override
  void dispose() {
    _reloj?.cancel();
    _controlador.dispose();
    super.dispose();
  }

  /// Arranca (o detiene) el paso automático según cuántos afiches hay y si se pidió menos movimiento.
  void _programar(int total, bool sinMovimiento) {
    if (total == _total && (_reloj != null) == (total > 1 && !sinMovimiento)) return;
    _total = total;
    _reloj?.cancel();
    _reloj = null;
    if (total < 2 || sinMovimiento) return;
    // El PageView ya está montado: el reloj solo existe mientras hay dos o más afiches en pantalla
    _reloj = Timer.periodic(kIntervaloAfiches, (_) {
      _controlador.animateToPage((_actual + 1) % _total,
          duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final eventos = ref.watch(homeUpcomingEventsProvider(kHomeAgendaLimit)).valueOrNull ?? const [];
    final afiches = afichesVigentes(eventos);
    final sinMovimiento = MediaQuery.disableAnimationsOf(context);
    _programar(afiches.length, sinMovimiento);
    if (afiches.isEmpty) return const HeroImage();

    final nc = context.nc;
    final actual = _actual.clamp(0, afiches.length - 1);
    return Semantics(
      label: 'Afiches de los próximos eventos',
      container: true,
      child: AspectRatio(
        // Cuadrado, como la obra destacada: los afiches suelen ser verticales
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: nc.itemFill,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: nc.border),
            boxShadow: nc.shadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _controlador,
                itemCount: afiches.length,
                onPageChanged: (i) => setState(() => _actual = i),
                itemBuilder: (_, i) => AficheCarrusel(
                  evento: afiches[i],
                  posicion: '${i + 1} de ${afiches.length}',
                ),
              ),
              if (afiches.length > 1)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: ExcludeSemantics(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < afiches.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == actual ? 18 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == actual ? Colors.white : Colors.white60,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
