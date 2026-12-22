import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:drift/drift.dart';
import 'package:quickstock/core/api/cloud_graphql_client.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/features/inventory/domain/customization_zone_spec.dart';
import 'package:quickstock/features/inventory/domain/inventory_repository.dart';

class InventoryRepositoryImpl implements InventoryRepository {
  static int _variantSequence = 0;
  final AppDatabase _db;

  InventoryRepositoryImpl(this._db);

  @override
  Stream<List<ProductsTableData>> watchProducts({String? storeId}) {
    return _db.watchAllProducts(storeId: storeId);
  }

  @override
  Stream<List<ProductWithVariants>> watchProductsWithVariants({
    String? storeId,
  }) {
    return _db.watchProductsWithVariants(storeId: storeId);
  }

  @override
  Stream<List<ProductWithVariants>> watchSimilarProducts(
    String category,
    String excludeProductId, {
    String? storeId,
    int limit = 10,
  }) {
    return _db.watchSimilarProducts(
      category: category,
      excludeProductId: excludeProductId,
      storeId: storeId,
      limit: limit,
    );
  }

  @override
  Stream<List<ProductVariant>> watchProductVariants() {
    return _db.watchAllProductVariants();
  }

  @override
  Stream<List<ProductVariant>> watchVariantsForProduct(String productId) {
    return _db.watchVariantsForProduct(productId);
  }

  @override
  Future<void> syncProductsFromCloud() async {
    if (!Amplify.isConfigured) return;
    try {
      const graphQLDocument = '''
        query ListProducts {
          listProducts {
            items {
              id
              storeId
              title
              category
              description
              variantLabel
              price
              stockCount
              isCustomizable
              variants {
                items {
                  id
                  productId
                  optionValue
                  stockCount
                  minThreshold
                  sku
                }
              }
              customizationZones {
                items {
                  id
                  productId
                  zoneName
                  helperText
                  previewImageUrl
                  displayOrder
                  allowText
                  allowImage
                  allowColor
                  maxTextLength
                  extraPrice
                  isRequired
                }
              }
            }
          }
        }
      ''';

      final data = await CloudGraphQLClient.query(document: graphQLDocument);

      if (data != null) {
        final items = data['listProducts']?['items'] as List<dynamic>?;

        if (items != null) {
          for (final rawItem in items) {
            final item = rawItem as Map<String, dynamic>;
            final productId = item['id'] as String;
            final product = ProductsTableCompanion(
              id: Value(productId),
              storeId: Value((item['storeId'] as String?) ?? 'store_default'),
              title: Value(item['title'] as String),
              category: Value((item['category'] as String?) ?? 'General'),
              description: Value(item['description'] as String?),
              variantLabel: Value(item['variantLabel'] as String?),
              price: Value((item['price'] as num).toDouble()),
              stockCount: Value(item['stockCount'] as int),
              isCustomizable:
                  Value((item['isCustomizable'] as bool?) ?? false),
              isSynced: const Value(true),
            );
            await _db.upsertProduct(product);

            final variantItems =
                item['variants']?['items'] as List<dynamic>? ?? const [];
            for (final rawVar in variantItems) {
              final v = rawVar as Map<String, dynamic>;
              await _db.upsertProductVariant(
                ProductVariantsCompanion.insert(
                  id: v['id'] as String,
                  productId: productId,
                  optionValue: v['optionValue'] as String,
                  stockCount: v['stockCount'] as int,
                  minThreshold: Value((v['minThreshold'] as int?) ?? 5),
                  sku: v['sku'] as String,
                ),
              );
            }

            final zoneItems =
                item['customizationZones']?['items'] as List<dynamic>? ??
                    const [];
            if (zoneItems.isNotEmpty) {
              await _db.replaceCustomizationZones(
                productId: productId,
                zones: [
                  for (final rawZone in zoneItems)
                    CustomizationZoneSpec(
                      id: (rawZone as Map<String, dynamic>)['id'] as String,
                      zoneName: rawZone['zoneName'] as String,
                      helperText: rawZone['helperText'] as String?,
                      previewImageUrl: rawZone['previewImageUrl'] as String?,
                      displayOrder: (rawZone['displayOrder'] as int?) ?? 0,
                      allowText: (rawZone['allowText'] as bool?) ?? true,
                      allowImage: (rawZone['allowImage'] as bool?) ?? false,
                      allowColor: (rawZone['allowColor'] as bool?) ?? false,
                      maxTextLength: rawZone['maxTextLength'] as int?,
                      extraPrice:
                          ((rawZone['extraPrice'] as num?) ?? 0.0).toDouble(),
                      isRequired: (rawZone['isRequired'] as bool?) ?? false,
                    ).toCompanion(productId: productId),
                ],
              );
            }
          }
        }
      }
    } catch (e) {
      safePrint('Error syncing products: $e');
    }
  }

