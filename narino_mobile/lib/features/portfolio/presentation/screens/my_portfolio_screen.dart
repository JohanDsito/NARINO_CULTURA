import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../../shared/widgets/dialogs/confirmar_accion.dart';
import '../../../../shared/widgets/dialogs/elegir_origen_foto.dart';
import '../../domain/archivo_portafolio.dart';
import '../../domain/portfolio_item_model.dart';
import '../providers/portfolio_provider.dart';
import 'my_portfolio_screen/datos_elemento_dialog.dart';
import 'my_portfolio_screen/elegir_tipo_archivo.dart';
import 'my_portfolio_screen/portafolio_item_tile.dart';

/// «Fotos y videos» del artista (#70): subir fotos y videos, editarlos, ordenarlos y borrarlos.
class MyPortfolioScreen extends ConsumerStatefulWidget {
  const MyPortfolioScreen({super.key});

  @override
  ConsumerState<MyPortfolioScreen> createState() => _MyPortfolioScreenState();
}

class _MyPortfolioScreenState extends ConsumerState<MyPortfolioScreen> {
  final _picker = ImagePicker();
  bool _ocupado = false;

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(m)));

  /// Corre una acción contra el servidor, vuelve a cargar la lista también si falla (así el orden que se ve es
  /// siempre el guardado) y avisa el resultado. Si la persona salió de la pantalla mientras tanto, no avisa nada.
  Future<void> _ejecutar(Future<void> Function() accion, String exito) async {
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() => _ocupado = true);
    var mensaje = exito;
    try {
      await accion();
    } catch (e) {
      mensaje = e.toString();
    }
    contenedor.invalidate(miPortafolioProvider);
    if (!mounted) return;
    setState(() => _ocupado = false);
    _snack(mensaje);
  }

  Future<void> _agregar() async {
    final esVideo = await elegirTipoArchivo(context);
    if (esVideo == null || !mounted) return;
    final origen = await elegirOrigenFoto(context, video: esVideo);
    if (origen == null) return;
    final archivo = esVideo
        ? await _picker.pickVideo(source: origen)
        : await _picker.pickImage(source: origen, maxWidth: 2400, imageQuality: 85);
    if (archivo == null || !mounted) return;
    final bytes = await ref.read(leerBytesArchivoProvider)(archivo);
    final error = errorArchivoPortafolio(bytes);
    if (!mounted) return;
    if (error != null) {
      _snack(error);
      return;
    }
    final datos = await pedirDatosElemento(context);
    if (datos == null || !mounted) return;
    await _ejecutar(
      () => ref.read(portfolioRepositoryProvider).upload(
            bytes: bytes,
            nombreArchivo: archivo.name,
            titulo: datos.titulo,
            descripcion: datos.descripcion,
          ),
      'Agregamos «${datos.titulo}» a tus fotos y videos.',
    );
  }

  Future<void> _editar(PortfolioItemModel item) async {
    final datos = await pedirDatosElemento(context, inicial: item);
    if (datos == null || !mounted) return;
    await _ejecutar(
      () => ref
          .read(portfolioRepositoryProvider)
          .update(item.id, titulo: datos.titulo, descripcion: datos.descripcion),
      'Guardamos los cambios.',
    );
  }

  Future<void> _borrar(PortfolioItemModel item) async {
    final ok = await confirmarAccion(
      context,
      titulo: '¿Borrar este elemento?',
      mensaje: '«${item.titulo}» dejará de aparecer en tu perfil. No se puede '
          'deshacer.',
      cancelar: 'Mantenerlo',
      confirmar: 'Sí, borrar',
      peligro: true,
    );
    if (!ok || !mounted) return;
    await _ejecutar(() => ref.read(portfolioRepositoryProvider).delete(item.id),
        'Borramos «${item.titulo}».');
  }

  void _mover(List<PortfolioItemModel> items, int i, int hacia) {
    final ids = [for (final item in items) item.id];
    ids[i] = items[i + hacia].id;
    ids[i + hacia] = items[i].id;
    _ejecutar(() => ref.read(portfolioRepositoryProvider).reorder(ids),
        'Guardamos el orden.');
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Scaffold(
      appBar: AppBar(title: const Text('Fotos y videos')),
      body: ref.watch(miPortafolioProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ListView(children: [
              NcEmptyState(
                icon: Icons.cloud_off_rounded,
                accent: nc.tomateA,
                title: 'No pudimos cargar tus fotos y videos',
                message: e.toString(),
                actionLabel: 'Reintentar',
                onAction: () => ref.invalidate(miPortafolioProvider),
              ),
            ]),
            data: (items) => items.isEmpty
                ? ListView(children: [
                    NcEmptyState(
                      icon: Icons.photo_library_outlined,
                      accent: nc.catalogo,
                      title: 'Todavía no has subido fotos ni videos',
                      message: 'Muestra tu proceso, tus exposiciones o tus '
                          'presentaciones. Aparecen en tu perfil público.',
                    ),
                  ])
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => PortafolioItemTile(
                      item: items[i],
                      onSubir:
                          _ocupado || i == 0 ? null : () => _mover(items, i, -1),
                      onBajar: _ocupado || i == items.length - 1
                          ? null
                          : () => _mover(items, i, 1),
                      onEditar: () => _editar(items[i]),
                      onBorrar: () => _borrar(items[i]),
                    ),
                  ),
          ),
      bottomNavigationBar: NcGlassBottomBar(
        child: NcPrimaryButton(
          label: 'Agregar foto o video',
          icon: Icons.add_photo_alternate_outlined,
          loading: _ocupado,
          onPressed: _agregar,
        ),
      ),
    );
  }
}
