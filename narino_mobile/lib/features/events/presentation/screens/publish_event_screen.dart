import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/limites.dart';
import '../../../../core/providers/user_role_provider.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/enumerar.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../../shared/widgets/dialogs/confirmar_accion.dart';
import '../../../../shared/widgets/dialogs/elegir_origen_foto.dart';
import '../../domain/cambios_evento.dart';
import '../../domain/error_afiche.dart';
import '../../domain/event_model.dart';
import '../../domain/event_suggestion.dart';
import '../providers/events_provider.dart';
import 'publish_event_screen/evento_afiche_section.dart';
import 'publish_event_screen/evento_cuando_section.dart';
import 'publish_event_screen/evento_datos_section.dart';
import 'publish_event_screen/evento_entradas_section.dart';
import 'publish_event_screen/evento_flyer_section.dart';
import 'publish_event_screen/evento_tipo_section.dart';

/// Publicar un evento en la agenda (acento tomate) o, con [evento], editar uno propio que está en revisión.
class PublishEventScreen extends ConsumerStatefulWidget {
  const PublishEventScreen({super.key, this.evento});

  /// El evento que se edita; `null` para crear uno nuevo.
  final EventModel? evento;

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
  // El tipo y la duración siempre tienen valor: cuentan como "ya escritos" solo si alguien los cambió (la persona o
  // una lectura del afiche).
  bool _tipoTocado = false;
  bool _duracionTocada = false;
  bool _enviando = false;
  bool _intentado = false;
  final _picker = ImagePicker();
  bool _leyendoAfiche = false;
  String? _avisoAfiche;
  String? _errorAfiche;
  // La foto del último afiche leído: si no se pone otra imagen, se sube como imagen del evento.
  List<int>? _aficheBytes;
  String? _aficheNombre;
  // Al editar, la duración exacta del evento guardado: se conserva mientras nadie elija otra (los botones solo
  // tienen duraciones redondas).
  Duration? _duracionOriginal;

  bool get _editando => widget.evento != null;

  @override
  void initState() {
    super.initState();
    final e = widget.evento;
    if (e != null) {
      _nombreCtrl.text = e.nombre;
      _lugarCtrl.text = e.lugar;
      _descCtrl.text = e.descripcion ?? '';
      _entradasCtrl.text = e.ticketUrl ?? '';
      // La imagen no se precarga: sin enlace nuevo, el evento conserva la suya (como en la web)
      _tipo = e.tipo;
      _inicio = e.fecha.toLocal();
      _duracionOriginal = duracionDe(e);
      _duracion = duracionMasCercana(_duracionOriginal!);
      // Lo guardado cuenta como "ya escrito": leer un afiche pregunta antes de reemplazarlo
      _tipoTocado = true;
      _duracionTocada = true;
    }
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
    // El calendario va de hoy a tres años. Una fecha ya pasada (la de un evento guardado o la que leyó la IA)
    // abre en hoy, y una posterior estira el final hasta ella: fuera del rango, el calendario no abre.
    final inicio = _inicio;
    final ultimo = DateTime(now.year + 3);
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: inicio != null && inicio.isAfter(ultimo) ? inicio : ultimo,
      initialDate: inicio == null || inicio.isBefore(DateUtils.dateOnly(now))
          ? now
          : inicio,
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
    final origen = await elegirOrigenFoto(context, aviso: Limites.subidaAvisoAfiche);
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
      _aficheBytes = bytes;
      _aficheNombre = foto.name;
      await _aplicar(sugerencia);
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

  /// Pone en el formulario lo que la IA leyó. Lo vacío se llena solo; si la lectura cambiaría algo que ya está
  /// escrito o elegido, primero pregunta si se reemplaza.
  Future<void> _aplicar(EventSuggestion s) async {
    if (!s.leidoConIa) {
      setState(() {
        _leyendoAfiche = false;
        _avisoAfiche = 'Ahora no podemos leer afiches. Completa los datos a '
            'mano.';
      });
      return;
    }
    final inicio = s.inicio;
    final fin = s.fin;
    final duracionLeida = inicio != null && fin != null && fin.isAfter(inicio)
        ? duracionMasCercana(fin.difference(inicio))
        : null;
    bool otroTexto(TextEditingController c, String? leido) =>
        leido != null && c.text.trim().isNotEmpty && c.text.trim() != leido.trim();
    final distintos = [
      if (otroTexto(_nombreCtrl, s.titulo)) 'el nombre',
      if (otroTexto(_lugarCtrl, s.lugar)) 'el lugar',
      if (otroTexto(_descCtrl, s.descripcion)) 'la descripción',
      if (_tipoTocado && s.tipo != null && s.tipo != _tipo) 'el tipo',
      if (_inicio != null && inicio != null && !inicio.isAtSameMomentAs(_inicio!))
        'la fecha',
      if (_duracionTocada && duracionLeida != null && duracionLeida != _duracion)
        'la duración',
    ];
    setState(() => _leyendoAfiche = false);
    var reemplazar = false;
    if (distintos.isNotEmpty) {
      reemplazar = await confirmarAccion(
        context,
        titulo: '¿Reemplazar lo que ya escribiste?',
        mensaje: 'El afiche trae otros datos para ${enumerarEnEspanol(distintos)}. '
            'Si no los reemplazas, solo llenamos lo que está vacío.',
        confirmar: 'Reemplazar',
        cancelar: 'Conservar lo mío',
      );
      if (!mounted) return;
    }
    // Un campo se llena si está vacío o si la persona eligió reemplazar
    bool llenar(bool ocupado) => !ocupado || reemplazar;
    setState(() {
      if (s.titulo != null && llenar(_nombreCtrl.text.trim().isNotEmpty)) {
        _nombreCtrl.text = s.titulo!;
      }
      if (s.lugar != null && llenar(_lugarCtrl.text.trim().isNotEmpty)) {
        _lugarCtrl.text = s.lugar!;
      }
      if (s.descripcion != null && llenar(_descCtrl.text.trim().isNotEmpty)) {
        _descCtrl.text = s.descripcion!;
      }
      if (s.tipo != null && llenar(_tipoTocado)) {
        _tipo = s.tipo!;
        _tipoTocado = true;
      }
      if (inicio != null && llenar(_inicio != null)) _inicio = inicio;
      if (duracionLeida != null && llenar(_duracionTocada)) {
        _duracion = duracionLeida;
        _duracionTocada = true;
        _duracionOriginal = null;
      }
      final conservo = distintos.isNotEmpty && !reemplazar;
      final queHicimos = conservo
          ? 'Llenamos lo que estaba vacío con lo que leímos del afiche y '
              'conservamos lo que ya escribiste.'
          : 'Llenamos el formulario con lo que leímos del afiche.';
      final sinFecha = _inicio == null ? ' No encontramos la fecha: elígela tú.' : '';
      _avisoAfiche = '$queHicimos Revisa los datos antes de guardar.$sinFecha';
    });
  }

  bool get _usaFotoDelAfiche =>
      _aficheBytes != null && _flyerCtrl.text.trim().isEmpty;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _intentado = true);
    if (!_formKey.currentState!.validate() || _inicio == null) return;
    final original = widget.evento;
    if (original != null) return _guardarCambios(original);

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
          // Con un enlace de imagen, ese manda; si no, la foto del afiche
          flyerBytes: _usaFotoDelAfiche ? _aficheBytes : null,
          flyerNombre: _usaFotoDelAfiche ? _aficheNombre : null,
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