  @override
  Future<void> updateVariantStock(String variantId, int newCount) async {
    await _db.updateVariantStock(variantId, newCount);
    if (!Amplify.isConfigured) return;
    try {
      const mutation = '''
        mutation UpdateProductVariant(\$id: ID!, \$stockCount: Int!) {
          updateProductVariant(input: {id: \$id, stockCount: \$stockCount}) {
            id
          }
        }
      ''';
      await CloudGraphQLClient.mutate(
        document: mutation,
        variables: {'id': variantId, 'stockCount': newCount},
      );
    } catch (e) {
      safePrint('Error syncing variant stock: $e');
    }
  }

  @override
  Future<void> decrementVariantStock(String variantId, int quantity) async {
    await _db.decrementVariantStock(variantId, quantity);
  }

  @override
  Future<void> deleteProduct(String productId) async {
    await _db.deleteProduct(productId);
    if (!Amplify.isConfigured) return;
    try {
      const mutation = '''
        mutation DeleteProduct(\$id: ID!) {
          deleteProduct(input: {id: \$id}) {
            id
          }
        }
      ''';
      await CloudGraphQLClient.mutate(
        document: mutation,
        variables: {'id': productId},
      );
    } catch (e) {
      safePrint('Error deleting product on cloud: $e');
    }
  }

  @override
  Future<String> addProductVariant({
    required String productId,
    required String optionValue,
    required int stockCount,
    required String sku,
    int minThreshold = 5,
  }) async {
    final variantId =
        'var_${DateTime.now().microsecondsSinceEpoch}_${++_variantSequence}';
    await _db.upsertProductVariant(
      ProductVariantsCompanion.insert(
        id: variantId,
        productId: productId,
        optionValue: optionValue,
        stockCount: stockCount,
        minThreshold: Value(minThreshold),
        sku: sku,
      ),
    );
    await _db.updateVariantStock(variantId, stockCount);
    return variantId;
  }

  @override
  Future<void> updateStock(
    String productId,
    int newCount, {
    String? variantId,
  }) async {
    if (variantId != null && variantId.isNotEmpty) {
      await _db.updateVariantStock(variantId, newCount);
    }

    try {
      final productData = await (_db.select(_db.productsTable)
            ..where((t) => t.id.equals(productId)))
          .getSingleOrNull();

      if (productData == null) return;

      final targetCount =
          variantId != null ? productData.stockCount : newCount;

      // Update Drift first with isSynced = false
      await _db.upsertProduct(
        productData
            .copyWith(
              stockCount: targetCount,
              isSynced: false,
            )
            .toCompanion(false),
      );

      // Attempt an Amplify API mutation
      const mutationDocument = '''
        mutation UpdateProduct(\$id: ID!, \$stockCount: Int!) {
          updateProduct(input: {id: \$id, stockCount: \$stockCount}) {
            id
          }
        }
      ''';

      final res = await CloudGraphQLClient.mutate(
        document: mutationDocument,
        variables: {
          'id': productId,
          'stockCount': targetCount,
        },
      );

      if (res != null) {
        // If successful, toggle isSynced = true
        await _db.upsertProduct(
          productData
              .copyWith(
                stockCount: targetCount,
                isSynced: true,
              )
              .toCompanion(false),
        );
      }
    } catch (e) {
      safePrint('Error updating stock on cloud: \$e');
    }
  }

  @override
  Stream<List<CustomizationZoneSpec>> watchCustomizationZones(
    String productId,
  ) {
    return _db
        .watchCustomizationZones(productId)
        .map((rows) => rows.map(CustomizationZoneSpec.fromDrift).toList());
  }

  @override
  Future<List<CustomizationZoneSpec>> getCustomizationZones(
    String productId,
  ) async {
    final rows = await _db.getCustomizationZones(productId);
    return rows.map(CustomizationZoneSpec.fromDrift).toList();
  }

  @override
  Future<void> saveCustomizationZones({
    required String productId,
    required List<CustomizationZoneSpec> zones,
  }) {
    return _db.replaceCustomizationZones(
      productId: productId,
      zones: [
        for (final zone in zones) zone.toCompanion(productId: productId),
      ],
    );
  }

  @override
  Future<void> deleteCustomizationZone(String zoneId) {
    return _db.deleteCustomizationZone(zoneId);
  }
}
