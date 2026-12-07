import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/supabase_config.dart';
import '../../domain/entities/chat_item.dart';
import '../../domain/entities/message_bubble.dart';
import 'chat_event.dart';
import 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  static const double messageCoinCost = 10.0;
  static const Set<String> _internalSystemTypes = {
    'device_registration',
    'signup_bonus',
    'admin_revenue',
    'rewarded_ad_config',
    'games_control_config',
    'meta_tracking_config',
    'economy_config',
    'app_settings',
    'mall_catalog_config',
    'fraud_alert',
    'audit_probe',
    'user_payout_methods',
    'withdrawal_gateways',
    'user_report',
    'call_rating',
    'host_application',
    'room_live_alert',
    'appeal_decision',
    'payout_decision',
    'report_action',
    'gem_adjust',
    'account_verification',
    'ip_security_log',
    'security_flag',
    'reward_rate_log',
    's2s_postback_tx',
    'security_config',
    'user_language',
  };

  RealtimeChannel? _dmChannel;
  RealtimeChannel? _sysChannel;
  String? _subscribedUserId;

  ChatBloc() : super(_createInitialState()) {
    on<LoadChatsEvent>(_onLoadChats);
    on<SendDirectMessageEvent>(_onSendDirectMessage);
    on<MarkChatAsReadEvent>(_onMarkChatAsRead);

    // Initial dynamic load from Supabase
    add(LoadChatsEvent());
    _subscribeToRealtime();
  }

  static ChatState _createInitialState() {
    return const ChatState(chats: [], messagesMap: {});
  }

  @override
  Future<void> close() {
    _dmChannel?.unsubscribe();
    _sysChannel?.unsubscribe();
    return super.close();
  }

  void _subscribeToRealtime() {
    final currentUserId = AuthSessionManager.currentUserId;
    if (currentUserId == null || currentUserId.isEmpty) return;
    if (_subscribedUserId == currentUserId && _dmChannel != null) return;

    _dmChannel?.unsubscribe();
    _sysChannel?.unsubscribe();
    _subscribedUserId = currentUserId;

    try {
      _dmChannel = SupabaseConfig.client
          .channel('public:direct_messages_$currentUserId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'direct_messages',
            callback: (_) {
              add(LoadChatsEvent());
            },
          )
          .subscribe();

      _sysChannel = SupabaseConfig.client
          .channel('public:system_messages_chat')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'system_messages',
            callback: (_) {
              add(LoadChatsEvent());
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('[ChatBloc] Realtime subscription error: $e');
    }
  }

  Future<void> _onLoadChats(LoadChatsEvent event, Emitter<ChatState> emit) async {
    try {
      final currentUserId = AuthSessionManager.currentUserId ?? '';
      if (currentUserId.isNotEmpty) {
        _subscribeToRealtime();
      }

      // 1. Fetch live user-facing system messages from Supabase (exclude internal JSON logs/configs)
      List<MessageBubble> sysBubbles = [];
      String lastSysContent = 'Welcome to Royal Chat Live!';
      int sysUnreadCount = 0;

      try {
        final sysRes = await SupabaseConfig.client
            .from('system_messages')
            .select()
            .order('created_at', ascending: false)
            .limit(40);

        final visibleRows = (sysRes as List).where((row) {
          final t = row['type']?.toString() ?? 'announcement';
          return !_internalSystemTypes.contains(t);
        }).toList();

        if (visibleRows.isNotEmpty) {
          sysBubbles = visibleRows.map((row) {
            final isRead = row['is_read'] as bool? ?? false;
            if (!isRead) sysUnreadCount++;
            return MessageBubble(
              id: row['id']?.toString() ?? 'sys_${DateTime.now().millisecondsSinceEpoch}',
              senderId: 'System',
              text: '${row['title'] ?? 'Notification'}: ${row['content'] ?? ''}',
              timestamp: DateTime.tryParse(row['created_at']?.toString() ?? '') ?? DateTime.now(),
              isMe: false,
            );
          }).toList();

          if (sysBubbles.isNotEmpty) {
            lastSysContent = sysBubbles.first.text;
          }
        }
      } catch (e) {
        debugPrint('[ChatBloc] Fetch system_messages error: $e');
      }

      // 2. Fetch direct messages from Supabase for current user
      final Map<String, List<MessageBubble>> dynamicMessages = {
        'system_msg': sysBubbles,
      };

      if (currentUserId.isNotEmpty) {
        try {
          final dmRes = await SupabaseConfig.client
              .from('direct_messages')
              .select()
              .or('sender_id.eq.$currentUserId,receiver_id.eq.$currentUserId')
              .order('created_at', ascending: true);

          for (final row in dmRes) {
            final sId = row['sender_id']?.toString() ?? '';
            final rId = row['receiver_id']?.toString() ?? '';
            final otherUserId = sId == currentUserId ? rId : sId;
            final chatId = 'dm_$otherUserId';

            final isMe = sId == currentUserId;
            final bubble = MessageBubble(
              id: row['id']?.toString() ?? 'dm_${DateTime.now().millisecondsSinceEpoch}',
              senderId: isMe ? 'Me' : otherUserId,
              text: row['message_text']?.toString() ?? '',
              timestamp: DateTime.tryParse(row['created_at']?.toString() ?? '') ?? DateTime.now(),
              isMe: isMe,
            );

            dynamicMessages.putIfAbsent(chatId, () => []).add(bubble);
          }
        } catch (e) {
          debugPrint('[ChatBloc] Fetch direct_messages error: $e');
        }
      }

      // 3. Fetch active community profiles to populate chat list
      final List<ChatItem> dynamicChats = [
        ChatItem(
          id: 'system_msg',
          title: 'System Messages',
          subtitle: lastSysContent,
          timestamp: 'Live',
          unreadCount: sysUnreadCount,
          type: ChatType.system,
        ),
      ];

      try {
        final profilesRes = await SupabaseConfig.client
            .from('profiles')
            .select()
            .limit(10);

        for (var p in profilesRes as List) {
          final pid = p['id']?.toString() ?? '';
          if (pid == currentUserId) continue;

          final name = p['nickname']?.toString() ?? 'Royal Friend';
          final avatar = p['avatar_url']?.toString() ?? '';
          final chatId = 'dm_$pid';

          final conversation = dynamicMessages[chatId] ?? [];
          final lastMsg = conversation.isNotEmpty ? conversation.last : null;
          final subtitle = lastMsg != null
              ? (lastMsg.isMe ? 'You: ${lastMsg.text}' : lastMsg.text)
              : 'Tap to start conversation';
          final timestamp = lastMsg != null
              ? '${lastMsg.timestamp.hour.toString().padLeft(2, '0')}:${lastMsg.timestamp.minute.toString().padLeft(2, '0')}'
              : 'Online';

          dynamicChats.add(
            ChatItem(
              id: chatId,
              title: name,
              subtitle: subtitle,
              timestamp: timestamp,
              unreadCount: 0,
              type: ChatType.direct,
              avatarUrl: avatar.isNotEmpty ? avatar : null,
            ),
          );
        }
      } catch (e) {
        debugPrint('[ChatBloc] Fetch profiles error: $e');
      }

      emit(state.copyWith(chats: dynamicChats, messagesMap: dynamicMessages));
    } catch (e) {
      debugPrint('[ChatBloc] Load error: $e');
    }
  }

  String _extractTargetUserId(String chatId) {
    if (chatId.startsWith('dm_')) return chatId.substring(3);
    if (chatId.startsWith('user_user_')) return chatId.substring(5);
    return chatId;
  }

  Future<void> _onSendDirectMessage(SendDirectMessageEvent event, Emitter<ChatState> emit) async {
    final currentUserId = AuthSessionManager.currentUserId ?? 'guest';
    final targetUserId = _extractTargetUserId(event.chatId);

    final currentList = state.messagesMap[event.chatId] ?? [];
    final newMessage = MessageBubble(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      senderId: 'Me',
      text: event.text,
      timestamp: DateTime.now(),
      isMe: true,
    );

    final updatedMap = Map<String, List<MessageBubble>>.from(state.messagesMap);
    updatedMap[event.chatId] = [...currentList, newMessage];

    final updatedChats = state.chats.map((c) {
      if (c.id == event.chatId) {
        return ChatItem(
          id: c.id,
          title: c.title,
          subtitle: 'You: ${event.text}',
          timestamp: 'Just now',
          unreadCount: 0,
          type: c.type,
          avatarUrl: c.avatarUrl,
        );
      }
      return c;
    }).toList();

    emit(state.copyWith(messagesMap: updatedMap, chats: updatedChats));

    // Persist to Supabase direct_messages table
    try {
      await SupabaseConfig.client.from('direct_messages').insert({
        'sender_id': currentUserId,
        'receiver_id': targetUserId,
        'message_text': event.text,
        'is_read': false,
      });
    } catch (e) {
      debugPrint('[ChatBloc] Supabase insert direct_message error: $e');
    }
  }

  Future<void> _onMarkChatAsRead(MarkChatAsReadEvent event, Emitter<ChatState> emit) async {
    final updatedChats = state.chats.map((c) {
      if (c.id == event.chatId) {
        return ChatItem(
          id: c.id,
          title: c.title,
          subtitle: c.subtitle,
          timestamp: c.timestamp,
          unreadCount: 0,
          type: c.type,
          avatarUrl: c.avatarUrl,
        );
      }
      return c;
    }).toList();

    emit(state.copyWith(chats: updatedChats));

    final currentUserId = AuthSessionManager.currentUserId ?? '';
    if (currentUserId.isEmpty) return;

    try {
      if (event.chatId == 'system_msg') {
        await SupabaseConfig.client
            .from('system_messages')
            .update({'is_read': true})
            .eq('is_read', false);
      } else {
        final targetUserId = _extractTargetUserId(event.chatId);
        await SupabaseConfig.client
            .from('direct_messages')
            .update({'is_read': true})
            .eq('sender_id', targetUserId)
            .eq('receiver_id', currentUserId)
            .eq('is_read', false);
      }
    } catch (e) {
      debugPrint('[ChatBloc] Mark read Supabase error: $e');
    }
  }
}
