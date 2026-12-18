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
import 'package:quickstock/features/customer/presentation/screens/product_detail_screen.dart';
import 'package:quickstock/features/customer/presentation/widgets/similar_items_carousel.dart';
import 'package:quickstock/features/delivery/presentation/screens/driver_dashboard_screen.dart';
import 'package:quickstock/features/inventory/domain/customization_zone_spec.dart';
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
      'AdminDashboardScreen: Single Item creates Standard variant and Multi-Variant mode saves Clothing sizes',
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

        // 1. Single Item (default) creates one 'Standard' variant
        final addBtn = find.text('Add Product');
        await tester.ensureVisible(addBtn);
        await tester.tap(addBtn);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Product Title'),
          'USB-C Hub',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Price'),
          '29.99',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Initial Stock'),
          '7',
        );
        final saveBtn1 = find.text('Save Product');
        await tester.ensureVisible(saveBtn1);
        await tester.tap(saveBtn1);
        await tester.pumpAndSettle();

        final productsAfterSingle =
            await testDb.select(testDb.productsTable).get();
        final hub = productsAfterSingle.firstWhere(
          (p) => p.title == 'USB-C Hub',
        );
        expect(hub.storeId, 'store_default');
        expect(hub.category, 'General');
        expect(hub.variantLabel, isNull);

        final hubVariants = await (testDb.select(testDb.productVariants)
              ..where((v) => v.productId.equals(hub.id)))
            .get();
        expect(hubVariants.length, 1);
        expect(hubVariants.first.optionValue, 'Standard');
        expect(hubVariants.first.stockCount, 7);

        // 2. Multi-variant mode via S, M, L, XL preset
        await tester.ensureVisible(addBtn);
        await tester.tap(addBtn);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Product Title'),
          'Linen Shirt',
        );
        final switchFinder = find.widgetWithText(
          SwitchListTile,
          'Single Item (No Variants)',
        );
        await tester.ensureVisible(switchFinder);
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Price'),
          '45.00',
        );
        final presetChip = find.text('S, M, L, XL');
        await tester.ensureVisible(presetChip);
        await tester.tap(presetChip);
        await tester.pumpAndSettle();

        final saveBtn2 = find.text('Save Product');
        await tester.ensureVisible(saveBtn2);
        await tester.tap(saveBtn2);
        await tester.pumpAndSettle();

        final productsAfterMulti =
            await testDb.select(testDb.productsTable).get();
        final shirt = productsAfterMulti.firstWhere(
          (p) => p.title == 'Linen Shirt',
        );
        expect(shirt.variantLabel, 'Size');

        final shirtVariants = await (testDb.select(testDb.productVariants)
              ..where((v) => v.productId.equals(shirt.id)))
            .get();
        expect(shirtVariants.map((v) => v.optionValue).toSet(), {
          'S',
          'M',
          'L',
          'XL',
        });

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

    testWidgets(
      'Storefront -> ProductDetailScreen: variant picker, SimilarItemsCarousel, and atomic variant checkout',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(inventoryNotifierProvider.notifier);
        await notifier.addNewProduct(
          title: 'Trail Jacket',
          category: 'Clothing',
          price: 89.0,
          stockCount: 5,
          variantLabel: 'Size',
          isSingleItem: false,
          variants: [
            const ProductVariantInput(
              optionValue: 'S',
              stockCount: 0,
              sku: 'JKT-S',
            ),
            const ProductVariantInput(
              optionValue: 'M',
              stockCount: 5,
              sku: 'JKT-M',
            ),
          ],
        );
        await notifier.addNewProduct(
          title: 'Fleece Vest',
          category: 'Clothing',
          price: 49.0,
          stockCount: 3,
          isSingleItem: true,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: CustomerStorefrontScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Trail Jacket card -> ProductDetailScreen
        await tester.tap(find.text('Trail Jacket'));
        await tester.pumpAndSettle();

        expect(find.byType(ProductDetailScreen), findsOneWidget);
        expect(find.byType(SimilarItemsCarousel), findsOneWidget);
        expect(find.text('Fleece Vest'), findsOneWidget);

        // 0-stock variant 'S' is disabled; 'M' is auto-selected
        final sChip = tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, 'S (Out)'),
        );
        expect(sChip.onSelected, isNull);

        // Add to Cart
        final addToCartBtn = find.text('Add to Cart');
        await tester.ensureVisible(addToCartBtn);
        await tester.tap(addToCartBtn);
        await tester.pumpAndSettle();

        final cart = container.read(cartNotifierProvider);
        expect(cart.length, 1);
        expect(cart.first.optionValue, 'M');
        expect(cart.first.variantId, isNotNull);

        // Open CartSheet and Checkout
        await tester.tap(find.byType(CartBadgeButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Checkout'));
        await tester.pumpAndSettle();

        final orderItems = await testDb.select(testDb.orderItems).get();
        expect(orderItems.length, 1);
        expect(orderItems.first.variantId, cart.first.variantId);
        expect(orderItems.first.optionValue, 'M');

        final mVariant = await (testDb.select(testDb.productVariants)
              ..where((v) => v.sku.equals('JKT-M')))
            .getSingle();
        expect(mVariant.stockCount, 4);

        await unmountTree(tester);
      },
    );

    testWidgets(
      'AdminDashboardScreen: Customizable Product toggle saves quick-chip and auto-labeled Area zones',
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

        final addBtn = find.text('Add Product');
        await tester.ensureVisible(addBtn);
        await tester.tap(addBtn);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Product Title'),
          'Custom Varsity Cap',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Price'),
          '32.00',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Initial Stock'),
          '15',
        );

        final customToggle = find.widgetWithText(
          SwitchListTile,
          'Customizable Product',
        );
        await tester.ensureVisible(customToggle);
        await tester.tap(customToggle);
        await tester.pumpAndSettle();

        expect(find.text('Customization Zones'), findsOneWidget);

        // Tap quick-suggestion chip "Front" for Zone 1
        final frontChip = find.widgetWithText(ActionChip, 'Front');
        await tester.ensureVisible(frontChip);
        await tester.tap(frontChip);
        await tester.pumpAndSettle();

        // Add Zone 2 and leave its name blank -> auto-labeled "Area 2"
        final addZoneBtn = find.text('Add Zone');
        await tester.ensureVisible(addZoneBtn);
        await tester.tap(addZoneBtn);
        await tester.pumpAndSettle();

        final saveBtn = find.text('Save Product');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        final products = await testDb.select(testDb.productsTable).get();
        final cap = products.firstWhere(
          (p) => p.title == 'Custom Varsity Cap',
        );
        expect(cap.isCustomizable, isTrue);

        final zones = await testDb.getCustomizationZones(cap.id);
        expect(zones.length, 2);
        expect(zones[0].zoneName, 'Front');
        expect(zones[1].zoneName, 'Area 2');

        await unmountTree(tester);
      },
    );

    testWidgets(
      'ProductDetailScreen customizer -> Cart upcharges -> WorkerFloorScreen Print Ticket checklist',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(inventoryNotifierProvider.notifier);
        await notifier.addNewProduct(
          title: 'Custom Team Tee',
          category: 'Clothing',
          price: 25.00,
          stockCount: 8,
          isSingleItem: true,
          isCustomizable: true,
          customizationZones: const [
            CustomizationZoneSpec(
              id: 'z_front',
              zoneName: 'Front Chest',
              helperText: 'Centered 2 inches below collar',
              displayOrder: 0,
              allowText: true,
              maxTextLength: 15,
              extraPrice: 5.00,
              isRequired: true,
            ),
          ],
        );

        final product = (await testDb.select(testDb.productsTable).get())
            .firstWhere((p) => p.title == 'Custom Team Tee');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: ProductDetailScreen(productId: product.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Customize Your Item'), findsOneWidget);
        expect(find.text('Centered 2 inches below collar'), findsOneWidget);

        // Required zone blocks Add to Cart until filled
        final addToCartBtn = find.text('Add to Cart');
        await tester.ensureVisible(addToCartBtn);
        await tester.tap(addToCartBtn);
        await tester.pumpAndSettle();
        expect(container.read(cartNotifierProvider), isEmpty);
        expect(find.textContaining('Please complete required zones'), findsOneWidget);

        // Fill required zone -> price updates to $30.00 ($25 + $5)
        await tester.enterText(
          find.widgetWithText(TextField, 'Custom Text for Front Chest'),
          'TIGERS 99',
        );
        await tester.pumpAndSettle();
        expect(find.text('\$30.00'), findsOneWidget);

        await tester.ensureVisible(addToCartBtn);
        await tester.tap(addToCartBtn);
        await tester.pumpAndSettle();

        final cart = container.read(cartNotifierProvider);
        expect(cart.length, 1);
        expect(cart.first.effectiveUnitPrice, 30.00);
        expect(cart.first.lineTotal, 30.00);

        // Checkout saves customizationsJson to OrderItems
        await tester.tap(find.byType(CartBadgeButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Checkout'));
        await tester.pumpAndSettle();

        final orderItems = await testDb.select(testDb.orderItems).get();
        expect(orderItems.length, 1);
        expect(orderItems.first.unitPrice, 30.00);
        expect(orderItems.first.customizationsJson, isNotNull);

        // Open WorkerFloorScreen Outbound Packing -> Print Ticket
        await unmountTree(tester);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: WorkerFloorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.drag(find.byType(TabBar), const Offset(-300, 0));
        await tester.pumpAndSettle();
        final outboundTab = find.widgetWithText(Tab, 'Outbound Packing');
        await tester.tap(outboundTab);
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Order #'));
        await tester.pumpAndSettle();

        expect(find.text('Zone Print Checklist'), findsOneWidget);
        expect(find.text('Front Chest'), findsOneWidget);
        expect(find.text('Centered 2 inches below collar'), findsOneWidget);
        expect(find.text('Text: "TIGERS 99"'), findsOneWidget);

        await unmountTree(tester);
      },
    );
  });
}
