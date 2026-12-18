import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/features/cart/domain/cart_item.dart';
import 'package:quickstock/features/inventory/domain/customization_zone_spec.dart';

class CartNotifier extends Notifier<List<CartItem>> {
  @override
  List<CartItem> build() => const [];

  /// Accepts either a [CartItem] or a [ProductsTableData] catalog product,
  /// optionally paired with a clothing size [variant] or [variantId]/[size].
  void addItem(
    Object itemOrProduct, {
    ProductVariant? variant,
    String? variantId,
    String? optionValue,
    String? size,
    String? imageUrl,
    String storeId = 'store_default',
    List<SelectedZoneCustomization> customizations = const [],
    List<CustomizationZoneSpec> customizationZones = const [],
  }) {
    final resolvedVariantId = variant?.id ?? variantId;
    final resolvedSize = variant?.optionValue ?? optionValue ?? size;

    final CartItem incoming = switch (itemOrProduct) {
      CartItem item => item.copyWith(
          variantId: resolvedVariantId ?? item.variantId,
          size: resolvedSize ?? item.size,
          customizations:
              customizations.isNotEmpty ? customizations : item.customizations,
          customizationZones: customizationZones.isNotEmpty
              ? customizationZones
              : item.customizationZones,
        ),
      ProductsTableData product => CartItem(
          productId: product.id,
          variantId: resolvedVariantId,
          size: resolvedSize,
          name: product.title,
          unitPrice: product.price,
          quantity: 1,
          imageUrl: imageUrl,
          storeId: storeId,
          customizations: customizations,
          customizationZones: customizationZones,
          product: product,
        ),
      _ => throw ArgumentError.value(
          itemOrProduct,
          'itemOrProduct',
          'Expected CartItem or ProductsTableData',
        ),
    };

    final existingIndex = state.indexWhere(
      (item) => item.cartLineKey == incoming.cartLineKey,
    );
    if (existingIndex >= 0) {
      final updated = List<CartItem>.from(state);
      updated[existingIndex] = updated[existingIndex].copyWith(
        quantity: updated[existingIndex].quantity + incoming.quantity,
      );
      state = updated;
    } else {
      state = [...state, incoming];
    }
  }

  /// Backward-compatible alias for [addItem].
  void addProduct(
    ProductsTableData product, {
    ProductVariant? variant,
    String? variantId,
    String? size,
  }) {
    addItem(
      product,
      variant: variant,
      variantId: variantId,
      size: size,
    );
  }

  void removeItem(String productIdOrVariantId, {String? variantId}) {
    final targetKey =
        (variantId != null && variantId.isNotEmpty)
            ? variantId
            : productIdOrVariantId;
    state = state
        .where(
          (item) =>
              item.cartLineKey != targetKey &&
              item.productId != targetKey &&
              item.variantId != targetKey,
        )
        .toList();
  }

  /// Adjusts an item's quantity by [delta] (e.g. `+1` or `-1`), matching by
  /// [variantId] or [productIdOrVariantId].
  /// Removes the item from the cart if the resulting quantity is `<= 0`.
  void updateQuantity(
    String productIdOrVariantId,
    int delta, {
    String? variantId,
  }) {
    final targetKey =
        (variantId != null && variantId.isNotEmpty)
            ? variantId
            : productIdOrVariantId;
    final existingIndex = state.indexWhere(
      (item) =>
          item.cartLineKey == targetKey ||
          item.variantId == targetKey ||
          item.productId == targetKey,
    );
    if (existingIndex < 0) return;

    final currentQty = state[existingIndex].quantity;
    final nextQty = currentQty + delta;

    if (nextQty <= 0) {
      final updated = List<CartItem>.from(state)..removeAt(existingIndex);
      state = updated;
      return;
    }

    final updated = List<CartItem>.from(state);
    updated[existingIndex] = updated[existingIndex].copyWith(
      quantity: nextQty,
    );
    state = updated;
  }

  void clearCart() {
    state = const [];
  }

  int get totalCount {
    return state.fold(0, (sum, item) => sum + item.quantity);
  }

  int get totalItemCount => totalCount;

  double get subtotalAmount {
    return state.fold(
      0.0,
      (sum, item) => sum + item.lineTotal,
    );
  }

  String get formattedSubtotal {
    return '\$${subtotalAmount.toStringAsFixed(2)}';
  }

  /// Backward-compatible alias for [subtotalAmount].
  double get total => subtotalAmount;
}

final cartNotifierProvider =
    NotifierProvider<CartNotifier, List<CartItem>>(CartNotifier.new);
