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
        'Sign In',
      );
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('Please enter your email'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
    });

    testWidgets(
      'Unified LoginScreen renders Sign In button, Create Account link, and Continue as Guest without portal toggle',
      (tester) async {
        await pumpLoginScreen(tester);

        expect(find.widgetWithText(FilledButton, 'Sign In'), findsOneWidget);
        expect(find.text('Customer Sign In'), findsNothing);
        expect(find.text('Staff Portal'), findsNothing);
        expect(
          find.text('Don\'t have an account? Create Account'),
          findsOneWidget,
        );
        expect(find.text('Continue as Guest'), findsOneWidget);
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
          'Sign In',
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

