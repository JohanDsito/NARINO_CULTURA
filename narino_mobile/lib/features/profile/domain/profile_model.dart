import '../../../core/utils/json_num.dart';
import 'colaborador_taller.dart';
import 'contacto_cuenta.dart';
export 'artistic_disciplines.dart';
export 'colaborador_taller.dart';
export 'contacto_cuenta.dart';

/// Modelo de dominio que representa el perfil del usuario (artista/comprador/gestor).
class ProfileModel {
  final String id;
  final String userId;
  final String nombreArtistico;
  final String disciplina;
  final String? biografia;
  final String? fotoUrl;
  final int seguidores;
  final int siguiendo;
  final bool esSeguido;
  final bool esVerificado;
  final Map<String, String> redesSociales;
  final int totalObras;
  final int obrasDisponibles;

  /// `true` cuando el perfil es de un músico (se navega a `/musicians/:slug`).
  final bool esMusico;

  final String? ciudad;

  /// Tipo de perfil (RF41): `INDIVIDUAL` o `TALLER`, como lo manda el backend.
  final String tipoPerfil;

  /// Teléfono público (RF44): el de la cuenta, solo si la persona lo publicó (V-0035); vacío si no.
  final String telefonoContacto;

  /// Oficios y servicios, en su orden (RF41).
  final List<String> servicios;

  /// Colaboradores, solo de un taller (RF41).
  final List<ColaboradorTaller> colaboradores;

  /// Respaldo de Corpocarnaval (RF43).
  final bool respaldado;

  /// Teléfono, apellido, enlaces e interruptor de la cuenta (#512), aparte de los del perfil artístico.
  final ContactoCuenta cuenta;

  /// Slug de su perfil de músico, si también hace música; vacío si no. El perfil público muestra entonces sus obras
  /// musicales junto a las de arte.
  final String musicianSlug;

  bool get esTaller => tipoPerfil == 'TALLER';

  const ProfileModel({
    required this.id,
    required this.userId,
    required this.nombreArtistico,
    required this.disciplina,
    this.biografia,
    this.fotoUrl,
    required this.seguidores,
    required this.siguiendo,
    required this.esSeguido,
    required this.esVerificado,
    required this.redesSociales,
    required this.totalObras,
    required this.obrasDisponibles,
    this.esMusico = false,
    this.ciudad,
    this.tipoPerfil = 'INDIVIDUAL',
    this.telefonoContacto = '',
    this.servicios = const [],
    this.colaboradores = const [],
    this.respaldado = false,
    this.cuenta = const ContactoCuenta(),
    this.musicianSlug = '',
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    final redes = <String, String>{};
    if (json['redes_sociales'] is Map) {
      redes.addAll(Map<String, String>.from(json['redes_sociales'] as Map));
    }
    // V-0035: el perfil artístico trae `contact`, lo que la persona publicó de su cuenta (null si no publicó). La cuenta
    // (`users/me`) trae sus enlaces arriba, con los mismos nombres
    final contacto = json['contact'] is Map ? (json['contact'] as Map).cast<String, dynamic>() : json;
    for (final c in ContactoCuenta.campos.entries) {
      final valor = contacto[c.value]?.toString();
      if (valor != null && valor.isNotEmpty) redes[c.key] = valor;
    }

    return ProfileModel(
      id: json['slug']?.toString() ?? json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? json['id']?.toString() ?? '',
      nombreArtistico: json['artistic_name']?.toString() ??
          json['nombre_artistico']?.toString() ??
          json['first_name']?.toString() ??
          '',
      disciplina: json['discipline']?.toString() ??
          json['disciplina']?.toString() ??
          '',
      biografia: json['bio']?.toString() ?? json['biografia']?.toString(),
      fotoUrl: textoNoVacio(json['avatar_url']) ??
          textoNoVacio(json['profile_image_url']) ??
          textoNoVacio(json['foto_url']),
      seguidores: parseJsonInt(json['followers_count'] ?? json['seguidores']),
      siguiendo: parseJsonInt(json['following_count'] ?? json['siguiendo']),
      esSeguido: (json['is_following'] as bool?) ??
          (json['es_seguido'] as bool?) ??
          false,
      // `is_verified` es la verificación del correo del usuario. Antes se
      // usaba `is_public` como respaldo y TODO perfil público salía
      // "verificado".
      esVerificado: (json['is_verified'] as bool?) ??
          (json['es_verificado'] as bool?) ??
          false,
      ciudad: textoNoVacio(json['city']) ?? textoNoVacio(json['ciudad']),
      redesSociales: redes,
      totalObras: parseJsonInt(json['artworks_count'] ?? json['total_obras']),
      obrasDisponibles:
          parseJsonInt(json['available_artworks'] ?? json['obras_disponibles']),
      esMusico: json['_tipo'] == 'musico',
      tipoPerfil: json['profile_type']?.toString().toUpperCase() ?? 'INDIVIDUAL',
      telefonoContacto: json['contact'] is Map ? json['contact']['phone']?.toString() ?? '' : '',
      servicios: [
        for (final s in (json['services'] is List ? json['services'] as List : const []))
          if (s.toString().trim().isNotEmpty) s.toString().trim(),
      ],
      colaboradores: [
        for (final m in (json['members'] is List ? json['members'] as List : const []))
          if (m is Map) ColaboradorTaller.fromJson(m.cast<String, dynamic>()),
      ],
      respaldado: json['is_endorsed'] == true,
      cuenta: json['_cuenta'] is Map
          ? ContactoCuenta.fromJson((json['_cuenta'] as Map).cast<String, dynamic>())
          : const ContactoCuenta(),
      musicianSlug: json['musician_slug']?.toString() ?? '',
    );
  }
}
