import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:drift/drift.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:quickstock/core/api/cloud_graphql_client.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/features/inventory/domain/customization_zone_spec.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/features/inventory/data/inventory_repository_impl.dart';
import 'package:quickstock/features/inventory/domain/inventory_repository.dart';

part 'inventory_notifier.g.dart';

class ProductVariantInput {
  const ProductVariantInput({
    this.id,
    required this.optionValue,
    required this.stockCount,
    required this.sku,
    this.minThreshold = 5,
  });

  final String? id;
  final String optionValue;
  final int stockCount;
  final String sku;
  final int minThreshold;
}

@riverpod
InventoryRepository inventoryRepository(InventoryRepositoryRef ref) {
  final db = ref.watch(appDatabaseProvider);
  return InventoryRepositoryImpl(db);
}

@riverpod
class InventoryNotifier extends _$InventoryNotifier {
  static int _idSequence = 0;
  static bool _hasTriggeredInitialSync = false;

  @override
  Stream<List<ProductsTableData>> build() {
    final db = ref.watch(appDatabaseProvider);
    if (!_hasTriggeredInitialSync) {
      _hasTriggeredInitialSync = true;
      Future.microtask(syncFromCloud);
    }
    return db.watchAllProducts();
  }

  Future<void> updateStock(
    String productId,
    int newCount, {
    String? variantId,
  }) async {
    final repository = ref.read(inventoryRepositoryProvider);
    await repository.updateStock(productId, newCount, variantId: variantId);
  }

  Future<void> updateVariantStock(String variantId, int newCount) async {
    final repository = ref.read(inventoryRepositoryProvider);
    await repository.updateVariantStock(variantId, newCount);
  }

  Future<void> decrementVariantStock(String variantId, int quantity) async {
    final repository = ref.read(inventoryRepositoryProvider);
    await repository.decrementVariantStock(variantId, quantity);
  }

  Future<void> deleteProduct(String productId) async {
    final repository = ref.read(inventoryRepositoryProvider);
    await repository.deleteProduct(productId);
  }

  Future<String> addProductVariant({
    required String productId,
    String? optionValue,
    String? size,
    required int stockCount,
    String? sku,
    int minThreshold = 5,
  }) async {
    final resolvedOption = (optionValue ?? size ?? 'Standard').trim();
    final repository = ref.read(inventoryRepositoryProvider);
    final resolvedSku = sku ??
        '${productId.toUpperCase()}-${resolvedOption.toUpperCase()}-${++_idSequence}';
    return repository.addProductVariant(
      productId: productId,
      optionValue: resolvedOption,
      stockCount: stockCount,
      sku: resolvedSku,
      minThreshold: minThreshold,
    );
  }

  Future<void> syncFromCloud() async {
    final repository = ref.read(inventoryRepositoryProvider);
    await repository.syncProductsFromCloud();
  }

