import 'package:drift/drift.dart';
import 'package:quickstock/core/database/tables/products_table.dart';

class CustomizationZones extends Table {
  TextColumn get id => text()();
  TextColumn get productId =>
      text().references(ProductsTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get zoneName => text()();
  TextColumn get helperText => text().nullable()();
  TextColumn get previewImageUrl => text().nullable()();
  IntColumn get displayOrder => integer().withDefault(const Constant(0))();
  BoolColumn get allowText => boolean().withDefault(const Constant(true))();
  BoolColumn get allowImage => boolean().withDefault(const Constant(false))();
  BoolColumn get allowColor => boolean().withDefault(const Constant(false))();
  IntColumn get maxTextLength => integer().nullable()();
  RealColumn get extraPrice => real().withDefault(const Constant(0.0))();
  BoolColumn get isRequired => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}
