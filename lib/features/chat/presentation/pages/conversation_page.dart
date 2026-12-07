import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/currency_constants.dart';
import '../../../../core/services/r2_storage_service.dart';
import '../../../../core/widgets/custom_avatar.dart';
import '../../../calls/presentation/pages/one_on_one_call_page.dart';
import '../../../moments/domain/entities/moment_post.dart';
import '../../../moments/presentation/pages/social_profile_page.dart';
import '../../../moments/presentation/widgets/moment_media_image.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../../profile/presentation/bloc/profile_event.dart';
import '../../../profile/presentation/bloc/profile_state.dart';
import '../../../profile/presentation/pages/coins_wallet_page.dart';
import '../../domain/entities/chat_item.dart';
import '../../domain/entities/message_bubble.dart';
import '../bloc/chat_bloc.dart';
import '../bloc/chat_event.dart';
import '../bloc/chat_state.dart';

class ConversationPage extends StatefulWidget {
  final ChatItem chat;

  const ConversationPage({super.key, required this.chat});

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  final TextEditingController _controller = TextEditingController();
  bool _isUploadingMedia = false;

  static const List<Map<String, dynamic>> _virtualGifts = [
    {'icon': '🌹', 'label': 'Rose', 'cost': 90},
    {'icon': '💐', 'label': 'Bouquet', 'cost': 450},
    {'icon': '💎', 'label': 'Diamond Ring', 'cost': 1800},
    {'icon': '🏎️', 'label': 'Supercar', 'cost': 9000},
    {'icon': '🚀', 'label': 'Rocket', 'cost': 45000},
  ];

  static const List<int> _quickCoinGifts = [90, 450, 900, 4500, 9000];

  String get _targetUserId =>
      widget.chat.id.startsWith('dm_') ? widget.chat.id.substring(3) : widget.chat.id;

  @override
  void initState() {
    super.initState();
    context.read<ChatBloc>().add(MarkChatAsReadEvent(widget.chat.id));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatCoins(int amount) {
    final s = amount.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final revIdx = s.length - i;
      buffer.write(s[i]);
      if (revIdx > 1 && revIdx % 3 == 1) {
        buffer.write(',');
      }
    }
    return buffer.toString();
  }