  Future<void> addNewProduct({
    String storeId = 'store_default',
    required String title,
    String category = 'General',
    required double price,
    required int stockCount,
    String? sku,
    String? description,
    String? variantLabel,
    bool isSingleItem = true,
    bool isCustomizable = false,
    List<CustomizationZoneSpec>? customizationZones,
    String? mediaUrl,
    String mediaType = 'image',
    Map<String, int>? sizeVariants,
    List<ProductVariantInput>? variants,
  }) async {
    final db = ref.read(appDatabaseProvider);
    final trimmedSku = sku?.trim() ?? '';
    final uniqueId = trimmedSku.isNotEmpty
        ? '${trimmedSku.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '_')}_${++_idSequence}'
        : 'prod_${DateTime.now().microsecondsSinceEpoch}_${++_idSequence}';

    final List<ProductVariantInput> resolvedVariants = [];
    if (variants != null && variants.isNotEmpty) {
      resolvedVariants.addAll(variants);
    } else if (sizeVariants != null && sizeVariants.isNotEmpty) {
      final baseSku =
          trimmedSku.isNotEmpty ? trimmedSku.toUpperCase() : uniqueId.toUpperCase();
      for (final entry in sizeVariants.entries) {
        resolvedVariants.add(
          ProductVariantInput(
            optionValue: entry.key,
            stockCount: entry.value,
            sku: '$baseSku-${entry.key.toUpperCase()}-${++_idSequence}',
          ),
        );
      }
    } else if (isSingleItem) {
      final baseSku =
          trimmedSku.isNotEmpty ? trimmedSku.toUpperCase() : uniqueId.toUpperCase();
      resolvedVariants.add(
        ProductVariantInput(
          optionValue: 'Standard',
          stockCount: stockCount,
          sku: '$baseSku-STD-${++_idSequence}',
        ),
      );
    }

    final initialTotalStock = resolvedVariants.isNotEmpty
        ? resolvedVariants.fold<int>(0, (sum, v) => sum + v.stockCount)
        : stockCount;

    final resolvedVariantLabel =
        (isSingleItem && (variants == null || variants.isEmpty) &&
                (sizeVariants == null || sizeVariants.isEmpty))
            ? null
            : (variantLabel?.trim().isNotEmpty == true
                ? variantLabel!.trim()
                : 'Size');

    if (mediaUrl != null && mediaUrl.trim().isNotEmpty) {
      await db.upsertProductMedia(
        productId: uniqueId,
        mediaUrl: mediaUrl.trim(),
        mediaType: mediaType,
      );
    }

    final resolvedZones = isCustomizable
        ? (customizationZones ?? const <CustomizationZoneSpec>[])
        : const <CustomizationZoneSpec>[];

    final List<({String id, String optionValue, int stockCount, int minThreshold, String sku})>
        createdVariants = [];

    await db.transaction(() async {
      await db.into(db.productsTable).insertOnConflictUpdate(
            ProductsTableCompanion.insert(
              id: uniqueId,
              storeId: Value(storeId),
              title: title,
              category: Value(
                category.trim().isEmpty ? 'General' : category.trim(),
              ),
              description: description != null
                  ? Value(description)
                  : const Value.absent(),
              variantLabel: resolvedVariantLabel != null
                  ? Value(resolvedVariantLabel)
                  : const Value.absent(),
              price: price,
              stockCount: initialTotalStock,
              isCustomizable: Value(isCustomizable && resolvedZones.isNotEmpty),
            ),
          );

      for (final variant in resolvedVariants) {
        final variantId = variant.id ??
            'var_${uniqueId}_${variant.optionValue.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}_${++_idSequence}';
        final resolvedSku =
            _resolveVariantSku(uniqueId, variant.optionValue, variant.sku);
        createdVariants.add((
          id: variantId,
          optionValue: variant.optionValue,
          stockCount: variant.stockCount,
          minThreshold: variant.minThreshold,
          sku: resolvedSku,
        ));
        await db.upsertProductVariant(
          ProductVariantsCompanion.insert(
            id: variantId,
            productId: uniqueId,
            optionValue: variant.optionValue,
            stockCount: variant.stockCount,
            minThreshold: Value(variant.minThreshold),
            sku: resolvedSku,
          ),
        );
      }

      if (resolvedZones.isNotEmpty) {
        await db.replaceCustomizationZones(
          productId: uniqueId,
          zones: [
            for (var i = 0; i < resolvedZones.length; i++)
              CustomizationZoneSpec(
                id: resolvedZones[i].id.isNotEmpty
                    ? resolvedZones[i].id
                    : 'zone_${uniqueId}_${i}_${++_idSequence}',
                zoneName: resolvedZones[i].zoneName,
                helperText: resolvedZones[i].helperText,
                previewImageUrl: resolvedZones[i].previewImageUrl,
                displayOrder: i,
                allowText: resolvedZones[i].allowText,
                allowImage: resolvedZones[i].allowImage,
                allowColor: resolvedZones[i].allowColor,
                maxTextLength: resolvedZones[i].maxTextLength,
                extraPrice: resolvedZones[i].extraPrice,
                isRequired: resolvedZones[i].isRequired,
              ).toCompanion(productId: uniqueId),
          ],
        );
      }
    });

    if (Amplify.isConfigured) {
      await _pushProductToCloud(
        id: uniqueId,
        storeId: storeId,
        title: title,
        category: category.trim().isEmpty ? 'General' : category.trim(),
        description: description,
        variantLabel: resolvedVariantLabel,
        price: price,
        stockCount: initialTotalStock,
        isCustomizable: isCustomizable && resolvedZones.isNotEmpty,
        variants: createdVariants,
      );
    }
  }

