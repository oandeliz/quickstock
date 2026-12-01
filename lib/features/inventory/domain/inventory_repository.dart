import 'package:quickstock/core/database/app_database.dart';

abstract class InventoryRepository {
  Stream<List<ProductsTableData>> watchProducts({String? storeId});
  Stream<List<ProductWithVariants>> watchProductsWithVariants({String? storeId});
  Stream<List<ProductWithVariants>> watchSimilarProducts(
    String category,
    String excludeProductId, {
    String? storeId,
    int limit = 10,
  });
  Stream<List<ProductVariant>> watchProductVariants();
  Stream<List<ProductVariant>> watchVariantsForProduct(String productId);
  Future<void> syncProductsFromCloud();
  Future<void> updateStock(String productId, int newCount, {String? variantId});
  Future<void> updateVariantStock(String variantId, int newCount);
  Future<void> decrementVariantStock(String variantId, int quantity);
  Future<void> deleteProduct(String productId);
  Future<String> addProductVariant({
    required String productId,
    required String optionValue,
    required int stockCount,
    required String sku,
    int minThreshold = 5,
  });
}
