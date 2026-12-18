import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/cart/presentation/providers/cart_notifier.dart';
import 'package:quickstock/features/cart/presentation/widgets/cart_badge_button.dart';
import 'package:quickstock/features/customer/presentation/widgets/similar_items_carousel.dart';
import 'package:quickstock/features/inventory/domain/customization_zone_spec.dart';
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
  String? _selectedZoneId;
  final Map<String, TextEditingController> _zoneTextControllers = {};
  final Map<String, TextEditingController> _zoneImageUrlControllers = {};
  final Map<String, String> _zonePickedImageUris = {};
  final Map<String, String> _zoneSelectedColors = {};
  final ImagePicker _picker = ImagePicker();

  static const List<({String hex, Color color, String label})> _colorSwatches = [
    (hex: '#111827', color: Color(0xFF111827), label: 'Black'),
    (hex: '#FFFFFF', color: Color(0xFFFFFFFF), label: 'White'),
    (hex: '#DC2626', color: Color(0xFFDC2626), label: 'Red'),
    (hex: '#2563EB', color: Color(0xFF2563EB), label: 'Blue'),
    (hex: '#16A34A', color: Color(0xFF16A34A), label: 'Green'),
    (hex: '#CA8A04', color: Color(0xFFCA8A04), label: 'Gold'),
    (hex: '#7C3AED', color: Color(0xFF7C3AED), label: 'Purple'),
  ];

  @override
  void dispose() {
    for (final ctrl in _zoneTextControllers.values) {
      ctrl.dispose();
    }
    for (final ctrl in _zoneImageUrlControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  TextEditingController _textControllerFor(String zoneId) =>
      _zoneTextControllers.putIfAbsent(zoneId, TextEditingController.new);

  TextEditingController _imageUrlControllerFor(String zoneId) =>
      _zoneImageUrlControllers.putIfAbsent(zoneId, TextEditingController.new);

  String? _effectiveZoneImage(String zoneId) {
    final picked = _zonePickedImageUris[zoneId];
    if (picked != null && picked.trim().isNotEmpty) return picked.trim();
    final typed = _zoneImageUrlControllers[zoneId]?.text.trim();
    if (typed != null && typed.isNotEmpty) return typed;
    return null;
  }

  SelectedZoneCustomization _buildSelectionForZone(CustomizationZoneSpec zone) {
    final text = _zoneTextControllers[zone.id]?.text.trim();
    final image = _effectiveZoneImage(zone.id);
    final color = _zoneSelectedColors[zone.id];
    return SelectedZoneCustomization(
      zoneId: zone.id,
      zoneName: zone.zoneName,
      textValue: (text != null && text.isNotEmpty) ? text : null,
      imageUrl: image,
      colorHex: color,
      extraPrice: zone.extraPrice,
    );
  }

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

    final rawZones = product.isCustomizable
        ? (ref.watch(customizationZonesForProductProvider(product.id)).valueOrNull ??
            const <CustomizationZoneSpec>[])
        : const <CustomizationZoneSpec>[];
    final zones = List<CustomizationZoneSpec>.from(rawZones)
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    CustomizationZoneSpec? activeZone;
    if (zones.isNotEmpty) {
      activeZone = zones.firstWhere(
        (z) => z.id == _selectedZoneId,
        orElse: () => zones.first,
      );
    }

    final selectedCustomizations = [
      for (final zone in zones) _buildSelectionForZone(zone),
    ].where((c) => c.hasValue).toList();
    final extraPriceTotal = selectedCustomizations.fold<double>(
      0.0,
      (sum, c) => sum + c.extraPrice,
    );
    final displayTotalPrice = product.price + extraPriceTotal;

    final heroImageUrl = (activeZone?.previewImageUrl != null &&
            activeZone!.previewImageUrl!.trim().isNotEmpty)
        ? activeZone.previewImageUrl
        : media?.mediaUrl;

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
                mediaUrl: heroImageUrl,
                mediaType: (activeZone?.previewImageUrl != null &&
                        activeZone!.previewImageUrl!.trim().isNotEmpty)
                    ? 'image'
                    : (media?.mediaType ?? 'image'),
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
                        label: Text(s.translateCategory(product.category)),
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '\$${displayTotalPrice.toStringAsFixed(2)}',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (extraPriceTotal > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          '(\$${product.price.toStringAsFixed(2)} + \$${extraPriceTotal.toStringAsFixed(2)})',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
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
                  if (zones.isNotEmpty && activeZone != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      s.tr(
                        es: 'Personaliza Tu Producto',
                        en: 'Customize Your Item',
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: zones.map((zone) {
                        final isSelected = activeZone!.id == zone.id;
                        final isFilled = _buildSelectionForZone(zone).hasValue;
                        final priceSuffix = zone.extraPrice > 0
                            ? ' (+\$${zone.extraPrice.toStringAsFixed(2)})'
                            : '';
                        final reqSuffix = zone.isRequired ? ' *' : '';
                        return ChoiceChip(
                          avatar: isFilled
                              ? const Icon(
                                  Icons.check_circle,
                                  size: 16,
                                  color: Colors.green,
                                )
                              : null,
                          label: Text(
                            '${zone.zoneName}$priceSuffix$reqSuffix',
                          ),
                          selected: isSelected,
                          onSelected: (_) {
                            setState(() {
                              _selectedZoneId = zone.id;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (activeZone.helperText != null &&
                              activeZone.helperText!.trim().isNotEmpty) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 16,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    activeZone.helperText!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (activeZone.allowText) ...[
                            TextField(
                              controller: _textControllerFor(activeZone.id),
                              maxLength: activeZone.maxTextLength,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: s.tr(
                                  es: 'Texto para ${activeZone.zoneName}',
                                  en: 'Custom Text for ${activeZone.zoneName}',
                                ),
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (activeZone.allowImage) ...[
                            Row(
                              children: [
                                if (_effectiveZoneImage(activeZone.id) !=
                                    null) ...[
                                  ProductMediaThumbnail(
                                    mediaUrl:
                                        _effectiveZoneImage(activeZone.id),
                                    mediaType: 'image',
                                    width: 44,
                                    height: 44,
                                    borderRadius: 8,
                                    iconSize: 20,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    try {
                                      final file = await _picker.pickImage(
                                        source: ImageSource.gallery,
                                        maxWidth: 900,
                                        maxHeight: 900,
                                        imageQuality: 78,
                                      );
                                      if (file == null) return;
                                      final bytes = await file.readAsBytes();
                                      final encoded = base64Encode(bytes);
                                      setState(() {
                                        _zonePickedImageUris[activeZone!.id] =
                                            'data:image/jpeg;base64,$encoded';
                                        _imageUrlControllerFor(activeZone.id)
                                            .clear();
                                      });
                                    } catch (_) {}
                                  },
                                  icon: const Icon(
                                    Icons.upload_file,
                                    size: 16,
                                  ),
                                  label: Text(
                                    s.tr(
                                      es: 'Subir Imagen',
                                      en: 'Upload Image',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller:
                                  _imageUrlControllerFor(activeZone.id),
                              onChanged: (val) {
                                if (val.trim().isNotEmpty) {
                                  _zonePickedImageUris.remove(activeZone!.id);
                                }
                                setState(() {});
                              },
                              decoration: InputDecoration(
                                labelText: s.tr(
                                  es: 'O URL de Imagen',
                                  en: 'Or Image URL',
                                ),
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (activeZone.allowColor) ...[
                            Text(
                              s.tr(es: 'Color', en: 'Color'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _colorSwatches.map((swatch) {
                                final isSelected =
                                    _zoneSelectedColors[activeZone!.id] ==
                                        swatch.hex;
                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      if (isSelected) {
                                        _zoneSelectedColors
                                            .remove(activeZone!.id);
                                      } else {
                                        _zoneSelectedColors[activeZone!.id] =
                                            swatch.hex;
                                      }
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: swatch.color,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isSelected
                                            ? theme.colorScheme.primary
                                            : Colors.grey.shade400,
                                        width: isSelected ? 3 : 1,
                                      ),
                                    ),
                                    child: isSelected
                                        ? Icon(
                                            Icons.check,
                                            size: 16,
                                            color: swatch.hex == '#FFFFFF'
                                                ? Colors.black
                                                : Colors.white,
                                          )
                                        : null,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: isOutOfStock
                          ? null
                          : () {
                              final missingRequired = zones
                                  .where(
                                    (z) =>
                                        z.isRequired &&
                                        !_buildSelectionForZone(z).hasValue,
                                  )
                                  .toList();
                              if (missingRequired.isNotEmpty) {
                                setState(() {
                                  _selectedZoneId = missingRequired.first.id;
                                });
                                final missingNames = missingRequired
                                    .map((z) => z.zoneName)
                                    .join(', ');
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: theme.colorScheme.error,
                                    content: Text(
                                      s.tr(
                                        es: 'Completa las zonas obligatorias: $missingNames',
                                        en: 'Please complete required zones: $missingNames',
                                      ),
                                    ),
                                  ),
                                );
                                return;
                              }

                              ref.read(cartNotifierProvider.notifier).addItem(
                                    product,
                                    variant: activeVariant,
                                    imageUrl: media?.mediaUrl,
                                    storeId: product.storeId,
                                    customizations: selectedCustomizations,
                                    customizationZones: zones,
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
