import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/features/cart/domain/cart_item.dart';

class CartNotifier extends Notifier<List<CartItem>> {
  @override
  List<CartItem> build() => const [];

  /// Accepts either a [CartItem] or a [ProductsTableData] catalog product.
  void addItem(
    Object itemOrProduct, {
    String? imageUrl,
    String storeId = 'store_default',
  }) {
    final CartItem incoming = switch (itemOrProduct) {
      CartItem item => item,
      ProductsTableData product => CartItem(
          productId: product.id,
          name: product.title,
          unitPrice: product.price,
          quantity: 1,
          imageUrl: imageUrl,
          storeId: storeId,
          product: product,
        ),
      _ => throw ArgumentError.value(
          itemOrProduct,
          'itemOrProduct',
          'Expected CartItem or ProductsTableData',
        ),
    };

    final existingIndex =
        state.indexWhere((item) => item.productId == incoming.productId);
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
  void addProduct(ProductsTableData product) {
    addItem(product);
  }

  void removeItem(String productId) {
    state = state.where((item) => item.productId != productId).toList();
  }

  /// Adjusts an item's quantity by [delta] (e.g. `+1` or `-1`).
  /// Removes the item from the cart if the resulting quantity is `<= 0`.
  void updateQuantity(String productId, int delta) {
    final existingIndex =
        state.indexWhere((item) => item.productId == productId);
    if (existingIndex < 0) return;

    final currentQty = state[existingIndex].quantity;
    final nextQty = currentQty + delta;

    if (nextQty <= 0) {
      removeItem(productId);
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
      (sum, item) => sum + (item.unitPrice * item.quantity),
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
