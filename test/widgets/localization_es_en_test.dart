import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:quickstock/features/auth/presentation/screens/login_screen.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:quickstock/features/customer/presentation/screens/customer_storefront_screen.dart';

void main() {
  group('Latin American Spanish (ES) & English (EN) Localization Tests', () {
    late AppDatabase testDb;

    setUp(() {
      testDb = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await testDb.close();
    });

    test(
      'AppStrings translates seeded catalog titles, descriptions, chat titles, and messages to Spanish',
      () {
        const esStrings = AppStrings(AppLanguage.es);
        expect(
          esStrings.translateProductTitle('Industrial Barcode Scanner Pro'),
          'Escáner Industrial de Código de Barras Pro',
        );
        expect(
          esStrings.translateChannelTitle(
            'Order #1001 • Active Delivery Transit',
          ),
          'Pedido #1001 • Entrega Activa en Ruta',
        );
        expect(
          esStrings.translateTeamRole('Warehouse Worker'),
          'Operador de Almacén',
        );
      },
    );

    testWidgets(
      'LanguageToggleButton switches CustomerStorefrontScreen between Spanish (ES) and English (EN)',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
          ],
        );
        addTearDown(container.dispose);

        // Set language to Spanish (ES)
        container
            .read(appLanguageProvider.notifier)
            .setLanguage(AppLanguage.es);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: CustomerStorefrontScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify Spanish storefront UI
        expect(find.text('Tienda Principal QuickStock'), findsOneWidget);
        expect(find.text('Mensaje a Tienda'), findsOneWidget);
        expect(find.text('Ingresar / Registro'), findsOneWidget);
        expect(find.text('ES'), findsOneWidget);

        // Tap LanguageToggleButton to switch to English (EN)
        await tester.tap(find.byType(LanguageToggleButton));
        await tester.pumpAndSettle();

        expect(find.text('QuickStock Flagship Store'), findsOneWidget);
        expect(find.text('Message Store'), findsOneWidget);
        expect(find.text('Sign In / Register'), findsOneWidget);
        expect(find.text('EN'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
      },
    );

    testWidgets(
      'LoginScreen, AdminDashboardScreen, and ChatInboxScreen render in Spanish when AppLanguage.es is active',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
          ],
        );
        addTearDown(container.dispose);

        container
            .read(appLanguageProvider.notifier)
            .setLanguage(AppLanguage.es);

        // 1. LoginScreen in Spanish
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: LoginScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Iniciar Sesión'), findsOneWidget);
        expect(find.text('Acceso Clientes'), findsOneWidget);
        expect(find.text('Portal de Personal'), findsOneWidget);
        expect(find.text('Ingresar como Cliente'), findsOneWidget);

        // 2. AdminDashboardScreen in Spanish
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: AdminDashboardScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Panel de Administración'), findsOneWidget);
        expect(find.text('Métricas del Negocio'), findsOneWidget);
        expect(find.text('Agregar Producto'), findsOneWidget);
        expect(find.text('Invitar Miembro'), findsOneWidget);

        // 3. ChatInboxScreen in Spanish
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: ChatInboxScreen(overrideRole: UserRole.admin),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Centro de Mensajes de la Tienda'), findsOneWidget);
        expect(find.text('Consultas de Clientes'), findsOneWidget);
        expect(find.text('Conductores en Ruta'), findsOneWidget);
        expect(find.text('Sala del Personal'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
      },
    );
  });
}
