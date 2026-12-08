import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/custom_avatar.dart';
import '../../../chat/domain/entities/chat_item.dart';
import '../../../chat/presentation/bloc/chat_bloc.dart';
import '../../../chat/presentation/bloc/chat_event.dart';
import '../../../chat/presentation/bloc/chat_state.dart';
import '../../domain/entities/moment_post.dart';
import '../bloc/moments_bloc.dart';
import '../bloc/moments_event.dart';
import 'moment_media_image.dart';

/// Sleek dark-emerald bottom sheet for sharing Moments & Reels to the
/// Community Feed, directly to DM friends in Chat, or copying a share link.
class MomentShareSheet extends StatefulWidget {
  final MomentPost post;

  const MomentShareSheet({super.key, required this.post});

  static Future<void> show(BuildContext context, MomentPost post) {
    final momentsBloc = context.read<MomentsBloc>();
    final chatBloc = context.read<ChatBloc>();

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: momentsBloc),
          BlocProvider.value(value: chatBloc),
        ],
        child: MomentShareSheet(post: post),
      ),
    );
  }

  @override
  State<MomentShareSheet> createState() => _MomentShareSheetState();
}

class _MomentShareSheetState extends State<MomentShareSheet> {
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  bool get _isReel => widget.post.category.toLowerCase() == 'video';

  void _shareToCommunityFeed() {
    context.read<MomentsBloc>().add(
          SharePostEvent(
            postId: widget.post.id,
            target: SharePostTarget.repostFeed,
            note: _noteController.text,
            fallbackPost: widget.post,
          ),
        );
    Navigator.pop(context);
  }

  void _shareToFriendChat(ChatItem friend) {
    final shareLabel = _isReel ? 'Reel' : 'Moment';
    context.read<ChatBloc>().add(
          SendDirectMessageEvent(
            chatId: friend.id,
            text:
                '🔗 Shared $shareLabel by ${widget.post.authorName}: "${widget.post.content}"',
          ),
        );
    context.read<MomentsBloc>().add(
          SharePostEvent(
            postId: widget.post.id,
            target: SharePostTarget.shareToChat,
            fallbackPost: widget.post,
            targetChatName: friend.title,
          ),
        );
    Navigator.pop(context);
  }

  void _copyShareLink() {
    final shareLabel = _isReel ? 'Reel' : 'Moment';
    Clipboard.setData(
      ClipboardData(
        text:
            'Check out this $shareLabel by ${widget.post.authorName} on Royal Chat Live: "${widget.post.content}"',
      ),
    );
    context.read<MomentsBloc>().add(
          SharePostEvent(
            postId: widget.post.id,
            target: SharePostTarget.copyLink,
            fallbackPost: widget.post,
          ),
        );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final post = widget.post;

    return Container(
      padding: EdgeInsets.fromLTRB(18, 12, 18, 22 + bottomInset),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0A3A2D),
            AppColors.darkEmerald,
          ],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(
            color: AppColors.gemEmerald.withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag Handle
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Sheet Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.gemEmerald.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.gemEmerald.withValues(alpha: 0.45),
                    ),
                  ),
                  child: const Icon(
                    Icons.share_rounded,
                    color: AppColors.navItemActive,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Share ${_isReel ? "Reel" : "Moment"}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Repost to feed or send directly to a friend',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Post / Reel Preview Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: Row(
                children: [
                  if (post.imageUrls.isNotEmpty)
                    MomentMediaImage(
                      source: post.imageUrls.first,
                      width: 56,
                      height: 56,
                      borderRadius: BorderRadius.circular(12),
                    )
                  else
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.gemEmerald.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _isReel
                            ? Icons.play_circle_fill_rounded
                            : Icons.auto_awesome_rounded,
                        color: AppColors.goldCoin,
                        size: 28,
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CustomAvatar(
                              imageUrl: post.authorAvatar,
                              fallbackName: post.authorName,
                              radius: 11,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                post.authorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _isReel
                                    ? AppColors.accentOrange
                                        .withValues(alpha: 0.22)
                                    : AppColors.gemEmerald
                                        .withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _isReel ? 'REEL' : 'MOMENT',
                                style: TextStyle(
                                  color: _isReel
                                      ? AppColors.accentOrangeLight
                                      : AppColors.navItemActive,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          post.content.isNotEmpty
                              ? post.content
                              : 'Shared media post',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Optional Repost Note Input
            TextField(
              controller: _noteController,
              style: const TextStyle(color: Colors.white, fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Add a note before sharing to feed (optional)...',
                hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 13,
                ),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.07),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: AppColors.gemEmerald,
                    width: 1.2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Primary Action: Share to Community Feed
            ElevatedButton.icon(
              onPressed: _shareToCommunityFeed,
              icon: const Icon(Icons.repeat_rounded, size: 19),
              label: const Text(
                'Share to Community Feed',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gemEmerald,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Send to Chat (DM) Friend Picker Strip
            Row(
              children: [
                const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: AppColors.goldCoin,
                  size: 16,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Send to Chat (DM)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  'Tap friend to send',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            BlocBuilder<ChatBloc, ChatState>(
              builder: (context, chatState) {
                final friends = chatState.chats
                    .where((c) =>
                        c.type != ChatType.system &&
                        c.title != 'System Messages' &&
                        c.title != 'System Message')
                    .toList();

                if (friends.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Text(
                      'No DM friends loaded yet. Open Messages to start a chat!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 12,
                      ),
                    ),
                  );
                }

                return SizedBox(
                  height: 92,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: friends.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final friend = friends[index];
                      return GestureDetector(
                        onTap: () => _shareToFriendChat(friend),
                        child: SizedBox(
                          width: 68,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  CustomAvatar(
                                    imageUrl: friend.avatarUrl ?? '',
                                    fallbackName: friend.title,
                                    radius: 25,
                                  ),
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 12,
                                      height: 12,
                                      decoration: BoxDecoration(
                                        color: AppColors.gemEmerald,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.darkEmerald,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                friend.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            // Copy Link Action
            InkWell(
              onTap: _copyShareLink,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.goldCoin.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.link_rounded,
                        color: AppColors.goldCoin,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Copy Link',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            'Copy ${_isReel ? "reel" : "post"} link & caption to clipboard',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.58),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.copy_rounded,
                      color: Colors.white.withValues(alpha: 0.6),
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
