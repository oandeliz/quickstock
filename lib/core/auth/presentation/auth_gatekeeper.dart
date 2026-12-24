import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/data/role_storage.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:quickstock/features/customer/presentation/screens/customer_storefront_screen.dart';
import 'package:quickstock/features/delivery/presentation/screens/driver_dashboard_screen.dart';
import 'package:quickstock/features/navigation/presentation/screens/dev_role_shell.dart';
import 'package:quickstock/features/warehouse/presentation/screens/worker_floor_screen.dart';

/// Reactive root gatekeeper that observes [authStateProvider] and renders
/// the appropriate dashboard screen based on resolved [UserRole].
class AuthGatekeeper extends ConsumerStatefulWidget {
  const AuthGatekeeper({super.key});

  @override
  ConsumerState<AuthGatekeeper> createState() => _AuthGatekeeperState();
}

class _AuthGatekeeperState extends ConsumerState<AuthGatekeeper> {
  static const bool _enableRoleSwitcher =
      bool.fromEnvironment('ENABLE_ROLE_SWITCHER');

  @override
  Widget build(BuildContext context) {
    if ((kDebugMode || _enableRoleSwitcher) && !isFlutterTest) {
      return const DevRoleShell();
    }

    final s = ref.watch(appStringsProvider);
    final authState = ref.watch(authStateProvider);

    return authState.when(
      loading: () => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.inventory_2,
                  size: 56,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'QuickStock',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 16),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(height: 12),
              Text(
                s.tr(
                  es: 'Verificando sesión de autenticación...',
                  en: 'Resolving user authentication session...',
                ),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
      error: (error, _) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 56,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  s.tr(
                    es: 'Error de Autenticación',
                    en: 'Authentication Error',
                  ),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => ref.refresh(authStateProvider),
                  icon: const Icon(Icons.refresh),
                  label: Text(
                    s.tr(es: 'Reintentar Sesión', en: 'Retry Session'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (role) {
        return switch (role) {
          UserRole.guest ||
          UserRole.customer =>
            const CustomerStorefrontScreen(),
          UserRole.driver => const DriverDashboardScreen(),
          UserRole.worker => const WorkerFloorScreen(),
          UserRole.admin ||
          UserRole.manager ||
          UserRole.support =>
            const AdminDashboardScreen(),
        };
      },
    );
  }
}