  /// `PATCH` con solo lo que cambió; si no cambió nada, lo dice y no llama al servidor.
  Future<void> _guardarCambios(EventModel original) async {
    final cambios = cambiosDelEvento(
      original,
      nombre: _nombreCtrl.text.trim(),
      tipo: _tipo,
      lugar: _lugarCtrl.text.trim(),
      descripcion: _descCtrl.text.trim(),
      imagenUrl: _flyerCtrl.text.trim(),
      entradasUrl: _entradasCtrl.text.trim(),
      inicio: _inicio!,
      duracion: _duracionOriginal ?? _duracion,
    );
    final messenger = ScaffoldMessenger.of(context);
    if (cambios.isEmpty && !_usaFotoDelAfiche) {
      messenger.showSnackBar(
          const SnackBar(content: Text('No cambiaste nada.')));
      return;
    }
    setState(() => _enviando = true);
    final ok = await ref.read(eventsProvider.notifier).actualizarEvento(
          original.id,
          cambios,
          flyerBytes: _usaFotoDelAfiche ? _aficheBytes : null,
          flyerNombre: _usaFotoDelAfiche ? _aficheNombre : null,
        );
    if (!mounted) return;
    setState(() => _enviando = false);
    if (ok) {
      ref.invalidate(eventDetailProvider(original.id));
      messenger.showSnackBar(
          const SnackBar(content: Text('Guardamos los cambios del evento.')));
      context.pop();
    } else {
      final err = ref.read(eventsProvider).errorMessage;
      messenger.showSnackBar(SnackBar(
          content: Text(err ?? 'No se pudieron guardar los cambios.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final role = ref.watch(currentUserRoleProvider).valueOrNull;
    final esBorrador = !_editando && !(role == 'gestor' || role == 'admin');
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        title: Text(_editando ? 'Editar evento' : 'Nuevo evento'),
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
              usaFoto: _usaFotoDelAfiche,
            ),
            const SizedBox(height: 16),
            EventoTipoSection(
              tipo: _tipo,
              onChanged: (t) => setState(() {
                _tipo = t;
                _tipoTocado = true;
              }),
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
              onDuracion: (d) => setState(() {
                _duracion = d;
                _duracionTocada = true;
                _duracionOriginal = null;
              }),
            ),
            const SizedBox(height: 16),
            EventoFlyerSection(flyer: _flyerCtrl, editando: _editando),
            const SizedBox(height: 16),
            EventoEntradasSection(entradas: _entradasCtrl),
          ],
        ),
      ),
      bottomNavigationBar: NcGlassBottomBar(
        child: NcPrimaryButton(
          label: _editando
              ? 'Guardar cambios'
              : (esBorrador ? 'Guardar borrador' : 'Publicar en la agenda'),
          icon: _editando || esBorrador
              ? Icons.save_outlined
              : Icons.campaign_outlined,
          loading: _enviando,
          onPressed: _submit,
        ),
      ),
    );
  }
}
