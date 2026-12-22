import 'dart:math';

import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:drift/drift.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:quickstock/core/api/cloud_graphql_client.dart';
import 'package:quickstock/core/database/app_database.dart';
import 'package:quickstock/core/providers/database_provider.dart';
import 'package:quickstock/core/database/tables/orders_table.dart';

part 'order_notifier.g.dart';

@riverpod
class OrderNotifier extends _$OrderNotifier {
  static bool _hasSyncedOrders = false;

  @override
  Stream<List<OrdersTableData>> build() {
    final db = ref.watch(appDatabaseProvider);
    if (!_hasSyncedOrders) {
      _hasSyncedOrders = true;
      Future.microtask(syncOrdersFromCloud);
    }
    return db.watchPendingOrders();
  }

  Future<void> syncOrdersFromCloud() async {
    if (!Amplify.isConfigured) return;
    try {
      const query = '''
        query ListOrders {
          listOrders {
            items {
              id
              customerId
              status
              deliveryToken
              totalAmount
              items {
                items {
                  id
                  orderId
                  productId
                  variantId
                  optionValue
                  productTitle
                  unitPrice
                  quantity
                  customizationsJson
                }
              }
            }
          }
        }
      ''';
      final decoded = await CloudGraphQLClient.query(
        document: query,
        requireUserPools: true,
      );
      if (decoded == null) return;
      final items =
          decoded['listOrders']?['items'] as List<dynamic>? ?? const [];
      final db = ref.read(appDatabaseProvider);

      for (final rawOrder in items) {
        final o = rawOrder as Map<String, dynamic>;
        final statusStr = (o['status'] as String?) ?? 'pending';
        final status = OrderStatus.values.firstWhere(
          (e) => e.name == statusStr,
          orElse: () => OrderStatus.pending,
        );
        await db.into(db.ordersTable).insertOnConflictUpdate(
              OrdersTableCompanion.insert(
                id: o['id'] as String,
                customerId: o['customerId'] as String,
                status: status,
                deliveryToken: o['deliveryToken'] as String,
                totalAmount: (o['totalAmount'] as num).toDouble(),
                isSynced: const Value(true),
              ),
            );

        final orderItemsList =
            o['items']?['items'] as List<dynamic>? ?? const [];
        for (final rawItem in orderItemsList) {
          final item = rawItem as Map<String, dynamic>;
          await db.into(db.orderItems).insertOnConflictUpdate(
                OrderItemsCompanion.insert(
                  id: item['id'] as String,
                  orderId: item['orderId'] as String,
                  productId: item['productId'] as String,
                  variantId: Value(item['variantId'] as String?),
                  optionValue: Value(item['optionValue'] as String?),
                  productTitle: item['productTitle'] as String,
                  unitPrice: (item['unitPrice'] as num).toDouble(),
                  quantity: item['quantity'] as int,
                  customizationsJson:
                      Value(item['customizationsJson'] as String?),
                ),
              );
        }
      }
    } catch (e) {
      safePrint('Error syncing orders from cloud: $e');
    }
  }

  Future<String> createOrder({required String customerId, required double totalAmount}) async {
    final db = ref.read(appDatabaseProvider);
    
    final secureRandom = Random.secure();
    final randomDigits = List.generate(6, (_) => secureRandom.nextInt(10)).join();
    final token = 'QS-$randomDigits';
    
    final orderId = 'ord_${DateTime.now().millisecondsSinceEpoch}_${secureRandom.nextInt(1000)}';

    await db.into(db.ordersTable).insert(
      OrdersTableCompanion.insert(

        id: orderId,
        customerId: customerId,
        status: OrderStatus.pending,
        deliveryToken: token,
        totalAmount: totalAmount,
      )
    );

    if (Amplify.isConfigured) {
      try {
        const mutation = '''
          mutation CreateOrder(\$input: CreateOrderInput!) {
            createOrder(input: \$input) {
              id
            }
          }
        ''';
        await CloudGraphQLClient.mutate(
          document: mutation,
          variables: {
            'input': {
              'id': orderId,
              'customerId': customerId,
              'status': OrderStatus.pending.name,
              'deliveryToken': token,
              'totalAmount': totalAmount,
            },
          },
        );
      } catch (e) {
        safePrint('Error pushing order to cloud: $e');
      }
    }

    return orderId;
  }
}

@riverpod
Stream<List<OrdersTableData>> completedOrders(CompletedOrdersRef ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchCompletedOrders();
}

@riverpod
Stream<List<OrderItem>> orderItemsForOrder(
  OrderItemsForOrderRef ref,
  String orderId,
) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchOrderItems(orderId);
}
