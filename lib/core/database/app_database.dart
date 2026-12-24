import 'package:drift/drift.dart';

import 'connection/connection.dart';
import 'tables/customization_zones.dart';
import 'tables/order_items_table.dart';
import 'tables/orders_table.dart';
import 'tables/product_variants.dart';
import 'tables/products_table.dart';

part 'app_database.g.dart';

class ProductWithVariants {
  const ProductWithVariants({
    required this.product,
    required this.variants,
  });

  final ProductsTableData product;
  final List<ProductVariant> variants;

  int get totalStock => variants.isNotEmpty
      ? variants.fold<int>(0, (sum, v) => sum + v.stockCount)
      : product.stockCount;

  bool get isSingleItem =>
      product.variantLabel == null || product.variantLabel!.trim().isEmpty;

  String get effectiveVariantLabel =>
      (product.variantLabel != null && product.variantLabel!.trim().isNotEmpty)
          ? product.variantLabel!.trim()
          : 'Option';

  bool get hasLowStockVariant => variants.isNotEmpty
      ? variants.any((v) => v.stockCount < v.minThreshold)
      : product.stockCount < 5;
}

extension ProductVariantCompat on ProductVariant {
  String get size => optionValue;
}

@DriftDatabase(
  tables: [
    ProductsTable,
    OrdersTable,
    ProductVariants,
    OrderItems,
    CustomizationZones,
  ],
)
class AppDatabase extends _$AppDatabase {
  final bool _seedDemoData;
  final bool _populateOnCreate;

  AppDatabase({bool seedDemoData = false})
      : _seedDemoData = seedDemoData,
        _populateOnCreate = true,
        super(connect());
  AppDatabase.forTesting(super.e)
      : _seedDemoData = false,
        _populateOnCreate = false;

  static const List<String> _legacyDummyProductIds = [
    'sku_wireless_scanner_01',
    'sku_thermal_printer_02',
    'sku_smart_scale_03',
    'sku_packing_tape_04',
    'sku_pallet_wrap_05',
  ];

  static const List<String> _legacyDummyVariantIds = [
    'var_scanner_s',
    'var_scanner_m',
    'var_scanner_l',
    'var_printer_m',
    'var_printer_l',
    'var_scale_xl',
  ];

