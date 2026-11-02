import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/features/cart/domain/cart_item.dart';
import 'package:quickstock/features/cart/presentation/providers/cart_notifier.dart';

void main() {
  group('CartNotifier Unit Tests', () {
    late ProviderContainer container;
    late CartNotifier notifier;

    setUp(() {
      container = ProviderContainer();
      notifier = container.read(cartNotifierProvider.notifier);
    });

    tearDown(() {
      container.dispose();
    });

    test('Initial state is empty (item count = 0, subtotal = \$0.00)', () {
      final items = container.read(cartNotifierProvider);

      expect(items, isEmpty);
      expect(notifier.totalCount, 0);
      expect(notifier.totalItemCount, 0);
      expect(notifier.subtotalAmount, 0.0);
      expect(notifier.formattedSubtotal, '\$0.00');
    });

    test('Adding an item increments count and computes correct total', () {
      final matcha = CartItem(
        productId: 'prod_matcha',
        name: 'Organic Matcha Powder',
        unitPrice: 24.50,
        quantity: 1,
        storeId: 'store_123',
      );

      notifier.addItem(matcha);

      final items = container.read(cartNotifierProvider);
      expect(items.length, 1);
      expect(notifier.totalCount, 1);
      expect(notifier.subtotalAmount, 24.50);
      expect(notifier.formattedSubtotal, '\$24.50');
    });

    test(
      'Adding duplicate item increments quantity without duplicating list items',
      () {
        final espresso = CartItem(
          productId: 'prod_espresso',
          name: 'Arabica Espresso Beans (1kg)',
          unitPrice: 18.00,
          quantity: 1,
          storeId: 'store_123',
        );

        notifier.addItem(espresso);
        notifier.addItem(espresso);

        final items = container.read(cartNotifierProvider);
        expect(items.length, 1);
        expect(items.first.quantity, 2);
        expect(notifier.totalCount, 2);
        expect(notifier.subtotalAmount, 36.00);
        expect(notifier.formattedSubtotal, '\$36.00');
      },
    );

    test(
      'Decrementing quantity updates subtotal; decrementing to 0 removes the item',
      () {
        final milk = CartItem(
          productId: 'prod_milk',
          name: 'Cold Press Almond Milk',
          unitPrice: 6.25,
          quantity: 2,
          storeId: 'store_123',
        );

        notifier.addItem(milk);
        expect(notifier.totalCount, 2);
        expect(notifier.subtotalAmount, 12.50);

        // Decrement by 1 -> quantity becomes 1
        notifier.updateQuantity('prod_milk', -1);
        expect(container.read(cartNotifierProvider).length, 1);
        expect(notifier.totalCount, 1);
        expect(notifier.subtotalAmount, 6.25);
        expect(notifier.formattedSubtotal, '\$6.25');

        // Decrement by 1 again -> quantity becomes 0 and item is removed
        notifier.updateQuantity('prod_milk', -1);
        expect(container.read(cartNotifierProvider), isEmpty);
        expect(notifier.totalCount, 0);
        expect(notifier.subtotalAmount, 0.0);
        expect(notifier.formattedSubtotal, '\$0.00');
      },
    );

    test('clearCart() resets state cleanly', () {
      notifier.addItem(
        CartItem(
          productId: 'prod_1',
          name: 'Artisanal Sourdough Loaf',
          unitPrice: 8.50,
          quantity: 2,
        ),
      );
      notifier.addItem(
        CartItem(
          productId: 'prod_2',
          name: 'Raw Wildflower Honey',
          unitPrice: 14.00,
          quantity: 1,
        ),
      );

      expect(container.read(cartNotifierProvider).length, 2);
      expect(notifier.totalCount, 3);
      expect(notifier.subtotalAmount, 31.00);

      notifier.clearCart();

      expect(container.read(cartNotifierProvider), isEmpty);
      expect(notifier.totalCount, 0);
      expect(notifier.subtotalAmount, 0.0);
      expect(notifier.formattedSubtotal, '\$0.00');
    });
  });
}

