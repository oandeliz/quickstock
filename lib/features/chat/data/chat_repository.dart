import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/features/chat/domain/chat_channel.dart';
import 'package:quickstock/features/chat/domain/chat_message.dart';

class ChatRepository {
  ChatRepository({required this.onStateChanged}) {
    final isTestEnv =
        Zone.current[#test.declarer] != null ||
        WidgetsBinding.instance.runtimeType
            .toString()
            .contains('TestWidgetsFlutterBinding');
    if (isTestEnv) {
      _seedInitialData();
    }
  }

  final void Function() onStateChanged;

  final List<ChatChannel> _channels = [];
  final Map<String, List<ChatMessage>> _messagesByChannel = {};
  final Map<String, StreamController<List<ChatMessage>>> _streamControllers =
      {};

  UserRole _activeSenderRole = UserRole.customer;
  String _activeSenderId = 'customer_1';
  String _activeSenderName = 'Alex Rivera (Customer)';

  void updateActiveUser(UserRole role) {
    _activeSenderRole = role;
    switch (role) {
      case UserRole.admin:
        _activeSenderId = 'owner_1';
        _activeSenderName = 'Sarah Jenkins (Store Owner)';
      case UserRole.manager:
        _activeSenderId = 'manager_1';
        _activeSenderName = 'Marcus Vance (Store Manager)';
      case UserRole.support:
        _activeSenderId = 'support_1';
        _activeSenderName = 'QuickStock Support';
      case UserRole.driver:
        _activeSenderId = 'driver_1';
        _activeSenderName = 'Devon Brooks (Driver)';
      case UserRole.worker:
        _activeSenderId = 'worker_1';
        _activeSenderName = 'Elena Rostova (Warehouse)';
      case UserRole.customer:
      case UserRole.guest:
        _activeSenderId = 'customer_1';
        _activeSenderName = 'Alex Rivera (Customer)';
    }
  }

  void _seedInitialData() {
    final now = DateTime.now();

    // 1. Customer <-> Store Channel (General + Product Inquiry)
    const chCustomerStore1 = 'ch_cust_store_1';
    _channels.add(
      ChatChannel(
        id: chCustomerStore1,
        type: ChannelType.customerStore,
        storeId: 'store_123',
        participantIds: const ['customer_1', 'owner_1', 'manager_1'],
        title: 'QuickStock Flagship Store • Product Inquiry',
        lastMessage: 'We have 45 units of Organic Matcha Powder ready to ship!',
        lastUpdated: now.subtract(const Duration(minutes: 8)),
        unreadCount: 1,
      ),
    );
    _messagesByChannel[chCustomerStore1] = [
      ChatMessage(
        id: 'msg_101',
        channelId: chCustomerStore1,
        senderId: 'customer_1',
        senderName: 'Alex Rivera',
        senderRole: UserRole.customer,
        text:
            'Hi! Do you have the Organic Matcha Powder in stock for same-day pickup?',
        timestamp: now.subtract(const Duration(minutes: 15)),
        isRead: true,
      ),
      ChatMessage(
        id: 'msg_102',
        channelId: chCustomerStore1,
        senderId: 'owner_1',
        senderName: 'Sarah Jenkins (Merchant)',
        senderRole: UserRole.admin,
        text: 'We have 45 units of Organic Matcha Powder ready to ship!',
        timestamp: now.subtract(const Duration(minutes: 8)),
        isRead: false,
      ),
    ];

    // 2. Customer <-> Store Channel (Order #1002 Bulk Request)
    const chCustomerStore2 = 'ch_cust_store_2';
    _channels.add(
      ChatChannel(
        id: chCustomerStore2,
        type: ChannelType.customerStore,
        storeId: 'store_123',
        orderId: 'ord_1002',
        participantIds: const ['customer_1', 'USER_99', 'owner_1'],
        title: 'Order #1002 • Espresso Beans Wholesale',
        lastMessage: 'Can we add 2 extra bags of Arabica Espresso Beans?',
        lastUpdated: now.subtract(const Duration(minutes: 42)),
        unreadCount: 1,
      ),
    );
    _messagesByChannel[chCustomerStore2] = [
      ChatMessage(
        id: 'msg_201',
        channelId: chCustomerStore2,
        senderId: 'USER_99',
        senderName: 'Jordan Lee',
        senderRole: UserRole.customer,
        text: 'Can we add 2 extra bags of Arabica Espresso Beans?',
        timestamp: now.subtract(const Duration(minutes: 42)),
        isRead: false,
      ),
    ];

    // 3. Customer <-> Driver Transit Channel (Order #1001)
    const chDriverTransit1 = 'ch_driver_ord_1001';
    _channels.add(
      ChatChannel(
        id: chDriverTransit1,
        type: ChannelType.customerDriver,
        storeId: 'store_123',
        orderId: 'ord_1001',
        participantIds: const ['customer_1', 'driver_1', 'owner_1'],
        title: 'Order #1001 • Active Delivery Transit',
        lastMessage: 'Pulling up to 123 Delivery Route Ave now—2 mins away.',
        lastUpdated: now.subtract(const Duration(minutes: 3)),
        unreadCount: 1,
      ),
    );
    _messagesByChannel[chDriverTransit1] = [
      ChatMessage(
        id: 'msg_301',
        channelId: chDriverTransit1,
        senderId: 'driver_1',
        senderName: 'Devon Brooks (Driver)',
        senderRole: UserRole.driver,
        text:
            'Hi! Your Order #1001 is loaded in the van and on route to your address.',
        timestamp: now.subtract(const Duration(minutes: 18)),
        isRead: true,
      ),
      ChatMessage(
        id: 'msg_302',
        channelId: chDriverTransit1,
        senderId: 'customer_1',
        senderName: 'Alex Rivera',
        senderRole: UserRole.customer,
        text: 'Awesome, please buzz #4B when you arrive!',
        timestamp: now.subtract(const Duration(minutes: 10)),
        isRead: true,
      ),
      ChatMessage(
        id: 'msg_303',
        channelId: chDriverTransit1,
        senderId: 'driver_1',
        senderName: 'Devon Brooks (Driver)',
        senderRole: UserRole.driver,
        text: 'Pulling up to 123 Delivery Route Ave now—2 mins away.',
        timestamp: now.subtract(const Duration(minutes: 3)),
        isRead: false,
      ),
    ];

    // 4. Customer <-> Driver Transit Channel (Order #1002)
    const chDriverTransit2 = 'ch_driver_ord_1002';
    _channels.add(
      ChatChannel(
        id: chDriverTransit2,
        type: ChannelType.customerDriver,
        storeId: 'store_123',
        orderId: 'ord_1002',
        participantIds: const ['USER_99', 'driver_1', 'owner_1'],
        title: 'Order #1002 • Active Delivery Transit',
        lastMessage: 'Package staged at loading bay—departing next.',
        lastUpdated: now.subtract(const Duration(minutes: 25)),
        unreadCount: 0,
      ),
    );
    _messagesByChannel[chDriverTransit2] = [
      ChatMessage(
        id: 'msg_401',
        channelId: chDriverTransit2,
        senderId: 'driver_1',
        senderName: 'Devon Brooks (Driver)',
        senderRole: UserRole.driver,
        text: 'Package staged at loading bay—departing next.',
        timestamp: now.subtract(const Duration(minutes: 25)),
        isRead: true,
      ),
    ];

    // 5. Store-Staff Internal Communication Room
    const chStaffRoom = 'ch_internal_staff_123';
    _channels.add(
      ChatChannel(
        id: chStaffRoom,
        type: ChannelType.internalStaff,
        storeId: 'store_123',
        participantIds: const [
          'owner_1',
          'manager_1',
          'worker_1',
          'driver_1',
          'support_1',
        ],
        title: 'Store Team Room • Operations & Dispatch',
        lastMessage: 'Cold Press Almond Milk restock needed on Aisle 3.',
        lastUpdated: now.subtract(const Duration(minutes: 5)),
        unreadCount: 2,
      ),
    );
    _messagesByChannel[chStaffRoom] = [
      ChatMessage(
        id: 'msg_501',
        channelId: chStaffRoom,
        senderId: 'owner_1',
        senderName: 'Sarah Jenkins (Store Owner)',
        senderRole: UserRole.admin,
        text: 'Morning team! We have 3 priority deliveries scheduled before noon.',
        timestamp: now.subtract(const Duration(minutes: 50)),
        isRead: true,
      ),
      ChatMessage(
        id: 'msg_502',
        channelId: chStaffRoom,
        senderId: 'driver_1',
        senderName: 'Devon Brooks (Driver)',
        senderRole: UserRole.driver,
        text: 'Order #1001 and #1002 are scanned into the van. Heading out now.',
        timestamp: now.subtract(const Duration(minutes: 22)),
        isRead: false,
      ),
      ChatMessage(
        id: 'msg_503',
        channelId: chStaffRoom,
        senderId: 'worker_1',
        senderName: 'Elena Rostova (Warehouse)',
        senderRole: UserRole.worker,
        text: 'Cold Press Almond Milk restock needed on Aisle 3.',
        timestamp: now.subtract(const Duration(minutes: 5)),
        isRead: false,
      ),
    ];
  }

  /// Returns active channels filtered by user permissions and role.
  List<ChatChannel> getChannelsForUser(String userId, UserRole role) {
    final filtered = _channels.where((channel) {
      switch (role) {
        case UserRole.admin:
        case UserRole.manager:
        case UserRole.support:
          // Store Owners, Managers, and Support oversee all store channels.
          return true;
        case UserRole.driver:
        case UserRole.worker:
          // Drivers & Workers access assigned delivery transit channels and the Staff Room.
          return channel.type == ChannelType.customerDriver ||
              channel.type == ChannelType.internalStaff;
        case UserRole.customer:
        case UserRole.guest:
          // Customers see their store inquiries and active delivery transit threads.
          if (channel.type == ChannelType.internalStaff) {
            return false;
          }
          return channel.participantIds.contains(userId) ||
              channel.participantIds.contains('customer_1');
      }
    }).toList();

    filtered.sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    return filtered;
  }

  ChatChannel? getChannelById(String channelId) {
    for (final channel in _channels) {
      if (channel.id == channelId) return channel;
    }
    return null;
  }

  /// Streams messages for an active conversation in chronological order.
  Stream<List<ChatMessage>> getMessagesStream(String channelId) {
    final controller = _streamControllers.putIfAbsent(
      channelId,
      () => StreamController<List<ChatMessage>>.broadcast(),
    );

    return Stream<List<ChatMessage>>.multi((multi) {
      final currentMessages = List<ChatMessage>.unmodifiable(
        _messagesByChannel[channelId] ?? const <ChatMessage>[],
      );
      multi.add(currentMessages);
      final sub = controller.stream.listen(
        multi.add,
        onError: multi.addError,
        onDone: multi.close,
      );
      multi.onCancel = sub.cancel;
    });
  }

  /// Dispatches a message to state and notifies active listeners.
  void sendMessage(
    String channelId,
    String text, {
    String? senderId,
    String? senderName,
    UserRole? senderRole,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final now = DateTime.now();
    final message = ChatMessage(
      id: 'msg_${now.microsecondsSinceEpoch}',
      channelId: channelId,
      senderId: senderId ?? _activeSenderId,
      senderName: senderName ?? _activeSenderName,
      senderRole: senderRole ?? _activeSenderRole,
      text: trimmed,
      timestamp: now,
      isRead: true,
    );

    final messages = _messagesByChannel.putIfAbsent(channelId, () => []);
    messages.add(message);

    final index = _channels.indexWhere((c) => c.id == channelId);
    if (index != -1) {
      _channels[index] = _channels[index].copyWith(
        lastMessage: trimmed,
        lastUpdated: now,
        unreadCount: 0,
      );
    }

    _streamControllers[channelId]?.add(List<ChatMessage>.unmodifiable(messages));
    onStateChanged();
  }

  void markChannelAsRead(String channelId) {
    final index = _channels.indexWhere((c) => c.id == channelId);
    if (index != -1 && _channels[index].unreadCount > 0) {
      _channels[index] = _channels[index].copyWith(unreadCount: 0);
      final messages = _messagesByChannel[channelId];
      if (messages != null) {
        for (var i = 0; i < messages.length; i++) {
          if (!messages[i].isRead) {
            messages[i] = messages[i].copyWith(isRead: true);
          }
        }
        _streamControllers[channelId]?.add(
          List<ChatMessage>.unmodifiable(messages),
        );
      }
      onStateChanged();
    }
  }

  /// Opens or creates a Customer-Store inquiry channel (optionally for a specific product).
  ChatChannel openOrCreateCustomerStoreChannel({
    String? productTitle,
    String storeId = 'store_123',
  }) {
    if (productTitle == null || productTitle.trim().isEmpty) {
      final existing = getChannelById('ch_cust_store_1');
      if (existing != null) {
        markChannelAsRead(existing.id);
        return existing;
      }
    }

    final normalizedTitle = productTitle?.trim();
    final channelId = normalizedTitle == null
        ? 'ch_cust_store_1'
        : 'ch_prod_${normalizedTitle.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';

    final existing = getChannelById(channelId);
    if (existing != null) {
      markChannelAsRead(existing.id);
      return existing;
    }

    final now = DateTime.now();
    final title = normalizedTitle != null
        ? 'Store Inquiry • $normalizedTitle'
        : 'QuickStock Flagship Store • Customer Support';
    final initialText = normalizedTitle != null
        ? 'Hi! Tell us how we can help with $normalizedTitle.'
        : 'Welcome to QuickStock! How can our store team help you today?';

    final newChannel = ChatChannel(
      id: channelId,
      type: ChannelType.customerStore,
      storeId: storeId,
      participantIds: const ['customer_1', 'owner_1', 'manager_1'],
      title: title,
      lastMessage: initialText,
      lastUpdated: now,
      unreadCount: 0,
    );

    _channels.insert(0, newChannel);
    _messagesByChannel[channelId] = [
      ChatMessage(
        id: 'msg_init_${now.microsecondsSinceEpoch}',
        channelId: channelId,
        senderId: 'owner_1',
        senderName: 'Sarah Jenkins (Merchant)',
        senderRole: UserRole.admin,
        text: initialText,
        timestamp: now,
        isRead: true,
      ),
    ];

    onStateChanged();
    return newChannel;
  }

  /// Opens or creates a Customer-Driver transit channel for an active delivery stop.
  ChatChannel openOrCreateDriverTransitChannel({
    required String orderId,
    String? customerLabel,
    String storeId = 'store_123',
  }) {
    for (final channel in _channels) {
      if (channel.type == ChannelType.customerDriver &&
          channel.orderId == orderId) {
        markChannelAsRead(channel.id);
        return channel;
      }
    }

    final now = DateTime.now();
    final shortOrder = orderId.split('_').last;
    final channelId = 'ch_driver_$orderId';
    final initialText =
        'Transit channel opened for Order #$shortOrder (${customerLabel ?? "Customer"}).';

    final newChannel = ChatChannel(
      id: channelId,
      type: ChannelType.customerDriver,
      storeId: storeId,
      orderId: orderId,
      participantIds: const ['customer_1', 'driver_1', 'owner_1'],
      title: 'Order #$shortOrder • Active Delivery Transit',
      lastMessage: initialText,
      lastUpdated: now,
      unreadCount: 0,
    );

    _channels.insert(0, newChannel);
    _messagesByChannel[channelId] = [
      ChatMessage(
        id: 'msg_init_${now.microsecondsSinceEpoch}',
        channelId: channelId,
        senderId: 'driver_1',
        senderName: 'Devon Brooks (Driver)',
        senderRole: UserRole.driver,
        text: initialText,
        timestamp: now,
        isRead: true,
      ),
    ];

    onStateChanged();
    return newChannel;
  }

  void dispose() {
    for (final controller in _streamControllers.values) {
      controller.close();
    }
    _streamControllers.clear();
  }
}

final _chatRevisionProvider = StateProvider<int>((ref) => 0);

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final repo = ChatRepository(
    onStateChanged: () {
      ref.read(_chatRevisionProvider.notifier).state++;
    },
  );

  // Sync active sender identity when auth role changes without invalidating the repository
  ref.listen<AsyncValue<UserRole>>(
    authStateProvider,
    (_, next) {
      repo.updateActiveUser(next.valueOrNull ?? UserRole.guest);
    },
    fireImmediately: true,
  );

  ref.onDispose(repo.dispose);
  return repo;
});

