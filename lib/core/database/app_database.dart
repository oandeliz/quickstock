import 'package:drift/drift.dart';

import 'connection/connection.dart';
import 'tables/products_table.dart';
import 'tables/orders_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [ProductsTable, OrdersTable])
class AppDatabase extends _$AppDatabase {
  final bool _seedDemoData;

  AppDatabase()
      : _seedDemoData = true,
        super(connect());
  AppDatabase.forTesting(super.e) : _seedDemoData = false;

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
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

  Future<void> upsertProduct(ProductsTableCompanion product) {
    return into(productsTable).insertOnConflictUpdate(product);
  }

  Future<void> decrementStock(String productId, int quantity) {
    return transaction(() async {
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
          ..where((t) => t.status.isInValues([OrderStatus.pending, OrderStatus.outForDelivery])))
        .watch();
  }

  Stream<List<OrdersTableData>> watchCompletedOrders() {
    return (select(ordersTable)..where((t) => t.status.equalsValue(OrderStatus.delivered))).watch();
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
