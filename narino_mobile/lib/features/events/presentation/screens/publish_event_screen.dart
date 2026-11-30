import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/providers/user_role_provider.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../../shared/widgets/dialogs/elegir_origen_foto.dart';
import '../../domain/error_afiche.dart';
import '../../domain/event_suggestion.dart';
import '../providers/events_provider.dart';
import 'publish_event_screen/evento_afiche_section.dart';
import 'publish_event_screen/evento_cuando_section.dart';
import 'publish_event_screen/evento_datos_section.dart';
import 'publish_event_screen/evento_entradas_section.dart';
import 'publish_event_screen/evento_flyer_section.dart';
import 'publish_event_screen/evento_tipo_section.dart';

/// Publicar un evento en la agenda (acento tomate).
class PublishEventScreen extends ConsumerStatefulWidget {
  const PublishEventScreen({super.key});

  @override
  ConsumerState<PublishEventScreen> createState() => _PublishEventScreenState();
}

class _PublishEventScreenState extends ConsumerState<PublishEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _lugarCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _flyerCtrl = TextEditingController();
  final _entradasCtrl = TextEditingController();

  String _tipo = 'concierto';
  DateTime? _inicio;
  Duration _duracion = const Duration(hours: 2);
  bool _enviando = false;
  bool _intentado = false;
  final _picker = ImagePicker();
  bool _leyendoAfiche = false;
  String? _avisoAfiche;
  String? _errorAfiche;

  @override
  void initState() {
    super.initState();
    _flyerCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _lugarCtrl.dispose();
    _descCtrl.dispose();
    _flyerCtrl.dispose();
    _entradasCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 3),
      initialDate: _inicio ?? now,
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_inicio ?? DateTime(2000, 1, 1, 19)),
    );
    if (!mounted || time == null) return;
    setState(() => _inicio =
        DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  /// Elige la foto del afiche, se la pasa a la IA y llena el formulario con lo que lea.
  /// Si la persona cierra la hoja o la galería sin elegir, no cambia nada.
  Future<void> _leerAfiche() async {
    final origen = await elegirOrigenFoto(context);
    if (origen == null || !mounted) return;
    final foto =
        await _picker.pickImage(source: origen, maxWidth: 1600, imageQuality: 85);
    if (foto == null || !mounted) return;
    setState(() {
      _leyendoAfiche = true;
      _avisoAfiche = null;
      _errorAfiche = null;
    });
    try {
      final bytes = await ref.read(leerBytesFotoProvider)(foto);
      final sugerencia = await ref
          .read(eventsRepositoryProvider)
          .extractFromFlyer(bytes: bytes, filename: foto.name);
      if (!mounted) return;
      _aplicar(sugerencia);
    } on ErrorAfiche catch (e) {
      _mostrarErrorAfiche(e.mensaje);
    } catch (_) {
      // Leer la foto del teléfono o la respuesta falló de otra forma: un mensaje claro, no el error técnico.
      _mostrarErrorAfiche('No pudimos leer la foto del afiche. Intenta con otra.');
    }
  }

  void _mostrarErrorAfiche(String mensaje) {
    if (!mounted) return;
    setState(() {
      _leyendoAfiche = false;
      _errorAfiche = mensaje;
    });
  }

  /// Pone en el formulario lo que la IA leyó (solo lo que encontró).
  void _aplicar(EventSuggestion s) {
    setState(() {
      _leyendoAfiche = false;
      if (!s.leidoConIa) {
        _avisoAfiche = 'Ahora no podemos leer afiches. Completa los datos a '
            'mano.';
        return;
      }
      if (s.titulo != null) _nombreCtrl.text = s.titulo!;
      if (s.lugar != null) _lugarCtrl.text = s.lugar!;
      if (s.descripcion != null) _descCtrl.text = s.descripcion!;
      if (s.tipo != null) _tipo = s.tipo!;
      if (s.inicio != null) {
        _inicio = s.inicio;
        if (s.fin != null && s.fin!.isAfter(s.inicio!)) {
          _duracion = duracionMasCercana(s.fin!.difference(s.inicio!));
        }
      }
      _avisoAfiche = 'Llenamos el formulario con lo que leímos del afiche. '
          'Revisa los datos antes de guardar.'
          '${s.inicio == null ? ' No encontramos la fecha: elígela tú.' : ''}';
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _intentado = true);
    if (!_formKey.currentState!.validate() || _inicio == null) return;

    final role = await ref.read(currentUserRoleProvider.future);
    // Gestores y admin publican directo; los artistas quedan en borrador.
    final publicar = role == 'gestor' || role == 'admin';
    setState(() => _enviando = true);
    final ok = await ref.read(eventsProvider.notifier).publishEvent(
          nombre: _nombreCtrl.text.trim(),
          tipo: _tipo,
          fecha: _inicio!.toIso8601String(),
          lugar: _lugarCtrl.text.trim(),
          descripcion: _descCtrl.text.trim(),
          imageUrl: _flyerCtrl.text.trim(),
          ticketUrl: _entradasCtrl.text.trim(),
          isPublished: publicar,
          duracion: _duracion,
        );
    if (!mounted) return;
    setState(() => _enviando = false);
    final messenger = ScaffoldMessenger.of(context);
    if (ok) {
      messenger.showSnackBar(SnackBar(
        content: Text(publicar
            ? '¡Tu evento ya está en la agenda!'
            : 'Evento guardado como borrador. Un gestor cultural lo '
                'publicará en la agenda.'),
      ));
      context.go('/events');
    } else {
      final err = ref.read(eventsProvider).errorMessage;
      messenger.showSnackBar(
          SnackBar(content: Text(err ?? 'No se pudo guardar el evento.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final role = ref.watch(currentUserRoleProvider).valueOrNull;
    final esBorrador = !(role == 'gestor' || role == 'admin');
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        title: const Text('Nuevo evento'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
          children: [
            if (esBorrador) ...[
              NcBanner(
                accent: nc.oroA,
                icon: Icons.edit_note_rounded,
                message: 'Tu evento se guardará como borrador y un gestor '
                    'cultural lo publicará en la agenda.',
              ),
              const SizedBox(height: 16),
            ],
            EventoAficheSection(
              leyendo: _leyendoAfiche,
              onLeer: _leerAfiche,
              aviso: _avisoAfiche,
              error: _errorAfiche,
            ),
            const SizedBox(height: 16),
            EventoTipoSection(
              tipo: _tipo,
              onChanged: (t) => setState(() => _tipo = t),
            ),
            const SizedBox(height: 16),
            EventoDatosSection(
              nombre: _nombreCtrl,
              lugar: _lugarCtrl,
              descripcion: _descCtrl,
            ),
            const SizedBox(height: 16),
            EventoCuandoSection(
              inicio: _inicio,
              duracion: _duracion,
              mostrarError: _intentado,
              onElegirFecha: _elegirFecha,
              onDuracion: (d) => setState(() => _duracion = d),
            ),
            const SizedBox(height: 16),
            EventoFlyerSection(flyer: _flyerCtrl),
            const SizedBox(height: 16),
            EventoEntradasSection(entradas: _entradasCtrl),
          ],
        ),
      ),
      bottomNavigationBar: NcGlassBottomBar(
        child: NcPrimaryButton(
          label: esBorrador ? 'Guardar borrador' : 'Publicar en la agenda',
          icon: esBorrador ? Icons.save_outlined : Icons.campaign_outlined,
          loading: _enviando,
          onPressed: _submit,
        ),
      ),
    );
  }
}
