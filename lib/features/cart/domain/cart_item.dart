import 'package:quickstock/core/database/app_database.dart';

class CartItem {
  final String productId;
  final String name;
  final double unitPrice;
  final int quantity;
  final String? imageUrl;
  final String storeId;
  final ProductsTableData? _productData;

  CartItem({
    String? productId,
    String? name,
    double? unitPrice,
    required this.quantity,
    this.imageUrl,
    this.storeId = 'store_default',
    ProductsTableData? product,
  })  : _productData = product,
        productId = productId ?? product?.id ?? '',
        name = name ?? product?.title ?? '',
        unitPrice = unitPrice ?? product?.price ?? 0.0;

  ProductsTableData get product =>
      _productData ??
      ProductsTableData(
        id: productId,
        title: name,
        description: null,
        price: unitPrice,
        stockCount: quantity,
        isSynced: true,
        lastUpdated: DateTime.now(),
      );

  double get lineTotal => unitPrice * quantity;

  CartItem copyWith({
    String? productId,
    String? name,
    double? unitPrice,
    int? quantity,
    String? imageUrl,
    String? storeId,
    ProductsTableData? product,
  }) {
    return CartItem(
      productId: productId ?? this.productId,
      name: name ?? this.name,
      unitPrice: unitPrice ?? this.unitPrice,
      quantity: quantity ?? this.quantity,
      imageUrl: imageUrl ?? this.imageUrl,
      storeId: storeId ?? this.storeId,
      product: product ?? _productData,
    );
  }
}

