import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/features/chat/data/chat_repository.dart';
import 'package:quickstock/features/chat/domain/chat_channel.dart';
import 'package:quickstock/features/chat/presentation/screens/chat_conversation_screen.dart';

class ChatInboxScreen extends ConsumerStatefulWidget {
  const ChatInboxScreen({super.key, this.overrideRole});

  final UserRole? overrideRole;

  @override
  ConsumerState<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends ConsumerState<ChatInboxScreen> {
  int _selectedStoreSegment = 0;

  void _openConversation(BuildContext context, ChatChannel channel) {
    ref.read(chatRepositoryProvider).markChannelAsRead(channel.id);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatConversationScreen(channel: channel),
      ),
    );
  }

  bool _isStoreOwnerOrManager(UserRole role) {
    return role == UserRole.admin ||
        role == UserRole.manager ||
        role == UserRole.support;
  }

  bool _isDriverOrWorker(UserRole role) {
    return role == UserRole.driver || role == UserRole.worker;
  }

  String _formatRelativeTime(DateTime timestamp) {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final authRole =
        widget.overrideRole ??
        ref.watch(authStateProvider).valueOrNull ??
        UserRole.guest;
    ref.watch(userChatChannelsProvider);
    final userId = switch (authRole) {
      UserRole.admin => 'owner_1',
      UserRole.manager => 'manager_1',
      UserRole.support => 'support_1',
      UserRole.driver => 'driver_1',
      UserRole.worker => 'worker_1',
      UserRole.customer || UserRole.guest => 'customer_1',
    };
    final allChannels = ref
        .watch(chatRepositoryProvider)
        .getChannelsForUser(userId, authRole);
    final theme = Theme.of(context);

    final isMerchantView = _isStoreOwnerOrManager(authRole);
    final isDriverWorkerView = _isDriverOrWorker(authRole);

    final String screenTitle = switch (authRole) {
      UserRole.admin ||
      UserRole.manager ||
      UserRole.support => 'Store Messages Hub',
      UserRole.driver => 'Driver Transit & Team Chat',
      UserRole.worker => 'Warehouse & Team Chat',
      UserRole.customer || UserRole.guest => 'My Store & Order Messages',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(
          screenTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          if (isMerchantView)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment<int>(
                      value: 0,
                      label: Text('Customer Inquiries'),
                      icon: Icon(Icons.storefront_outlined, size: 18),
                    ),
                    ButtonSegment<int>(
                      value: 1,
                      label: Text('Driver Transit'),
                      icon: Icon(Icons.local_shipping_outlined, size: 18),
                    ),
                    ButtonSegment<int>(
                      value: 2,
                      label: Text('Staff Room'),
                      icon: Icon(Icons.groups_outlined, size: 18),
                    ),
                  ],
                  selected: {_selectedStoreSegment},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _selectedStoreSegment = selection.first;
                    });
                  },
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.5,
              ),
              child: Row(
                children: [
                  Icon(
                    isDriverWorkerView
                        ? Icons.local_shipping_outlined
                        : Icons.chat_bubble_outline,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isDriverWorkerView
                          ? 'Assigned delivery transit threads & Store Team Room'
                          : 'Direct inquiries with the store and active delivery drivers',
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _buildChannelList(
              context,
              allChannels: allChannels,
              isMerchantView: isMerchantView,
              isDriverWorkerView: isDriverWorkerView,
            ),
          ),
        ],
      ),
      floatingActionButton: (!isMerchantView && !isDriverWorkerView)
          ? FloatingActionButton.extended(
              onPressed: () {
                final channel = ref
                    .read(chatRepositoryProvider)
                    .openOrCreateCustomerStoreChannel();
                _openConversation(context, channel);
              },
              icon: const Icon(Icons.support_agent),
              label: const Text('Message Store'),
            )
          : null,
    );
  }

  Widget _buildChannelList(
    BuildContext context, {
    required List<ChatChannel> allChannels,
    required bool isMerchantView,
    required bool isDriverWorkerView,
  }) {
    final List<ChatChannel> displayedChannels;

    if (isMerchantView) {
      final targetType = switch (_selectedStoreSegment) {
        0 => ChannelType.customerStore,
        1 => ChannelType.customerDriver,
        _ => ChannelType.internalStaff,
      };
      displayedChannels = allChannels
          .where((c) => c.type == targetType)
          .toList();
    } else if (isDriverWorkerView) {
      displayedChannels = allChannels
          .where(
            (c) =>
                c.type == ChannelType.customerDriver ||
                c.type == ChannelType.internalStaff,
          )
          .toList();
    } else {
      displayedChannels = allChannels
          .where((c) => c.type != ChannelType.internalStaff)
          .toList();
    }

    if (displayedChannels.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.forum_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 12),
              const Text(
                'No active conversations in this channel view.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: displayedChannels.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final channel = displayedChannels[index];
        return _buildChannelCard(context, channel);
      },
    );
  }

  Widget _buildChannelCard(BuildContext context, ChatChannel channel) {
    final theme = Theme.of(context);
    final (IconData icon, Color accent) = switch (channel.type) {
      ChannelType.customerStore => (Icons.storefront, Colors.deepPurple),
      ChannelType.customerDriver => (Icons.local_shipping, Colors.teal),
      ChannelType.internalStaff => (Icons.groups, Colors.indigo),
    };

    return Card(
      elevation: channel.unreadCount > 0 ? 2 : 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: channel.unreadCount > 0
              ? accent.withValues(alpha: 0.45)
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        onTap: () => _openConversation(context, channel),
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: accent.withValues(alpha: 0.12),
          child: Icon(icon, color: accent),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                channel.title,
                style: TextStyle(
                  fontWeight: channel.unreadCount > 0
                      ? FontWeight.bold
                      : FontWeight.w600,
                  fontSize: 15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _formatRelativeTime(channel.lastUpdated),
              style: TextStyle(
                fontSize: 11,
                color: channel.unreadCount > 0
                    ? accent
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: channel.unreadCount > 0
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  channel.lastMessage,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: channel.unreadCount > 0
                        ? theme.colorScheme.onSurface
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: channel.unreadCount > 0
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ),
              if (channel.unreadCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${channel.unreadCount}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

