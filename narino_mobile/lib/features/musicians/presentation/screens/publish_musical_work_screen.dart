import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/design/design.dart';
import '../../data/musician_repository.dart';
import '../../domain/musical_work_model.dart';
import '../providers/musician_provider.dart';
import 'publish_musical_work_screen/duracion.dart';
import 'publish_musical_work_screen/obra_musical_datos_section.dart';
import 'publish_musical_work_screen/obra_musical_enlaces_section.dart';

/// Publicar una obra musical con enlaces para escucharla (acento azul).
/// Con [obra] edita esa obra (`PATCH musicians/works/{id}/`) en vez de crear una.
class PublishMusicalWorkScreen extends ConsumerStatefulWidget {
  const PublishMusicalWorkScreen({super.key, this.obra});

  final MusicalWorkModel? obra;

  @override
  ConsumerState<PublishMusicalWorkScreen> createState() =>
      _PublishMusicalWorkScreenState();
}

class _PublishMusicalWorkScreenState
    extends ConsumerState<PublishMusicalWorkScreen> {
  final _musicianRepo = MusicianRepository();
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _youtubeCtrl = TextEditingController();
  final _soundcloudCtrl = TextEditingController();
  final _spotifyCtrl = TextEditingController();
  final _durationCtrl = TextEditingController();
  String? _workType = 'STUDIO';
  DateTime? _releaseDate;
  bool _isSaving = false;
  String? _error;

  bool get _editando => widget.obra != null;

  @override
  void initState() {
    super.initState();
    final o = widget.obra;
    if (o == null) return;
    _titleCtrl.text = o.title;
    _descriptionCtrl.text = o.description ?? '';
    _youtubeCtrl.text = o.youtubeUrl ?? '';
    _soundcloudCtrl.text = o.soundcloudEmbed ?? '';
    _spotifyCtrl.text = o.spotifyTrackUrl ?? '';
    final segundos = o.durationSeconds;
    if (segundos != null) {
      _durationCtrl.text =
          '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}';
    }
    if (kTiposObraMusical.containsKey(o.workType)) _workType = o.workType;
    _releaseDate = DateTime.tryParse(o.releaseDate ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _youtubeCtrl.dispose();
    _soundcloudCtrl.dispose();
    _spotifyCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _releaseDate ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _releaseDate = picked);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final slug = (await _musicianRepo.getMyProfile())?.slug;
      if (slug == null || slug.isEmpty) {
        setState(() {
          _isSaving = false;
          _error = 'Primero completa tu perfil musical.';
        });
        return;
      }
      final d = _releaseDate;
      final payload = <String, dynamic>{
        'title': _titleCtrl.text.trim(),
        if (_workType != null) 'work_type': _workType,
        if (_descriptionCtrl.text.trim().isNotEmpty)
          'description': _descriptionCtrl.text.trim(),
        if (_youtubeCtrl.text.trim().isNotEmpty)
          'youtube_url': _youtubeCtrl.text.trim(),
        if (_soundcloudCtrl.text.trim().isNotEmpty)
          'soundcloud_embed': _soundcloudCtrl.text.trim(),
        if (_spotifyCtrl.text.trim().isNotEmpty)
          'spotify_track_url': _spotifyCtrl.text.trim(),
        if (d != null)
          'release_date': '${d.year.toString().padLeft(4, '0')}-'
              '${d.month.toString().padLeft(2, '0')}-'
              '${d.day.toString().padLeft(2, '0')}',
        if (segundosDeDuracion(_durationCtrl.text) != null)
          'duration_seconds': segundosDeDuracion(_durationCtrl.text),
      };
      if (_editando) {
        // Al editar se envía todo: un campo vaciado también se borra en el servidor.
        payload
          ..['description'] = _descriptionCtrl.text.trim()
          ..['youtube_url'] = _youtubeCtrl.text.trim()
          ..['soundcloud_embed'] = _soundcloudCtrl.text.trim()
          ..['spotify_track_url'] = _spotifyCtrl.text.trim()
          ..putIfAbsent('release_date', () => null)
          ..putIfAbsent('duration_seconds', () => null);
        await _musicianRepo.updateWork(widget.obra!.id, payload);
      } else {
        await _musicianRepo.addWork(slug, payload);
      }
      if (!mounted) return;
      ref.invalidate(musicianWorksProvider(slug));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_editando
              ? 'Guardamos los cambios de tu obra'
              : '¡Tu obra ya está en tu perfil!')));
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        title: Text(_editando ? 'Editar obra musical' : 'Subir obra musical'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
          children: [
            ObraMusicalDatosSection(
              tipo: _workType,
              onTipo: (t) => setState(() => _workType = t),
              titulo: _titleCtrl,
              descripcion: _descriptionCtrl,
              lanzamiento: _releaseDate,
              onElegirFecha: _pickDate,
              duracion: _durationCtrl,
            ),
            const SizedBox(height: 16),
            ObraMusicalEnlacesSection(
              youtube: _youtubeCtrl,
              spotify: _spotifyCtrl,
              soundcloud: _soundcloudCtrl,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              NcBanner.error(context, _error!),
            ],
          ],
        ),
      ),
      bottomNavigationBar: NcGlassBottomBar(
        child: NcPrimaryButton(
          label: _editando ? 'Guardar cambios' : 'Publicar obra',
          icon: _editando
              ? Icons.check_rounded
              : Icons.library_music_outlined,
          loading: _isSaving,
          onPressed: _submit,
        ),
      ),
    );
  }
}
