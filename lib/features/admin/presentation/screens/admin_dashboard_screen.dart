import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/admin/data/team_invitation_service.dart';
import 'package:quickstock/features/chat/data/chat_repository.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_inbox_screen.dart';
import 'package:quickstock/features/inventory/presentation/providers/inventory_notifier.dart';
import 'package:quickstock/features/orders/presentation/providers/order_notifier.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  void _showAddProductModal(BuildContext context, AppStrings s) {
    final titleCtrl = TextEditingController();
    final skuCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final stockCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 20,
            right: 20,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.tr(es: 'Agregar Nuevo Producto', en: 'Add New Product'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(
                  labelText: s.tr(
                    es: 'Nombre del Producto',
                    en: 'Product Title',
                  ),
                  border: const OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: skuCtrl,
                decoration: InputDecoration(
                  labelText: s.tr(es: 'SKU (Opcional)', en: 'SKU (Optional)'),
                  border: const OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.characters,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: s.tr(es: 'Precio', en: 'Price'),
                        prefixText: '\$',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: stockCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'Inventario Inicial',
                          en: 'Initial Stock',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: s.tr(es: 'Descripción', en: 'Description'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () {
                  final title = titleCtrl.text.trim();
                  final price = double.tryParse(priceCtrl.text) ?? 0.0;
                  final stock = int.tryParse(stockCtrl.text) ?? 0;
                  final desc = descCtrl.text.trim();

                  if (title.isNotEmpty) {
                    ref.read(inventoryNotifierProvider.notifier).addNewProduct(
                          title: title,
                          price: price,
                          stockCount: stock,
                          description: desc.isEmpty ? null : desc,
                        );
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          s.tr(
                            es: '$title agregado al catálogo.',
                            en: '$title added to catalog.',
                          ),
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.add),
                label: Text(
                  s.tr(es: 'Guardar Producto', en: 'Save Product'),
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  void _showInviteTeamModal(BuildContext context, AppStrings s) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    String selectedRole = 'Manager';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(
                s.tr(
                  es: 'Invitar Miembro del Equipo',
                  en: 'Invite Team Member',
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'Nombre Completo',
                          en: 'Full Name',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: s.tr(
                          es: 'Correo de Trabajo',
                          en: 'Work Email',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedRole,
                      decoration: InputDecoration(
                        labelText: s.tr(es: 'Rol', en: 'Role'),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'Manager',
                          child: Text(s.tr(es: 'Gerente', en: 'Manager')),
                        ),
                        DropdownMenuItem(
                          value: 'Warehouse Worker',
                          child: Text(
                            s.tr(
                              es: 'Operador de Almacén',
                              en: 'Warehouse Worker',
                            ),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Worker',
                          child: Text(
                            s.tr(
                              es: 'Trabajador de Piso (Worker)',
                              en: 'Worker',
                            ),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'Driver',
                          child: Text(s.tr(es: 'Conductor', en: 'Driver')),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setStateDialog(() => selectedRole = val);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.blue.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: Colors.blue,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.tr(
                                es: 'El colaborador recibirá un correo con su contraseña temporal de acceso.',
                                en: 'The employee will receive an email with their temporary sign-in password.',
                              ),
                              style: TextStyle(
                                color: Colors.blue.shade900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(s.tr(es: 'Cancelar', en: 'Cancel')),
                ),
                FilledButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    final email = emailCtrl.text.trim();
                    if (name.isEmpty || email.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            s.tr(
                              es: 'Por favor ingresa nombre y correo.',
                              en: 'Please enter both name and email.',
                            ),
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(context);
                    await ref.read(teamMembersProvider.notifier).inviteMember(
                          name: name,
                          email: email,
                          role: selectedRole,
                        );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            s.tr(
                              es: 'Correo de invitación enviado a $email con credenciales temporales.',
                              en: 'Invitation email sent to $email with temporary sign-in credentials.',
                            ),
                          ),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  },
                  child: Text(
                    s.tr(es: 'Enviar Invitación', en: 'Send Invite'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(inventoryNotifierProvider);
    final lowStock = ref.watch(lowStockProductsProvider);
    final ordersAsync = ref.watch(orderNotifierProvider);
    final teamMembers = ref.watch(teamMembersProvider);
    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);

    double totalValuation = 0.0;
    int activeSkus = 0;
    if (productsAsync.valueOrNull != null) {
      activeSkus = productsAsync.valueOrNull!.length;
      for (final p in productsAsync.valueOrNull!) {
        totalValuation += (p.price * p.stockCount);
      }
    }

    final pendingDeliveries = ordersAsync.valueOrNull?.length ?? 0;
    final unreadMessages = ref.watch(unreadChatCountProvider);

    void openStoreMessages() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const ChatInboxScreen(overrideRole: UserRole.admin),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Text(
          s.tr(es: 'Panel de Administración', en: 'Admin Dashboard'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple.shade900,
        foregroundColor: Colors.white,
        actions: [
          const LanguageToggleButton(lightForeground: true),
          IconButton(
            tooltip: s.tr(es: 'Mensajes de la Tienda', en: 'Store Messages'),
            onPressed: openStoreMessages,
            icon: Badge(
              isLabelVisible: unreadMessages > 0,
              label: Text('$unreadMessages'),
              child: const Icon(Icons.forum_outlined),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: openStoreMessages,
        backgroundColor: Colors.deepPurple.shade800,
        foregroundColor: Colors.white,
        icon: Badge(
          isLabelVisible: unreadMessages > 0,
          label: Text('$unreadMessages'),
          child: const Icon(Icons.chat_bubble_outline),
        ),
        label: Text(
          s.tr(es: 'Mensajes de Tienda', en: 'Store Messages'),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.tr(es: 'Métricas del Negocio', en: 'Business Metrics'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.5,
              children: [
                _buildMetricCard(
                  context,
                  s.tr(es: 'Valoración Total', en: 'Total Valuation'),
                  '\$${totalValuation.toStringAsFixed(2)}',
                  Icons.attach_money,
                  Colors.green,
                ),
                _buildMetricCard(
                  context,
                  s.tr(es: 'SKUs Activos', en: 'Active SKUs'),
                  '$activeSkus',
                  Icons.inventory,
                  Colors.blue,
                ),
                _buildMetricCard(
                  context,
                  s.tr(es: 'Stock Bajo', en: 'Low Stock Items'),
                  '${lowStock.length}',
                  Icons.warning_amber_rounded,
                  Colors.orange,
                ),
                _buildMetricCard(
                  context,
                  s.tr(es: 'Entregas Pendientes', en: 'Pending Deliveries'),
                  '$pendingDeliveries',
                  Icons.local_shipping,
                  Colors.purple,
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  s.tr(es: 'Gestión de Catálogo', en: 'Catalog Management'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showAddProductModal(context, s),
                  icon: const Icon(Icons.add),
                  label: Text(
                    s.tr(es: 'Agregar Producto', en: 'Add Product'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.inventory_2,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                title: Text(
                  s.tr(es: 'Ver Catálogo Completo', en: 'View Full Catalog'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  s.tr(
                    es: '$activeSkus artículos registrados en base de datos',
                    en: '$activeSkus items tracked in database',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        s.tr(
                          es: 'Abriendo vista de catálogo completo',
                          en: 'Navigate to full catalog view',
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  s.tr(es: 'Gestión de Equipo', en: 'Team Management'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showInviteTeamModal(context, s),
                  icon: const Icon(Icons.person_add),
                  label: Text(
                    s.tr(es: 'Invitar Miembro', en: 'Invite Member'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: teamMembers.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  return _buildTeamMemberTile(teamMembers[index], s);
                },
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.3), width: 1.5),
      ),
      color: color.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: color.withValues(alpha: 0.8),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamMemberTile(TeamMember member, AppStrings s) {
    final roleColor = switch (member.role.toLowerCase()) {
      'manager' => Colors.deepPurple,
      'driver' => Colors.green,
      'warehouse worker' || 'worker' => Colors.orange,
      _ => Colors.blue,
    };

    final isPending = member.status == TeamMemberStatus.pendingInvite;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: roleColor.withValues(alpha: 0.1),
        child: Text(
          member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
          style: TextStyle(color: roleColor, fontWeight: FontWeight.bold),
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              member.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isPending) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.amber.shade400),
              ),
              child: Text(
                s.tr(es: 'Invitación Pendiente', en: 'Pending Invite'),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber.shade900,
                ),
              ),
            ),
          ],
        ],
      ),
      subtitle: Text(
        '${member.email} • ${isPending ? s.tr(es: "Invitado", en: "Invited") : s.tr(es: "Activo", en: "Active")}',
        style: TextStyle(
          color: isPending ? Colors.amber.shade900 : Colors.grey.shade600,
          fontSize: 12,
        ),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: roleColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          s.translateTeamRole(member.role),
          style: TextStyle(
            color: roleColor,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
