import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/cart/presentation/providers/cart_notifier.dart';
import 'package:quickstock/features/cart/presentation/widgets/cart_badge_button.dart';
import 'package:quickstock/features/customer/presentation/widgets/similar_items_carousel.dart';
import 'package:quickstock/features/inventory/presentation/providers/inventory_notifier.dart';
import 'package:quickstock/features/inventory/presentation/widgets/product_media_thumbnail.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.productId,
    this.initialProduct,
  });

  final String productId;
  final ProductWithVariants? initialProduct;

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  String? _selectedVariantId;

  ProductVariant? _resolveSelectedVariant(ProductWithVariants item) {
    final variants = item.variants;
    if (variants.isEmpty) return null;

    if (item.product.variantLabel == null) {
      return variants.firstWhere(
        (v) => v.optionValue.toLowerCase() == 'standard',
        orElse: () => variants.first,
      );
    }

    if (_selectedVariantId != null) {
      final match = variants.where((v) => v.id == _selectedVariantId);
      if (match.isNotEmpty) return match.first;
    }

    return variants.firstWhere(
      (v) => v.stockCount > 0,
      orElse: () => variants.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsWithVariantsProvider);
    final allItems = productsAsync.valueOrNull ?? const [];
    final liveItem = allItems
            .where((item) => item.product.id == widget.productId)
            .firstOrNull ??
        widget.initialProduct;

    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);

    if (liveItem == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(s.tr(es: 'Producto', en: 'Product')),
        ),
        body: Center(
          child: productsAsync.isLoading
              ? const CircularProgressIndicator()
              : Text(
                  s.tr(
                    es: 'Producto no encontrado.',
                    en: 'Product not found.',
                  ),
                ),
        ),
      );
    }

    final product = liveItem.product;
    final mediaMap =
        ref.watch(productMediaMapProvider).valueOrNull ?? const {};
    final media = mediaMap[product.id];
    final displayTitle = s.translateProductTitle(product.title);
    final activeVariant = _resolveSelectedVariant(liveItem);
    final availableStock =
        activeVariant != null ? activeVariant.stockCount : product.stockCount;
    final isOutOfStock = availableStock <= 0;
    final showVariantChips =
        product.variantLabel != null && liveItem.variants.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          displayTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: const [
          LanguageToggleButton(),
          CartBadgeButton(),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 300,
              width: double.infinity,
              child: ProductMediaThumbnail(
                mediaUrl: media?.mediaUrl,
                mediaType: media?.mediaType ?? 'image',
                borderRadius: 0,
                iconSize: 88,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Chip(
                        label: Text(product.category),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        avatar: Icon(
                          isOutOfStock
                              ? Icons.cancel_outlined
                              : Icons.check_circle_outline,
                          size: 16,
                          color: isOutOfStock
                              ? theme.colorScheme.error
                              : Colors.green.shade700,
                        ),
                        label: Text(
                          isOutOfStock
                              ? s.tr(es: 'Agotado', en: 'Out of Stock')
                              : s.tr(
                                  es: '$availableStock en stock',
                                  en: '$availableStock in stock',
                                ),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    displayTitle,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '\$${product.price.toStringAsFixed(2)}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (showVariantChips) ...[
                    const SizedBox(height: 18),
                    Text(
                      '${product.variantLabel}: ${activeVariant?.optionValue ?? ''}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: liveItem.variants.map((variant) {
                        final hasStock = variant.stockCount > 0;
                        final isSelected = activeVariant?.id == variant.id;
                        return ChoiceChip(
                          label: Text(
                            hasStock
                                ? variant.optionValue
                                : '${variant.optionValue} (${s.tr(es: "Agotado", en: "Out")})',
                            style: hasStock
                                ? null
                                : TextStyle(
                                    decoration: TextDecoration.lineThrough,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.45),
                                  ),
                          ),
                          selected: isSelected,
                          onSelected: hasStock
                              ? (_) {
                                  setState(() {
                                    _selectedVariantId = variant.id;
                                  });
                                }
                              : null,
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: isOutOfStock
                          ? null
                          : () {
                              ref.read(cartNotifierProvider.notifier).addItem(
                                    product,
                                    variant: activeVariant,
                                    imageUrl: media?.mediaUrl,
                                    storeId: product.storeId,
                                  );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    activeVariant != null &&
                                            product.variantLabel != null
                                        ? s.tr(
                                            es: '¡$displayTitle (${activeVariant.optionValue}) agregado al carrito!',
                                            en: '$displayTitle (${activeVariant.optionValue}) added to cart!',
                                          )
                                        : s.tr(
                                            es: '¡$displayTitle agregado al carrito!',
                                            en: '$displayTitle added to cart!',
                                          ),
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(Icons.add_shopping_cart),
                      label: Text(
                        isOutOfStock
                            ? s.tr(es: 'Agotado', en: 'Out of Stock')
                            : s.tr(
                                es: 'Agregar al Carrito',
                                en: 'Add to Cart',
                              ),
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    s.tr(es: 'Descripción', en: 'Description'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    (product.description != null &&
                            product.description!.trim().isNotEmpty)
                        ? product.description!
                        : s.tr(
                            es: 'Disponible para entrega local rápida o recolección en tienda.',
                            en: 'Available for fast local delivery or store pickup.',
                          ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 28),
            SimilarItemsCarousel(
              category: product.category,
              excludeProductId: product.id,
            ),
          ],
        ),
      ),
    );
  }
}
