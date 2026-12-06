import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Duración del cambio entre pestañas de la barra inferior.
const kCambioDePestana = Duration(milliseconds: 180);

/// La página de una pestaña de la barra inferior: aparece con un fundido corto. Con la transición de página de
/// Android (la de abrir una pantalla nueva), cambiar de pestaña se veía brusco y lento.
CustomTransitionPage<void> paginaDePestana(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: kCambioDePestana,
    reverseTransitionDuration: kCambioDePestana,
    transitionsBuilder: (_, animation, __, child) => FadeTransition(
      opacity: CurveTween(curve: Curves.easeOut).animate(animation),
      child: child,
    ),
  );
}
