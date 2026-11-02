import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/features/auth/presentation/screens/email_confirmation_screen.dart';
import 'package:quickstock/features/auth/presentation/screens/register_screen.dart';

void main() {
  group('Store Owner Self-Serve Registration Tests', () {
    test(
      'AuthRepository.buildSignUpAttributes includes custom:role=admin and custom:store_name for Store Owners',
      () {
        const repo = AuthRepository();

        final shopperAttrs = repo.buildSignUpAttributes(
          name: 'Alex Shopper',
          isStoreOwner: false,
        );
        expect(shopperAttrs.containsKey('custom:role'), isFalse);

        final ownerAttrs = repo.buildSignUpAttributes(
          name: 'Sarah Owner',
          isStoreOwner: true,
          storeName: 'Apex Hardware & Supply',
          businessAddress: '500 Commerce Blvd',
        );
        expect(ownerAttrs['custom:role'], equals('admin'));
        expect(
          ownerAttrs['custom:store_name'],
          equals('Apex Hardware & Supply'),
        );
      },
    );

    testWidgets(
      'Selecting "Store Owner" reveals Store Name and Business Address fields and validates them',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: RegisterScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initially in Shopper / Customer mode: Store Name is not visible
        expect(find.widgetWithText(TextFormField, 'Store Name'), findsNothing);
        expect(
          find.widgetWithText(TextFormField, 'Business Address / Location'),
          findsNothing,
        );

        // Switch segmented toggle to Store Owner
        await tester.tap(find.text('Store Owner'));
        await tester.pumpAndSettle();

        expect(
          find.widgetWithText(TextFormField, 'Store Name'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(TextFormField, 'Business Address / Location'),
          findsOneWidget,
        );
        expect(find.text('Create Store Owner Account'), findsOneWidget);

        // Submit empty Store Owner form and verify Store Name & Business Address validation
        final submitBtn = find.widgetWithText(
          FilledButton,
          'Create Store Owner Account',
        );
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(find.text('Please enter your store name'), findsOneWidget);
        expect(find.text('Please enter your business address'), findsOneWidget);

        // Fill valid Store Owner registration fields
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Full Name'),
          'Sarah Jenkins',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Store Name'),
          'Apex Hardware & Supply',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Business Address / Location'),
          '500 Commerce Blvd, Suite 200',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email Address'),
          'sarah@apexhardware.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'StoreAdminPass123!',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirm Password'),
          'StoreAdminPass123!',
        );

        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        // Transitions to EmailConfirmationScreen with Store Owner context
        expect(find.byType(EmailConfirmationScreen), findsOneWidget);
        expect(find.textContaining('sarah@apexhardware.com'), findsOneWidget);
        final confirmScreen = tester.widget<EmailConfirmationScreen>(
          find.byType(EmailConfirmationScreen),
        );
        expect(confirmScreen.isStoreOwner, isTrue);
        expect(confirmScreen.storeName, equals('Apex Hardware & Supply'));
      },
    );

    test(
      'Confirming Store Owner registration assigns UserRole.admin session state',
      () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        await container.read(authRepositoryProvider).confirmSignUp(
              email: 'sarah@apexhardware.com',
              confirmationCode: '123456',
              isStoreOwner: true,
            );
        await container
            .read(authStateProvider.notifier)
            .completePostConfirmation(
              email: 'sarah@apexhardware.com',
              isStoreOwner: true,
            );

        final role = container.read(authStateProvider).valueOrNull;
        expect(role, equals(UserRole.admin));
      },
    );
  });
}
