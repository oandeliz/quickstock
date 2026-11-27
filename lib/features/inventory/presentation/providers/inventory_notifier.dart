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
    String? description,
    Map<String, int>? sizeVariants,
  }) async {
    final db = ref.read(appDatabaseProvider);
    final uniqueId =
        'prod_${DateTime.now().microsecondsSinceEpoch}_${++_idSequence}';
    final initialTotalStock = sizeVariants != null && sizeVariants.isNotEmpty
        ? sizeVariants.values.fold<int>(0, (sum, count) => sum + count)
        : stockCount;

    await db.into(db.productsTable).insert(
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
      final repository = ref.read(inventoryRepositoryProvider);
      for (final entry in sizeVariants.entries) {
        await repository.addProductVariant(
          productId: uniqueId,
          size: entry.key,
          stockCount: entry.value,
          sku: '${uniqueId.toUpperCase()}-${entry.key.toUpperCase()}',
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
