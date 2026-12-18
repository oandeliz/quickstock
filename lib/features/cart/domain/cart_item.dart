import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/features/inventory/domain/customization_zone_spec.dart';

class CartItem {
  final String productId;
  final String? variantId;
  final String? size;
  final String name;
  final double unitPrice;
  final int quantity;
  final String? imageUrl;
  final String storeId;
  final List<SelectedZoneCustomization> customizations;
  final List<CustomizationZoneSpec> customizationZones;
  final String? _customizationsJson;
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
    this.customizations = const [],
    this.customizationZones = const [],
    String? customizationsJson,
    ProductsTableData? product,
  })  : _productData = product,
        _customizationsJson = customizationsJson,
        size = optionValue ?? size,
        productId = productId ?? product?.id ?? '',
        name = name ?? product?.title ?? '',
        unitPrice = unitPrice ?? product?.price ?? 0.0;

  /// Selected variant option label (e.g. `'M'`, `'128GB'`, `'Standard'`).
  String? get optionValue => size;

  String? get customizationsJson =>
      _customizationsJson ?? SelectedZoneCustomization.encodeList(customizations);

  double get customizationUpcharge => customizations
      .where((c) => c.hasValue)
      .fold<double>(0.0, (sum, c) => sum + c.extraPrice);

  double get effectiveUnitPrice => unitPrice + customizationUpcharge;

  /// Unique cart line identifier combining [variantId] (or [productId]) and customizations.
  String get cartLineKey {
    final baseKey =
        (variantId != null && variantId!.isNotEmpty) ? variantId! : productId;
    final json = customizationsJson;
    if (json == null || json.isEmpty) return baseKey;
    return '${baseKey}_${json.hashCode}';
  }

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

  double get lineTotal => effectiveUnitPrice * quantity;

  CartItem copyWith({
    String? productId,
    String? variantId,
    String? size,
    String? name,
    double? unitPrice,
    int? quantity,
    String? imageUrl,
    String? storeId,
    List<SelectedZoneCustomization>? customizations,
    List<CustomizationZoneSpec>? customizationZones,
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
      customizations: customizations ?? this.customizations,
      customizationZones: customizationZones ?? this.customizationZones,
      customizationsJson: customizationsJson ?? _customizationsJson,
      product: product ?? _productData,
    );
  }
}
