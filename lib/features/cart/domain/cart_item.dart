import 'package:quickstock/core/database/app_database.dart';

class CartItem {
  final String productId;
  final String? variantId;
  final String? size;
  final String name;
  final double unitPrice;
  final int quantity;
  final String? imageUrl;
  final String storeId;
  final String? customizationsJson;
  final ProductsTableData? _productData;

  CartItem({
    String? productId,
    this.variantId,
    String? optionValue,
    String? size,
    String? name,
    double? unitPrice,
    required this.quantity,
    this.imageUrl,
    this.storeId = 'store_default',
    this.customizationsJson,
    ProductsTableData? product,
  })  : _productData = product,
        size = optionValue ?? size,
        productId = productId ?? product?.id ?? '',
        name = name ?? product?.title ?? '',
        unitPrice = unitPrice ?? product?.price ?? 0.0;

  /// Selected variant option label (e.g. `'M'`, `'128GB'`, `'Standard'`).
  String? get optionValue => size;

  /// Unique cart line identifier combining [variantId] (when present) or [productId].
  String get cartLineKey =>
      (variantId != null && variantId!.isNotEmpty) ? variantId! : productId;

  ProductsTableData get product =>
      _productData ??
      ProductsTableData(
        id: productId,
        storeId: storeId,
        title: name,
        category: 'General',
        description: null,
        variantLabel: size != null ? 'Option' : null,
        price: unitPrice,
        stockCount: quantity,
        isCustomizable: customizationsJson != null,
        isSynced: true,
        lastUpdated: DateTime.now(),
      );

  double get lineTotal => unitPrice * quantity;

  CartItem copyWith({
    String? productId,
    String? variantId,
    String? size,
    String? name,
    double? unitPrice,
    int? quantity,
    String? imageUrl,
    String? storeId,
    String? customizationsJson,
    ProductsTableData? product,
  }) {
    return CartItem(
      productId: productId ?? this.productId,
      variantId: variantId ?? this.variantId,
      size: size ?? this.size,
      name: name ?? this.name,
      unitPrice: unitPrice ?? this.unitPrice,
      quantity: quantity ?? this.quantity,
      imageUrl: imageUrl ?? this.imageUrl,
      storeId: storeId ?? this.storeId,
      customizationsJson: customizationsJson ?? this.customizationsJson,
      product: product ?? _productData,
    );
  }
}
