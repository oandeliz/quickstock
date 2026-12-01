import 'package:drift/drift.dart';

import 'products_table.dart';

class ProductVariants extends Table {
  TextColumn get id => text()();
  TextColumn get productId =>
      text().references(ProductsTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get optionValue => text()();
  IntColumn get stockCount => integer()();
  IntColumn get minThreshold => integer().withDefault(const Constant(5))();
  TextColumn get sku => text().unique()();

  @override
  Set<Column> get primaryKey => {id};
}
