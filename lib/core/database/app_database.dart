import 'package:drift/drift.dart';

import 'connection/connection.dart';
import 'tables/orders_table.dart';
import 'tables/product_variants.dart';
import 'tables/products_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [ProductsTable, OrdersTable, ProductVariants])
class AppDatabase extends _$AppDatabase {
  final bool _seedDemoData;

  AppDatabase()
      : _seedDemoData = true,
        super(connect());
  AppDatabase.forTesting(super.e) : _seedDemoData = false;

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.createTable(productVariants);
          }
        },
        beforeOpen: (details) async {
          if (_seedDemoData) {
            final existingProducts = await select(productsTable).get();
            if (existingProducts.isEmpty) {
              await _seedInitialCatalogAndOrders();
            }
          }
        },
      );

  Future<void> _seedInitialCatalogAndOrders() async {
    await batch((b) {
      b.insertAllOnConflictUpdate(productsTable, [
        ProductsTableCompanion.insert(
          id: 'sku_wireless_scanner_01',
          title: 'Industrial Barcode Scanner Pro',
          description: const Value(
            'Rugged 2D QR & barcode scanner with Bluetooth 5.2.',
          ),
          price: 149.99,
          stockCount: 24,
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'sku_thermal_printer_02',
          title: 'Thermal Shipping Label Printer',
          description: const Value(
            'High-speed 4x6 direct thermal label printer.',
          ),
          price: 189.50,
          stockCount: 12,
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'sku_smart_scale_03',
          title: 'Digital Warehouse Freight Scale',
          description: const Value(
            'Heavy-duty platform scale up to 300 lbs capacity.',
          ),
          price: 94.00,
          stockCount: 3,
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'sku_packing_tape_04',
          title: 'Heavy-Duty Packing Tape (36-Pack)',
          description: const Value(
            'Reinforced acrylic adhesive rolls for outbound cartons.',
          ),
          price: 54.99,
          stockCount: 42,
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'sku_pallet_wrap_05',
          title: 'Stretch Pallet Wrap Film (4-Roll)',
          description: const Value(
            '80-gauge industrial cast stretch film, 18" x 1500 ft.',
          ),
          price: 68.00,
          stockCount: 2,
          isSynced: const Value(true),
        ),
      ]);
    });

    final existingVariants = await select(productVariants).get();
    if (existingVariants.isEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(productVariants, [
          ProductVariantsCompanion.insert(
            id: 'var_scanner_s',
            productId: 'sku_wireless_scanner_01',
            size: 'S',
            stockCount: 6,
            minThreshold: const Value(3),
            sku: 'SCAN-01-S',
          ),
          ProductVariantsCompanion.insert(
            id: 'var_scanner_m',
            productId: 'sku_wireless_scanner_01',
            size: 'M',
            stockCount: 10,
            minThreshold: const Value(5),
            sku: 'SCAN-01-M',
          ),
          ProductVariantsCompanion.insert(
            id: 'var_scanner_l',
            productId: 'sku_wireless_scanner_01',
            size: 'L',
            stockCount: 8,
            minThreshold: const Value(5),
            sku: 'SCAN-01-L',
          ),
          ProductVariantsCompanion.insert(
            id: 'var_printer_m',
            productId: 'sku_thermal_printer_02',
            size: 'M',
            stockCount: 7,
            minThreshold: const Value(4),
            sku: 'PRNT-02-M',
          ),
          ProductVariantsCompanion.insert(
            id: 'var_printer_l',
            productId: 'sku_thermal_printer_02',
            size: 'L',
            stockCount: 5,
            minThreshold: const Value(4),
            sku: 'PRNT-02-L',
          ),
          ProductVariantsCompanion.insert(
            id: 'var_scale_xl',
            productId: 'sku_smart_scale_03',
            size: 'XL',
            stockCount: 3,
            minThreshold: const Value(5),
            sku: 'SCAL-03-XL',
          ),
        ]);
      });
    }

    final existingOrders = await select(ordersTable).get();
    if (existingOrders.isEmpty) {
      await batch((b) {
        b.insertAllOnConflictUpdate(ordersTable, [
          OrdersTableCompanion.insert(
            id: 'ord_1001',
            customerId: 'Apex Logistics Hub',
            status: OrderStatus.pending,
            deliveryToken: 'QS-482910',
            totalAmount: 339.49,
            isSynced: const Value(true),
          ),
          OrdersTableCompanion.insert(
            id: 'ord_1002',
            customerId: 'Metro Fulfillment Center',
            status: OrderStatus.outForDelivery,
            deliveryToken: 'QS-739204',
            totalAmount: 149.99,
            isSynced: const Value(true),
          ),
          OrdersTableCompanion.insert(
            id: 'ord_1000',
            customerId: 'Harbor Freight Depot',
            status: OrderStatus.delivered,
            deliveryToken: 'QS-119384',
            totalAmount: 244.50,
            isSynced: const Value(true),
          ),
        ]);
      });
    }
  }

  Stream<List<ProductsTableData>> watchAllProducts() {
    return select(productsTable).watch();
  }

  Stream<List<ProductVariant>> watchAllProductVariants() {
    return select(productVariants).watch();
  }

  Stream<List<ProductVariant>> watchVariantsForProduct(String productId) {
    return (select(productVariants)
          ..where((t) => t.productId.equals(productId)))
        .watch();
  }

  Future<List<ProductVariant>> getVariantsForProduct(String productId) {
    return (select(productVariants)
          ..where((t) => t.productId.equals(productId)))
        .get();
  }

  Future<void> upsertProduct(ProductsTableCompanion product) {
    return into(productsTable).insertOnConflictUpdate(product);
  }

  Future<void> upsertProductVariant(ProductVariantsCompanion variant) {
    return into(productVariants).insertOnConflictUpdate(variant);
  }

  Future<void> _syncParentProductStockFromVariants(String productId) async {
    final variants = await (select(productVariants)
          ..where((t) => t.productId.equals(productId)))
        .get();
    if (variants.isEmpty) return;

    final parentProduct = await (select(productsTable)
          ..where((t) => t.id.equals(productId)))
        .getSingleOrNull();
    if (parentProduct == null) return;

    final totalStock =
        variants.fold<int>(0, (sum, variant) => sum + variant.stockCount);
    await update(productsTable).replace(
      parentProduct.copyWith(stockCount: totalStock),
    );
  }

  Future<void> updateVariantStock(String variantId, int newCount) {
    return transaction(() async {
      final variant = await (select(productVariants)
            ..where((t) => t.id.equals(variantId)))
          .getSingle();
      await update(productVariants).replace(
        variant.copyWith(stockCount: newCount),
      );
      await _syncParentProductStockFromVariants(variant.productId);
    });
  }

  Future<void> decrementVariantStock(String variantId, int quantity) {
    return transaction(() async {
      final variant = await (select(productVariants)
            ..where((t) => t.id.equals(variantId)))
          .getSingle();
      if (variant.stockCount >= quantity) {
        await update(productVariants).replace(
          variant.copyWith(stockCount: variant.stockCount - quantity),
        );
        await _syncParentProductStockFromVariants(variant.productId);
      } else {
        throw Exception('Insufficient variant stock');
      }
    });
  }

  Future<void> decrementStock(
    String productId,
    int quantity, {
    String? variantId,
  }) {
    return transaction(() async {
      if (variantId != null && variantId.isNotEmpty) {
        final variant = await (select(productVariants)
              ..where((t) => t.id.equals(variantId)))
            .getSingleOrNull();
        if (variant != null) {
          if (variant.stockCount >= quantity) {
            await update(productVariants).replace(
              variant.copyWith(stockCount: variant.stockCount - quantity),
            );
            await _syncParentProductStockFromVariants(variant.productId);
            return;
          } else {
            throw Exception('Insufficient variant stock');
          }
        }
      }

      // Check if productId itself is a variantId
      final directVariant = await (select(productVariants)
            ..where((t) => t.id.equals(productId)))
          .getSingleOrNull();
      if (directVariant != null) {
        if (directVariant.stockCount >= quantity) {
          await update(productVariants).replace(
            directVariant.copyWith(
              stockCount: directVariant.stockCount - quantity,
            ),
          );
          await _syncParentProductStockFromVariants(directVariant.productId);
          return;
        } else {
          throw Exception('Insufficient variant stock');
        }
      }

      final product = await (select(productsTable)
            ..where((t) => t.id.equals(productId)))
          .getSingle();
      if (product.stockCount >= quantity) {
        await update(productsTable).replace(
          product.copyWith(stockCount: product.stockCount - quantity),
        );
      } else {
        throw Exception('Insufficient stock');
      }
    });
  }

  Stream<List<OrdersTableData>> watchPendingOrders() {
    return (select(ordersTable)
          ..where((t) => t.status.isInValues([
                OrderStatus.pending,
                OrderStatus.outForDelivery,
              ])))
        .watch();
  }

  Stream<List<OrdersTableData>> watchCompletedOrders() {
    return (select(ordersTable)
          ..where((t) => t.status.equalsValue(OrderStatus.delivered)))
        .watch();
  }

  Future<void> confirmDelivery(String orderId, String token) {
    return transaction(() async {
      final order = await (select(ordersTable)
            ..where((t) => t.id.equals(orderId)))
          .getSingle();
      if (order.deliveryToken == token) {
        await update(ordersTable).replace(
          order.copyWith(status: OrderStatus.delivered),
        );
      } else {
        throw Exception('Invalid delivery token');
      }
    });
  }
}