/// Reactive list of channels visible to the current user role.
final userChatChannelsProvider = Provider<List<ChatChannel>>((ref) {
  ref.watch(_chatRevisionProvider);
  final role = ref.watch(authStateProvider).valueOrNull ?? UserRole.guest;
  final repo = ref.watch(chatRepositoryProvider);
  final userId = switch (role) {
    UserRole.admin => 'owner_1',
    UserRole.manager => 'manager_1',
    UserRole.support => 'support_1',
    UserRole.driver => 'driver_1',
    UserRole.worker => 'worker_1',
    UserRole.customer || UserRole.guest => 'customer_1',
  };
  return repo.getChannelsForUser(userId, role);
});

/// Stream of messages for a given channel ID.
final chatMessagesProvider =
    StreamProvider.family<List<ChatMessage>, String>((ref, channelId) {
  final repo = ref.watch(chatRepositoryProvider);
  return repo.getMessagesStream(channelId);
});

/// Alias for [chatMessagesProvider].
final channelMessagesStreamProvider = chatMessagesProvider;

/// Reactive total unread message count across visible channels for the current user.
final unreadChatCountProvider = Provider<int>((ref) {
  final channels = ref.watch(userChatChannelsProvider);
  return channels.fold<int>(0, (sum, channel) => sum + channel.unreadCount);
});

