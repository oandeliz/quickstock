import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:quickstock/features/customer/presentation/screens/customer_storefront_screen.dart';
import 'package:quickstock/features/delivery/presentation/screens/driver_dashboard_screen.dart';
import 'package:quickstock/features/warehouse/presentation/screens/warehouse_floor_screen.dart';

class DevRoleShell extends ConsumerStatefulWidget {
  const DevRoleShell({super.key});

  @override
  ConsumerState<DevRoleShell> createState() => _DevRoleShellState();
}

class _DevRoleShellState extends ConsumerState<DevRoleShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    CustomerStorefrontScreen(),
    DriverDashboardScreen(),
    WarehouseFloorScreen(),
    AdminDashboardScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);

    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.storefront_outlined),
            selectedIcon: const Icon(Icons.storefront),
            label: s.tr(es: 'Cliente', en: 'Customer'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.local_shipping_outlined),
            selectedIcon: const Icon(Icons.local_shipping),
            label: s.tr(es: 'Conductor', en: 'Driver'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.warehouse_outlined),
            selectedIcon: const Icon(Icons.warehouse),
            label: s.tr(es: 'Almacén', en: 'Warehouse'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: const Icon(Icons.admin_panel_settings),
            label: s.tr(es: 'Admin', en: 'Admin'),
          ),
        ],
      ),
    );
  }
}
