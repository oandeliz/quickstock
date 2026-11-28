import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/chat/data/chat_repository.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:quickstock/features/delivery/presentation/widgets/delivery_scanner_view.dart';
import 'package:quickstock/features/orders/presentation/providers/order_notifier.dart';
import 'package:quickstock/features/settings/presentation/screens/settings_screen.dart';

class DriverDashboardScreen extends ConsumerStatefulWidget {
  const DriverDashboardScreen({super.key});

  @override
  ConsumerState<DriverDashboardScreen> createState() =>
      _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends ConsumerState<DriverDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openScanner(String orderId) async {
    final s = ref.read(appStringsProvider);
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.85,
          child: DeliveryScannerView(orderId: orderId),
        ),
      ),
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.tr(
              es: '¡Entrega verificada con éxito! Movido a paradas completadas.',
              en: 'Delivery successful! Moved to completed stops.',
            ),
          ),
        ),
      );
    }
  }

  void _openTransitChat(OrdersTableData order, AppStrings s) {
    final customerLabel = order.customerId == 'GUEST'
        ? s.tr(es: 'Cliente Invitado', en: 'Guest Customer')
        : order.customerId;
    final channel = ref
        .read(chatRepositoryProvider)
        .openOrCreateDriverTransitChannel(
          orderId: order.id,
          customerLabel: customerLabel,
        );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatConversationScreen(channel: channel),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingOrdersAsync = ref.watch(orderNotifierProvider);
    final completedOrdersAsync = ref.watch(completedOrdersProvider);
    final unreadChatCount = ref.watch(unreadChatCountProvider);
    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);

    final pendingCount = pendingOrdersAsync.valueOrNull?.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.tr(es: 'Panel de Conductor', en: 'Driver Dashboard'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          const LanguageToggleButton(),
          IconButton(
            tooltip: s.tr(
              es: 'Chat de Conductor y Equipo',
              en: 'Driver & Team Chat',
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      const ChatInboxScreen(overrideRole: UserRole.driver),
                ),
              );
            },
            icon: Badge(
              isLabelVisible: unreadChatCount > 0,
              label: Text('$unreadChatCount'),
              child: const Icon(Icons.forum_outlined),
            ),
          ),
          IconButton(
            tooltip: s.tr(es: 'Configuración', en: 'Settings'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SettingsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.settings_outlined),
          ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green),
            ),
            child: Row(
              children: [
                const Icon(Icons.circle, size: 10, color: Colors.green),
                const SizedBox(width: 6),
                Text(
                  s.tr(es: 'En Línea / En Ruta', en: 'Online / On Route'),
                  style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: theme.colorScheme.primary,
          tabs: [
            Tab(
              text: s.tr(
                es: 'Paradas Activas ($pendingCount)',
                en: 'Active Stops ($pendingCount)',
              ),
            ),
            Tab(
              text: s.tr(
                es: 'Paradas Completadas',
                en: 'Completed Stops',
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            color: Colors.amber.shade100,
            child: Row(
              children: [
                Icon(
                  Icons.offline_bolt,
                  color: Colors.amber.shade900,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.tr(
                      es: 'Modo sin Conexión Activo: Los escaneos se guardan localmente si pierdes señal móvil.',
                      en: 'Offline Mode Active: Scans are saved locally if you lose cellular connection.',
                    ),
                    style: TextStyle(
                      color: Colors.amber.shade900,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildActiveStops(pendingOrdersAsync, s),
                _buildCompletedStops(completedOrdersAsync, s),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveStops(
    AsyncValue<List<OrdersTableData>> asyncOrders,
    AppStrings s,
  ) {
    return asyncOrders.when(
      data: (orders) {
        if (orders.isEmpty) {
          return Center(
            child: Text(
              s.tr(
                es: 'No hay entregas activas. ¡Estás al día! 🎉',
                en: 'No active deliveries. You\'re all caught up! 🎉',
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: orders.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final order = orders[index];
            final shortId = order.id.split('_').last;
            return Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.tr(
                            es: 'Pedido #$shortId',
                            en: 'Order #$shortId',
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            s.tr(es: 'Pendiente', en: 'Pending'),
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.person, size: 16, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(
                          order.customerId == 'GUEST'
                              ? s.tr(
                                  es: 'Cliente Invitado',
                                  en: 'Guest Customer',
                                )
                              : order.customerId,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.location_on,
                          size: 16,
                          color: Colors.grey,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            s.tr(
                              es: 'Av. Ruta de Entrega 123, Ciudad Logística',
                              en: '123 Delivery Route Ave, Logistics City, CA 90210',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openTransitChat(order, s),
                            icon: const Icon(
                              Icons.chat_bubble_outline,
                              size: 18,
                            ),
                            label: Text(
                              s.tr(es: 'Chat en Ruta', en: 'Transit Chat'),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _openScanner(order.id),
                            icon: const Icon(Icons.qr_code_scanner),
                            label: Text(
                              s.tr(
                                es: 'Verificar Entrega',
                                en: 'Verify Drop-off',
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildCompletedStops(
    AsyncValue<List<OrdersTableData>> asyncOrders,
    AppStrings s,
  ) {
    return asyncOrders.when(
      data: (orders) {
        if (orders.isEmpty) {
          return Center(
            child: Text(
              s.tr(
                es: 'Aún no hay entregas completadas.',
                en: 'No completed deliveries yet.',
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: orders.length,
          separatorBuilder: (_, _) => const Divider(),
          itemBuilder: (context, index) {
            final order = orders[index];
            final shortId = order.id.split('_').last;
            return ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.green,
                child: Icon(Icons.check, color: Colors.white),
              ),
              title: Text(
                s.tr(es: 'Pedido #$shortId', en: 'Order #$shortId'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                s.tr(
                  es: 'Entregado con éxito',
                  en: 'Delivered successfully',
                ),
              ),
              trailing: Text(
                '\$${order.totalAmount.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text('Error: $e')),
    );
  }
}
