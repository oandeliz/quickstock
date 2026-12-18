import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/features/cart/presentation/providers/cart_notifier.dart';
import 'package:quickstock/features/orders/presentation/widgets/delivery_qr_view.dart';

typedef CartDrawerSheet = CartSheet;

class CartSheet extends ConsumerStatefulWidget {
  const CartSheet({super.key});

  @override
  ConsumerState<CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends ConsumerState<CartSheet> {
  bool _isCheckingOut = false;

  String _generateDeliveryToken() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    final code = List.generate(
      6,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
    return 'QS-$code';
  }

  Future<void> _proceedToCheckout() async {
    final cartItems = ref.read(cartNotifierProvider);
    if (cartItems.isEmpty || _isCheckingOut) return;

    setState(() => _isCheckingOut = true);

    try {
      final s = ref.read(appStringsProvider);
      final notifier = ref.read(cartNotifierProvider.notifier);
      final subtotal = notifier.subtotalAmount;
      final token = _generateDeliveryToken();
      final orderId = 'ORD-${DateTime.now().millisecondsSinceEpoch}';
      final db = ref.read(appDatabaseProvider);

      await db.placeOrderAtomic(
        orderId: orderId,
        customerId: 'GUEST',
        deliveryToken: token,
        totalAmount: subtotal,
        items: [
          for (final item in cartItems)
            (
              productId: item.productId,
              variantId: item.variantId,
              optionValue: item.optionValue,
              title: item.name,
              unitPrice: item.effectiveUnitPrice,
              quantity: item.quantity,
              customizationsJson: item.customizationsJson,
            ),
        ],
      );

      notifier.clearCart();

      if (!mounted) return;
      final rootNavigator = Navigator.of(context);
      rootNavigator.pop();

      await showDialog<void>(
        context: rootNavigator.context,
        builder: (dialogContext) {
          final theme = Theme.of(dialogContext);
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.tr(
                      es: '¡Pedido Realizado con Éxito! 🎉',
                      en: 'Order Placed Successfully! 🎉',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.tr(
                      es: 'Muestra este código QR de verificación a tu conductor al momento de la entrega.',
                      en: 'Show this verification QR code to your driver upon delivery.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  DeliveryQrView(
                    orderId: orderId,
                    deliveryToken: token,
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.tr(
                              es: 'Total Pagado: \$${subtotal.toStringAsFixed(2)} • Código $token guardado para verificación sin conexión.',
                              en: 'Total Paid: \$${subtotal.toStringAsFixed(2)} • Token $token saved for offline driver verification.',
                            ),
                            style: TextStyle(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: Text(s.tr(es: 'Listo', en: 'Done')),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isCheckingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartItems = ref.watch(cartNotifierProvider);
    final cartNotifier = ref.read(cartNotifierProvider.notifier);
    final totalCount = cartNotifier.totalCount;
    final formattedSubtotal = cartNotifier.formattedSubtotal;
    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(
                            s.tr(es: 'Tu Carrito', en: 'Your Cart'),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (totalCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                s.tr(
                                  es: '$totalCount artículos',
                                  en: '$totalCount items',
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (cartItems.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => cartNotifier.clearCart(),
                          icon: const Icon(
                            Icons.delete_sweep_outlined,
                            size: 18,
                          ),
                          label: Text(s.tr(es: 'Vaciar', en: 'Clear')),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: cartItems.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shopping_cart_outlined,
                                size: 64,
                                color: theme.colorScheme.outline,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                s.tr(
                                  es: 'Tu carrito está vacío',
                                  en: 'Your cart is empty',
                                ),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                s.tr(
                                  es: 'Explora la tienda y agrega productos para comenzar.',
                                  en: 'Browse the storefront and add items to get started.',
                                ),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: cartItems.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final item = cartItems[index];
                            final displayName =
                                s.translateProductTitle(item.name);
                            return Card(
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 52,
                                      height: 52,
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme
                                            .surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        Icons.inventory_2_outlined,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.size != null &&
                                                    item.size!.isNotEmpty
                                                ? '$displayName (${item.size})'
                                                : displayName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            s.tr(
                                              es: '\$${item.effectiveUnitPrice.toStringAsFixed(2)} c/u • \$${item.lineTotal.toStringAsFixed(2)}',
                                              en: '\$${item.effectiveUnitPrice.toStringAsFixed(2)} each • \$${item.lineTotal.toStringAsFixed(2)}',
                                            ),
                                            style: TextStyle(
                                              color: theme.colorScheme.primary,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                          if (item.customizations.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              item.customizations
                                                  .where((c) => c.hasValue)
                                                  .map(
                                                    (c) =>
                                                        '${c.zoneName}: ${c.textValue ?? c.colorHex ?? s.tr(es: "Imagen", en: "Image")}',
                                                  )
                                                  .join(' • '),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                            Icons.remove_circle_outline,
                                          ),
                                          tooltip: s.tr(
                                            es: 'Disminuir cantidad',
                                            en: 'Decrease quantity',
                                          ),
                                          onPressed: () {
                                            cartNotifier.updateQuantity(
                                              item.cartLineKey,
                                              -1,
                                              variantId: item.variantId,
                                            );
                                          },
                                        ),
                                        Text(
                                          '${item.quantity}',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.add_circle_outline,
                                          ),
                                          tooltip: s.tr(
                                            es: 'Aumentar cantidad',
                                            en: 'Increase quantity',
                                          ),
                                          onPressed: () {
                                            cartNotifier.updateQuantity(
                                              item.cartLineKey,
                                              1,
                                              variantId: item.variantId,
                                            );
                                          },
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.delete_outline,
                                            color: theme.colorScheme.error,
                                          ),
                                          tooltip: s.tr(
                                            es: 'Eliminar artículo',
                                            en: 'Remove item',
                                          ),
                                          onPressed: () {
                                            cartNotifier.removeItem(
                                              item.cartLineKey,
                                              variantId: item.variantId,
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                if (cartItems.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      border: Border(
                        top: BorderSide(color: theme.colorScheme.outlineVariant),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              s.tr(
                                es: 'Artículos ($totalCount)',
                                en: 'Items ($totalCount)',
                              ),
                              style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              formattedSubtotal,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              s.tr(
                                es: 'Envío Estimado',
                                en: 'Estimated Delivery',
                              ),
                              style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              s.tr(es: 'GRATIS', en: 'FREE'),
                              style: const TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Subtotal',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              formattedSubtotal,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed:
                              _isCheckingOut ? null : _proceedToCheckout,
                          icon: const Icon(Icons.qr_code_2),
                          label: Text(
                            s.tr(es: 'Pagar Ahora', en: 'Checkout'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
