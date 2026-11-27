import 'dart:async';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/auth/presentation/auth_gatekeeper.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/features/customer/presentation/screens/customer_storefront_screen.dart';
import 'package:quickstock/features/delivery/presentation/providers/delivery_notifier.dart';
import 'package:quickstock/features/inventory/presentation/providers/inventory_notifier.dart';
import 'package:quickstock/features/orders/presentation/providers/order_notifier.dart';

class _RecoveringAuthStateNotifier extends AuthStateNotifier {
  int _attempts = 0;

  @override
  Future<UserRole> build() async {
    _attempts++;
    if (_attempts == 1) {
      throw Exception('Network timeout while fetching Cognito session');
    }
    return UserRole.customer;
  }
}

class _LoadingAuthStateNotifier extends AuthStateNotifier {
  final Completer<UserRole> completer = Completer<UserRole>();

  @override
  Future<UserRole> build() => completer.future;
}

void main() {
  group('Senior Lead Audit: Edge Cases, Transactions & Resilience Suite', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test(
      'Finding 1: Rapid concurrent addNewProduct calls within the same millisecond never collide on primary key',
      () async {
        final notifier = container.read(inventoryNotifierProvider.notifier);

        // Fire 10 product inserts concurrently in the same event-loop tick
        await Future.wait(
          List.generate(
            10,
            (i) => notifier.addNewProduct(
              title: 'Rapid SKU #$i',
              price: 10.0 + i,
              stockCount: 5 + i,
            ),
          ),
        );

        final allProducts = await db.select(db.productsTable).get();
        expect(allProducts.length, 10);
        final uniqueIds = allProducts.map((p) => p.id).toSet();
        expect(uniqueIds.length, 10);
      },
    );

    test(
      'Finding 2: AppDatabase.decrementStock deducts valid quantities and rolls back on insufficient stock without negative inventory',
      () async {
        await db.upsertProduct(
          ProductsTableCompanion.insert(
            id: 'sku_test_stock',
            title: 'Precision Torque Wrench',
            price: 79.99,
            stockCount: 5,
            isSynced: const Value(true),
          ),
        );

        // 1. Valid deduction: 5 - 3 = 2
        await db.decrementStock('sku_test_stock', 3);
        var product = await (db.select(db.productsTable)
              ..where((t) => t.id.equals('sku_test_stock')))
            .getSingle();
        expect(product.stockCount, 2);

        // 2. Insufficient stock deduction: attempting to deduct 4 when only 2 remain throws and preserves 2
        await expectLater(
          db.decrementStock('sku_test_stock', 4),
          throwsA(isA<Exception>()),
        );

        product = await (db.select(db.productsTable)
              ..where((t) => t.id.equals('sku_test_stock')))
            .getSingle();
        expect(product.stockCount, 2);
      },
    );

    test(
      'ProductVariants: tracks clothing size variants and decrements stock by variantId while syncing parent product total',
      () async {
        await db.upsertProduct(
          ProductsTableCompanion.insert(
            id: 'prod_jacket_01',
            title: 'High-Vis Warehouse Work Jacket',
            price: 64.00,
            stockCount: 15,
            isSynced: const Value(true),
          ),
        );

        final notifier = container.read(inventoryNotifierProvider.notifier);
        final varSmallId = await notifier.addProductVariant(
          productId: 'prod_jacket_01',
          size: 'S',
          stockCount: 5,
          sku: 'JKT-01-S',
          minThreshold: 3,
        );
        final varLargeId = await notifier.addProductVariant(
          productId: 'prod_jacket_01',
          size: 'L',
          stockCount: 10,
          sku: 'JKT-01-L',
          minThreshold: 4,
        );

        // Decrement 2 units from size 'L' by variantId
        await db.decrementStock(
          'prod_jacket_01',
          2,
          variantId: varLargeId,
        );

        final variants = await db.getVariantsForProduct('prod_jacket_01');
        final smallVar = variants.firstWhere((v) => v.id == varSmallId);
        final largeVar = variants.firstWhere((v) => v.id == varLargeId);
        expect(smallVar.stockCount, 5);
        expect(largeVar.stockCount, 8);

        // Parent product aggregate stockCount is automatically updated to 5 + 8 = 13
        final parent = await (db.select(db.productsTable)
              ..where((t) => t.id.equals('prod_jacket_01')))
            .getSingle();
        expect(parent.stockCount, 13);
      },
    );

    test(
      'Finding 3: Offline-first InventoryRepository.updateStock persists updated stock locally with isSynced=false when cloud is unreachable',
      () async {
        await db.upsertProduct(
          ProductsTableCompanion.insert(
            id: 'sku_offline_sync',
            title: 'Thermal Label Roll',
            price: 22.00,
            stockCount: 10,
            isSynced: const Value(true),
          ),
        );

        // Update stock while Amplify cloud is unconfigured/offline
        await container
            .read(inventoryNotifierProvider.notifier)
            .updateStock('sku_offline_sync', 25);

        final updated = await (db.select(db.productsTable)
              ..where((t) => t.id.equals('sku_offline_sync')))
            .getSingle();

        expect(updated.stockCount, 25);
        expect(
          updated.isSynced,
          isFalse,
          reason:
              'Offline stock updates must be marked isSynced=false so they sync when connectivity returns.',
        );
      },
    );

    test(
      'Finding 4: Order lifecycle moves order from orderNotifierProvider (Active) to completedOrdersProvider (Delivered) upon token verification',
      () async {
        final activeSub = container.listen(orderNotifierProvider, (_, _) {});
        final completedSub =
            container.listen(completedOrdersProvider, (_, _) {});
        addTearDown(() {
          activeSub.close();
          completedSub.close();
        });

        final orderId = await container
            .read(orderNotifierProvider.notifier)
            .createOrder(customerId: 'cust_lifecycle', totalAmount: 99.50);

        await Future<void>.delayed(const Duration(milliseconds: 50));

        // Initially in Active Stops and absent from Completed Stops
        final activeBefore =
            container.read(orderNotifierProvider).valueOrNull ?? [];
        final completedBefore =
            container.read(completedOrdersProvider).valueOrNull ?? [];
        expect(activeBefore.any((o) => o.id == orderId), isTrue);
        expect(completedBefore.any((o) => o.id == orderId), isFalse);

        final orderRow = activeBefore.firstWhere((o) => o.id == orderId);

        // Driver verifies delivery token
        final verified = await container
            .read(deliveryNotifierProvider.notifier)
            .verifyAndDeliver(
              orderId: orderId,
              scannedToken: orderRow.deliveryToken,
            );
        expect(verified, isTrue);

        await Future<void>.delayed(const Duration(milliseconds: 50));

        // Now removed from Active Stops and present in Completed Stops
        final activeAfter =
            container.read(orderNotifierProvider).valueOrNull ?? [];
        final completedAfter =
            container.read(completedOrdersProvider).valueOrNull ?? [];
        expect(activeAfter.any((o) => o.id == orderId), isFalse);
        expect(completedAfter.any((o) => o.id == orderId), isTrue);
      },
    );

    testWidgets(
      'Finding 5: AuthGatekeeper handles AsyncLoading and AsyncError states and recovers via "Retry Session"',
      (tester) async {
        // 1. Verify AsyncLoading state UI
        final loadingNotifier = _LoadingAuthStateNotifier();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authStateProvider.overrideWith(() => loadingNotifier),
            ],
            child: const MaterialApp(
              home: AuthGatekeeper(),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.text('Resolving user authentication session...'),
          findsOneWidget,
        );

        // Complete the loading future so no pending timers/futures remain
        loadingNotifier.completer.complete(UserRole.guest);
        await tester.pumpAndSettle();
        expect(find.byType(CustomerStorefrontScreen), findsOneWidget);

        // Unmount first ProviderScope before mounting the error-recovery ProviderScope
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);

        // 2. Verify AsyncError state UI and "Retry Session" recovery
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              authStateProvider.overrideWith(_RecoveringAuthStateNotifier.new),
            ],
            child: const MaterialApp(
              home: AuthGatekeeper(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Authentication Error'), findsOneWidget);
        expect(find.text('Retry Session'), findsOneWidget);

        // Tap "Retry Session" -> second build() succeeds with UserRole.customer -> mounts CustomerStorefrontScreen
        await tester.tap(find.text('Retry Session'));
        await tester.pumpAndSettle();

        expect(find.byType(CustomerStorefrontScreen), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
      },
    );
  });
}
