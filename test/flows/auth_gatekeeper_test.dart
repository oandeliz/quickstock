import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/auth/presentation/auth_gatekeeper.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/features/customer/presentation/screens/customer_storefront_screen.dart';
import 'package:quickstock/features/delivery/presentation/screens/driver_dashboard_screen.dart';
import 'package:quickstock/features/warehouse/presentation/screens/warehouse_floor_screen.dart';

class _MockAuthStateNotifier extends AuthStateNotifier {
  _MockAuthStateNotifier(this.mockState);

  final AsyncValue<UserRole> mockState;

  @override
  Future<UserRole> build() async {
    state = mockState;
    return mockState.requireValue;
  }
}

void main() {
  group('AuthGatekeeper Flow & Role Routing Tests', () {
    late AppDatabase testDb;

    setUp(() {
      testDb = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await testDb.close();
    });

    Future<void> pumpGatekeeper(
      WidgetTester tester,
      AsyncValue<UserRole> authState,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            authStateProvider.overrideWith(
              () => _MockAuthStateNotifier(authState),
            ),
          ],
          child: const MaterialApp(
            home: AuthGatekeeper(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> unmountGatekeeper(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    }

    testWidgets(
      'Mounts DriverDashboardScreen when authStateProvider returns AsyncData(UserRole.driver)',
      (tester) async {
        await pumpGatekeeper(tester, const AsyncData(UserRole.driver));
        expect(find.byType(DriverDashboardScreen), findsOneWidget);
        await unmountGatekeeper(tester);
      },
    );

    testWidgets(
      'Mounts WarehouseFloorScreen when authStateProvider returns AsyncData(UserRole.worker)',
      (tester) async {
        await pumpGatekeeper(tester, const AsyncData(UserRole.worker));
        expect(find.byType(WarehouseFloorScreen), findsOneWidget);
        await unmountGatekeeper(tester);
      },
    );

    testWidgets(
      'Mounts CustomerStorefrontScreen when authStateProvider returns AsyncData(UserRole.customer)',
      (tester) async {
        await pumpGatekeeper(tester, const AsyncData(UserRole.customer));
        expect(find.byType(CustomerStorefrontScreen), findsOneWidget);
        await unmountGatekeeper(tester);
      },
    );
  });
}

