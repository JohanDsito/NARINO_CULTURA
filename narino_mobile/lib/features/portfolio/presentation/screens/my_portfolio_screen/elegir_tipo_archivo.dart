import 'package:flutter/material.dart';

/// Hoja "¿Qué quieres subir?": `true` para un video, `false` para una foto y `null` si se cierra sin elegir.
Future<bool?> elegirTipoArchivo(BuildContext context) {
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: const Text('Foto'),
            subtitle: const Text('JPEG, PNG, WebP o HEIC, hasta 10 MB'),
            onTap: () => Navigator.pop(ctx, false),
          ),
          ListTile(
            leading: const Icon(Icons.videocam_outlined),
            title: const Text('Video'),
            subtitle: const Text('MP4, MOV o WebM, hasta 50 MB'),
            onTap: () => Navigator.pop(ctx, true),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
