import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/features/chat/data/chat_repository.dart';
import 'package:quickstock/features/chat/domain/chat_channel.dart';

void main() {
  group('ChatRepository & Multi-Channel Permissions Unit Tests', () {
    late ProviderContainer container;
    late ChatRepository repo;

    setUp(() {
      container = ProviderContainer();
      repo = container.read(chatRepositoryProvider);
    });

    tearDown(() {
      container.dispose();
    });

    test(
      'getChannelsForUser filters channels accurately by UserRole permissions',
      () {
        // Store Owner / Admin sees all 3 channel types
        final adminChannels = repo.getChannelsForUser(
          'owner_1',
          UserRole.admin,
        );
        expect(
          adminChannels.any((c) => c.type == ChannelType.customerStore),
          isTrue,
        );
        expect(
          adminChannels.any((c) => c.type == ChannelType.customerDriver),
          isTrue,
        );
        expect(
          adminChannels.any((c) => c.type == ChannelType.internalStaff),
          isTrue,
        );

        // Driver sees only customerDriver and internalStaff channels
        final driverChannels = repo.getChannelsForUser(
          'driver_1',
          UserRole.driver,
        );
        expect(
          driverChannels.every(
            (c) =>
                c.type == ChannelType.customerDriver ||
                c.type == ChannelType.internalStaff,
          ),
          isTrue,
        );
        expect(
          driverChannels.any((c) => c.type == ChannelType.customerStore),
          isFalse,
        );

        // Customer never sees internalStaff channels
        final customerChannels = repo.getChannelsForUser(
          'customer_1',
          UserRole.customer,
        );
        expect(
          customerChannels.any((c) => c.type == ChannelType.internalStaff),
          isFalse,
        );
        expect(
          customerChannels.any((c) => c.type == ChannelType.customerStore),
          isTrue,
        );
      },
    );

    test(
      'sendMessage dispatches new message to stream and updates channel lastMessage',
      () async {
        const channelId = 'ch_cust_store_1';
        final stream = repo.getMessagesStream(channelId);

        final initialMessages = await stream.first;
        final initialCount = initialMessages.length;

        repo.sendMessage(
          channelId,
          'Can I pick up 3 boxes this afternoon?',
          senderId: 'customer_1',
          senderName: 'Alex Rivera',
          senderRole: UserRole.customer,
        );

        final updatedMessages = await stream.first;
        expect(updatedMessages.length, initialCount + 1);
        expect(
          updatedMessages.last.text,
          'Can I pick up 3 boxes this afternoon?',
        );
        expect(updatedMessages.last.senderRole, UserRole.customer);

        final updatedChannel = repo.getChannelById(channelId);
        expect(
          updatedChannel?.lastMessage,
          'Can I pick up 3 boxes this afternoon?',
        );
      },
    );

    test(
      'openOrCreateCustomerStoreChannel and openOrCreateDriverTransitChannel create linked threads',
      () {
        final productChannel = repo.openOrCreateCustomerStoreChannel(
          productTitle: 'Cold Press Almond Milk',
        );
        expect(productChannel.type, ChannelType.customerStore);
        expect(productChannel.title, contains('Cold Press Almond Milk'));

        final transitChannel = repo.openOrCreateDriverTransitChannel(
          orderId: 'ord_9999',
          customerLabel: 'Taylor Swift',
        );
        expect(transitChannel.type, ChannelType.customerDriver);
        expect(transitChannel.orderId, 'ord_9999');
        expect(transitChannel.title, contains('Order #9999'));
      },
    );
  });
}

