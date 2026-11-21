import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';
import 'package:quickstock/core/auth/domain/user_role.dart';
import 'package:quickstock/core/l10n/app_localizations.dart';
import 'package:quickstock/core/l10n/language_toggle_button.dart';
import 'package:quickstock/features/chat/data/chat_repository.dart';
import 'package:quickstock/features/chat/domain/chat_channel.dart';
import 'package:quickstock/features/chat/domain/chat_message.dart';

class ChatConversationScreen extends ConsumerStatefulWidget {
  const ChatConversationScreen({
    super.key,
    required this.channel,
    this.initialDraftText,
  });

  final ChatChannel channel;
  final String? initialDraftText;

  @override
  ConsumerState<ChatConversationScreen> createState() =>
      _ChatConversationScreenState();
}

class _ChatConversationScreenState
    extends ConsumerState<ChatConversationScreen> {
  late final TextEditingController _textController;
  final ScrollController _scrollController = ScrollController();

  List<String> _quickActions(AppStrings s) => [
        s.tr(es: 'Verificar stock', en: 'Check stock'),
        s.tr(es: 'En la puerta', en: 'At the door'),
        s.tr(es: 'Pedido listo', en: 'Order ready'),
        s.tr(es: 'En camino', en: 'On my way'),
        s.tr(es: 'Listo para retirar', en: 'Available for pickup'),
      ];

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.initialDraftText);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(chatRepositoryProvider).markChannelAsRead(widget.channel.id);
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage([String? overrideText]) {
    final text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty) return;

    final currentRole =
        ref.read(authStateProvider).valueOrNull ?? UserRole.guest;
    ref.read(chatRepositoryProvider).sendMessage(
          widget.channel.id,
          text,
          senderRole: currentRole,
        );

    if (overrideText == null) {
      _textController.clear();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatTimestamp(DateTime timestamp) {
    final hour12 = timestamp.hour % 12 == 0 ? 12 : timestamp.hour % 12;
    final minute = timestamp.minute.toString().padLeft(2, '0');
    final period = timestamp.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  _RoleBadgeStyle _roleBadgeStyle(
    UserRole role,
    ThemeData theme,
    AppStrings s,
  ) {
    return switch (role) {
      UserRole.admin || UserRole.manager => _RoleBadgeStyle(
          label: role == UserRole.admin
              ? s.tr(es: 'Comercio', en: 'Merchant')
              : s.tr(es: 'Gerente', en: 'Store Manager'),
          icon: Icons.storefront,
          badgeBg: Colors.deepPurple.shade100,
          badgeFg: Colors.deepPurple.shade900,
          bubbleBg: Colors.deepPurple.shade50,
          bubbleBorder: Colors.deepPurple.shade200,
        ),
      UserRole.driver => _RoleBadgeStyle(
          label: s.tr(es: 'Conductor', en: 'Driver'),
          icon: Icons.local_shipping,
          badgeBg: Colors.teal.shade100,
          badgeFg: Colors.teal.shade900,
          bubbleBg: Colors.teal.shade50,
          bubbleBorder: Colors.teal.shade200,
        ),
      UserRole.worker || UserRole.support => _RoleBadgeStyle(
          label: role == UserRole.worker
              ? s.tr(es: 'Operador', en: 'Worker')
              : s.tr(es: 'Soporte', en: 'Support Staff'),
          icon: Icons.badge,
          badgeBg: Colors.amber.shade100,
          badgeFg: Colors.amber.shade900,
          bubbleBg: Colors.amber.shade50,
          bubbleBorder: Colors.amber.shade200,
        ),
      UserRole.customer || UserRole.guest => _RoleBadgeStyle(
          label: s.tr(es: 'Cliente', en: 'Customer'),
          icon: Icons.person,
          badgeBg: theme.colorScheme.secondaryContainer,
          badgeFg: theme.colorScheme.onSecondaryContainer,
          bubbleBg: theme.colorScheme.surfaceContainerHighest,
          bubbleBorder: theme.colorScheme.outlineVariant,
        ),
    };
  }

  String _channelTypeDisplayLabel(ChannelType type, AppStrings s) {
    return switch (type) {
      ChannelType.customerStore => s.tr(
          es: 'Consulta de Cliente',
          en: 'Customer Inquiry',
        ),
      ChannelType.customerDriver => s.tr(
          es: 'Entrega en Ruta',
          en: 'Driver Transit',
        ),
      ChannelType.internalStaff => s.tr(
          es: 'Sala del Personal',
          en: 'Staff Room',
        ),
    };
  }

  bool _isFromCurrentUser(ChatMessage message, UserRole currentRole) {
    if (currentRole == UserRole.guest || currentRole == UserRole.customer) {
      return message.senderRole == UserRole.customer ||
          message.senderRole == UserRole.guest;
    }
    return message.senderRole == currentRole;
  }

  @override
  Widget build(BuildContext context) {
    final messagesAsync = ref.watch(chatMessagesProvider(widget.channel.id));
    final currentRole =
        ref.watch(authStateProvider).valueOrNull ?? UserRole.guest;
    final s = ref.watch(appStringsProvider);
    final theme = Theme.of(context);

    final channelBadgeColor = switch (widget.channel.type) {
      ChannelType.customerStore => Colors.deepPurple,
      ChannelType.customerDriver => Colors.teal,
      ChannelType.internalStaff => Colors.indigo,
    };

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.translateChannelTitle(widget.channel.title),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: channelBadgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _channelTypeDisplayLabel(widget.channel.type, s),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: channelBadgeColor,
                    ),
                  ),
                ),
                if (widget.channel.orderId != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    s.tr(
                      es: '• Pedido #${widget.channel.orderId!.split('_').last}',
                      en: '• Order #${widget.channel.orderId!.split('_').last}',
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        actions: const [
          LanguageToggleButton(),
          SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Messages stream list
          Expanded(
            child: messagesAsync.when(
              data: (messages) {
                if (messages.isEmpty) {
                  return Center(
                    child: Text(
                      s.tr(
                        es: 'Aún no hay mensajes. ¡Inicia la conversación abajo!',
                        en: 'No messages yet. Start the conversation below!',
                      ),
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  itemCount: messages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isMine = _isFromCurrentUser(message, currentRole);
                    final style =
                        _roleBadgeStyle(message.senderRole, theme, s);

                    return Align(
                      alignment: isMine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isMine
                                ? theme.colorScheme.primaryContainer
                                : style.bubbleBg,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(isMine ? 16 : 4),
                              bottomRight: Radius.circular(isMine ? 4 : 16),
                            ),
                            border: Border.all(
                              color: isMine
                                  ? theme.colorScheme.primary
                                      .withValues(alpha: 0.3)
                                  : style.bubbleBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      message.senderName,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: style.badgeBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          style.icon,
                                          size: 11,
                                          color: style.badgeFg,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          style.label,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: style.badgeFg,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.translateChatMessage(message.text),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.bottomRight,
                                child: Text(
                                  _formatTimestamp(message.timestamp),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Text(
                  s.tr(
                    es: 'No se pudo cargar el chat: $error',
                    en: 'Unable to load chat: $error',
                  ),
                ),
              ),
            ),
          ),

          // Quick action chips bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _quickActions(s).map((label) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: const Icon(Icons.bolt, size: 15),
                      label: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => _sendMessage(label),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // Composer bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              color: theme.colorScheme.surface,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: s.tr(
                          es: 'Escribe un mensaje...',
                          en: 'Write a message...',
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sendMessage,
                    icon: const Icon(Icons.send_rounded),
                    tooltip: s.tr(es: 'Enviar Mensaje', en: 'Send Message'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleBadgeStyle {
  const _RoleBadgeStyle({
    required this.label,
    required this.icon,
    required this.badgeBg,
    required this.badgeFg,
    required this.bubbleBg,
    required this.bubbleBorder,
  });

  final String label;
  final IconData icon;
  final Color badgeBg;
  final Color badgeFg;
  final Color bubbleBg;
  final Color bubbleBorder;
}
