import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/custom_avatar.dart';
import '../../../../core/widgets/gemgala_background.dart';
import '../../../../core/widgets/royal_brand_logo.dart';
import '../../domain/entities/chat_item.dart';
import '../bloc/chat_bloc.dart';
import '../bloc/chat_state.dart';
import 'conversation_page.dart';
import 'system_messages_page.dart';

class MessagesTabPage extends StatefulWidget {
  const MessagesTabPage({super.key});

  @override
  State<MessagesTabPage> createState() => _MessagesTabPageState();
}

class _MessagesTabPageState extends State<MessagesTabPage> {
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddFriendSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddFriendOrStartChatSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GemgalaBackground(
      child: Column(
        children: [
          // Sleek dark-emerald header with Search and Add Friend actions
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: AppColors.darkEmerald.withValues(alpha: 0.72),
              border: Border(
                bottom: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: _isSearching
                ? Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white, size: 22),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setState(() {
                            _isSearching = false;
                            _searchQuery = '';
                            _searchController.clear();
                          });
                        },
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: AppColors.gemEmerald.withValues(alpha: 0.55),
                            ),
                          ),
                          child: TextField(
                            controller: _searchController,
                            autofocus: true,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 14),
                            onChanged: (val) {
                              setState(() => _searchQuery = val.trim());
                            },
                            decoration: InputDecoration(
                              hintText: 'Search chats or friends...',
                              hintStyle: const TextStyle(
                                color: Colors.white54,
                                fontSize: 13.5,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: AppColors.navItemActive,
                                size: 19,
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 24,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 11),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _searchQuery = '';
                                          _searchController.clear();
                                        });
                                      },
                                      child: const Icon(Icons.clear_rounded,
                                          color: Colors.white70, size: 18),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _headerActionButton(
                        icon: Icons.person_add_alt_1_rounded,
                        color: AppColors.goldCoin,
                        tooltip: 'Add Friend',
                        onTap: () => _openAddFriendSheet(context),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      const RoyalBrandLogo(size: 28),
                      const SizedBox(width: 10),
                      Text(
                        'Messages',
                        style: AppTextStyles.headerLarge.copyWith(
                          fontSize: 21,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const Spacer(),
                      _headerActionButton(
                        icon: Icons.person_add_alt_1_rounded,
                        color: AppColors.goldCoin,
                        tooltip: 'Add Friend',
                        onTap: () => _openAddFriendSheet(context),
                      ),
                      const SizedBox(width: 10),
                      _headerActionButton(
                        icon: Icons.search_rounded,
                        color: AppColors.navItemActive,
                        tooltip: 'Search Messages',
                        onTap: () {
                          setState(() => _isSearching = true);
                        },
                      ),
                    ],
                  ),
          ),

          // Chat items list with Search Filtering
          Expanded(
            child: BlocBuilder<ChatBloc, ChatState>(
              builder: (context, state) {
                final filteredChats = _searchQuery.isEmpty
                    ? state.chats
                    : state.chats.where((chat) {
                        final titleMatch = chat.title
                            .toLowerCase()
                            .contains(_searchQuery.toLowerCase());
                        final subMatch = chat.subtitle
                            .toLowerCase()
                            .contains(_searchQuery.toLowerCase());
                        return titleMatch || subMatch;
                      }).toList();

                if (filteredChats.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.06),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.1),
                              ),
                            ),
                            child: Icon(
                              _isSearching
                                  ? Icons.search_off_rounded
                                  : Icons.chat_bubble_outline_rounded,
                              color: Colors.white54,
                              size: 42,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _isSearching
                                ? 'No chats found matching "$_searchQuery"'
                                : 'No conversations yet',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 14),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => _openAddFriendSheet(context),
                            icon: const Icon(Icons.person_add_rounded,
                                size: 18, color: Colors.black87),
                            label: const Text(
                              'Search Community Friends',
                              style: TextStyle(
                                  color: Colors.black87,
                                  fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.goldCoin,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
                  itemCount: filteredChats.length,
                  itemBuilder: (context, index) {
                    final chat = filteredChats[index];
                    return _buildChatListItem(context, chat);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerActionButton({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.08),
              border: Border.all(
                color: color.withValues(alpha: 0.28),
              ),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
        ),
      ),
    );
  }

  Widget _buildChatListItem(BuildContext context, ChatItem chat) {
    final isSystem =
        chat.title == 'System Messages' || chat.title == 'System Message';
    final hasUnread = chat.unreadCount > 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: hasUnread
            ? AppColors.bgMidGreen.withValues(alpha: 0.68)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasUnread
              ? AppColors.gemEmerald.withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: 0.09),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            if (isSystem) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const SystemMessagesPage(),
                ),
              );
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ConversationPage(chat: chat),
                ),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _buildLeadingAvatar(chat),
                    if (chat.type == ChatType.direct)
                      Positioned(
                        right: -1,
                        bottom: -1,
                        child: Container(
                          width: 13,
                          height: 13,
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
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    chat.title,
                                    style: AppTextStyles.titleMedium.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isSystem) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.gemEmerald
                                          .withValues(alpha: 0.22),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Official',
                                      style: TextStyle(
                                        color: AppColors.navItemActive,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            chat.timestamp,
                            style: AppTextStyles.caption.copyWith(
                              color: hasUnread
                                  ? AppColors.navItemActive
                                  : Colors.white54,
                              fontWeight:
                                  hasUnread ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              chat.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: hasUnread
                                    ? Colors.white.withValues(alpha: 0.92)
                                    : Colors.white60,
                                fontSize: 13,
                                fontWeight: hasUnread
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (hasUnread) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 20,
                                minHeight: 20,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.badgePink,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Text(
                                  '${chat.unreadCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeadingAvatar(ChatItem chat) {
    if (chat.type == ChatType.system) {
      return Container(
        width: 50,
        height: 50,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFC7F9E2),
        ),
        child: const Center(
          child: Icon(
            Icons.notifications_active_rounded,
            color: Color(0xFF0F9D58),
            size: 26,
          ),
        ),
      );
    } else if (chat.type == ChatType.strangers) {
      return Container(
        width: 50,
        height: 50,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFC7F9E2),
        ),
        child: Center(
          child: Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.goldCoin,
            ),
            child: Center(
              child: Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF0F9D58),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return CustomAvatar(
      imageUrl: chat.avatarUrl ?? '',
      fallbackName: chat.title,
      radius: 25,
    );
  }
}

