import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/auth/presentation/screens/login_screen.dart';
import 'package:quickstock/features/cart/presentation/providers/cart_notifier.dart';
import 'package:quickstock/features/cart/presentation/widgets/cart_badge_button.dart';
import 'package:quickstock/features/cart/presentation/widgets/cart_sheet.dart';
import 'package:quickstock/features/chat/data/chat_repository.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:quickstock/features/inventory/presentation/providers/inventory_notifier.dart';

class CustomerStorefrontScreen extends ConsumerWidget {
  const CustomerStorefrontScreen({super.key});

  void _showCameraMock(BuildContext context, AppStrings s) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                s.tr(es: 'Búsqueda Visual', en: 'Visual Search'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: Text(s.tr(es: 'Tomar Foto', en: 'Take Photo')),
                onTap: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        s.tr(
                          es: '¡Búsqueda Visual disponible próximamente!',
                          en: 'Visual Search coming in Day 7!',
                        ),
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: Text(
                  s.tr(es: 'Elegir de la Galería', en: 'Choose from Gallery'),
                ),
                onTap: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        s.tr(
                          es: '¡Búsqueda Visual disponible próximamente!',
                          en: 'Visual Search coming in Day 7!',
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _showCartSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const CartSheet(),
    );
  }

  void _openStoreChat(
    BuildContext context,
    WidgetRef ref, {
    String? productTitle,
  }) {
    final s = ref.read(appStringsProvider);
    final channel = ref
        .read(chatRepositoryProvider)
        .openOrCreateCustomerStoreChannel(productTitle: productTitle);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatConversationScreen(
          channel: channel,
          initialDraftText: productTitle != null
              ? s.tr(
                  es: '¡Hola! ¿Tienen "$productTitle" disponible en este momento?',
                  en: 'Hi! Is "$productTitle" available right now?',
                )
              : null,
        ),
      ),
    );
  }

  void _showProductDetailsSheet(
    BuildContext context,
    WidgetRef ref,
    ProductsTableData product,
  ) {
    final theme = Theme.of(context);
    final s = ref.read(appStringsProvider);
    final isOutOfStock = product.stockCount <= 0;
    final displayTitle = s.translateProductTitle(product.title);
    final displayDesc = s.translateProductDescription(product.description);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        String? selectedVariantId;
        return Consumer(
          builder: (sheetContext, sheetRef, _) {
            final variants = sheetRef
                    .watch(productVariantsByProductProvider(product.id))
                    .valueOrNull ??
                const <ProductVariant>[];
            ProductVariant? activeVariant;
            if (variants.isNotEmpty) {
              activeVariant = variants.firstWhere(
                (v) => v.id == selectedVariantId,
                orElse: () => variants.first,
              );
            }
            final effectiveStock =
                activeVariant?.stockCount ?? product.stockCount;
            final effectiveOutOfStock = effectiveStock <= 0 || isOutOfStock;

            return StatefulBuilder(
              builder: (sheetContext, setSheetState) {
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color:
                                    theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                Icons.inventory_2,
                                size: 34,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayTitle,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    s.tr(
                                      es: '\$${product.price.toStringAsFixed(2)} • $effectiveStock disponibles',
                                      en: '\$${product.price.toStringAsFixed(2)} • $effectiveStock in stock',
                                    ),
                                    style: TextStyle(
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (displayDesc != null &&
                            displayDesc.trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            displayDesc,
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (variants.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            s.tr(es: 'Talla / Variante', en: 'Size / Variant'),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: variants.map((variant) {
                              final isSelected = activeVariant?.id == variant.id;
                              return ChoiceChip(
                                label: Text(
                                  '${variant.size} (${variant.stockCount})',
                                ),
                                selected: isSelected,
                                onSelected: (_) {
                                  setSheetState(() {
                                    selectedVariantId = variant.id;
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(sheetContext);
                                  _openStoreChat(
                                    context,
                                    ref,
                                    productTitle: displayTitle,
                                  );
                                },
                                icon: const Icon(
                                  Icons.chat_bubble_outline,
                                  size: 18,
                                ),
                                label: Text(
                                  s.tr(
                                    es: 'Mensaje a Tienda',
                                    en: 'Message Store',
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: effectiveOutOfStock
                                    ? null
                                    : () {
                                        ref
                                            .read(
                                              cartNotifierProvider.notifier,
                                            )
                                            .addItem(
                                              product,
                                              variant: activeVariant,
                                            );
                                        Navigator.pop(sheetContext);
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              s.tr(
                                                es: '¡$displayTitle agregado al carrito!',
                                                en: '${product.title} added to cart!',
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                icon: const Icon(
                                  Icons.add_shopping_cart,
                                  size: 18,
                                ),
                                label: Text(
                                  s.tr(
                                    es: 'Agregar al Carrito',
                                    en: 'Add to Cart',
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(filteredProductsProvider);
    final unreadChatCount = ref.watch(unreadChatCountProvider);
    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'QuickStock',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          const LanguageToggleButton(),
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
            child: Text(
              s.tr(es: 'Ingresar / Registro', en: 'Sign In / Register'),
            ),
          ),
          IconButton(
            tooltip: s.tr(es: 'Bandeja de Mensajes', en: 'Messages Inbox'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ChatInboxScreen(),
                ),
              );
            },
            icon: Badge(
              isLabelVisible: unreadChatCount > 0,
              label: Text('$unreadChatCount'),
              child: const Icon(Icons.forum_outlined),
            ),
          ),
          CartBadgeButton(
            onPressed: () => _showCartSheet(context),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SearchBar(
              hintText: s.tr(
                es: 'Buscar productos...',
                en: 'Search products...',
              ),
              leading: const Icon(Icons.search),
              trailing: [
                IconButton(
                  icon: const Icon(Icons.camera_alt),
                  tooltip: s.tr(es: 'Búsqueda Visual', en: 'Visual Search'),
                  onPressed: () => _showCameraMock(context, s),
                ),
              ],
              onChanged: (value) {
                ref.read(productSearchQueryProvider.notifier).update(value);
              },
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // Store Profile Header with "Message Store" button
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primary,
                  child: Icon(
                    Icons.storefront,
                    size: 20,
                    color: theme.colorScheme.onPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.tr(
                          es: 'Tienda Principal QuickStock',
                          en: 'QuickStock Flagship Store',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        s.tr(
                          es: 'Comercio Verificado • Entrega Local Rápida',
                          en: 'Verified Merchant • Fast Local Delivery',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _openStoreChat(context, ref),
                  icon: const Icon(Icons.chat_bubble_outline, size: 16),
                  label: Text(
                    s.tr(es: 'Mensaje a Tienda', en: 'Message Store'),
                  ),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: products.isEmpty
                ? Center(
                    child: Text(
                      s.tr(
                        es: 'No se encontraron productos.',
                        en: 'No products found.',
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 250,
                      childAspectRatio: 0.72,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final product = products[index];
                      final displayTitle =
                          s.translateProductTitle(product.title);
                      final isLowStock =
                          product.stockCount < 5 && product.stockCount > 0;
                      final isOutOfStock = product.stockCount <= 0;

                      return Card(
                        clipBehavior: Clip.antiAlias,
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: InkWell(
                          onTap: () =>
                              _showProductDetailsSheet(context, ref, product),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Container(
                                      color: theme
                                          .colorScheme.surfaceContainerHighest,
                                      child: Icon(
                                        Icons.inventory_2,
                                        size: 64,
                                        color: theme
                                            .colorScheme.onSurfaceVariant
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: IconButton.filledTonal(
                                        tooltip: s.tr(
                                          es: 'Consultar sobre este producto',
                                          en: 'Message Store about item',
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _openStoreChat(
                                          context,
                                          ref,
                                          productTitle: displayTitle,
                                        ),
                                        icon: const Icon(
                                          Icons.chat_bubble_outline,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayTitle,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '\$${product.price.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        color: theme.colorScheme.primary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isOutOfStock
                                                ? theme
                                                    .colorScheme.errorContainer
                                                : isLowStock
                                                    ? Colors.orange.shade100
                                                    : theme.colorScheme
                                                        .primaryContainer,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            isOutOfStock
                                                ? s.tr(
                                                    es: 'Agotado',
                                                    en: 'Out of Stock',
                                                  )
                                                : isLowStock
                                                    ? s.tr(
                                                        es: 'Pocas Unidades',
                                                        en: 'Low Stock',
                                                      )
                                                    : s.tr(
                                                        es: 'Disponible',
                                                        en: 'In Stock',
                                                      ),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: isOutOfStock
                                                  ? theme.colorScheme
                                                      .onErrorContainer
                                                  : isLowStock
                                                      ? Colors.orange.shade900
                                                      : theme.colorScheme
                                                          .onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      onPressed: isOutOfStock
                                          ? null
                                          : () {
                                              ref
                                                  .read(cartNotifierProvider
                                                      .notifier)
                                                  .addItem(product);
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    s.tr(
                                                      es: '¡$displayTitle agregado al carrito!',
                                                      en: '${product.title} added to cart!',
                                                    ),
                                                  ),
                                                  duration: const Duration(
                                                    seconds: 2,
                                                  ),
                                                  action: SnackBarAction(
                                                    label: s.tr(
                                                      es: 'Ver Carrito',
                                                      en: 'View Cart',
                                                    ),
                                                    onPressed: () =>
                                                        _showCartSheet(context),
                                                  ),
                                                ),
                                              );
                                            },
                                      icon: const Icon(
                                        Icons.add_shopping_cart,
                                        size: 16,
                                      ),
                                      label: Text(
                                        s.tr(es: 'Agregar', en: 'Add'),
                                      ),
                                      style: FilledButton.styleFrom(
                                        minimumSize:
                                            const Size(double.infinity, 36),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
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
                  ),
          ),
        ],
      ),
    );
  }
}
