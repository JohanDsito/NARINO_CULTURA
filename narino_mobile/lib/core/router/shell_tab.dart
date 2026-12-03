import 'package:flutter/material.dart';

/// Una pestaña de la barra inferior.

class ShellTab {
  const ShellTab({
    required this.path,
    required this.label,
    required this.iconOutlined,
    required this.iconFilled,
    this.tambien = const [],
  });

  final String path;

  /// Otras rutas que también son de esta pestaña: la otra pestaña interna (V-0033).
  final List<String> tambien;
  final String label;
  final IconData iconOutlined;
  final IconData iconFilled;
}
