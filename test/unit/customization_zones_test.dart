import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/features/inventory/domain/customization_zone_spec.dart';
import 'package:quickstock/features/inventory/presentation/providers/inventory_notifier.dart';

void main() {
  group('CustomizationZones & CustomizationZoneSpec Tests', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('CustomizationZoneSpec and SelectedZoneCustomization JSON roundtrip', () {
      const spec = CustomizationZoneSpec(
        id: 'zone_front',
        zoneName: 'Left Chest',
        helperText: 'Max 2 lines of embroidery',
        previewImageUrl: 'https://example.com/chest.png',
        displayOrder: 1,
        allowText: true,
        allowImage: true,
        allowColor: true,
        maxTextLength: 24,
        extraPrice: 4.50,
        isRequired: true,
      );

      final parsedSpec = CustomizationZoneSpec.fromJson(spec.toJson());
      expect(parsedSpec.id, 'zone_front');
      expect(parsedSpec.zoneName, 'Left Chest');
      expect(parsedSpec.helperText, 'Max 2 lines of embroidery');
      expect(parsedSpec.previewImageUrl, 'https://example.com/chest.png');
      expect(parsedSpec.displayOrder, 1);
      expect(parsedSpec.allowText, isTrue);
      expect(parsedSpec.allowImage, isTrue);
      expect(parsedSpec.allowColor, isTrue);
      expect(parsedSpec.maxTextLength, 24);
      expect(parsedSpec.extraPrice, 4.50);
      expect(parsedSpec.isRequired, isTrue);

      final encoded = SelectedZoneCustomization.encodeList([
        const SelectedZoneCustomization(
          zoneId: 'zone_front',
          zoneName: 'Left Chest',
          textValue: 'Oscar',
          colorHex: '#FF5500',
          extraPrice: 4.50,
        ),
        const SelectedZoneCustomization(
          zoneId: 'zone_empty',
          zoneName: 'Back',
        ),
      ]);
      expect(encoded, isNotNull);

      final decoded = SelectedZoneCustomization.decodeList(encoded);
      expect(decoded.length, 1);
      expect(decoded.first.zoneId, 'zone_front');
      expect(decoded.first.textValue, 'Oscar');
      expect(decoded.first.colorHex, '#FF5500');
      expect(decoded.first.extraPrice, 4.50);
    });

    test('Repository saves, streams, and cascades CustomizationZones and order JSON', () async {
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      await db.into(db.productsTable).insert(
            ProductsTableCompanion.insert(
              id: 'prod_custom_1',
              title: 'Custom Hoodie',
              price: 49.99,
              stockCount: 10,
            ),
          );

      final notifier = container.read(inventoryNotifierProvider.notifier);
      await notifier.saveCustomizationZones(
        productId: 'prod_custom_1',
        zones: const [
          CustomizationZoneSpec(
            id: 'z_back',
            zoneName: 'Back Print',
            displayOrder: 2,
            allowText: false,
            allowImage: true,
            extraPrice: 8.0,
          ),
          CustomizationZoneSpec(
            id: 'z_sleeve',
            zoneName: 'Right Sleeve',
            helperText: 'Up to 10 characters',
            displayOrder: 1,
            maxTextLength: 10,
            isRequired: true,
          ),
        ],
      );

      final product = await (db.select(db.productsTable)
            ..where((t) => t.id.equals('prod_custom_1')))
          .getSingle();
      expect(product.isCustomizable, isTrue);

      final zones = await container.read(
        customizationZonesForProductProvider('prod_custom_1').future,
      );
      expect(zones.map((z) => z.zoneName).toList(), [
        'Right Sleeve',
        'Back Print',
      ]);

      final customizationsJson = SelectedZoneCustomization.encodeList([
        const SelectedZoneCustomization(
          zoneId: 'z_sleeve',
          zoneName: 'Right Sleeve',
          textValue: 'TEAM 01',
        ),
      ]);

      await db.placeOrderAtomic(
        orderId: 'ord_custom_1',
        customerId: 'cust_1',
        deliveryToken: 'QS-123456',
        totalAmount: 49.99,
        items: [
          (
            productId: 'prod_custom_1',
            variantId: null,
            optionValue: 'Standard',
            title: 'Custom Hoodie',
            unitPrice: 49.99,
            quantity: 1,
            customizationsJson: customizationsJson,
          ),
        ],
      );

      final orderItem = await (db.select(db.orderItems)
            ..where((t) => t.orderId.equals('ord_custom_1')))
          .getSingle();
      expect(orderItem.customizationsJson, customizationsJson);

      await db.deleteProduct('prod_custom_1');
      final remainingZones = await db.getCustomizationZones('prod_custom_1');
      expect(remainingZones, isEmpty);
    });
  });
}
