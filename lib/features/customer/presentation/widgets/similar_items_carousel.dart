import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/features/customer/presentation/screens/product_detail_screen.dart';
import 'package:quickstock/features/inventory/presentation/providers/inventory_notifier.dart';
import 'package:quickstock/features/inventory/presentation/widgets/product_media_thumbnail.dart';

class SimilarItemsCarousel extends ConsumerWidget {
  const SimilarItemsCarousel({
    super.key,
    required this.category,
    required this.excludeProductId,
  });

  final String category;
  final String excludeProductId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final similarAsync = ref.watch(
      similarProductsProvider((
        category: category,
        excludeProductId: excludeProductId,
      )),
    );
    final items = similarAsync.valueOrNull ?? const [];
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final mediaMap =
        ref.watch(productMediaMapProvider).valueOrNull ?? const {};
    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            s.tr(es: 'Artículos Similares', en: 'Similar Items'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 224,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = items[index];
              final product = item.product;
              final media = mediaMap[product.id];
              final displayTitle = s.translateProductTitle(product.title);
              final isOutOfStock = item.totalStock <= 0;

              return SizedBox(
                width: 156,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  elevation: 1.5,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ProductDetailScreen(
                            productId: product.id,
                            initialProduct: item,
                          ),
                        ),
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 118,
                          width: double.infinity,
                          child: ProductMediaThumbnail(
                            mediaUrl: media?.mediaUrl,
                            mediaType: media?.mediaType ?? 'image',
                            borderRadius: 0,
                            iconSize: 40,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '\$${product.price.toStringAsFixed(2)}',
                                style: TextStyle(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              if (isOutOfStock)
                                Text(
                                  s.tr(es: 'Agotado', en: 'Out of Stock'),
                                  style: TextStyle(
                                    color: theme.colorScheme.error,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