  void _openPeerProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SocialProfilePage(
          userId: _targetUserId,
          fallbackPost: MomentPost(
            id: 'dm_peer_$_targetUserId',
            authorId: _targetUserId,
            authorName: widget.chat.title,
            authorAvatar: widget.chat.avatarUrl ?? '',
            countryFlag: '🌍',
            authorLevel: 1,
            content: '',
            imageUrls: const [],
            category: 'All',
            location: 'Global',
            createdAt: DateTime.now(),
          ),
        ),
      ),
    );
  }

  void _showInsufficientCoinsSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        action: SnackBarAction(
          label: 'Top Up',
          textColor: Colors.white,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CoinsWalletPage()),
            );
          },
        ),
      ),
    );
  }

  Future<void> _pickAndSendMedia() async {
    if (_isUploadingMedia) return;

    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    final profileBloc = context.read<ProfileBloc>();
    final chatBloc = context.read<ChatBloc>();
    final currentCoins = profileBloc.state.profile.coinBalance;
    if (currentCoins < ChatBloc.messageCoinCost) {
      _showInsufficientCoinsSnackBar(
        'Insufficient coins! Sending media costs ${ChatBloc.messageCoinCost.toInt()} 🪙.',
      );
      return;
    }

    setState(() => _isUploadingMedia = true);
    try {
      final bytes = await picked.readAsBytes();
      final lowerName = picked.name.toLowerCase();
      final ext = lowerName.endsWith('.png') ? 'png' : 'jpg';
      final contentType = ext == 'png' ? 'image/png' : 'image/jpeg';
      final path =
          'dm_media/${_targetUserId}_${DateTime.now().millisecondsSinceEpoch}.$ext';

      final uploadedUrl = await R2StorageService.instance.uploadBytes(
        bytes: bytes,
        path: path,
        contentType: contentType,
      );

      if (!mounted) return;
      if (uploadedUrl == null || uploadedUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to upload image. Please try again.'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      profileBloc.add(
        DeductCoinsEvent(
          amount: ChatBloc.messageCoinCost,
          sourceType: 'chat_charge',
          description: 'Direct media to ${widget.chat.title}',
          referenceId: widget.chat.id,
        ),
      );

      chatBloc.add(
        SendDirectMessageEvent(
          chatId: widget.chat.id,
          text: '[MEDIA_IMG]|$uploadedUrl',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Media upload failed: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploadingMedia = false);
      }
    }
  }

  void _showImagePreview(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogCtx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(14),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: MomentMediaImage(
                source: url,
                fit: BoxFit.contain,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                ),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(dialogCtx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendGiftOrCoin(
    BuildContext modalCtx, {
    required String icon,
    required String label,
    required int cost,
  }) async {
    final profileBloc = context.read<ProfileBloc>();
    final chatBloc = context.read<ChatBloc>();
    final currentCoins = profileBloc.state.profile.coinBalance;

    if (currentCoins < cost) {
      Navigator.pop(modalCtx);
      _showInsufficientCoinsSnackBar(
        'Insufficient Red Coins! $label requires ${_formatCoins(cost)} 🪙.',
      );
      return;
    }

    Navigator.pop(modalCtx);

    profileBloc.add(
      DeductCoinsEvent(
        amount: cost.toDouble(),
        sourceType: 'gift_fee',
        description: 'DM Gift $label to ${widget.chat.title}',
        referenceId: _targetUserId,
      ),
    );

    chatBloc.add(
      SendDirectMessageEvent(
        chatId: widget.chat.id,
        text: '[GIFT_MSG]|$icon|$label|$cost',
      ),
    );

    if (_targetUserId.isNotEmpty &&
        _targetUserId != AuthSessionManager.currentUserId) {
      try {
        final row = await SupabaseConfig.client
            .from('profiles')
            .select('gem_balance')
            .eq('id', _targetUserId)
            .maybeSingle();
        if (row != null) {
          final prev = (row['gem_balance'] as num?)?.toDouble() ?? 0.0;
          final earnedDiamonds =
              CurrencyConstants.redCoinsToHostDiamonds(cost.toDouble());
          await SupabaseConfig.client
              .from('profiles')
              .update({'gem_balance': prev + earnedDiamonds})
              .eq('id', _targetUserId);
        }
      } catch (e) {
        debugPrint('[ConversationPage] Credit recipient gem_balance error: $e');
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('🎉 Sent $icon $label (${_formatCoins(cost)} 🪙) to ${widget.chat.title}!'),
        backgroundColor: AppColors.gemEmerald,
      ),
    );
  }

  void _openGiftAndCoinSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.dialogSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: AppColors.goldCoin, width: 1.2),
            ),
          ),
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 12,
            bottom: MediaQuery.of(modalCtx).viewPadding.bottom + 18,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.card_giftcard_rounded,
                      color: AppColors.goldCoin,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Send Coin & Virtual Gift',
                            style: AppTextStyles.titleBold.copyWith(fontSize: 16),
                          ),
                          Text(
                            'To ${widget.chat.title}',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.gemEmerald,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    BlocBuilder<ProfileBloc, ProfileState>(
                      builder: (_, pState) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.goldCoin.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.goldCoin.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            '🪙 ${_formatCoins(pState.profile.coinBalance.toInt())}',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.goldCoin,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Virtual Gifts',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.textWhite70,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _virtualGifts.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.02,
                  ),
                  itemBuilder: (_, idx) {
                    final gift = _virtualGifts[idx];
                    final icon = gift['icon'] as String;
                    final label = gift['label'] as String;
                    final cost = gift['cost'] as int;

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _sendGiftOrCoin(
                        modalCtx,
                        icon: icon,
                        label: label,
                        cost: cost,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.goldCoin.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(icon, style: const TextStyle(fontSize: 28)),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              style: AppTextStyles.caption.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '🪙 ${_formatCoins(cost)}',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.goldCoin,
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                Text(
                  'Quick Red Coin Gift',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.textWhite70,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _quickCoinGifts.map((amount) {
                    final formatted = _formatCoins(amount);
                    return InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _sendGiftOrCoin(
                        modalCtx,
                        icon: '🪙',
                        label: 'Red Coin Gift',
                        cost: amount,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.goldCoin.withValues(alpha: 0.20),
                              AppColors.gemEmerald.withValues(alpha: 0.20),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.goldCoin.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Text(
                          '🪙 $formatted Red Coins',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.goldCoin,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMessageBubble(MessageBubble msg) {
    if (msg.text.startsWith('[MEDIA_IMG]|')) {
      final url = msg.text.substring('[MEDIA_IMG]|'.length).trim();
      return Align(
        alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: msg.isMe
                ? AppColors.primaryGreen.withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: msg.isMe
                  ? AppColors.gemEmerald.withValues(alpha: 0.5)
                  : Colors.white12,
            ),
          ),
          child: GestureDetector(
            onTap: () => _showImagePreview(url),
            child: MomentMediaImage(
              source: url,
              width: 220,
              height: 180,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      );
    }

    if (msg.text.startsWith('[GIFT_MSG]|')) {
      final parts = msg.text.split('|');
      final icon = parts.length > 1 && parts[1].isNotEmpty ? parts[1] : '🎁';
      final label =
          parts.length > 2 && parts[2].isNotEmpty ? parts[2] : 'Virtual Gift';
      final rawCost = parts.length > 3 ? int.tryParse(parts[3].trim()) : null;
      final costLabel =
          rawCost != null ? _formatCoins(rawCost) : (parts.length > 3 ? parts[3] : '0');

      return Align(
        alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.76,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.goldCoin.withValues(alpha: 0.24),
                AppColors.gemEmerald.withValues(alpha: 0.24),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.goldCoin.withValues(alpha: 0.8),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.goldCoin.withValues(alpha: 0.22),
                blurRadius: 12,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.black26,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.goldCoin.withValues(alpha: 0.6),
                  ),
                ),
                child: Text(icon, style: const TextStyle(fontSize: 24)),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      msg.isMe ? 'GIFT SENT' : 'GIFT RECEIVED',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.gemCyan,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        fontSize: 9,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '🪙 $costLabel Red Coins',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.goldCoin,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: msg.isMe
              ? AppColors.primaryGreen
              : Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(msg.isMe ? 16 : 4),
            bottomRight: Radius.circular(msg.isMe ? 4 : 16),
          ),
          border: Border.all(
            color: msg.isMe
                ? AppColors.gemEmerald.withValues(alpha: 0.4)
                : Colors.white12,
          ),
        ),
        child: Text(
          msg.text,
          style: AppTextStyles.bodyMedium.copyWith(color: Colors.white),
        ),
      ),
    );
  }

  void _sendTextMessage() {
    final txt = _controller.text.trim();
    if (txt.isEmpty) return;

    final profileBloc = context.read<ProfileBloc>();
    final currentCoins = profileBloc.state.profile.coinBalance;
    if (currentCoins < ChatBloc.messageCoinCost) {
      _showInsufficientCoinsSnackBar(
        'Insufficient coins! Sending a message costs ${ChatBloc.messageCoinCost.toInt()} 🪙.',
      );
      return;
    }

    profileBloc.add(
      DeductCoinsEvent(
        amount: ChatBloc.messageCoinCost,
        sourceType: 'chat_charge',
        description: 'Direct text to ${widget.chat.title}',
        referenceId: widget.chat.id,
      ),
    );

    context.read<ChatBloc>().add(
          SendDirectMessageEvent(chatId: widget.chat.id, text: txt),
        );
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDarkGreen,
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: _openPeerProfile,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.goldCoin, width: 1.5),
                  ),
                  child: CustomAvatar(
                    imageUrl: widget.chat.avatarUrl,
                    fallbackName: widget.chat.title,
                    radius: 17,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.chat.title,
                        style: AppTextStyles.titleBold.copyWith(fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Text(
                        'View profile ›',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.gemEmerald,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        backgroundColor: AppColors.bottomNavBg,
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.call_rounded, color: AppColors.gemEmerald),
            tooltip: '1v1 Voice Call (10 🪙/sec)',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OneOnOneCallPage(
                    calleeId: widget.chat.id,
                    calleeName: widget.chat.title,
                    calleeAvatar: widget.chat.avatarUrl ?? '',
                    isVideoCall: false,
                    coinsPerSecond: 10,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.videocam_rounded, color: AppColors.goldCoin),
            tooltip: '1v1 Video Call (100 🪙/sec)',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OneOnOneCallPage(
                    calleeId: widget.chat.id,
                    calleeName: widget.chat.title,
                    calleeAvatar: widget.chat.avatarUrl ?? '',
                    isVideoCall: true,
                    coinsPerSecond: 100,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: BlocBuilder<ChatBloc, ChatState>(
              builder: (context, state) {
                final messages = state.messagesMap[widget.chat.id] ?? [];
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _buildMessageBubble(messages[i]),
                );
              },
            ),
          ),
          // Input bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            color: AppColors.bottomNavBg,
            child: SafeArea(
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Send Photo (${ChatBloc.messageCoinCost.toInt()} 🪙)',
                    onPressed: _isUploadingMedia ? null : _pickAndSendMedia,
                    icon: _isUploadingMedia
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.gemEmerald,
                            ),
                          )
                        : const Icon(
                            Icons.add_photo_alternate_rounded,
                            color: AppColors.gemEmerald,
                          ),
                  ),
                  IconButton(
                    tooltip: 'Send Coin & Virtual Gift',
                    onPressed: _openGiftAndCoinSheet,
                    icon: const Icon(
                      Icons.card_giftcard_rounded,
                      color: AppColors.goldCoin,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      style: const TextStyle(color: Colors.white),
                      onSubmitted: (_) => _sendTextMessage(),
                      decoration: InputDecoration(
                        hintText:
                            'Type a message (${ChatBloc.messageCoinCost.toInt()} 🪙/msg)...',
                        hintStyle: const TextStyle(
                          color: Colors.white38,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: Colors.black26,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(
                      Icons.send_rounded,
                      color: AppColors.gemEmerald,
                    ),
                    onPressed: _sendTextMessage,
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