/// Bottom Sheet for Searching Friends, finding User IDs, and starting new conversations
class _AddFriendOrStartChatSheet extends StatefulWidget {
  const _AddFriendOrStartChatSheet();

  @override
  State<_AddFriendOrStartChatSheet> createState() =>
      _AddFriendOrStartChatSheetState();
}

class _AddFriendOrStartChatSheetState
    extends State<_AddFriendOrStartChatSheet> {
  final TextEditingController _queryController = TextEditingController();
  String _filter = '';
  List<Map<String, String>> _liveUsers = [];

  // Recommended / Active starter users fallback if offline
  final List<Map<String, String>> _starterUsers = [
    {
      'id': 'user_yanboyy',
      'name': 'yanboyy',
      'handle': '@yanboyy_ctg',
      'avatar': 'royal_avatar://YB:E65100',
      'flag': '🇧🇩',
      'status': 'Lucky Wheel Player',
    },
    {
      'id': 'user_sadia',
      'name': 'SadiaQueen',
      'handle': '@sadia_queen',
      'avatar': 'royal_avatar://SQ:8E24AA',
      'flag': '🇧🇩',
      'status': 'Voice Room Host',
    },
    {
      'id': 'user_arafat',
      'name': 'Arafat_BD',
      'handle': '@arafat_dhaka',
      'avatar': 'royal_avatar://AB:00897B',
      'flag': '🇧🇩',
      'status': '7 Up 7 Down Master',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadLiveProfiles();
  }

  Future<void> _loadLiveProfiles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final locationGranted = prefs.getBool('location_granted') ?? false;
      final myCountry = (AuthSessionManager.currentUserCountry ?? '').toLowerCase();
      final rows = await SupabaseConfig.client
          .from('profiles')
          .select('id, nickname, username_handle, avatar_url, country, country_flag, bio')
          .limit(20);
      final myId = AuthSessionManager.currentUserId ?? '';
      final list = (rows as List)
          .map((r) => Map<String, dynamic>.from(r))
          .where((r) => (r['id']?.toString() ?? '') != myId)
          .map((r) {
            final isNearby = locationGranted &&
                myCountry.isNotEmpty &&
                (r['country']?.toString().toLowerCase() ?? '') == myCountry;
            return {
              'id': r['id']?.toString() ?? '',
              'name': r['nickname']?.toString() ?? 'Player',
              'handle': r['username_handle']?.toString() ?? '@royal_user',
              'avatar': r['avatar_url']?.toString() ?? 'royal_avatar://RC:1F7A52',
              'flag': r['country_flag']?.toString() ?? '🌍',
              'status': isNearby
                  ? '📍 Nearby Active Friend'
                  : ((r['bio']?.toString().isNotEmpty ?? false)
                      ? r['bio'].toString()
                      : 'Active in Royal Chat Live'),
              'isNearby': isNearby.toString(),
            };
          })
          .toList();
      if (locationGranted) {
        list.sort((a, b) => (b['isNearby'] == 'true' ? 1 : 0).compareTo(a['isNearby'] == 'true' ? 1 : 0));
      }
      if (mounted && list.isNotEmpty) {
        setState(() => _liveUsers = list);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _startChatWithUser(Map<String, String> user) {
    final rawId = user['id']!;
    final chat = ChatItem(
      id: rawId.startsWith('dm_') ? rawId : 'dm_$rawId',
      title: user['name']!,
      subtitle: 'Say hi to ${user['name']} 👋',
      timestamp: 'Now',
      unreadCount: 0,
      type: ChatType.direct,
      avatarUrl: user['avatar'],
    );

    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ConversationPage(chat: chat),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myId = AuthSessionManager.currentUserId ?? 'user_shihab_102';
    final sourceUsers = _liveUsers.isNotEmpty ? _liveUsers : _starterUsers;

    final filtered = _filter.isEmpty
        ? sourceUsers
        : sourceUsers.where((u) {
            final q = _filter.toLowerCase();
            return u['name']!.toLowerCase().contains(q) ||
                u['handle']!.toLowerCase().contains(q) ||
                u['id']!.toLowerCase().contains(q);
          }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: const BoxDecoration(
        color: Color(0xFF13231B),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.goldCoin.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_add_alt_1_rounded,
                  color: AppColors.goldCoin,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Start Chat / Add Friend',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Find users by ID, Name, or Handle',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white70),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // User's own ID Card with Copy button
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                const Icon(Icons.badge_rounded,
                    color: AppColors.goldCoin, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your User ID (Share to receive chats)',
                        style: TextStyle(color: Colors.white60, fontSize: 11),
                      ),
                      Text(
                        myId,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: myId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('✨ User ID copied to clipboard!'),
                        duration: Duration(seconds: 2),
                        backgroundColor: AppColors.gemEmerald,
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.goldCoin.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: AppColors.goldCoin.withOpacity(0.5)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.copy_rounded,
                            size: 14, color: AppColors.goldCoin),
                        SizedBox(width: 4),
                        Text(
                          'Copy',
                          style: TextStyle(
                            color: AppColors.goldCoin,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Search Field
          TextField(
            controller: _queryController,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            onChanged: (val) {
              setState(() => _filter = val.trim());
            },
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white.withOpacity(0.08),
              hintText: 'Search User ID or Name...',
              hintStyle: const TextStyle(color: Colors.white38),
              prefixIcon:
                  const Icon(Icons.search_rounded, color: AppColors.goldCoin),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),

          // List Header
          const Text(
            'Recommended & Active Community Members',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),

          // Users List
          Expanded(
            child: ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, __) =>
                  Divider(color: Colors.white.withOpacity(0.06), height: 1),
              itemBuilder: (context, idx) {
                final user = filtered[idx];
                return ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  leading: Stack(
                    children: [
                      CustomAvatar(
                        imageUrl: user['avatar']!,
                        fallbackName: user['name']!,
                        radius: 22,
                        countryFlag: user['flag'],
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.gemEmerald,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: const Color(0xFF13231B), width: 1.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                  title: Text(
                    user['name']!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    '${user['handle']} • ${user['status']}',
                    style:
                        const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: ElevatedButton.icon(
                    onPressed: () => _startChatWithUser(user),
                    icon: const Icon(Icons.chat_bubble_rounded,
                        size: 15, color: Colors.black87),
                    label: const Text(
                      'Chat',
                      style: TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.goldCoin,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
