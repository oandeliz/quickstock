import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/features/auth/presentation/screens/email_confirmation_screen.dart';
import 'package:quickstock/features/auth/presentation/screens/login_screen.dart';

class _UnconfirmedAuthRepository extends AuthRepository {
  const _UnconfirmedAuthRepository();

  @override
  Future<SignInResult> signIn(String email, String password) async {
    return const SignInResult(
      isSignedIn: false,
      nextStep: AuthNextSignInStep(
        signInStep: AuthSignInStep.confirmSignUp,
      ),
    );
  }
}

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

    testWidgets(
      'Signing in with an unconfirmed account (confirmSignUp) automatically opens EmailConfirmationScreen',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                const _UnconfirmedAuthRepository(),
              ),
            ],
            child: const MaterialApp(
              home: LoginScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email Address'),
          'unconfirmed@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'QuickStock123!',
        );

        final submitButton = find.widgetWithText(
          FilledButton,
          'Sign In as Customer',
        );
        await tester.ensureVisible(submitButton);
        await tester.tap(submitButton);
        await tester.pumpAndSettle();

        expect(find.byType(EmailConfirmationScreen), findsOneWidget);
        expect(find.text('Confirm Your Email'), findsOneWidget);
        expect(find.textContaining('unconfirmed@example.com'), findsWidgets);
      },
    );
  });
}

