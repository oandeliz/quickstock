import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/features/cart/domain/cart_item.dart';
import 'package:quickstock/features/cart/presentation/providers/cart_notifier.dart';
import 'package:quickstock/features/cart/presentation/widgets/cart_badge_button.dart';
import 'package:quickstock/features/chat/data/chat_repository.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_inbox_screen.dart';

void main() {
  group('CartSheet & Multi-Channel Chat UI Widget Tests', () {
    testWidgets(
      'CartBadgeButton displays live count and opens CartSheet with quantity steppers',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        container.read(cartNotifierProvider.notifier).addItem(
              CartItem(
                productId: 'prod_matcha',
                name: 'Organic Matcha Powder',
                unitPrice: 24.50,
                quantity: 1,
              ),
            );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                appBar: AppBar(
                  actions: const [CartBadgeButton()],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Badge shows '1'
        expect(find.text('1'), findsOneWidget);

        // Tap CartBadgeButton to open CartSheet
        await tester.tap(find.byType(CartBadgeButton));
        await tester.pumpAndSettle();

        expect(find.text('Your Cart'), findsOneWidget);
        expect(find.text('Organic Matcha Powder'), findsOneWidget);
        expect(find.text('\$24.50'), findsWidgets);

        // Tap '+' stepper to increment quantity to 2
        await tester.tap(find.byTooltip('Increase quantity'));
        await tester.pumpAndSettle();

        expect(container.read(cartNotifierProvider.notifier).totalCount, 2);
        expect(find.text('\$49.00'), findsWidgets);
      },
    );

    testWidgets(
      'ChatInboxScreen displays 3 segmented tabs for Store Owners and switches channel lists',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: ChatInboxScreen(overrideRole: UserRole.admin),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Customer Inquiries'), findsOneWidget);
        expect(find.text('Driver Transit'), findsOneWidget);
        expect(find.text('Staff Room'), findsOneWidget);

        // Switch to Driver Transit tab
        await tester.tap(find.text('Driver Transit'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Order #1001 • Active Delivery Transit'),
          findsOneWidget,
        );

        // Switch to Staff Room tab
        await tester.tap(find.text('Staff Room'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Store Team Room • Operations & Dispatch'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ChatConversationScreen renders role badges and sends quick-action chip messages',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final channel = container
            .read(chatRepositoryProvider)
            .openOrCreateCustomerStoreChannel();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: ChatConversationScreen(channel: channel),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify quick action chips are rendered
        expect(find.text('Check stock'), findsOneWidget);
        expect(find.text('At the door'), findsOneWidget);
        expect(find.text('Order ready'), findsOneWidget);

        // Tap 'Check stock' quick action chip and verify message bubble appears
        await tester.tap(find.text('Check stock'));
        await tester.pumpAndSettle();

        expect(find.text('Check stock'), findsNWidgets(2));
      },
    );
  });
}

