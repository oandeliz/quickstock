// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'order_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$completedOrdersHash() => r'5aece13cacd3cd83d8aad5c6e70a04d08a0c3080';

/// See also [completedOrders].
@ProviderFor(completedOrders)
final completedOrdersProvider =
    AutoDisposeStreamProvider<List<OrdersTableData>>.internal(
      completedOrders,
      name: r'completedOrdersProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$completedOrdersHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef CompletedOrdersRef =
    AutoDisposeStreamProviderRef<List<OrdersTableData>>;
String _$orderItemsForOrderHash() =>
    r'df12191eab27e2b2e158a061e5edce41ffaf4cb2';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

/// See also [orderItemsForOrder].
@ProviderFor(orderItemsForOrder)
const orderItemsForOrderProvider = OrderItemsForOrderFamily();

/// See also [orderItemsForOrder].
class OrderItemsForOrderFamily extends Family<AsyncValue<List<OrderItem>>> {
  /// See also [orderItemsForOrder].
  const OrderItemsForOrderFamily();

  /// See also [orderItemsForOrder].
  OrderItemsForOrderProvider call(String orderId) {
    return OrderItemsForOrderProvider(orderId);
  }

  @override
  OrderItemsForOrderProvider getProviderOverride(
    covariant OrderItemsForOrderProvider provider,
  ) {
    return call(provider.orderId);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'orderItemsForOrderProvider';
}

/// See also [orderItemsForOrder].
class OrderItemsForOrderProvider
    extends AutoDisposeStreamProvider<List<OrderItem>> {
  /// See also [orderItemsForOrder].
  OrderItemsForOrderProvider(String orderId)
    : this._internal(
        (ref) => orderItemsForOrder(ref as OrderItemsForOrderRef, orderId),
        from: orderItemsForOrderProvider,
        name: r'orderItemsForOrderProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$orderItemsForOrderHash,
        dependencies: OrderItemsForOrderFamily._dependencies,
        allTransitiveDependencies:
            OrderItemsForOrderFamily._allTransitiveDependencies,
        orderId: orderId,
      );

  OrderItemsForOrderProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.orderId,
  }) : super.internal();

  final String orderId;

  @override
  Override overrideWith(
    Stream<List<OrderItem>> Function(OrderItemsForOrderRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: OrderItemsForOrderProvider._internal(
        (ref) => create(ref as OrderItemsForOrderRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        orderId: orderId,
      ),
    );
  }

  @override
  AutoDisposeStreamProviderElement<List<OrderItem>> createElement() {
    return _OrderItemsForOrderProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OrderItemsForOrderProvider && other.orderId == orderId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, orderId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin OrderItemsForOrderRef on AutoDisposeStreamProviderRef<List<OrderItem>> {
  /// The parameter `orderId` of this provider.
  String get orderId;
}

class _OrderItemsForOrderProviderElement
    extends AutoDisposeStreamProviderElement<List<OrderItem>>
    with OrderItemsForOrderRef {
  _OrderItemsForOrderProviderElement(super.provider);

  @override
  String get orderId => (origin as OrderItemsForOrderProvider).orderId;
}

String _$orderNotifierHash() => r'f8669528c1c2a6fa09e66273f5b7727c13f76681';

/// See also [OrderNotifier].
@ProviderFor(OrderNotifier)
final orderNotifierProvider =
    AutoDisposeStreamNotifierProvider<
      OrderNotifier,
      List<OrdersTableData>
    >.internal(
      OrderNotifier.new,
      name: r'orderNotifierProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$orderNotifierHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$OrderNotifier = AutoDisposeStreamNotifier<List<OrdersTableData>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