  Future<void> _pushProductToCloud({
    required String id,
    required String storeId,
    required String title,
    required String category,
    String? description,
    String? variantLabel,
    required double price,
    required int stockCount,
    required bool isCustomizable,
    required List<({String id, String optionValue, int stockCount, int minThreshold, String sku})>
        variants,
  }) async {
    try {
      const createProductMutation = '''
        mutation CreateProduct(\$input: CreateProductInput!) {
          createProduct(input: \$input) {
            id
          }
        }
      ''';
      final created = await CloudGraphQLClient.mutate(
        document: createProductMutation,
        variables: {
          'input': {
            'id': id,
            'storeId': storeId,
            'title': title,
            'category': category,
            'description': ?description,
            'variantLabel': ?variantLabel,
            'price': price,
            'stockCount': stockCount,
            'isCustomizable': isCustomizable,
          },
        },
      );

      if (created == null) return;

      const createVariantMutation = '''
        mutation CreateProductVariant(\$input: CreateProductVariantInput!) {
          createProductVariant(input: \$input) {
            id
          }
        }
      ''';
      for (final v in variants) {
        await CloudGraphQLClient.mutate(
          document: createVariantMutation,
          variables: {
            'input': {
              'id': v.id,
              'productId': id,
              'optionValue': v.optionValue,
              'stockCount': v.stockCount,
              'minThreshold': v.minThreshold,
              'sku': v.sku,
            },
          },
        );
      }
    } catch (e) {
      safePrint('Error pushing product to cloud: $e');
    }
  }

  String _resolveVariantSku(
    String productId,
    String optionValue,
    String rawSku,
  ) {
    final trimmed = rawSku.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final sanitizedOpt =
        optionValue.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final optPart = sanitizedOpt.isEmpty ? 'VAR' : sanitizedOpt;
    return '${productId.toUpperCase()}-$optPart-${++_idSequence}';
  }

  Future<void> updateProductWithVariants({
    required String productId,
    String storeId = 'store_default',
    required String title,
    String category = 'General',
    required double price,
    int? stockCount,
    String? description,
    String? variantLabel,
    bool isSingleItem = true,
    bool isCustomizable = false,
    List<CustomizationZoneSpec>? customizationZones,
    String? mediaUrl,
    String mediaType = 'image',
    List<ProductVariantInput>? variants,
  }) async {
    final db = ref.read(appDatabaseProvider);
    final List<ProductVariantInput> resolvedVariants = [];
    if (variants != null && variants.isNotEmpty) {
      resolvedVariants.addAll(variants);
    } else if (isSingleItem) {
      resolvedVariants.add(
        ProductVariantInput(
          optionValue: 'Standard',
          stockCount: stockCount ?? 1,
          sku: '${productId.toUpperCase()}-STD-${++_idSequence}',
        ),
      );
    }

    final totalStock = resolvedVariants.isNotEmpty
        ? resolvedVariants.fold<int>(0, (sum, v) => sum + v.stockCount)
        : (stockCount ?? 0);

    final resolvedVariantLabel =
        (isSingleItem && (variants == null || variants.isEmpty))
            ? null
            : (variantLabel?.trim().isNotEmpty == true
                ? variantLabel!.trim()
                : 'Size');

    if (mediaUrl != null && mediaUrl.trim().isNotEmpty) {
      await db.upsertProductMedia(
        productId: productId,
        mediaUrl: mediaUrl.trim(),
        mediaType: mediaType,
      );
    }

    final resolvedZones = isCustomizable
        ? (customizationZones ?? const <CustomizationZoneSpec>[])
        : const <CustomizationZoneSpec>[];

    await db.transaction(() async {
      await db.upsertProduct(
        ProductsTableCompanion(
          id: Value(productId),
          storeId: Value(storeId),
          title: Value(title),
          category: Value(category.trim().isEmpty ? 'General' : category.trim()),
          description:
              description != null ? Value(description) : const Value.absent(),
          variantLabel: Value(resolvedVariantLabel),
          price: Value(price),
          stockCount: Value(totalStock),
          isCustomizable: Value(isCustomizable && resolvedZones.isNotEmpty),
          isSynced: const Value(false),
        ),
      );

      final companions = [
        for (final v in resolvedVariants)
          ProductVariantsCompanion.insert(
            id: v.id ??
                'var_${productId}_${v.optionValue.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}_${++_idSequence}',
            productId: productId,
            optionValue: v.optionValue,
            stockCount: v.stockCount,
            minThreshold: Value(v.minThreshold),
            sku: _resolveVariantSku(productId, v.optionValue, v.sku),
          ),
      ];

      await db.replaceProductVariants(
        productId: productId,
        variants: companions,
      );

      await db.replaceCustomizationZones(
        productId: productId,
        zones: [
          for (var i = 0; i < resolvedZones.length; i++)
            CustomizationZoneSpec(
              id: resolvedZones[i].id.isNotEmpty
                  ? resolvedZones[i].id
                  : 'zone_${productId}_${i}_${++_idSequence}',
              zoneName: resolvedZones[i].zoneName,
              helperText: resolvedZones[i].helperText,
              previewImageUrl: resolvedZones[i].previewImageUrl,
              displayOrder: i,
              allowText: resolvedZones[i].allowText,
              allowImage: resolvedZones[i].allowImage,
              allowColor: resolvedZones[i].allowColor,
              maxTextLength: resolvedZones[i].maxTextLength,
              extraPrice: resolvedZones[i].extraPrice,
              isRequired: resolvedZones[i].isRequired,
            ).toCompanion(productId: productId),
        ],
      );
    });
  }

