import 'package:drift/drift.dart';

class ProductsTable extends Table {
  TextColumn get id => text()();
  TextColumn get storeId =>
      text().withDefault(const Constant('store_default'))();
  TextColumn get title => text()();
  TextColumn get category => text().withDefault(const Constant('General'))();
  TextColumn get description => text().nullable()();
  TextColumn get variantLabel => text().nullable()();
  RealColumn get price => real()();
  IntColumn get stockCount => integer()();
  BoolColumn get isCustomizable =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get lastUpdated => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
