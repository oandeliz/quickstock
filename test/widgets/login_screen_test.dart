import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/features/auth/presentation/screens/login_screen.dart';

void main() {
  group('LoginScreen Widget Tests', () {
    Future<void> pumpLoginScreen(WidgetTester tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Email and password input fields are visible', (tester) async {
      await pumpLoginScreen(tester);

      expect(
        find.widgetWithText(TextFormField, 'Email Address'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(TextFormField, 'Password'),
        findsOneWidget,
      );
    });

    testWidgets('Displays validation error messages when submitting empty form',
        (tester) async {
      await pumpLoginScreen(tester);

      final submitButton = find.widgetWithText(
        FilledButton,
        'Sign In as Customer',
      );
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('Please enter your email'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
    });

    testWidgets(
      'Switching between "Customer Sign In" and "Staff Portal" updates instructional text and submit label',
      (tester) async {
        await pumpLoginScreen(tester);

        // Initially on Customer Sign In
        expect(find.text('Sign In as Customer'), findsOneWidget);
        expect(
          find.textContaining(
            'Staff Portal (Managers, Drivers, Warehouse).',
          ),
          findsNothing,
        );

        // Switch to Staff Portal
        await tester.tap(find.text('Staff Portal'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining(
            'Staff Portal (Managers, Drivers, Warehouse). First-time users should use the temporary password sent by email.',
          ),
          findsOneWidget,
        );
        expect(find.text('Sign In to Staff Portal'), findsOneWidget);

        // Switch back to Customer Sign In
        await tester.tap(find.text('Customer Sign In'));
        await tester.pumpAndSettle();

        expect(find.text('Sign In as Customer'), findsOneWidget);
        expect(
          find.textContaining(
            'Staff Portal (Managers, Drivers, Warehouse).',
          ),
          findsNothing,
        );
      },
    );
  });
}

