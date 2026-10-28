import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/auth/presentation/auth_gatekeeper.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:quickstock/features/auth/presentation/screens/customer_register_screen.dart';
import 'package:quickstock/features/auth/presentation/screens/email_confirmation_screen.dart';
import 'package:quickstock/features/auth/presentation/screens/login_screen.dart';
import 'package:quickstock/features/customer/presentation/screens/customer_storefront_screen.dart';
import 'package:quickstock/features/delivery/presentation/screens/driver_dashboard_screen.dart';
import 'package:quickstock/features/warehouse/presentation/screens/warehouse_floor_screen.dart';

class _StubAuthStateNotifier extends AuthStateNotifier {
  final UserRole initialRole;

  _StubAuthStateNotifier(this.initialRole);

  @override
  Future<UserRole> build() async => initialRole;
}

class _ChallengeAuthRepository extends AuthRepository {
  const _ChallengeAuthRepository();

  @override
  Future<SignInResult> signIn(String email, String password) async {
    return const SignInResult(
      isSignedIn: false,
      nextStep: AuthNextSignInStep(
        signInStep: AuthSignInStep.confirmSignInWithNewPassword,
      ),
    );
  }
}

void main() {
  group('Deliverable A: UserRole Domain & Claims Resolution', () {
    const authRepo = AuthRepository();

    test(
      'Cognito group strings map accurately to UserRole enum values',
      () {
        expect(
          authRepo.resolveRoleFromGroups(['Admins']),
          equals(UserRole.admin),
        );
        expect(
          authRepo.resolveRoleFromGroups(['Managers']),
          equals(UserRole.manager),
        );
        expect(
          authRepo.resolveRoleFromGroups(['Workers']),
          equals(UserRole.worker),
        );
        expect(
          authRepo.resolveRoleFromGroups(['Drivers']),
          equals(UserRole.driver),
        );
        expect(
          authRepo.resolveRoleFromGroups(['Support']),
          equals(UserRole.support),
        );
        expect(
          authRepo.resolveRoleFromGroups(['Customers']),
          equals(UserRole.customer),
        );
        // Authenticated users with no matching staff group default to customer
        expect(
          authRepo.resolveRoleFromGroups(const []),
          equals(UserRole.customer),
        );
      },
    );

    test(
      'Unauthenticated session resolves to UserRole.guest',
      () async {
        final role = await authRepo.getCurrentUserRole();
        expect(role, equals(UserRole.guest));
      },
    );

    test(
      'UserRole helper getters (isStaff, canManageInventory, isDriver, isCustomer, isSupport)',
      () {
        // admin
        expect(UserRole.admin.isStaff, isTrue);
        expect(UserRole.admin.canManageInventory, isTrue);
        expect(UserRole.admin.isDriver, isFalse);
        expect(UserRole.admin.isCustomer, isFalse);
        expect(UserRole.admin.isSupport, isFalse);

        // manager
        expect(UserRole.manager.isStaff, isTrue);
        expect(UserRole.manager.canManageInventory, isTrue);
        expect(UserRole.manager.isDriver, isFalse);
        expect(UserRole.manager.isCustomer, isFalse);
        expect(UserRole.manager.isSupport, isFalse);

        // worker
        expect(UserRole.worker.isStaff, isTrue);
        expect(UserRole.worker.canManageInventory, isFalse);
        expect(UserRole.worker.isDriver, isFalse);
        expect(UserRole.worker.isCustomer, isFalse);
        expect(UserRole.worker.isSupport, isFalse);

        // driver
        expect(UserRole.driver.isStaff, isTrue);
        expect(UserRole.driver.canManageInventory, isFalse);
        expect(UserRole.driver.isDriver, isTrue);
        expect(UserRole.driver.isCustomer, isFalse);
        expect(UserRole.driver.isSupport, isFalse);

        // support
        expect(UserRole.support.isStaff, isTrue);
        expect(UserRole.support.canManageInventory, isFalse);
        expect(UserRole.support.isDriver, isFalse);
        expect(UserRole.support.isCustomer, isFalse);
        expect(UserRole.support.isSupport, isTrue);

        // customer
        expect(UserRole.customer.isStaff, isFalse);
        expect(UserRole.customer.canManageInventory, isFalse);
        expect(UserRole.customer.isDriver, isFalse);
        expect(UserRole.customer.isCustomer, isTrue);
        expect(UserRole.customer.isSupport, isFalse);

        // guest
        expect(UserRole.guest.isStaff, isFalse);
        expect(UserRole.guest.canManageInventory, isFalse);
        expect(UserRole.guest.isDriver, isFalse);
        expect(UserRole.guest.isCustomer, isTrue);
        expect(UserRole.guest.isSupport, isFalse);
      },
    );
  });

  group('Deliverable B: AuthGatekeeper Route Mapping', () {
    late AppDatabase testDb;

    setUp(() {
      testDb = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await testDb.close();
    });

    Future<void> pumpGatekeeperWithRole(
      WidgetTester tester,
      UserRole role,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            authStateProvider.overrideWith(() => _StubAuthStateNotifier(role)),
          ],
          child: const MaterialApp(
            home: AuthGatekeeper(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> disposeGatekeeperTree(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    }

    testWidgets(
      'Emitting UserRole.driver renders DriverDashboardScreen',
      (tester) async {
        await pumpGatekeeperWithRole(tester, UserRole.driver);
        expect(find.byType(DriverDashboardScreen), findsOneWidget);
        await disposeGatekeeperTree(tester);
      },
    );

    testWidgets(
      'Emitting UserRole.worker renders WarehouseFloorScreen',
      (tester) async {
        await pumpGatekeeperWithRole(tester, UserRole.worker);
        expect(find.byType(WarehouseFloorScreen), findsOneWidget);
        await disposeGatekeeperTree(tester);
      },
    );

    testWidgets(
      'Emitting UserRole.admin renders AdminDashboardScreen',
      (tester) async {
        await pumpGatekeeperWithRole(tester, UserRole.admin);
        expect(find.byType(AdminDashboardScreen), findsOneWidget);
        await disposeGatekeeperTree(tester);
      },
    );

    testWidgets(
      'Emitting UserRole.manager renders AdminDashboardScreen',
      (tester) async {
        await pumpGatekeeperWithRole(tester, UserRole.manager);
        expect(find.byType(AdminDashboardScreen), findsOneWidget);
        await disposeGatekeeperTree(tester);
      },
    );

    testWidgets(
      'Emitting UserRole.customer renders CustomerStorefrontScreen',
      (tester) async {
        await pumpGatekeeperWithRole(tester, UserRole.customer);
        expect(find.byType(CustomerStorefrontScreen), findsOneWidget);
        await disposeGatekeeperTree(tester);
      },
    );

    testWidgets(
      'Emitting UserRole.guest renders CustomerStorefrontScreen',
      (tester) async {
        await pumpGatekeeperWithRole(tester, UserRole.guest);
        expect(find.byType(CustomerStorefrontScreen), findsOneWidget);
        await disposeGatekeeperTree(tester);
      },
    );
  });

  group('Deliverable C: Login Screen & Temporary Password Challenge', () {
    testWidgets(
      'LoginScreen renders Customer Sign In and Staff Portal controls and triggers Set New Password challenge modal',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                const _ChallengeAuthRepository(),
              ),
            ],
            child: const MaterialApp(
              home: LoginScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify both portal controls exist
        expect(find.text('Customer Sign In'), findsOneWidget);
        expect(find.text('Staff Portal'), findsOneWidget);

        // Switch to Staff Portal
        await tester.tap(find.text('Staff Portal'));
        await tester.pumpAndSettle();

        expect(find.text('Sign In to Staff Portal'), findsOneWidget);

        // Enter staff credentials and submit
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email Address'),
          'driver@quickstock.internal',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'TempPass123!',
        );

        final staffSignInButton = find.text('Sign In to Staff Portal');
        await tester.ensureVisible(staffSignInButton);
        await tester.pumpAndSettle();
        await tester.tap(staffSignInButton);
        await tester.pumpAndSettle();

        // Verify permanent password reset challenge modal appears
        expect(find.text('Set New Password'), findsOneWidget);
        expect(
          find.textContaining('Temporary password detected'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(TextFormField, 'New Permanent Password'),
          findsOneWidget,
        );
        expect(find.text('Confirm New Password'), findsOneWidget);
      },
    );
  });

  group('Deliverable D: Customer Self-Registration & Confirmation Code', () {
    testWidgets(
      'CustomerRegisterScreen validates form inputs and transitions to EmailConfirmationScreen with 6-digit confirmation code field',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: CustomerRegisterScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Trigger validation on empty fields
        final createAccountButton = find.widgetWithText(
          FilledButton,
          'Create Account',
        );
        await tester.ensureVisible(createAccountButton);
        await tester.tap(createAccountButton);
        await tester.pumpAndSettle();

        expect(find.text('Please enter your full name'), findsOneWidget);
        expect(find.text('Please enter your email'), findsOneWidget);
        expect(find.text('Please enter a password'), findsOneWidget);

        // 2. Fill valid registration inputs
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Full Name'),
          'Jane Doe',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email Address'),
          'jane.doe@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'SecurePass123!',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirm Password'),
          'SecurePass123!',
        );

        await tester.ensureVisible(createAccountButton);
        await tester.tap(createAccountButton);
        await tester.pumpAndSettle();

        // 3. Verify transition to EmailConfirmationScreen with 6-digit OTP field
        expect(find.byType(EmailConfirmationScreen), findsOneWidget);
        expect(find.text('Confirm Your Email'), findsOneWidget);
        expect(find.textContaining('jane.doe@example.com'), findsOneWidget);

        final codeFieldFinder = find.widgetWithText(
          TextFormField,
          'Confirmation Code',
        );
        expect(codeFieldFinder, findsOneWidget);

        // Verify 6-digit validation on EmailConfirmationScreen
        await tester.enterText(codeFieldFinder, '123');
        await tester.tap(find.text('Verify & Complete'));
        await tester.pumpAndSettle();
        expect(
          find.text('Please enter the 6-digit confirmation code'),
          findsOneWidget,
        );
      },
    );
  });
}