  static const List<String> _legacyDummyOrderIds = [
    'ord_1000',
    'ord_1001',
    'ord_1002',
  ];

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          if (_populateOnCreate) {
            await _populateInitialStoreData();
          }
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.createTable(productVariants);
          }
          if (from < 3) {
            await _migrateToV3(m);
          }
          if (from < 4) {
            await m.createTable(orderItems);
          }
          if (from < 5) {
            await _migrateToV5(m);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await _ensureV3TablesAndColumns();
          if (_seedDemoData) {
            final existingProducts = await select(productsTable).get();
            if (existingProducts.isEmpty) {
              await _seedInitialCatalogAndOrders();
            }
          } else {
            await _purgeLegacyDummyData();
          }
        },
      );

  Future<void> _migrateToV3(Migrator m) async {
    for (final column in [
      productsTable.storeId,
      productsTable.category,
      productsTable.variantLabel,
    ]) {
      try {
        await m.addColumn(productsTable, column);
      } catch (_) {
        // Column may already exist from a prior partial migration
      }
    }

    try {
      final info = await customSelect('PRAGMA table_info(product_variants)').get();
      final hasOptionValue =
          info.any((row) => row.read<String>('name') == 'option_value');
      if (!hasOptionValue) {
        await customStatement(
          'CREATE TABLE IF NOT EXISTS product_variants_v3 ('
          'id TEXT NOT NULL PRIMARY KEY, '
          'product_id TEXT NOT NULL REFERENCES products_table (id) ON DELETE CASCADE, '
          'option_value TEXT NOT NULL, '
          'stock_count INTEGER NOT NULL, '
          'min_threshold INTEGER NOT NULL DEFAULT 5, '
          'sku TEXT NOT NULL UNIQUE'
          ')',
        );
        final hasSize = info.any((row) => row.read<String>('name') == 'size');
        if (hasSize) {
          await customStatement(
            'INSERT OR IGNORE INTO product_variants_v3 '
            '(id, product_id, option_value, stock_count, min_threshold, sku) '
            'SELECT id, product_id, size, stock_count, min_threshold, sku FROM product_variants',
          );
        }
        await customStatement('DROP TABLE IF EXISTS product_variants');
        await customStatement(
          'ALTER TABLE product_variants_v3 RENAME TO product_variants',
        );
      }
    } catch (_) {
      await m.createTable(productVariants);
    }
  }

  Future<void> _migrateToV5(Migrator m) async {
    try {
      await m.addColumn(productsTable, productsTable.isCustomizable);
    } catch (_) {
      // Column may already exist from a prior partial migration
    }
    try {
      await m.addColumn(orderItems, orderItems.customizationsJson);
    } catch (_) {
      // Column may already exist from a prior partial migration
    }
    try {
      await m.createTable(customizationZones);
    } catch (_) {
      // Table may already exist
    }
  }

  Future<void> _ensureV3TablesAndColumns() async {
    for (final ddl in [
      "ALTER TABLE products_table ADD COLUMN store_id TEXT NOT NULL DEFAULT 'store_default'",
      "ALTER TABLE products_table ADD COLUMN category TEXT NOT NULL DEFAULT 'General'",
      'ALTER TABLE products_table ADD COLUMN variant_label TEXT',
    ]) {
      try {
        await customStatement(ddl);
      } catch (_) {
        // Column already exists
      }
    }

    try {
      await customStatement(
        'CREATE TABLE IF NOT EXISTS product_variants ('
        'id TEXT NOT NULL PRIMARY KEY, '
        'product_id TEXT NOT NULL REFERENCES products_table (id) ON DELETE CASCADE, '
        'option_value TEXT NOT NULL, '
        'stock_count INTEGER NOT NULL, '
        'min_threshold INTEGER NOT NULL DEFAULT 5, '
        'sku TEXT NOT NULL UNIQUE'
        ')',
      );
      final info = await customSelect('PRAGMA table_info(product_variants)').get();
      final hasOptionValue =
          info.any((row) => row.read<String>('name') == 'option_value');
      if (!hasOptionValue) {
        await customStatement(
          'ALTER TABLE product_variants RENAME COLUMN size TO option_value',
        );
      }
      await customStatement(
        'CREATE TABLE IF NOT EXISTS product_media ('
        'product_id TEXT NOT NULL PRIMARY KEY, '
        'media_url TEXT NOT NULL, '
        'media_type TEXT NOT NULL DEFAULT \'image\''
        ')',
      );
      await customStatement(
        'CREATE TABLE IF NOT EXISTS order_items ('
        'id TEXT NOT NULL PRIMARY KEY, '
        'order_id TEXT NOT NULL REFERENCES orders_table (id) ON DELETE CASCADE, '
        'product_id TEXT NOT NULL, '
        'variant_id TEXT, '
        'option_value TEXT, '
        'product_title TEXT NOT NULL, '
        'unit_price REAL NOT NULL, '
        'quantity INTEGER NOT NULL, '
        'customizations_json TEXT'
        ')',
      );
      for (final ddl in [
        'ALTER TABLE products_table ADD COLUMN is_customizable INTEGER NOT NULL DEFAULT 0',
        'ALTER TABLE order_items ADD COLUMN customizations_json TEXT',
      ]) {
        try {
          await customStatement(ddl);
        } catch (_) {
          // Column already exists
        }
      }
      await customStatement(
        'CREATE TABLE IF NOT EXISTS customization_zones ('
        'id TEXT NOT NULL PRIMARY KEY, '
        'product_id TEXT NOT NULL REFERENCES products_table (id) ON DELETE CASCADE, '
        'zone_name TEXT NOT NULL, '
        'helper_text TEXT, '
        'preview_image_url TEXT, '
        'display_order INTEGER NOT NULL DEFAULT 0, '
        'allow_text INTEGER NOT NULL DEFAULT 1, '
        'allow_image INTEGER NOT NULL DEFAULT 0, '
        'allow_color INTEGER NOT NULL DEFAULT 0, '
        'max_text_length INTEGER, '
        'extra_price REAL NOT NULL DEFAULT 0.0, '
        'is_required INTEGER NOT NULL DEFAULT 0'
        ')',
      );
    } catch (_) {
      // Tables/columns already up to date
    }
  }

  Future<void> _purgeLegacyDummyData() async {
    try {
      await (delete(productVariants)
            ..where((t) => t.id.isIn(_legacyDummyVariantIds)))
          .go();
    } catch (_) {}
    try {
      await (delete(productsTable)
            ..where((t) => t.id.isIn(_legacyDummyProductIds)))
          .go();
    } catch (_) {}
    try {
      await (delete(ordersTable)
            ..where((t) => t.id.isIn(_legacyDummyOrderIds)))
          .go();
    } catch (_) {}
  }

  Future<void> _populateInitialStoreData() async {
    const teeImg =
        'https://images.unsplash.com/photo-1521572163474-6864f9cf17ab?auto=format&fit=crop&w=600&q=80';
    const hoodieImg =
        'https://images.unsplash.com/photo-1556821840-3a63f95609a7?auto=format&fit=crop&w=600&q=80';
    const capImg =
        'https://images.unsplash.com/photo-1588850561407-ed78c282e89b?auto=format&fit=crop&w=600&q=80';
    const mugImg =
        'https://images.unsplash.com/photo-1514228742587-6b1558fcca3d?auto=format&fit=crop&w=600&q=80';
    const tumblerImg =
        'https://images.unsplash.com/photo-1576566588028-4147f3842f27?auto=format&fit=crop&w=600&q=80';
    const toteImg =
        'https://images.unsplash.com/photo-1544816155-12df9643f363?auto=format&fit=crop&w=600&q=80';

    await batch((b) {
      b.insertAllOnConflictUpdate(productsTable, [
        ProductsTableCompanion.insert(
          id: 'prod_classic_tee',
          storeId: const Value('store_default'),
          title: 'Custom Graphic Tee',
          category: const Value('Apparel'),
          description: const Value(
            'Heavyweight 100% combed ring-spun cotton tee ready for custom chest or back prints.',
          ),
          variantLabel: const Value('Size'),
          price: 24.99,
          stockCount: 35,
          isCustomizable: const Value(true),
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'prod_fleece_hoodie',
          storeId: const Value('store_default'),
          title: 'Essential Pullover Hoodie',
          category: const Value('Apparel'),
          description: const Value(
            'Midweight brushed fleece hoodie with double-lined hood and kangaroo pocket.',
          ),
          variantLabel: const Value('Size'),
          price: 54.00,
          stockCount: 28,
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'prod_twill_cap',
          storeId: const Value('store_default'),
          title: 'Structured Twill Cap',
          category: const Value('Apparel'),
          description: const Value(
            '6-panel chino twill cap with adjustable brass buckle strap.',
          ),
          variantLabel: const Value('Fit'),
          price: 22.50,
          stockCount: 19,
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'prod_ceramic_mug',
          storeId: const Value('store_default'),
          title: '11oz Ceramic Mug',
          category: const Value('Drinkware'),
          description: const Value(
            'Dishwasher-safe glossy ceramic mug with full-wrap sublimation coating.',
          ),
          variantLabel: const Value('Finish'),
          price: 16.99,
          stockCount: 29,
          isCustomizable: const Value(true),
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'prod_insulated_tumbler',
          storeId: const Value('store_default'),
          title: '20oz Insulated Tumbler',
          category: const Value('Drinkware'),
          description: const Value(
            'Double-wall vacuum insulated stainless tumbler with spill-resistant lid.',
          ),
          variantLabel: const Value('Color'),
          price: 29.50,
          stockCount: 18,
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'prod_canvas_tote',
          storeId: const Value('store_default'),
          title: 'Heavy Canvas Market Tote',
          category: const Value('Accessories'),
          description: const Value(
            '12oz organic cotton canvas tote with reinforced gusset and webbed handles.',
          ),
          variantLabel: const Value('Edition'),
          price: 19.99,
          stockCount: 24,
          isSynced: const Value(true),
        ),
      ]);

      b.insertAllOnConflictUpdate(productVariants, [
        ProductVariantsCompanion.insert(
          id: 'var_tee_s',
          productId: 'prod_classic_tee',
          optionValue: 'S',
          stockCount: 14,
          minThreshold: const Value(5),
          sku: 'TEE-BLK-S',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_tee_m',
          productId: 'prod_classic_tee',
          optionValue: 'M',
          stockCount: 3,
          minThreshold: const Value(5),
          sku: 'TEE-BLK-M',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_tee_l',
          productId: 'prod_classic_tee',
          optionValue: 'L',
          stockCount: 18,
          minThreshold: const Value(5),
          sku: 'TEE-BLK-L',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_tee_xl',
          productId: 'prod_classic_tee',
          optionValue: 'XL',
          stockCount: 0,
          minThreshold: const Value(5),
          sku: 'TEE-BLK-XL',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_hoodie_s',
          productId: 'prod_fleece_hoodie',
          optionValue: 'S',
          stockCount: 8,
          minThreshold: const Value(5),
          sku: 'HDY-SLT-S',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_hoodie_m',
          productId: 'prod_fleece_hoodie',
          optionValue: 'M',
          stockCount: 12,
          minThreshold: const Value(5),
          sku: 'HDY-SLT-M',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_hoodie_l',
          productId: 'prod_fleece_hoodie',
          optionValue: 'L',
          stockCount: 2,
          minThreshold: const Value(5),
          sku: 'HDY-SLT-L',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_hoodie_xl',
          productId: 'prod_fleece_hoodie',
          optionValue: 'XL',
          stockCount: 6,
          minThreshold: const Value(5),
          sku: 'HDY-SLT-XL',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_cap_std',
          productId: 'prod_twill_cap',
          optionValue: 'Standard',
          stockCount: 15,
          minThreshold: const Value(5),
          sku: 'CAP-TWL-STD',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_cap_xl',
          productId: 'prod_twill_cap',
          optionValue: 'XL',
          stockCount: 4,
          minThreshold: const Value(5),
          sku: 'CAP-TWL-XL',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_mug_white',
          productId: 'prod_ceramic_mug',
          optionValue: 'Matte White',
          stockCount: 20,
          minThreshold: const Value(5),
          sku: 'MUG-11-WHT',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_mug_black',
          productId: 'prod_ceramic_mug',
          optionValue: 'Midnight Black',
          stockCount: 9,
          minThreshold: const Value(5),
          sku: 'MUG-11-BLK',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_tumbler_slate',
          productId: 'prod_insulated_tumbler',
          optionValue: 'Slate',
          stockCount: 11,
          minThreshold: const Value(4),
          sku: 'TMB-20-SLT',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_tumbler_sand',
          productId: 'prod_insulated_tumbler',
          optionValue: 'Sand',
          stockCount: 7,
          minThreshold: const Value(4),
          sku: 'TMB-20-SND',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_tote_natural',
          productId: 'prod_canvas_tote',
          optionValue: 'Natural',
          stockCount: 16,
          minThreshold: const Value(5),
          sku: 'TOT-CNV-NAT',
        ),
        ProductVariantsCompanion.insert(
          id: 'var_tote_charcoal',
          productId: 'prod_canvas_tote',
          optionValue: 'Charcoal',
          stockCount: 8,
          minThreshold: const Value(5),
          sku: 'TOT-CNV-CHR',
        ),
      ]);

      b.insertAllOnConflictUpdate(customizationZones, [
        CustomizationZonesCompanion.insert(
          id: 'zone_tee_chest',
          productId: 'prod_classic_tee',
          zoneName: 'Left Chest Embroidery',
          helperText: const Value(
            'Add a monogram or short team name (max 14 characters).',
          ),
          previewImageUrl: const Value(teeImg),
          displayOrder: const Value(0),
          allowText: const Value(true),
          allowImage: const Value(false),
          allowColor: const Value(true),
          maxTextLength: const Value(14),
          extraPrice: const Value(5.00),
          isRequired: const Value(false),
        ),
        CustomizationZonesCompanion.insert(
          id: 'zone_tee_back',
          productId: 'prod_classic_tee',
          zoneName: 'Back Graphic Print',
          helperText: const Value(
            'Enter custom back print text or select an accent color.',
          ),
          previewImageUrl: const Value(hoodieImg),
          displayOrder: const Value(1),
          allowText: const Value(true),
          allowImage: const Value(true),
          allowColor: const Value(false),
          maxTextLength: const Value(30),
          extraPrice: const Value(8.50),
          isRequired: const Value(false),
        ),
        CustomizationZonesCompanion.insert(
          id: 'zone_mug_wrap',
          productId: 'prod_ceramic_mug',
          zoneName: 'Full-Wrap Print',
          helperText: const Value(
            'Custom text or artwork wrapped around the mug.',
          ),
          previewImageUrl: const Value(mugImg),
          displayOrder: const Value(0),
          allowText: const Value(true),
          allowImage: const Value(true),
          allowColor: const Value(true),
          maxTextLength: const Value(32),
          extraPrice: const Value(4.50),
          isRequired: const Value(false),
        ),
        CustomizationZonesCompanion.insert(
          id: 'zone_mug_rim',
          productId: 'prod_ceramic_mug',
          zoneName: 'Inner Rim Accent',
          helperText: const Value(
            'Pick a glazed accent color for the inner rim.',
          ),
          previewImageUrl: const Value(mugImg),
          displayOrder: const Value(1),
          allowText: const Value(false),
          allowImage: const Value(false),
          allowColor: const Value(true),
          extraPrice: const Value(2.00),
          isRequired: const Value(false),
        ),
      ]);

      b.insertAllOnConflictUpdate(ordersTable, [
        OrdersTableCompanion.insert(
          id: 'ord_init_2001',
          customerId: 'Maya Lin',
          status: OrderStatus.pending,
          deliveryToken: 'QS-482910',
          totalAmount: 51.48,
          isSynced: const Value(true),
        ),
        OrdersTableCompanion.insert(
          id: 'ord_init_2002',
          customerId: 'Carlos Rivera',
          status: OrderStatus.pending,
          deliveryToken: 'QS-739204',
          totalAmount: 76.50,
          isSynced: const Value(true),
        ),
        OrdersTableCompanion.insert(
          id: 'ord_init_2003',
          customerId: 'Elena Rostova',
          status: OrderStatus.delivered,
          deliveryToken: 'QS-195842',
          totalAmount: 49.49,
          isSynced: const Value(true),
        ),
        OrdersTableCompanion.insert(
          id: 'ord_init_2004',
          customerId: 'Jordan Vance',
          status: OrderStatus.outForDelivery,
          deliveryToken: 'QS-618359',
          totalAmount: 54.00,
          isSynced: const Value(true),
        ),
      ]);

      b.insertAllOnConflictUpdate(orderItems, [
        OrderItemsCompanion.insert(
          id: 'oi_init_2001_1',
          orderId: 'ord_init_2001',
          productId: 'prod_ceramic_mug',
          variantId: const Value('var_mug_white'),
          optionValue: const Value('Matte White'),
          productTitle: '11oz Ceramic Mug',
          unitPrice: 21.49,
          quantity: 1,
          customizationsJson: const Value(
            '[{"zoneId":"zone_mug_wrap","zoneName":"Full-Wrap Print","textValue":"QUICKSTOCK CREW","colorHex":"#311B92","extraPrice":4.5}]',
          ),
        ),
        OrderItemsCompanion.insert(
          id: 'oi_init_2001_2',
          orderId: 'ord_init_2001',
          productId: 'prod_classic_tee',
          variantId: const Value('var_tee_l'),
          optionValue: const Value('L'),
          productTitle: 'Custom Graphic Tee',
          unitPrice: 29.99,
          quantity: 1,
          customizationsJson: const Value(
            '[{"zoneId":"zone_tee_chest","zoneName":"Left Chest Embroidery","textValue":"MAYA","colorHex":"#1E88E5","extraPrice":5.0}]',
          ),
        ),
        OrderItemsCompanion.insert(
          id: 'oi_init_2002_1',
          orderId: 'ord_init_2002',
          productId: 'prod_fleece_hoodie',
          variantId: const Value('var_hoodie_m'),
          optionValue: const Value('M'),
          productTitle: 'Essential Pullover Hoodie',
          unitPrice: 54.00,
          quantity: 1,
        ),
        OrderItemsCompanion.insert(
          id: 'oi_init_2002_2',
          orderId: 'ord_init_2002',
          productId: 'prod_twill_cap',
          variantId: const Value('var_cap_std'),
          optionValue: const Value('Standard'),
          productTitle: 'Structured Twill Cap',
          unitPrice: 22.50,
          quantity: 1,
        ),
        OrderItemsCompanion.insert(
          id: 'oi_init_2003_1',
          orderId: 'ord_init_2003',
          productId: 'prod_insulated_tumbler',
          variantId: const Value('var_tumbler_slate'),
          optionValue: const Value('Slate'),
          productTitle: '20oz Insulated Tumbler',
          unitPrice: 29.50,
          quantity: 1,
        ),
        OrderItemsCompanion.insert(
          id: 'oi_init_2003_2',
          orderId: 'ord_init_2003',
          productId: 'prod_canvas_tote',
          variantId: const Value('var_tote_natural'),
          optionValue: const Value('Natural'),
          productTitle: 'Heavy Canvas Market Tote',
          unitPrice: 19.99,
          quantity: 1,
        ),
        OrderItemsCompanion.insert(
          id: 'oi_init_2004_1',
          orderId: 'ord_init_2004',
          productId: 'prod_fleece_hoodie',
          variantId: const Value('var_hoodie_l'),
          optionValue: const Value('L'),
          productTitle: 'Essential Pullover Hoodie',
          unitPrice: 54.00,
          quantity: 1,
        ),
      ]);
    });

    await customStatement(
      'CREATE TABLE IF NOT EXISTS product_media ('
      'product_id TEXT NOT NULL PRIMARY KEY, '
      'media_url TEXT NOT NULL, '
      'media_type TEXT NOT NULL DEFAULT \'image\''
      ')',
    );
    final mediaEntries = <String, String>{
      'prod_classic_tee': teeImg,
      'prod_fleece_hoodie': hoodieImg,
      'prod_twill_cap': capImg,
      'prod_ceramic_mug': mugImg,
      'prod_insulated_tumbler': tumblerImg,
      'prod_canvas_tote': toteImg,
    };
    for (final entry in mediaEntries.entries) {
      await customStatement(
        'INSERT OR REPLACE INTO product_media (product_id, media_url, media_type) VALUES (?, ?, ?)',
        [entry.key, entry.value, 'image'],
      );
    }
  }

  Future<void> _seedInitialCatalogAndOrders() async {
    await batch((b) {
      b.insertAllOnConflictUpdate(productsTable, [
        ProductsTableCompanion.insert(
          id: 'sku_wireless_scanner_01',
          storeId: const Value('store_default'),
          title: 'Industrial Barcode Scanner Pro',
          category: const Value('Electronics'),
          description: const Value(
            'Rugged 2D QR & barcode scanner with Bluetooth 5.2.',
          ),
          variantLabel: const Value('Size'),
          price: 149.99,
          stockCount: 24,
          isSynced: const Value(true),
        ),
        ProductsTableCompanion.insert(
          id: 'sku_thermal_printer_02',
          storeId: const Value('store_default'),
          title: 'Thermal Shipping Label Printer',
          category: const Value('Electronics'),
          description: const Value(
            'High-speed 4x6 direct thermal label printer.',
          ),
          variantLabel: const Value('Model'),
          price: 189.50,
          stockCount: 12,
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
            optionValue: 'S',
            stockCount: 6,
            minThreshold: const Value(3),
            sku: 'SCAN-01-S',
          ),
          ProductVariantsCompanion.insert(
            id: 'var_scanner_m',
            productId: 'sku_wireless_scanner_01',
            optionValue: 'M',
            stockCount: 10,
            minThreshold: const Value(5),
            sku: 'SCAN-01-M',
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
        ]);
      });
    }
  }

  Stream<List<ProductsTableData>> watchAllProducts({String? storeId}) {
    final query = select(productsTable);
    if (storeId != null && storeId.isNotEmpty) {
      query.where((t) => t.storeId.equals(storeId));
    }
    return query.watch();
  }

  Stream<List<ProductWithVariants>> watchProductsWithVariants({
    String? storeId,
  }) {
    final query = select(productsTable).join([
      leftOuterJoin(
        productVariants,
        productVariants.productId.equalsExp(productsTable.id),
      ),
    ]);
    if (storeId != null && storeId.isNotEmpty) {
      query.where(productsTable.storeId.equals(storeId));
    }

    return query.watch().map((rows) {
      final Map<String, ProductsTableData> productsById = {};
      final Map<String, List<ProductVariant>> variantsByProductId = {};

      for (final row in rows) {
        final product = row.readTable(productsTable);
        productsById.putIfAbsent(product.id, () => product);
        final variant = row.readTableOrNull(productVariants);
        if (variant != null) {
          variantsByProductId.putIfAbsent(product.id, () => []).add(variant);
        }
      }

      return [
        for (final entry in productsById.entries)
          ProductWithVariants(
            product: entry.value,
            variants: variantsByProductId[entry.key] ?? const [],
          ),
      ];
    });
  }

  Stream<List<ProductWithVariants>> watchSimilarProducts({
    required String category,
    required String excludeProductId,
    String? storeId,
    int limit = 10,
  }) {
    return watchProductsWithVariants(storeId: storeId).map((all) {
      final normalizedCat = category.trim().toLowerCase();
      final matches = all
          .where(
            (item) =>
                item.product.id != excludeProductId &&
                item.product.category.trim().toLowerCase() == normalizedCat,
          )
          .take(limit)
          .toList();
      return matches;
    });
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

  Future<void> deleteProduct(String productId) {
    return transaction(() async {
      try {
        await customStatement(
          'DELETE FROM product_media WHERE product_id = ?',
          [productId],
        );
      } catch (_) {}
      await (delete(productVariants)
            ..where((t) => t.productId.equals(productId)))
          .go();
      await (delete(productsTable)..where((t) => t.id.equals(productId))).go();
    });
  }

  Future<void> replaceProductVariants({
    required String productId,
    required List<ProductVariantsCompanion> variants,
  }) {
    return transaction(() async {
      await (delete(productVariants)
            ..where((t) => t.productId.equals(productId)))
          .go();
      if (variants.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(productVariants, variants);
        });
      }
      await _syncParentProductStockFromVariants(productId);
    });
  }

  Future<void> upsertProductMedia({
    required String productId,
    required String mediaUrl,
    String mediaType = 'image',
  }) async {
    await customStatement(
      'CREATE TABLE IF NOT EXISTS product_media ('
      'product_id TEXT NOT NULL PRIMARY KEY, '
      'media_url TEXT NOT NULL, '
      'media_type TEXT NOT NULL DEFAULT \'image\''
      ')',
    );
    await customStatement(
      'INSERT OR REPLACE INTO product_media (product_id, media_url, media_type) VALUES (?, ?, ?)',
      [productId, mediaUrl, mediaType],
    );
  }

  Future<Map<String, ({String mediaUrl, String mediaType})>>
      getAllProductMedia() async {
    try {
      await customStatement(
        'CREATE TABLE IF NOT EXISTS product_media ('
        'product_id TEXT NOT NULL PRIMARY KEY, '
        'media_url TEXT NOT NULL, '
        'media_type TEXT NOT NULL DEFAULT \'image\''
        ')',
      );
      await customStatement(
        'CREATE TABLE IF NOT EXISTS order_items ('
        'id TEXT NOT NULL PRIMARY KEY, '
        'order_id TEXT NOT NULL REFERENCES orders_table (id) ON DELETE CASCADE, '
        'product_id TEXT NOT NULL, '
        'variant_id TEXT, '
        'option_value TEXT, '
        'product_title TEXT NOT NULL, '
        'unit_price REAL NOT NULL, '
        'quantity INTEGER NOT NULL, '
        'customizations_json TEXT'
        ')',
      );
      for (final ddl in [
        'ALTER TABLE products_table ADD COLUMN is_customizable INTEGER NOT NULL DEFAULT 0',
        'ALTER TABLE order_items ADD COLUMN customizations_json TEXT',
      ]) {
        try {
          await customStatement(ddl);
        } catch (_) {
          // Column already exists
        }
      }
      await customStatement(
        'CREATE TABLE IF NOT EXISTS customization_zones ('
        'id TEXT NOT NULL PRIMARY KEY, '
        'product_id TEXT NOT NULL REFERENCES products_table (id) ON DELETE CASCADE, '
        'zone_name TEXT NOT NULL, '
        'helper_text TEXT, '
        'preview_image_url TEXT, '
        'display_order INTEGER NOT NULL DEFAULT 0, '
        'allow_text INTEGER NOT NULL DEFAULT 1, '
        'allow_image INTEGER NOT NULL DEFAULT 0, '
        'allow_color INTEGER NOT NULL DEFAULT 0, '
        'max_text_length INTEGER, '
        'extra_price REAL NOT NULL DEFAULT 0.0, '
        'is_required INTEGER NOT NULL DEFAULT 0'
        ')',
      );
      final rows = await customSelect(
        'SELECT product_id, media_url, media_type FROM product_media',
      ).get();
      return {
        for (final row in rows)
          row.read<String>('product_id'): (
            mediaUrl: row.read<String>('media_url'),
            mediaType: row.read<String>('media_type'),
          ),
      };
    } catch (_) {
      return const {};
    }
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

  Stream<List<CustomizationZone>> watchCustomizationZones(String productId) {
    return (select(customizationZones)
          ..where((t) => t.productId.equals(productId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.displayOrder),
            (t) => OrderingTerm.asc(t.zoneName),
          ]))
        .watch();
  }

  Future<List<CustomizationZone>> getCustomizationZones(String productId) {
    return (select(customizationZones)
          ..where((t) => t.productId.equals(productId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.displayOrder),
            (t) => OrderingTerm.asc(t.zoneName),
          ]))
        .get();
  }

  Future<void> upsertCustomizationZone(CustomizationZonesCompanion zone) {
    return into(customizationZones).insertOnConflictUpdate(zone);
  }

  Future<void> deleteCustomizationZone(String zoneId) {
    return (delete(customizationZones)..where((t) => t.id.equals(zoneId))).go();
  }

  Future<void> replaceCustomizationZones({
    required String productId,
    required List<CustomizationZonesCompanion> zones,
  }) {
    return transaction(() async {
      await (delete(customizationZones)
            ..where((t) => t.productId.equals(productId)))
          .go();
      for (final zone in zones) {
        await into(customizationZones).insertOnConflictUpdate(zone);
      }
      await (update(productsTable)..where((t) => t.id.equals(productId)))
          .write(ProductsTableCompanion(isCustomizable: Value(zones.isNotEmpty)));
    });
  }

  Future<void> placeOrderAtomic({
    required String orderId,
    required String customerId,
    required String deliveryToken,
    required double totalAmount,
    required List<
        ({
          String productId,
          String? variantId,
          String? optionValue,
          String title,
          double unitPrice,
          int quantity,
          String? customizationsJson,
        })> items,
  }) {
    return transaction(() async {
      await into(ordersTable).insert(
        OrdersTableCompanion.insert(
          id: orderId,
          customerId: customerId,
          status: OrderStatus.pending,
          deliveryToken: deliveryToken,
          totalAmount: totalAmount,
        ),
      );

      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        final lineId = 'oi_${orderId}_$i';
        await into(orderItems).insert(
          OrderItemsCompanion.insert(
            id: lineId,
            orderId: orderId,
            productId: item.productId,
            variantId: item.variantId != null && item.variantId!.isNotEmpty
                ? Value(item.variantId)
                : const Value.absent(),
            optionValue:
                item.optionValue != null && item.optionValue!.isNotEmpty
                    ? Value(item.optionValue)
                    : const Value.absent(),
            productTitle: item.title,
            unitPrice: item.unitPrice,
            quantity: item.quantity,
            customizationsJson: item.customizationsJson != null &&
                    item.customizationsJson!.isNotEmpty
                ? Value(item.customizationsJson)
                : const Value.absent(),
          ),
        );

        if (item.variantId != null && item.variantId!.isNotEmpty) {
          final variant = await (select(productVariants)
                ..where((t) => t.id.equals(item.variantId!)))
              .getSingleOrNull();
          if (variant != null) {
            if (variant.stockCount < item.quantity) {
              throw Exception('Insufficient variant stock');
            }
            await update(productVariants).replace(
              variant.copyWith(stockCount: variant.stockCount - item.quantity),
            );
            await _syncParentProductStockFromVariants(variant.productId);
            continue;
          }
        }

        final product = await (select(productsTable)
              ..where((t) => t.id.equals(item.productId)))
            .getSingleOrNull();
        if (product != null) {
          if (product.stockCount < item.quantity) {
            throw Exception('Insufficient stock');
          }
          await update(productsTable).replace(
            product.copyWith(stockCount: product.stockCount - item.quantity),
          );
        }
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

  Stream<List<OrderItem>> watchOrderItems(String orderId) {
    return (select(orderItems)..where((t) => t.orderId.equals(orderId)))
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
