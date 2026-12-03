import 'package:narino_cultura/core/utils/json_num.dart';

export 'event_types.dart';

/// Modelo de dominio que representa un evento cultural en la agenda.
class EventModel {
  final String id;
  final String nombre;
  final String tipo;
  final DateTime fecha;

  /// Fin del evento (`end_date`); si no llega, se asume 2 horas.
  final DateTime? fechaFin;
  final String lugar;
  final String? descripcion;
  final String? flyerUrl;
  final List<String> artistasRelacionados;
  final bool esDestacado;
  final bool esPasado;
  final bool estaSuscrito;
  final double? latitud;
  final double? longitud;

  /// `false` = borrador (solo lo ven quien lo creó, gestores y admin).
  final bool publicado;

  /// Enlace donde se compran las entradas (`ticket_url`), si el evento lo tiene.
  final String? ticketUrl;

  /// Id de quien organiza el evento (`organizer.id`): solo esa persona lo edita o lo borra.
  final String? organizadorId;

  /// Nombre y contacto publicado de quien organiza (#512); `null` si no llega.
  final OrganizadorEvento? organizador;

  const EventModel({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.fecha,
    this.fechaFin,
    required this.lugar,
    this.descripcion,
    this.flyerUrl,
    required this.artistasRelacionados,
    required this.esDestacado,
    required this.esPasado,
    required this.estaSuscrito,
    this.latitud,
    this.longitud,
    this.publicado = true,
    this.ticketUrl,
    this.organizadorId,
    this.organizador,
  });

  factory EventModel.fromJson(Map<String, dynamic> json) {
    // El backend devuelve nombres en inglés; se aceptan ambos como fallback.
    final rawFecha = json['start_date'] ?? json['fecha'];
    final parsedFecha =
        DateTime.tryParse(rawFecha?.toString() ?? '') ?? DateTime.now();

    final rawTipo =
        (json['event_type'] ?? json['tipo'] ?? 'otro').toString().toLowerCase();

    final rawArtistas = json['featured_musicians'] ??
        json['artists'] ??
        json['artistas_relacionados'] ??
        json['artistas'] ??
        const <dynamic>[];
    final artistasList = (rawArtistas is List ? rawArtistas : const <dynamic>[])
        .map((e) {
          if (e is Map) {
            final nombre = e['nombre']?.toString() ??
                e['nombre_artistico']?.toString() ??
                e['artistic_name']?.toString() ??
                e['name']?.toString();
            if (nombre != null && nombre.isNotEmpty) return nombre;
            final id = e['id']?.toString();
            if (id != null && id.isNotEmpty) return id;
          }
          return e.toString();
        })
        .where((e) => e.trim().isNotEmpty)
        .toList();

    return EventModel(
      id: json['id']?.toString() ?? '',
      nombre: json['title']?.toString() ??
          json['nombre']?.toString() ??
          'Sin título',
      tipo: rawTipo,
      fecha: parsedFecha,
      lugar: json['location']?.toString() ??
          json['lugar']?.toString() ??
          'Sin lugar',
      descripcion:
          json['description']?.toString() ?? json['descripcion']?.toString(),
      flyerUrl: json['flyer_url']?.toString() ??
          json['image_url']?.toString() ??
          json['flyer']?.toString(),
      artistasRelacionados: artistasList,
      esDestacado: json['es_destacado'] as bool? ??
          json['is_featured'] as bool? ??
          false,
      fechaFin:
          DateTime.tryParse(json['end_date']?.toString() ?? '')?.toLocal(),
      // Un evento en curso no es "pasado": se compara con la fecha de fin.
      esPasado: (DateTime.tryParse(json['end_date']?.toString() ?? '') ??
              parsedFecha.add(const Duration(hours: 2)))
          .isBefore(DateTime.now()),
      publicado: json['is_published'] as bool? ?? true,
      ticketUrl: _urlNoVacia(json['ticket_url']),
      organizadorId: _organizadorId(json['organizer']),
      organizador: json['organizer'] is Map
          ? OrganizadorEvento.fromJson((json['organizer'] as Map).cast<String, dynamic>())
          : null,
      estaSuscrito: json['is_registered'] as bool? ??
          json['esta_suscrito'] as bool? ??
          json['is_subscribed'] as bool? ??
          false,
      latitud:
          parseJsonDouble(json['latitud']) ?? parseJsonDouble(json['latitude']),
      longitud: parseJsonDouble(json['longitud']) ??
          parseJsonDouble(json['longitude']),
    );
  }

  /// `organizer` llega como objeto con su `id`; sin él, `null`.
  static String? _organizadorId(Object? organizer) {
    final id = organizer is Map ? organizer['id']?.toString() : null;
    return (id == null || id.isEmpty) ? null : id;
  }

  /// El backend manda "" cuando no hay enlace: se normaliza a `null`.
  static String? _urlNoVacia(Object? v) {
    final s = v?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  String get tipoLabel {
    const map = {
      'concierto': '🎵 Concierto',
      'exposicion': '🎨 Exposición',
      'taller': '🖌️ Taller',
      'feria': '🏪 Feria',
      'espectaculo': '🎭 Espectáculo',
      'otro': '📅 Evento',
    };
    return map[tipo] ?? '📅 Evento';
  }

  String get fechaFormateada {
    const meses = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    return '${fecha.day} ${meses[fecha.month - 1]} · ${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}';
  }
}

/// Quien organiza un evento y lo que decidió publicar (#512): el backend manda `contact` solo si el gestor o el
/// artista encendió «Mostrar mi contacto y mis enlaces en público» (o si viene de su perfil, que ya es público).
class OrganizadorEvento {
  const OrganizadorEvento({required this.nombre, this.enlaces = const {}, this.telefono = ''});

  final String nombre;

  /// Red (`website`, `instagram`, `facebook`, `tiktok`, `youtube`) → enlace http(s); solo las que tienen uno.
  final Map<String, String> enlaces;
  final String telefono;

  static const _redes = ['website', 'instagram', 'facebook', 'tiktok', 'youtube'];

  factory OrganizadorEvento.fromJson(Map<String, dynamic> json) {
    final contacto = json['contact'] is Map ? (json['contact'] as Map).cast<String, dynamic>() : const {};
    return OrganizadorEvento(
      nombre: '${json['first_name'] ?? ''} ${json['last_name'] ?? ''}'.trim(),
      enlaces: {
        for (final red in _redes)
          // Solo http(s): nada de javascript: ni otros esquemas
          if (_esHttp(contacto['${red}_url'])) red: contacto['${red}_url'].toString(),
      },
      telefono: contacto['phone']?.toString().trim() ?? '',
    );
  }

  static bool _esHttp(Object? v) {
    final uri = Uri.tryParse(v?.toString() ?? '');
    return uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.contains('.');
  }
}
