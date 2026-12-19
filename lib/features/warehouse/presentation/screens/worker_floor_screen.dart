import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/inventory/domain/customization_zone_spec.dart';
import 'package:quickstock/features/inventory/presentation/providers/inventory_notifier.dart';
import 'package:quickstock/features/inventory/presentation/widgets/product_media_thumbnail.dart';
import 'package:quickstock/features/orders/presentation/providers/order_notifier.dart';
import 'package:quickstock/features/settings/presentation/screens/settings_screen.dart';

typedef WarehouseFloorScreen = WorkerFloorScreen;

class WorkerFloorScreen extends ConsumerStatefulWidget {
  const WorkerFloorScreen({
    super.key,
    this.storeId = 'store_default',
  });

  final String storeId;

  @override
  ConsumerState<WorkerFloorScreen> createState() => _WorkerFloorScreenState();
}

class _WorkerFloorScreenState extends ConsumerState<WorkerFloorScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final Map<String, String> _selectedVariantByProduct = {};
  final Set<String> _expandedProductIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showOverrideModal(
    BuildContext context,
    ProductsTableData product,
    AppStrings s, {
    ProductVariant? activeVariant,
  }) {
    final initialCount = activeVariant?.stockCount ?? product.stockCount;
    final TextEditingController countController =
        TextEditingController(text: initialCount.toString());
    String selectedReason = 'Received shipment';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 20,
                right: 20,
                top: 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.tr(
                      es: 'Ajuste Manual de Inventario',
                      en: 'Manual Stock Override',
                    ),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    activeVariant != null
                        ? '${s.tr(es: "Artículo", en: "Item")}: ${s.translateProductTitle(product.title)} (${activeVariant.size})'
                        : '${s.tr(es: "Artículo", en: "Item")}: ${s.translateProductTitle(product.title)}',
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: countController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: s.tr(
                        es: 'Nueva Cantidad en Stock',
                        en: 'New Stock Count',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: selectedReason,
                    decoration: InputDecoration(
                      labelText: s.tr(
                        es: 'Motivo del Ajuste',
                        en: 'Override Reason',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'Received shipment',
                        child: Text(
                          s.tr(
                            es: 'Recepción de mercancía',
                            en: 'Received shipment',
                          ),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'Damaged goods',
                        child: Text(
                          s.tr(
                            es: 'Mercancía dañada',
                            en: 'Damaged goods',
                          ),
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'Audit correction',
                        child: Text(
                          s.tr(
                            es: 'Corrección de auditoría',
                            en: 'Audit correction',
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setStateModal(() => selectedReason = val);
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () {
                      final newCount =
                          int.tryParse(countController.text) ?? initialCount;
                      ref
                          .read(inventoryNotifierProvider.notifier)
                          .updateStock(
                            product.id,
                            newCount,
                            variantId: activeVariant?.id,
                          );
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            s.tr(
                              es: 'Inventario actualizado.',
                              en: 'Stock updated. Reason: $selectedReason',
                            ),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.save),
                    label: Text(
                      s.tr(es: 'Confirmar Ajuste', en: 'Confirm Override'),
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(appStringsProvider);

    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: Text(
          s.tr(es: 'Operaciones de Almacén', en: 'Warehouse Operations'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.blueGrey.shade900,
        foregroundColor: Colors.white,
        actions: [
          const LanguageToggleButton(lightForeground: true),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: s.tr(
              es: 'Escanear Código de Barras',
              en: 'Quick Scan Barcode',
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    s.tr(
                      es: 'Abriendo escáner de códigos de barras...',
                      en: 'Barcode scanner opening...',
                    ),
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: s.tr(es: 'Configuración', en: 'Settings'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SettingsScreen(),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey.shade400,
          indicatorColor: Colors.amber,
          isScrollable: true,
          tabs: [
            Tab(text: s.tr(es: 'Inventario Activo', en: 'Active Inventory')),
            Tab(text: s.tr(es: 'Stock Bajo', en: 'Low Stock')),
            Tab(
              text: s.tr(
                es: 'Aprobaciones de Reabastecimiento',
                en: 'Restock Approvals',
              ),
            ),
            Tab(
              text: s.tr(es: 'Empaque de Salida', en: 'Outbound Packing'),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildInventoryList(theme, s, lowStockOnly: false),
          _buildInventoryList(theme, s, lowStockOnly: true),
          _buildRestockApprovals(theme, s),
          _buildOutboundPacking(theme, s),
        ],
      ),
    );
  }

  Widget _buildInventoryList(
    ThemeData theme,
    AppStrings s, {
    required bool lowStockOnly,
  }) {
    final allScoped = ref
        .watch(filteredProductsWithVariantsProvider)
        .where((entry) => entry.product.storeId == widget.storeId)
        .toList();
    final filtered = lowStockOnly
        ? allScoped.where((entry) {
            if (entry.variants.isNotEmpty) {
              return entry.variants.any((v) => v.stockCount <= v.minThreshold);
            }
            return entry.product.stockCount <= 5;
          }).toList()
        : allScoped;
    final mediaMap =
        ref.watch(productMediaMapProvider).valueOrNull ?? const {};

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: theme.colorScheme.surface,
          child: SearchBar(
            hintText: s.tr(
              es: 'Escanear o buscar SKU, código, nombre...',
              en: 'Scan or search SKU, barcode, title...',
            ),
            leading: const Icon(Icons.search),
            trailing: [
              IconButton(icon: const Icon(Icons.tune), onPressed: () {}),
            ],
            elevation: WidgetStateProperty.all(1),
            onChanged: (val) {
              ref.read(productSearchQueryProvider.notifier).update(val);
            },
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    lowStockOnly
                        ? s.tr(
                            es: 'Sin artículos con stock bajo.',
                            en: 'No low-stock items.',
                          )
                        : s.tr(
                            es: 'No se encontró inventario.',
                            en: 'No inventory found.',
                          ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = filtered[index];
                    final item = entry.product;
                    final itemMedia = mediaMap[item.id];
                    final itemVariants = entry.variants;
                    ProductVariant? selectedVariant;
                    if (itemVariants.isNotEmpty) {
                      final selectedId = _selectedVariantByProduct[item.id];
                      selectedVariant = itemVariants.firstWhere(
                        (v) => v.id == selectedId,
                        orElse: () => itemVariants.first,
                      );
                    }

                    final activeStock =
                        selectedVariant?.stockCount ?? item.stockCount;
                    final threshold = selectedVariant?.minThreshold ?? 5;
                    final isLowStock = itemVariants.isNotEmpty
                        ? itemVariants
                            .any((v) => v.stockCount <= v.minThreshold)
                        : activeStock <= threshold;
                    final isExpanded = _expandedProductIds.contains(item.id);

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ProductMediaThumbnail(
                                  mediaUrl: itemMedia?.mediaUrl,
                                  mediaType: itemMedia?.mediaType ?? 'image',
                                  width: 60,
                                  height: 60,
                                  borderRadius: 8,
                                  iconSize: 28,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.translateProductTitle(item.title),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        selectedVariant != null
                                            ? '${s.translateCategory(item.category)} • ${selectedVariant.sku} • ${selectedVariant.optionValue}'
                                            : '${s.translateCategory(item.category)} • SKU: ${(item.id.length > 8 ? item.id.substring(0, 8) : item.id).toUpperCase()}',
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 12,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                      if (isLowStock)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4.0),
                                          child: Text(
                                            s.tr(
                                              es: 'STOCK BAJO',
                                              en: 'LOW STOCK',
                                            ),
                                            style: TextStyle(
                                              color: theme.colorScheme.error,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove),
                                        color: theme
                                            .colorScheme.onPrimaryContainer,
                                        onPressed: () {
                                          if (activeStock > 0) {
                                            HapticFeedback.lightImpact();
                                            ref
                                                .read(
                                                  inventoryNotifierProvider
                                                      .notifier,
                                                )
                                                .updateStock(
                                                  item.id,
                                                  activeStock - 1,
                                                  variantId:
                                                      selectedVariant?.id,
                                                );
                                          }
                                        },
                                      ),
                                      Container(
                                        constraints:
                                            const BoxConstraints(minWidth: 40),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '$activeStock',
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: theme.colorScheme
                                                .onPrimaryContainer,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.add),
                                        color: theme
                                            .colorScheme.onPrimaryContainer,
                                        onPressed: () {
                                          HapticFeedback.lightImpact();
                                          ref
                                              .read(
                                                inventoryNotifierProvider
                                                    .notifier,
                                              )
                                              .updateStock(
                                                item.id,
                                                activeStock + 1,
                                                variantId: selectedVariant?.id,
                                              );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  icon: const Icon(Icons.edit_note),
                                  tooltip: s.tr(
                                    es: 'Ajuste Manual',
                                    en: 'Manual Override',
                                  ),
                                  onPressed: () => _showOverrideModal(
                                    context,
                                    item,
                                    s,
                                    activeVariant: selectedVariant,
                                  ),
                                ),
                                if (itemVariants.isNotEmpty)
                                  IconButton(
                                    icon: Icon(
                                      isExpanded
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                    ),
                                    tooltip: s.tr(
                                      es: 'Ver variantes',
                                      en: 'Toggle variants',
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        if (isExpanded) {
                                          _expandedProductIds.remove(item.id);
                                        } else {
                                          _expandedProductIds.add(item.id);
                                        }
                                      });
                                    },
                                  ),
                              ],
                            ),
                            if (itemVariants.isNotEmpty && isExpanded) ...[
                              const Divider(height: 20),
                              for (final variant in itemVariants)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${entry.effectiveVariantLabel}: ${variant.optionValue}',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: variant.stockCount <=
                                                        variant.minThreshold
                                                    ? theme.colorScheme.error
                                                    : null,
                                              ),
                                            ),
                                            Text(
                                              'SKU: ${variant.sku} • Min: ${variant.minThreshold}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey,
                                                fontFamily: 'monospace',
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                          size: 20,
                                        ),
                                        onPressed: variant.stockCount > 0
                                            ? () {
                                                HapticFeedback.lightImpact();
                                                ref
                                                    .read(
                                                      inventoryNotifierProvider
                                                          .notifier,
                                                    )
                                                    .updateStock(
                                                      item.id,
                                                      variant.stockCount - 1,
                                                      variantId: variant.id,
                                                    );
                                              }
                                            : null,
                                      ),
                                      SizedBox(
                                        width: 32,
                                        child: Text(
                                          '${variant.stockCount}',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.add_circle_outline,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          HapticFeedback.lightImpact();
                                          ref
                                              .read(
                                                inventoryNotifierProvider
                                                    .notifier,
                                              )
                                              .updateStock(
                                                item.id,
                                                variant.stockCount + 1,
                                                variantId: variant.id,
                                              );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRestockApprovals(ThemeData theme, AppStrings s) {
    final lowStock = ref.watch(lowStockProductsProvider);
    final lowStockVariants = ref.watch(lowStockVariantsProvider);

    if (lowStock.isEmpty && lowStockVariants.isEmpty) {
      return Center(
        child: Text(
          s.tr(
            es: 'Todo el inventario está en niveles óptimos. Sin aprobaciones pendientes.',
            en: 'All stocks are healthy. No pending approvals.',
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        ...lowStock.map((item) {
          return Card(
            child: ListTile(
              leading: const Icon(
                Icons.warning_amber_rounded,
                color: Colors.orange,
              ),
              title: Text(
                s.translateProductTitle(item.title),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                s.tr(
                  es: 'Stock Actual: ${item.stockCount}',
                  en: 'Current Stock: ${item.stockCount}',
                ),
              ),
              trailing: FilledButton.tonal(
                onPressed: () {
                  ref
                      .read(inventoryNotifierProvider.notifier)
                      .updateStock(item.id, item.stockCount + 50);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        s.tr(
                          es: '50 unidades aprobadas.',
                          en: 'Approved 50 units.',
                        ),
                      ),
                    ),
                  );
                },
                child: Text(s.tr(es: 'Aprobar +50', en: 'Approve +50')),
              ),
            ),
          );
        }),
        ...lowStockVariants.map((variant) {
          return Card(
            child: ListTile(
              leading: const Icon(
                Icons.checkroom_outlined,
                color: Colors.deepOrange,
              ),
              title: Text(
                '${variant.sku} • ${s.tr(es: "Talla", en: "Size")} ${variant.size}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                s.tr(
                  es: 'Stock de Talla: ${variant.stockCount} (Mín: ${variant.minThreshold})',
                  en: 'Variant Stock: ${variant.stockCount} (Min: ${variant.minThreshold})',
                ),
              ),
              trailing: FilledButton.tonal(
                onPressed: () {
                  ref
                      .read(inventoryNotifierProvider.notifier)
                      .updateVariantStock(variant.id, variant.stockCount + 25);
                },
                child: Text(s.tr(es: 'Reponer +25', en: 'Restock +25')),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildOutboundPacking(ThemeData theme, AppStrings s) {
    final pendingOrdersAsync = ref.watch(orderNotifierProvider);

    return pendingOrdersAsync.when(
      data: (orders) {
        if (orders.isEmpty) {
          return Center(
            child: Text(
              s.tr(
                es: 'No hay pedidos pendientes de empaque.',
                en: 'No outbound orders pending packing.',
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: orders.length,
          itemBuilder: (context, index) {
            final order = orders[index];
            final shortId = order.id.split('_').last;
            return Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.blue,
                  child: Icon(Icons.inventory, color: Colors.white),
                ),
                title: Text(
                  s.tr(es: 'Pedido #$shortId', en: 'Order #$shortId'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  s.tr(
                    es: 'Estado: Listo para Empacar',
                    en: 'Status: Ready to Pack',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showPrintTicketSheet(context, order, s),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text('Error: $e')),
    );
  }

  void _showPrintTicketSheet(
    BuildContext context,
    OrdersTableData order,
    AppStrings s,
  ) {
    final shortId = order.id.split('_').last;
    final checkedZones = <String>{};

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, scrollController) {
            return Consumer(
              builder: (context, sheetRef, _) {
                final theme = Theme.of(context);
                final itemsAsync =
                    sheetRef.watch(orderItemsForOrderProvider(order.id));
                return StatefulBuilder(
                  builder: (context, setSheetState) {
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                          child: Row(
                            children: [
                              const Icon(Icons.print_outlined),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.tr(
                                        es: 'Ticket de Impresión • Pedido #$shortId',
                                        en: 'Print Ticket • Order #$shortId',
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 17,
                                      ),
                                    ),
                                    Text(
                                      'Token: ${order.deliveryToken} • \$${order.totalAmount.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: theme
                                            .colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.pop(sheetCtx),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: itemsAsync.when(
                            loading: () => const Center(
                              child: CircularProgressIndicator(),
                            ),
                            error: (e, _) => Center(child: Text('Error: $e')),
                            data: (items) {
                              if (items.isEmpty) {
                                return Center(
                                  child: Text(
                                    s.tr(
                                      es: 'Sin artículos registrados en este pedido.',
                                      en: 'No line items recorded for this order.',
                                    ),
                                  ),
                                );
                              }
                              return ListView.separated(
                                controller: scrollController,
                                padding: const EdgeInsets.all(16),
                                itemCount: items.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, idx) {
                                  final item = items[idx];
                                  final customizations =
                                      SelectedZoneCustomization.decodeList(
                                    item.customizationsJson,
                                  );
                                  final zoneSpecs = sheetRef
                                          .watch(
                                            customizationZonesForProductProvider(
                                              item.productId,
                                            ),
                                          )
                                          .valueOrNull ??
                                      const <CustomizationZoneSpec>[];

                                  return Card(
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(
                                        color:
                                            theme.colorScheme.outlineVariant,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${item.quantity}x ${item.productTitle}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                              ),
                                              Chip(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                label: Text(
                                                  item.optionValue ??
                                                      'Standard',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (customizations.isNotEmpty) ...[
                                            const Divider(height: 16),
                                            Text(
                                              s.tr(
                                                es: 'Lista de Zonas a Imprimir',
                                                en: 'Zone Print Checklist',
                                              ),
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color:
                                                    theme.colorScheme.primary,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            for (final c in customizations) ...[
                                              Builder(
                                                builder: (context) {
                                                  final spec = zoneSpecs
                                                      .where(
                                                        (z) => z.id == c.zoneId,
                                                      )
                                                      .firstOrNull;
                                                  final checkKey =
                                                      '${item.id}_${c.zoneId}';
                                                  final isChecked = checkedZones
                                                      .contains(checkKey);
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                      bottom: 8,
                                                    ),
                                                    child: InkWell(
                                                      onTap: () {
                                                        setSheetState(() {
                                                          if (isChecked) {
                                                            checkedZones.remove(
                                                              checkKey,
                                                            );
                                                          } else {
                                                            checkedZones.add(
                                                              checkKey,
                                                            );
                                                          }
                                                        });
                                                      },
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        8,
                                                      ),
                                                      child: Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Icon(
                                                            isChecked
                                                                ? Icons
                                                                    .check_box
                                                                : Icons
                                                                    .check_box_outline_blank,
                                                            color: isChecked
                                                                ? Colors.green
                                                                : theme
                                                                    .colorScheme
                                                                    .onSurfaceVariant,
                                                          ),
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          if (spec
                                                                  ?.previewImageUrl !=
                                                              null) ...[
                                                            ProductMediaThumbnail(
                                                              mediaUrl: spec!
                                                                  .previewImageUrl,
                                                              mediaType:
                                                                  'image',
                                                              width: 44,
                                                              height: 44,
                                                              borderRadius: 6,
                                                              iconSize: 20,
                                                            ),
                                                            const SizedBox(
                                                              width: 8,
                                                            ),
                                                          ],
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  c.zoneName,
                                                                  style: TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    decoration: isChecked
                                                                        ? TextDecoration
                                                                            .lineThrough
                                                                        : null,
                                                                  ),
                                                                ),
                                                                if (spec?.helperText !=
                                                                        null &&
                                                                    spec!
                                                                        .helperText!
                                                                        .trim()
                                                                        .isNotEmpty)
                                                                  Text(
                                                                    spec
                                                                        .helperText!,
                                                                    style:
                                                                        TextStyle(
                                                                      fontSize:
                                                                          11,
                                                                      color: theme
                                                                          .colorScheme
                                                                          .onSurfaceVariant,
                                                                    ),
                                                                  ),
                                                                if (c.textValue !=
                                                                    null)
                                                                  Text(
                                                                    '${s.tr(es: "Texto", en: "Text")}: "${c.textValue}"',
                                                                    style:
                                                                        const TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                    ),
                                                                  ),
                                                                if (c.colorHex !=
                                                                    null)
                                                                  Text(
                                                                    'Color: ${c.colorHex}',
                                                                    style:
                                                                        const TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                    ),
                                                                  ),
                                                                if (c.imageUrl !=
                                                                    null) ...[
                                                                  const SizedBox(
                                                                    height: 4,
                                                                  ),
                                                                  ProductMediaThumbnail(
                                                                    mediaUrl: c
                                                                        .imageUrl,
                                                                    mediaType:
                                                                        'image',
                                                                    width: 40,
                                                                    height: 40,
                                                                    borderRadius:
                                                                        6,
                                                                    iconSize:
                                                                        18,
                                                                  ),
                                                                ],
                                                              ],
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ],
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}