  Future<void> saveCustomizationZones({
    required String productId,
    required List<CustomizationZoneSpec> zones,
  }) {
    final repository = ref.read(inventoryRepositoryProvider);
    return repository.saveCustomizationZones(
      productId: productId,
      zones: zones,
    );
  }

  Future<void> deleteCustomizationZone(String zoneId) {
    final repository = ref.read(inventoryRepositoryProvider);
    return repository.deleteCustomizationZone(zoneId);
  }
}

@riverpod
class ProductSearchQuery extends _$ProductSearchQuery {
  @override
  String build() => '';
  void update(String query) => state = query;
}

@riverpod
List<ProductsTableData> filteredProducts(FilteredProductsRef ref) {
  final query = ref.watch(productSearchQueryProvider).toLowerCase().trim();
  final inventory = ref.watch(inventoryNotifierProvider).valueOrNull ?? [];
  if (query.isEmpty) return inventory;
  return inventory
      .where(
        (p) =>
            p.title.toLowerCase().contains(query) ||
            p.category.toLowerCase().contains(query),
      )
      .toList();
}

@riverpod
List<ProductsTableData> lowStockProducts(LowStockProductsRef ref) {
  final inventory = ref.watch(inventoryNotifierProvider).valueOrNull ?? [];
  return inventory.where((p) => p.stockCount < 5).toList();
}

/// Streams all [ProductWithVariants] across the catalog.
final productsWithVariantsProvider =
    StreamProvider<List<ProductWithVariants>>((ref) {
  final repository = ref.watch(inventoryRepositoryProvider);
  return repository.watchProductsWithVariants();
});

/// Filtered [ProductWithVariants] matching the active search query.
final filteredProductsWithVariantsProvider =
    Provider<List<ProductWithVariants>>((ref) {
  final query = ref.watch(productSearchQueryProvider).toLowerCase().trim();
  final items = ref.watch(productsWithVariantsProvider).valueOrNull ?? const [];
  if (query.isEmpty) return items;
  return items
      .where(
        (item) =>
            item.product.title.toLowerCase().contains(query) ||
            item.product.category.toLowerCase().contains(query) ||
            item.variants.any(
              (v) =>
                  v.optionValue.toLowerCase().contains(query) ||
                  v.sku.toLowerCase().contains(query),
            ),
      )
      .toList();
});

/// Streams all product variants across the catalog.
final productVariantsProvider = StreamProvider<List<ProductVariant>>((ref) {
  final repository = ref.watch(inventoryRepositoryProvider);
  return repository.watchProductVariants();
});

/// Streams product variants for a specific [productId].
final productVariantsByProductProvider =
    StreamProvider.family<List<ProductVariant>, String>((ref, productId) {
  final repository = ref.watch(inventoryRepositoryProvider);
  return repository.watchVariantsForProduct(productId);
});

/// Streams customizable zones for a specific [productId].
final customizationZonesForProductProvider =
    StreamProvider.family<List<CustomizationZoneSpec>, String>(
  (ref, productId) {
    final repository = ref.watch(inventoryRepositoryProvider);
    return repository.watchCustomizationZones(productId);
  },
);

/// Streams similar products in the same [category], excluding [excludeProductId].
final similarProductsProvider = StreamProvider.family<List<ProductWithVariants>,
    ({String category, String excludeProductId})>((ref, args) {
  final repository = ref.watch(inventoryRepositoryProvider);
  return repository.watchSimilarProducts(
    args.category,
    args.excludeProductId,
  );
});

/// Returns variants whose [stockCount] is below their [minThreshold].
final lowStockVariantsProvider = Provider<List<ProductVariant>>((ref) {
  final variants = ref.watch(productVariantsProvider).valueOrNull ?? const [];
  return variants.where((v) => v.stockCount < v.minThreshold).toList();
});

/// Maps `productId` -> `(mediaUrl, mediaType)` for attached product photos and videos.
final productMediaMapProvider =
    FutureProvider<Map<String, ({String mediaUrl, String mediaType})>>(
      (ref) async {
        ref.watch(inventoryNotifierProvider);
        final db = ref.watch(appDatabaseProvider);
        return db.getAllProductMedia();
      },
    );
