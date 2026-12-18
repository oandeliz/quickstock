import 'package:drift/drift.dart';
import 'package:quickstock/core/database/tables/orders_table.dart';

class OrderItems extends Table {
  TextColumn get id => text()();
  TextColumn get orderId =>
      text().references(OrdersTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get productId => text()();
  TextColumn get variantId => text().nullable()();
  TextColumn get optionValue => text().nullable()();
  TextColumn get productTitle => text()();
  RealColumn get unitPrice => real()();
  IntColumn get quantity => integer()();
  TextColumn get customizationsJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
