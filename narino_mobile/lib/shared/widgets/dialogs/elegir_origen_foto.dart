import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Hoja "galería o cámara". `null` si se cierra sin elegir. Con [video], la cámara graba un video. Con [aviso], arriba
/// dice qué formatos y qué peso se pueden subir, antes de elegir.
Future<ImageSource?> elegirOrigenFoto(BuildContext context, {bool video = false, String? aviso}) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (aviso != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(aviso, style: Theme.of(ctx).textTheme.bodySmall),
            ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          ListTile(
            leading: Icon(
                video ? Icons.videocam_outlined : Icons.photo_camera_outlined),
            title: Text(video ? 'Grabar un video' : 'Tomar una foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
