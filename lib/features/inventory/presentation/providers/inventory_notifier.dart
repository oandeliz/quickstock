import 'package:drift/drift.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/features/inventory/data/inventory_repository_impl.dart';
import 'package:quickstock/features/inventory/domain/inventory_repository.dart';

part 'inventory_notifier.g.dart';

@riverpod
InventoryRepository inventoryRepository(InventoryRepositoryRef ref) {
  final db = ref.watch(appDatabaseProvider);
  return InventoryRepositoryImpl(db);
}

@riverpod
class InventoryNotifier extends _$InventoryNotifier {
  static int _idSequence = 0;

  @override
  Stream<List<ProductsTableData>> build() {
    final db = ref.watch(appDatabaseProvider);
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
    required String size,
    required int stockCount,
    String? sku,
    int minThreshold = 5,
  }) async {
    final repository = ref.read(inventoryRepositoryProvider);
    final resolvedSku =
        sku ?? '${productId.toUpperCase()}-${size.toUpperCase()}';
    return repository.addProductVariant(
      productId: productId,
      size: size,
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
    required String title,
    required double price,
    required int stockCount,
    String? sku,
    String? description,
    String? mediaUrl,
    String mediaType = 'image',
    Map<String, int>? sizeVariants,
  }) async {
    final db = ref.read(appDatabaseProvider);
    try {
      await db.customStatement(
        'CREATE TABLE IF NOT EXISTS product_variants ('
        'id TEXT NOT NULL PRIMARY KEY, '
        'product_id TEXT NOT NULL REFERENCES products_table (id) ON DELETE CASCADE, '
        'size TEXT NOT NULL, '
        'stock_count INTEGER NOT NULL, '
        'min_threshold INTEGER NOT NULL DEFAULT 5, '
        'sku TEXT NOT NULL'
        ')',
      );
    } catch (_) {}

    final trimmedSku = sku?.trim() ?? '';
    final uniqueId = trimmedSku.isNotEmpty
        ? '${trimmedSku.toLowerCase()}_${++_idSequence}'
        : 'prod_${DateTime.now().microsecondsSinceEpoch}_${++_idSequence}';
    final initialTotalStock = sizeVariants != null && sizeVariants.isNotEmpty
        ? sizeVariants.values.fold<int>(0, (sum, count) => sum + count)
        : stockCount;

    if (mediaUrl != null && mediaUrl.trim().isNotEmpty) {
      await db.upsertProductMedia(
        productId: uniqueId,
        mediaUrl: mediaUrl.trim(),
        mediaType: mediaType,
      );
    }

    await db.into(db.productsTable).insertOnConflictUpdate(
          ProductsTableCompanion.insert(
            id: uniqueId,
            title: title,
            price: price,
            stockCount: initialTotalStock,
            description:
                description != null ? Value(description) : const Value.absent(),
          ),
        );

    if (sizeVariants != null && sizeVariants.isNotEmpty) {
      final baseSku =
          trimmedSku.isNotEmpty ? trimmedSku.toUpperCase() : uniqueId.toUpperCase();
      for (final entry in sizeVariants.entries) {
        final variantId =
            'var_${uniqueId}_${entry.key.toLowerCase()}_${++_idSequence}';
        await db.upsertProductVariant(
          ProductVariantsCompanion.insert(
            id: variantId,
            productId: uniqueId,
            size: entry.key,
            stockCount: entry.value,
            minThreshold: const Value(5),
            sku: '$baseSku-${entry.key.toUpperCase()}',
          ),
        );
      }
    }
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
  return inventory.where((p) => p.title.toLowerCase().contains(query)).toList();
}

@riverpod
List<ProductsTableData> lowStockProducts(LowStockProductsRef ref) {
  final inventory = ref.watch(inventoryNotifierProvider).valueOrNull ?? [];
  return inventory.where((p) => p.stockCount < 5).toList();
}

/// Streams all clothing size variants across the catalog.
final productVariantsProvider = StreamProvider<List<ProductVariant>>((ref) {
  final repository = ref.watch(inventoryRepositoryProvider);
  return repository.watchProductVariants();
});

/// Streams clothing size variants for a specific [productId].
final productVariantsByProductProvider =
    StreamProvider.family<List<ProductVariant>, String>((ref, productId) {
  final repository = ref.watch(inventoryRepositoryProvider);
  return repository.watchVariantsForProduct(productId);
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

