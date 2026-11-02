import 'package:quickstock/features/chat/domain/channel_type.dart';

export 'package:quickstock/features/chat/domain/channel_type.dart';

class ChatChannel {
  final String id;
  final ChannelType type;
  final String storeId;
  final String? orderId;
  final List<String> participantIds;
  final String title;
  final String lastMessage;
  final DateTime lastUpdated;
  final int unreadCount;

  const ChatChannel({
    required this.id,
    required this.type,
    required this.storeId,
    this.orderId,
    required this.participantIds,
    required this.title,
    required this.lastMessage,
    required this.lastUpdated,
    this.unreadCount = 0,
  });

  /// Schema-compatible convenience getters.
  List<String> get participants => participantIds;
  String get lastMessageText => lastMessage;
  DateTime get lastMessageTimestamp => lastUpdated;

  ChatChannel copyWith({
    String? id,
    ChannelType? type,
    String? storeId,
    String? orderId,
    List<String>? participantIds,
    String? title,
    String? lastMessage,
    DateTime? lastUpdated,
    int? unreadCount,
  }) {
    return ChatChannel(
      id: id ?? this.id,
      type: type ?? this.type,
      storeId: storeId ?? this.storeId,
      orderId: orderId ?? this.orderId,
      participantIds: participantIds ?? this.participantIds,
      title: title ?? this.title,
      lastMessage: lastMessage ?? this.lastMessage,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}

