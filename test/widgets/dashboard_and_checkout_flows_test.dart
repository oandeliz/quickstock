import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/features/admin/data/team_invitation_service.dart';
import 'package:quickstock/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:quickstock/features/cart/domain/cart_item.dart';
import 'package:quickstock/features/cart/presentation/providers/cart_notifier.dart';
import 'package:quickstock/features/cart/presentation/widgets/cart_badge_button.dart';
import 'package:quickstock/features/customer/presentation/screens/customer_storefront_screen.dart';
import 'package:quickstock/features/delivery/presentation/screens/driver_dashboard_screen.dart';
import 'package:quickstock/features/inventory/presentation/providers/inventory_notifier.dart';
import 'package:quickstock/features/navigation/presentation/screens/dev_role_shell.dart';
import 'package:quickstock/features/orders/presentation/widgets/delivery_qr_view.dart';
import 'package:quickstock/features/warehouse/presentation/screens/warehouse_floor_screen.dart';

void main() {
  group('End-to-End Dashboard, Warehouse, Checkout & DevRoleShell UI Tests', () {
    late AppDatabase testDb;

    setUp(() {
      testDb = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await testDb.close();
    });

    Future<void> unmountTree(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    }

    testWidgets(
      'AdminDashboardScreen: Add Product modal saves new SKU and Invite Member dialog adds team member',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: AdminDashboardScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Open "Add Product" modal
        final addProductBtn = find.text('Add Product');
        await tester.ensureVisible(addProductBtn);
        await tester.tap(addProductBtn);
        await tester.pumpAndSettle();

        expect(find.text('Add New Product'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextField, 'Product Title'),
          'Cold Brew Concentrate',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Price'),
          '15.50',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Initial Stock'),
          '12',
        );

        final saveProductBtn = find.text('Save Product');
        await tester.ensureVisible(saveProductBtn);
        await tester.tap(saveProductBtn);
        await tester.pumpAndSettle();

        final products = await testDb.select(testDb.productsTable).get();
        expect(
          products.any((p) => p.title == 'Cold Brew Concentrate'),
          isTrue,
        );

        // 2. Open "Invite Member" dialog
        final inviteMemberBtn = find.text('Invite Member');
        await tester.ensureVisible(inviteMemberBtn);
        await tester.tap(inviteMemberBtn);
        await tester.pumpAndSettle();

        expect(find.text('Invite Team Member'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextField, 'Full Name'),
          'Jordan Dispatch',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Work Email'),
          'jordan@quickstock.internal',
        );

        await tester.tap(find.text('Send Invite'));
        await tester.pumpAndSettle();

        final teamMembers = container.read(teamMembersProvider);
        expect(
          teamMembers.any((m) => m.email == 'jordan@quickstock.internal'),
          isTrue,
        );

        await unmountTree(tester);
      },
    );

    testWidgets(
      'WarehouseFloorScreen: Manual Stock Override modal and Restock Approvals "+50" update inventory',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
          ],
        );
        addTearDown(container.dispose);

        // Seed a low-stock item (stockCount: 3)
        await container
            .read(inventoryNotifierProvider.notifier)
            .addNewProduct(
              title: 'Nitro Cold Brew Keg',
              price: 85.0,
              stockCount: 3,
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: WarehouseFloorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nitro Cold Brew Keg'), findsOneWidget);
        expect(find.text('LOW STOCK'), findsOneWidget);

        // 1. Open Manual Stock Override modal
        await tester.tap(find.byTooltip('Manual Override'));
        await tester.pumpAndSettle();

        expect(find.text('Manual Stock Override'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'New Stock Count'),
          '4',
        );
        await tester.tap(find.text('Confirm Override'));
        await tester.pumpAndSettle();

        // 2. Switch to "Restock Approvals" tab and approve +50 units
        await tester.tap(find.text('Restock Approvals'));
        await tester.pumpAndSettle();

        expect(find.text('Current Stock: 4'), findsOneWidget);
        await tester.tap(find.text('Approve +50'));
        await tester.pumpAndSettle();

        final updatedProducts =
            await testDb.select(testDb.productsTable).get();
        final keg = updatedProducts.firstWhere(
          (p) => p.title == 'Nitro Cold Brew Keg',
        );
        expect(keg.stockCount, 54);

        await unmountTree(tester);
      },
    );

    testWidgets(
      'CartSheet Checkout creates pending order in Drift, clears cart, and displays DeliveryQrView token',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
          ],
        );
        addTearDown(container.dispose);

        container.read(cartNotifierProvider.notifier).addItem(
              CartItem(
                productId: 'prod_checkout_1',
                name: 'Artisanal Sourdough Loaf',
                unitPrice: 9.00,
                quantity: 2,
              ),
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                appBar: AppBar(
                  actions: const [CartBadgeButton()],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open CartSheet
        await tester.tap(find.byType(CartBadgeButton));
        await tester.pumpAndSettle();

        expect(find.text('Checkout'), findsOneWidget);

        // Tap Checkout
        await tester.tap(find.text('Checkout'));
        await tester.pumpAndSettle();

        // Verify DeliveryQrView modal is displayed with generated QS- token
        expect(find.byType(DeliveryQrView), findsOneWidget);
        expect(find.textContaining('Order Placed Successfully!'), findsOneWidget);
        expect(find.textContaining('Token: QS-'), findsOneWidget);

        // Cart is cleared and order is saved in Drift
        expect(container.read(cartNotifierProvider), isEmpty);
        final orders = await testDb.select(testDb.ordersTable).get();
        expect(orders.length, 1);
        expect(orders.first.totalAmount, 18.00);
        expect(orders.first.deliveryToken, startsWith('QS-'));

        final doneBtn = find.text('Done');
        await tester.ensureVisible(doneBtn);
        await tester.tap(doneBtn);
        await tester.pumpAndSettle();
        await unmountTree(tester);
      },
    );

    testWidgets(
      'DevRoleShell bottom navigation switches between Customer, Driver, Warehouse, and Admin screens',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: DevRoleShell(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Default tab 0: CustomerStorefrontScreen
        expect(find.byType(CustomerStorefrontScreen), findsOneWidget);

        // Switch to tab 1: DriverDashboardScreen
        await tester.tap(find.text('Driver'));
        await tester.pumpAndSettle();
        expect(find.byType(DriverDashboardScreen), findsOneWidget);

        // Switch to tab 2: WarehouseFloorScreen
        await tester.tap(find.text('Warehouse'));
        await tester.pumpAndSettle();
        expect(find.byType(WarehouseFloorScreen), findsOneWidget);

        // Switch to tab 3: AdminDashboardScreen
        await tester.tap(find.text('Admin'));
        await tester.pumpAndSettle();
        expect(find.byType(AdminDashboardScreen), findsOneWidget);

        await unmountTree(tester);
      },
    );
  });
}
