import 'package:flutter/material.dart';

/// Envuelve [pantalla] para poder "cerrarla" sin destruir los providers de la
/// app (como pasa al salir de una pantalla): `visible.value = false`.
Widget desmontable(ValueNotifier<bool> visible, Widget pantalla) =>
    ValueListenableBuilder<bool>(
      valueListenable: visible,
      builder: (_, v, __) => v ? pantalla : const SizedBox(),
    );
