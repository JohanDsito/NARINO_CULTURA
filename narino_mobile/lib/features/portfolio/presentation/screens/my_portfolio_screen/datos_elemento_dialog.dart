import 'package:flutter/material.dart';

import '../../../domain/portfolio_item_model.dart';
import '../../../../../core/constants/limites.dart';

/// Pide el título y la descripción de un elemento de «Fotos y videos». Con [inicial], arranca con sus datos.
/// Devuelve `null` si se cancela.
Future<({String titulo, String descripcion})?> pedirDatosElemento(
  BuildContext context, {
  PortfolioItemModel? inicial,
}) {
  return showDialog(
    context: context,
    builder: (_) => DatosElementoDialog(inicial: inicial),
  );
}

class DatosElementoDialog extends StatefulWidget {
  const DatosElementoDialog({super.key, this.inicial});

  final PortfolioItemModel? inicial;

  @override
  State<DatosElementoDialog> createState() => _DatosElementoDialogState();
}

class _DatosElementoDialogState extends State<DatosElementoDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _titulo = TextEditingController(text: widget.inicial?.titulo);
  late final _descripcion =
      TextEditingController(text: widget.inicial?.descripcion);

  @override
  void dispose() {
    _titulo.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
        context, (titulo: _titulo.text.trim(), descripcion: _descripcion.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.inicial == null ? 'Datos del elemento' : 'Editar'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _titulo,
              maxLength: Limites.tituloPortafolio,
              decoration: const InputDecoration(labelText: 'Título'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Escribe un título.' : null,
            ),
            TextFormField(
              controller: _descripcion,
              maxLength: Limites.descripcionPortafolio,
              maxLines: 3,
              minLines: 1,
              decoration:
                  const InputDecoration(labelText: 'Descripción (opcional)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        TextButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}
