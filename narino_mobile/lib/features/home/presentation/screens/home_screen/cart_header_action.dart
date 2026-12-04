import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/providers/user_role_provider.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../../marketplace/presentation/providers/cart_provider.dart';

class CartHeaderAction extends ConsumerWidget {
  const CartHeaderAction({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // V-0035: el administrador no compra
    if (ref.watch(isAdminProvider).valueOrNull == true) return const SizedBox.shrink();
    final count = ref.watch(cartProvider.select((s) => s.items.length));
    return NcIconButton(
      icon: Icons.shopping_bag_outlined,
      tooltip: 'Carrito',
      badge: count,
      onPressed: () => context.push('/marketplace/cart'),
    );
  }
}
