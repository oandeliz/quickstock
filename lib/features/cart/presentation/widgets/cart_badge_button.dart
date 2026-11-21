import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/features/cart/presentation/providers/cart_notifier.dart';
import 'package:quickstock/features/cart/presentation/widgets/cart_sheet.dart';

typedef CartBadgeIcon = CartBadgeButton;

class CartBadgeButton extends ConsumerWidget {
  final VoidCallback? onPressed;

  const CartBadgeButton({super.key, this.onPressed});

  void _openCartSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const CartSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(cartNotifierProvider);
    final totalCount = items.fold<int>(0, (sum, item) => sum + item.quantity);
    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);

    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          icon: const Icon(Icons.shopping_cart_outlined),
          tooltip: s.tr(es: 'Tu Carrito', en: 'Your Cart'),
          onPressed: onPressed ?? () => _openCartSheet(context),
        ),
        if (totalCount > 0)
          Positioned(
            right: 4,
            top: 4,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 2,
                ),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                decoration: BoxDecoration(
                  color: theme.colorScheme.error,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$totalCount',
                  style: TextStyle(
                    color: theme.colorScheme.onError,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
