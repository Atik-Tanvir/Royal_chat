import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/r2_config.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/services/verification_gate.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/widgets/currency_badge.dart';
import '../../../../core/widgets/custom_avatar.dart';
import '../../../../core/widgets/gemgala_background.dart';
import '../../../../core/widgets/royal_brand_logo.dart';
import '../../../chat/domain/entities/chat_item.dart';
import '../../../chat/presentation/pages/conversation_page.dart';
import '../../../moments/presentation/bloc/moments_bloc.dart';
import '../../../moments/presentation/bloc/moments_event.dart';
import '../bloc/party_bloc.dart';
import '../bloc/party_event.dart';
import '../bloc/party_state.dart';
import '../widgets/party_category_bar.dart';
import '../widgets/party_room_card.dart';
import '../widgets/single_chat_card.dart';
import '../../domain/entities/party_room.dart';
import '../widgets/create_room_dialog.dart';
import 'live_audio_room_page.dart';
import 'party_category_rooms_page.dart';
import 'region_selector_page.dart';
import '../../../profile/presentation/widgets/signin_reward_dialog.dart';
import '../../../profile/presentation/pages/task_center_page.dart';
import '../../../profile/presentation/pages/backpack_store_page.dart';
import '../../../games/presentation/pages/bucket_prediction_game_page.dart';
import '../../../leaderboard/presentation/pages/leaderboard_page.dart';
import '../../../profile/presentation/pages/coins_wallet_page.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../../profile/presentation/bloc/profile_state.dart';

class PartyTabPage extends StatefulWidget {
  const PartyTabPage({super.key});

  @override
  State<PartyTabPage> createState() => _PartyTabPageState();
}

class _PartyGameMeta {
  final String key;
  final String emoji;
  final String stake;
  final String payout;
  final String mode;
  final Color color;
  final IconData icon;

  const _PartyGameMeta({
    required this.key,
    required this.emoji,
    required this.stake,
    required this.payout,
    required this.mode,
    required this.color,
    required this.icon,
  });
}

class _PartyTabPageState extends State<PartyTabPage> {
  static const List<String> _featuredGames = [
    'Ludo',
    'Lucky Race',
    'Bucket Spin',
    'Balloon Sky',
  ];

  static const Map<String, _PartyGameMeta> _gameMetadata = {
    'Ludo': _PartyGameMeta(
      key: 'Ludo',
      emoji: '🎲',
      stake: '100–5K',
      payout: '3.5x',
      mode: '4-House Dice',
      color: Color(0xFF8B5CF6),
      icon: Icons.casino_rounded,
    ),
    'Lucky Race': _PartyGameMeta(
      key: 'Lucky Race',
      emoji: '🏎️',
      stake: '100–10K',
      payout: '1.9x–9.9x',
      mode: 'Live Track',
      color: Color(0xFFFFB800),
      icon: Icons.sports_motorsports_rounded,
    ),
    'Bucket Spin': _PartyGameMeta(
      key: 'Bucket Spin',
      emoji: '🪣',
      stake: '100–10K',
      payout: '2x–8x',
      mode: '8-Item Spin',
      color: Color(0xFFFF6B6B),
      icon: Icons.donut_large_rounded,
    ),
    'Balloon Sky': _PartyGameMeta(
      key: 'Balloon Sky',
      emoji: '🎈',
      stake: '100–5K',
      payout: '1.5x–10x',
      mode: 'Sky Crash',
      color: Color(0xFFFF3366),
      icon: Icons.rocket_launch_rounded,
    ),
  };

  String _selectedLanguage = 'All';
  String _selectedRegion = 'All';
  String? _hoveredCategory;
  Map<String, dynamic>? _activeBanner;
  bool _isLocationGranted = false;
  bool _nearbyOnly = false;
  List<Map<String, String>> _nearbyFriends = [];

  @override
  void initState() {
    super.initState();
    _loadLiveBanner();
    _loadNearbyDiscovery();
  }

  Future<void> _loadNearbyDiscovery() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final granted = prefs.getBool('location_granted') ?? false;
      if (mounted) {
        setState(() {
          _isLocationGranted = granted;
          _nearbyOnly = granted;
        });
      }
      final myId = AuthSessionManager.currentUserId ?? '';
      final myCountry = (AuthSessionManager.currentUserCountry ?? '').toLowerCase();
      final rows = await SupabaseConfig.client
          .from('profiles')
          .select('id, nickname, avatar_url, country, country_flag, is_online')
          .limit(15);
      final list = (rows as List)
          .map((r) => Map<String, dynamic>.from(r))
          .where((r) => (r['id']?.toString() ?? '') != myId)
          .map((r) => {
                'id': r['id']?.toString() ?? '',
                'name': r['nickname']?.toString() ?? 'Player',
                'avatar': r['avatar_url']?.toString() ?? '',
                'country': r['country']?.toString() ?? 'Global',
                'flag': r['country_flag']?.toString() ?? '🌍',
                'isNearby': ((r['country']?.toString() ?? '').toLowerCase() == myCountry).toString(),
              })
          .toList();
      list.sort((a, b) => (b['isNearby'] == 'true' ? 1 : 0).compareTo(a['isNearby'] == 'true' ? 1 : 0));
      if (mounted) {
        setState(() => _nearbyFriends = list);
      }
    } catch (_) {}
  }

  void _promptEnableLiveLocation(BuildContext context) {
    showDialog(
      context: context,
      builder: (dlgContext) => Dialog(
        backgroundColor: const Color(0xFF09261E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.gemEmerald, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_on_rounded, color: AppColors.goldCoin, size: 44),
              const SizedBox(height: 14),
              const Text(
                'Share Your Live Location',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Share your live location to discover active nearby party voice rooms and get friend suggestions near you.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gemEmerald,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    Navigator.pop(dlgContext);
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('location_granted', true);
                    await AuthSessionManager.detectAndSaveDeviceRegion();
                    await _loadNearbyDiscovery();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('📍 Live location enabled — showing nearby party rooms & friends!'),
                        backgroundColor: AppColors.gemEmerald,
                      ),
                    );
                  },
                  child: const Text('Allow', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dlgContext),
                child: const Text('Not Now', style: TextStyle(color: Colors.white54)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadLiveBanner() async {
    try {
      final rows = await SupabaseConfig.client
          .from('banners')
          .select()
          .eq('is_active', true)
          .order('sort_order', ascending: true)
          .limit(3)
          .timeout(const Duration(seconds: 3));
      if (!mounted || (rows as List).isEmpty) return;
      final preferred = rows.cast<Map<String, dynamic>>().firstWhere(
            (b) => (b['target_tab']?.toString() ?? 'All') == 'Party' ||
                (b['target_tab']?.toString() ?? 'All') == 'All',
            orElse: () => Map<String, dynamic>.from(rows.first as Map),
          );
      setState(() => _activeBanner = preferred);
    } catch (_) {}
  }

  void _openLanguagePickerSheet(BuildContext context) {
    final languages = [
      {'name': 'All', 'label': 'All Languages', 'flag': '🌐'},
      {'name': 'English', 'label': 'English', 'flag': '🇺🇸'},
      {'name': 'Bangla', 'label': 'Bangla', 'flag': '🇧🇩'},
      {'name': 'Arabic', 'label': 'Arabic', 'flag': '🇸🇦'},
      {'name': 'Hindi', 'label': 'Hindi', 'flag': '🇮🇳'},
      {'name': 'Urdu', 'label': 'Urdu', 'flag': '🇵🇰'},
      {'name': 'Bahasa', 'label': 'Indonesian', 'flag': '🇮🇩'},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: const BoxDecoration(
            color: Color(0xFF13231B),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.translate, color: AppColors.gemCyan, size: 22),
                  const SizedBox(width: 10),
                  const Text(
                    'Select Room Language',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...languages.map((l) {
                final isSel = _selectedLanguage == l['name'];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Text(l['flag']!, style: const TextStyle(fontSize: 20)),
                  title: Text(
                    l['label']!,
                    style: TextStyle(
                      color: isSel ? AppColors.gemCyan : Colors.white,
                      fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                  trailing: isSel
                      ? const Icon(Icons.check_circle_rounded, color: AppColors.gemCyan)
                      : null,
                  onTap: () {
                    setState(() => _selectedLanguage = l['name']!);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openRegionPicker(BuildContext context) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => RegionSelectorPage(
          selectedRegion: _selectedRegion,
          onSelectRegion: (reg) {
            if (mounted) setState(() => _selectedRegion = reg);
          },
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() => _selectedRegion = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GemgalaBackground(
      child: Stack(
        children: [
          CustomScrollView(
            slivers: [
              // Top Bar with Royal Brand Logo & Currencies
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      // Royal Brand Logo & Title
                      const RoyalBrandLogo(size: 34, showText: true),
                      const Spacer(),
                      BlocBuilder<ProfileBloc, ProfileState>(
                        builder: (context, profileState) {
                          final coins = profileState.profile.coinBalance;
                          final amountStr = coins >= 1000
                              ? '${(coins / 1000).toStringAsFixed(2)}K'
                              : coins.toInt().toString();
                          return GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const CoinsWalletPage(),
                                ),
                              );
                            },
                            child: CurrencyBadge(amount: amountStr),
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      // Daily Sign-in Reward Calendar Icon (Next to award)
                      GestureDetector(
                        onTap: () {
                          SignInRewardDialog.show(context);
                        },
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: const Color(0xFFFFE082),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.calendar_month_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // 8-Item Bucket Game Quick Icon
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const BucketPredictionGamePage()),
                          );
                        },
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFF9100), Color(0xFFFF3D00)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: const Color(0xFFFFD180),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFF3D00).withValues(alpha: 0.35),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.stars_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Task Center Quick Icon
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const TaskCenterPage()),
                          );
                        },
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF00E676), Color(0xFF00B0FF)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: const Color(0xFFB9F6CA),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00E676).withValues(alpha: 0.35),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.assignment_turned_in_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Mall & Backpack Quick Icon
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const BackpackStorePage()),
                          );
                        },
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF8E24AA), Color(0xFFE91E63)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: const Color(0xFFF48FB1),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFE91E63).withValues(alpha: 0.35),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.storefront_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Award / Leaderboard Trophy Icon
                      IconButton(
                        icon: const Icon(Icons.emoji_events_rounded, color: AppColors.goldCoin, size: 26),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LeaderboardPage(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // Royal Hero Promotional Banner ("Royal Championship VIP")
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LeaderboardPage(initialTabIndex: 1),
                        ),
                      );
                    },
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF0C4638),
                            Color(0xFF136852),
                            Color(0xFF2A5240),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.borderGold.withValues(alpha: 0.6),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                          BoxShadow(
                            color: AppColors.goldCoin.withValues(alpha: 0.15),
                            blurRadius: 16,
                            spreadRadius: -2,
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          if (_activeBanner?['image_url'] != null &&
                              _activeBanner!['image_url'].toString().isNotEmpty)
                            Positioned.fill(
                              child: Opacity(
                                opacity: 0.28,
                                child: Image.network(
                                  R2Config.getWebSafeUrl(
                                    _activeBanner!['image_url'].toString(),
                                  ),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.goldCoin,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'SEASON 1',
                                              style: TextStyle(
                                                color: Colors.black,
                                                fontSize: 9,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _activeBanner?['title']?.toString().isNotEmpty == true
                                                  ? _activeBanner!['title'].toString()
                                                  : 'Royal Voice Arena',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.headerMedium.copyWith(
                                                color: const Color(0xFFFFF8DC),
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          const Icon(Icons.emoji_events, color: AppColors.goldCoin, size: 18),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              _activeBanner?['subtitle']?.toString().isNotEmpty == true
                                                  ? _activeBanner!['subtitle'].toString()
                                                  : 'Grand Pool \$10,000',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.titleBold.copyWith(
                                                color: AppColors.goldCoin,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          const Icon(Icons.diamond, color: AppColors.gemCyan, size: 14),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const RadialGradient(
                                      colors: [Color(0xFF1E3A2F), Color(0xFF0B2920)],
                                    ),
                                    border: Border.all(color: AppColors.borderGold, width: 1.5),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.goldCoin.withValues(alpha: 0.3),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: const Center(
                                    child: RoyalBrandLogo(size: 34),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Sub-tabs: Follow, Party, Chat, Top
              SliverToBoxAdapter(
                child: BlocBuilder<PartyBloc, PartyState>(
                  builder: (context, state) {
                    final tabs = ['Follow', 'Party', 'Chat', 'Top'];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: tabs.map((tab) {
                          final isSelected = state.selectedSubTab == tab;
                          return GestureDetector(
                            onTap: () => context.read<PartyBloc>().add(SelectSubTabEvent(tab)),
                            child: Column(
                              children: [
                                Text(
                                  tab,
                                  style: AppTextStyles.titleMedium.copyWith(
                                    color: isSelected ? Colors.white : Colors.white60,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                if (isSelected)
                                  Container(
                                    width: 20,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: AppColors.gemEmerald,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),
              ),

              // Filter Dropdown Chips (Language / Country)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => _openLanguagePickerSheet(context),
                        child: _buildFilterChip(
                          _selectedLanguage,
                          icon: Icons.translate,
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => _openRegionPicker(context),
                        child: _buildFilterChip(
                          _selectedRegion,
                          icon: Icons.language,
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () {
                          if (!_isLocationGranted) {
                            _promptEnableLiveLocation(context);
                          } else {
                            setState(() => _nearbyOnly = !_nearbyOnly);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: _nearbyOnly && _isLocationGranted
                                ? AppColors.gemEmerald.withValues(alpha: 0.25)
                                : AppColors.primaryGreen.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _nearbyOnly && _isLocationGranted
                                  ? AppColors.gemEmerald
                                  : Colors.white.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.my_location_rounded,
                                size: 14,
                                color: _isLocationGranted ? AppColors.gemEmerald : AppColors.goldCoin,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _isLocationGranted ? 'Nearby' : 'Enable Nearby',
                                style: AppTextStyles.caption.copyWith(
                                  color: Colors.white,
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
              ),

              // Nearby Suggested Friends Strip (visible when Live Location is Allowed)
              if (_isLocationGranted && _nearbyFriends.isNotEmpty)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryGreen.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.gemEmerald.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.near_me_rounded, color: AppColors.gemEmerald, size: 15),
                                SizedBox(width: 6),
                                Text(
                                  'Nearby Suggested Friends',
                                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            Text(
                              '${_nearbyFriends.length} active',
                              style: const TextStyle(color: AppColors.gemEmerald, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 68,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _nearbyFriends.length.clamp(0, 10),
                            separatorBuilder: (_, __) => const SizedBox(width: 12),
                            itemBuilder: (context, idx) {
                              final f = _nearbyFriends[idx];
                              return GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ConversationPage(
                                        chat: ChatItem(
                                          id: 'dm_${f['id']}',
                                          title: f['name'] ?? 'Friend',
                                          subtitle: 'Nearby friend suggestion',
                                          timestamp: 'Now',
                                          unreadCount: 0,
                                          type: ChatType.direct,
                                          avatarUrl: f['avatar'],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                                child: SizedBox(
                                  width: 56,
                                  child: Column(
                                    children: [
                                      CustomAvatar(
                                        imageUrl: f['avatar'] ?? '',
                                        fallbackName: f['name'] ?? 'U',
                                        radius: 20,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        f['name'] ?? 'User',
                                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Category Horizontal Icon Row + Live Hover Pill (Only shown when Party sub-tab is active)
              SliverToBoxAdapter(
                child: BlocBuilder<PartyBloc, PartyState>(
                  builder: (context, state) {
                    if (state.selectedSubTab != 'Party') {
                      return const SizedBox.shrink();
                    }
                    final baseRooms = _filterBaseRooms(state.allRooms, state.selectedSubTab);
                    final counts = _computeCategoryCounts(baseRooms);
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 4),
                          child: PartyCategoryBar(
                            selectedCategory: state.selectedCategory,
                            playerCounts: counts.playerCounts,
                            roomCounts: counts.roomCounts,
                            onHoverCategory: (cat) {
                              if (_hoveredCategory != cat) {
                                setState(() => _hoveredCategory = cat);
                              }
                            },
                            onSelectCategory: (cat) {
                              context.read<PartyBloc>().add(SelectCategoryFilterEvent(cat));
                            },
                          ),
                        ),
                        if (_hoveredCategory != null)
                          _buildHoverCategoryStrip(
                            context,
                            _hoveredCategory!,
                            counts.playerCounts,
                            counts.roomCounts,
                          ),
                      ],
                    );
                  },
                ),
              ),

              // Categorized Room Cards
              BlocBuilder<PartyBloc, PartyState>(
                builder: (context, state) {
                  if (state.isLoading) {
                    return const SliverFillRemaining(
                      child: Center(
                        child: CircularProgressIndicator(color: AppColors.gemEmerald),
                      ),
                    );
                  }

                  // Single Host 2-column view when "Chat" tab is selected (Matches Gamegala Single Host layout)
                  if (state.selectedSubTab == 'Chat') {
                    return _buildSingleChatGrid(context);
                  }

                  final baseRooms = _filterBaseRooms(state.allRooms, state.selectedSubTab);

                  // If a specific category filter is picked, show Game Details Card + flat 3-col grid
                  if (state.selectedCategory != 'All') {
                    final displayRooms = baseRooms
                        .where((r) => _matchesGameCategory(r.category, state.selectedCategory))
                        .toList();

                    if (displayRooms.isEmpty) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _getCategoryIcon(state.selectedCategory),
                                  size: 60,
                                  color: Colors.white24,
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'No live rooms in ${state.selectedCategory}',
                                  style: AppTextStyles.titleMedium.copyWith(color: Colors.white70),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Explore all categories or change region filter',
                                  style: AppTextStyles.caption.copyWith(color: Colors.white38),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 18),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.gemEmerald,
                                    foregroundColor: Colors.black,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  ),
                                  onPressed: () {
                                    context.read<PartyBloc>().add(const SelectCategoryFilterEvent('All'));
                                  },
                                  child: const Text('Show All Rooms'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    return SliverList(
                      delegate: SliverChildListDelegate([
                        _buildSelectedGameDetailsCard(
                          context,
                          state.selectedCategory,
                          displayRooms,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                          child: GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: displayRooms.length,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 0.72,
                            ),
                            itemBuilder: (context, index) {
                              final room = displayRooms[index];
                              return PartyRoomCard(
                                room: room,
                                onTap: () => _openRoomWithGame(
                                  context,
                                  room,
                                  state.selectedCategory,
                                ),
                              );
                            },
                          ),
                        ),
                      ]),
                    );
                  }

                  // 'All' view: All Games overview cards + grouped sections
                  final ludoRooms = baseRooms.where((r) => _matchesGameCategory(r.category, 'Ludo')).toList();
                  final luckyRaceRooms = baseRooms.where((r) => _matchesGameCategory(r.category, 'Lucky Race')).toList();
                  final bucketSpinRooms = baseRooms.where((r) => _matchesGameCategory(r.category, 'Bucket Spin')).toList();
                  final balloonSkyRooms = baseRooms.where((r) => _matchesGameCategory(r.category, 'Balloon Sky')).toList();
                  final chatRooms = baseRooms.where((r) => r.category == 'Chatroom').toList();
                  final pkRooms = baseRooms.where((r) => r.category == 'PK').toList();

                  return SliverList(
                    delegate: SliverChildListDelegate([
                      _buildAllGamesOverview(context, baseRooms),
                      _buildRoomSection(
                        context,
                        'Ludo',
                        ludoRooms,
                        Icons.casino_rounded,
                        const Color(0xFF8B5CF6),
                        gameKey: 'Ludo',
                      ),
                      _buildRoomSection(
                        context,
                        'Lucky Race',
                        luckyRaceRooms,
                        Icons.sports_motorsports_rounded,
                        const Color(0xFFFFB800),
                        gameKey: 'Lucky Race',
                      ),
                      _buildRoomSection(
                        context,
                        'Bucket Spin',
                        bucketSpinRooms,
                        Icons.donut_large_rounded,
                        const Color(0xFFFF6B6B),
                        gameKey: 'Bucket Spin',
                      ),
                      _buildRoomSection(
                        context,
                        'Balloon Sky',
                        balloonSkyRooms,
                        Icons.rocket_launch_rounded,
                        const Color(0xFFFF3366),
                        gameKey: 'Balloon Sky',
                      ),
                      _buildRoomSection(context, 'Chatroom', chatRooms, Icons.forum_rounded, const Color(0xFFFF6B6B)),
                      _buildRoomSection(context, 'PK', pkRooms, Icons.offline_bolt_rounded, const Color(0xFFFF3366)),
                      const SizedBox(height: 90), // Space for floating Create Room button
                    ]),
                  );
                },
              ),
            ],
          ),

          // Floating "🎮 Create a Room" Button matching Screenshot 4
          Positioned(
            left: 0,
            right: 0,
            bottom: 16,
            child: Center(
              child: GestureDetector(
                onTap: () => _openCreateRoomModal(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 13),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF00E676), Color(0xFF00B0FF)],
                    ),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.8), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.goldCoin.withValues(alpha: 0.4),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sports_esports_rounded, color: Colors.black87, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        'Create a Room',
                        style: AppTextStyles.titleBold.copyWith(
                          color: Colors.black,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, {required IconData icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryGreen.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.gemCyan),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(color: Colors.white),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_drop_down, size: 16, color: Colors.white70),
        ],
      ),
    );
  }

  bool _matchesGameCategory(String roomCategory, String targetCategory) {
    if (targetCategory == 'All') return true;
    final normalizedRoom = roomCategory.trim().toLowerCase();
    final normalizedTarget = targetCategory.trim().toLowerCase();
    if (normalizedTarget == 'ludo') {
      return normalizedRoom == 'ludo' || normalizedRoom == 'lucky number';
    }
    return normalizedRoom == normalizedTarget;
  }

  List<PartyRoom> _filterBaseRooms(List<PartyRoom> rooms, String selectedSubTab) {
    var filtered = _selectedRegion == 'All'
        ? List<PartyRoom>.from(rooms)
        : rooms.where((r) {
            return r.countryFlag.contains(_selectedRegion) ||
                r.title.toLowerCase().contains(_selectedRegion.toLowerCase());
          }).toList();
    if (_selectedLanguage != 'All') {
      final lang = _selectedLanguage.toLowerCase();
      final byLang = filtered.where((r) =>
          r.title.toLowerCase().contains(lang) ||
          (lang == 'bangla' && r.countryFlag == '🇧🇩') ||
          (lang == 'hindi' && r.countryFlag == '🇮🇳') ||
          (lang == 'urdu' && r.countryFlag == '🇵🇰')).toList();
      if (byLang.isNotEmpty) filtered = byLang;
    }
    if (selectedSubTab == 'Top') {
      filtered.sort((a, b) => b.onlineCount.compareTo(a.onlineCount));
    } else if (_nearbyOnly && _isLocationGranted) {
      final myFlag = AuthSessionManager.currentUserCountryFlag ?? '';
      if (myFlag.isNotEmpty) {
        filtered.sort((a, b) =>
            (b.countryFlag == myFlag ? 1 : 0).compareTo(a.countryFlag == myFlag ? 1 : 0));
      }
    }
    return filtered;
  }

  ({Map<String, int> playerCounts, Map<String, int> roomCounts}) _computeCategoryCounts(
    List<PartyRoom> rooms,
  ) {
    final playerCounts = <String, int>{};
    final roomCounts = <String, int>{};
    int totalGamePlayers = 0;
    int totalGameRooms = 0;

    for (final gameKey in _featuredGames) {
      final matching = rooms.where((r) => _matchesGameCategory(r.category, gameKey));
      final rCount = matching.length;
      final pCount = matching.fold<int>(0, (sum, r) => sum + r.onlineCount);
      roomCounts[gameKey] = rCount;
      playerCounts[gameKey] = pCount;
      totalGameRooms += rCount;
      totalGamePlayers += pCount;
    }

    roomCounts['All'] = totalGameRooms;
    playerCounts['All'] = totalGamePlayers;

    return (playerCounts: playerCounts, roomCounts: roomCounts);
  }

  Future<void> _openRoomWithGame(
    BuildContext context,
    PartyRoom room,
    String? gameKey,
  ) async {
    final ok = await VerificationGate.ensureVerified(
      context,
      reason:
          'Verify your Google, Email, or Phone account before joining or creating a live party room.',
    );
    if (!ok || !context.mounted) return;
    final String? validGameKey =
        (gameKey != null && _gameMetadata.containsKey(gameKey)) ? gameKey : null;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LiveAudioRoomPage(
          room: room,
          initialGameKey: validGameKey,
        ),
      ),
    );
  }

  Widget _buildHoverCategoryStrip(
    BuildContext context,
    String hoveredCategory,
    Map<String, int> playerCounts,
    Map<String, int> roomCounts,
  ) {
    final int players = playerCounts[hoveredCategory] ?? 0;
    final int rooms = roomCounts[hoveredCategory] ?? 0;
    final meta = _gameMetadata[hoveredCategory];
    final Color accentColor = meta?.color ?? const Color(0xFF00E5A3);
    final String emoji = meta?.emoji ?? '🎮';
    final String text = hoveredCategory == 'All'
        ? '$emoji All Games • $players playing in $rooms rooms — Tap to view all'
        : '$emoji $hoveredCategory • $players playing in $rooms rooms — Tap to see rooms';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: GestureDetector(
        onTap: () => context.read<PartyBloc>().add(SelectCategoryFilterEvent(hoveredCategory)),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accentColor.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.arrow_forward_ios_rounded, size: 12, color: accentColor),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAllGamesOverview(BuildContext context, List<PartyRoom> baseRooms) {
    final counts = _computeCategoryCounts(baseRooms);
    final totalPlayers = counts.playerCounts['All'] ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sports_esports_rounded, color: AppColors.gemEmerald, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'All Games • Live Rooms',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleBold.copyWith(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.gemEmerald.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gemEmerald.withValues(alpha: 0.4)),
                ),
                child: Text(
                  '👥 $totalPlayers live',
                  style: const TextStyle(
                    color: AppColors.gemEmerald,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._featuredGames.map((gameKey) {
            final meta = _gameMetadata[gameKey]!;
            final gameRooms = baseRooms
                .where((r) => _matchesGameCategory(r.category, gameKey))
                .toList();
            final int players = counts.playerCounts[gameKey] ?? 0;
            final int roomCount = gameRooms.length;
            final String roomTitles = gameRooms.isEmpty
                ? 'No active rooms'
                : gameRooms.take(2).map((r) => r.title).join(', ') +
                    (gameRooms.length > 2 ? '...' : '');
            final String summary =
                '$roomCount ${roomCount == 1 ? 'room' : 'rooms'} · $roomTitles';

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () {
                  context.read<PartyBloc>().add(SelectCategoryFilterEvent(gameKey));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E2920).withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: meta.color.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: meta.color.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: meta.color.withValues(alpha: 0.45)),
                        ),
                        child: Center(
                          child: Icon(meta.icon, color: meta.color, size: 20),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '${meta.emoji} ${meta.key}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.titleMedium.copyWith(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: meta.color.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    meta.payout,
                                    style: TextStyle(
                                      color: meta.color,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption.copyWith(
                                color: Colors.white60,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.gemEmerald.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.gemEmerald.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          '👥 $players playing',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, size: 16, color: Colors.white54),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSelectedGameDetailsCard(
    BuildContext context,
    String gameKey,
    List<PartyRoom> displayRooms,
  ) {
    final meta = _gameMetadata[gameKey];
    final Color accentColor = meta?.color ?? AppColors.gemEmerald;
    final String emoji = meta?.emoji ?? '🎮';
    final int totalPlayers = displayRooms.fold<int>(0, (sum, r) => sum + r.onlineCount);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF0E2B22),
            accentColor.withValues(alpha: 0.14),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentColor.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentColor.withValues(alpha: 0.5)),
                ),
                child: Center(
                  child: Icon(
                    meta?.icon ?? Icons.sports_esports_rounded,
                    color: accentColor,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$emoji $gameKey',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleBold.copyWith(
                        color: Colors.white,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$totalPlayers playing · ${displayRooms.length} active ${displayRooms.length == 1 ? 'room' : 'rooms'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (displayRooms.isNotEmpty) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _openRoomWithGame(context, displayRooms.first, gameKey),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00E5A3), Color(0xFF00B884)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00E5A3).withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow_rounded, color: Colors.black, size: 16),
                        SizedBox(width: 4),
                        Text(
                          'Play Now',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (meta != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildGameSpecChip('Stake', meta.stake, accentColor),
                _buildGameSpecChip('Payout', meta.payout, AppColors.goldCoin),
                _buildGameSpecChip('Mode', meta.mode, AppColors.gemCyan),
              ],
            ),
          ],
          if (displayRooms.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 30,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: displayRooms.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, idx) {
                  final room = displayRooms[idx];
                  return GestureDetector(
                    onTap: () => _openRoomWithGame(context, room, gameKey),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 185),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.podcasts_rounded, size: 12, color: AppColors.gemEmerald),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              room.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '(${room.onlineCount})',
                            style: const TextStyle(
                              color: AppColors.gemEmerald,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGameSpecChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.92),
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Ludo':
      case 'Lucky Number':
        return Icons.casino_rounded;
      case 'Lucky Race':
        return Icons.sports_motorsports_rounded;
      case 'Bucket Spin':
        return Icons.donut_large_rounded;
      case 'Balloon Sky':
        return Icons.rocket_launch_rounded;
      case 'Chatroom':
        return Icons.forum_rounded;
      case 'PK':
        return Icons.offline_bolt_rounded;
      default:
        return Icons.grid_view_rounded;
    }
  }

  Widget _buildRoomSection(
    BuildContext context,
    String title,
    List<PartyRoom> rooms,
    IconData icon,
    Color? iconColor, {
    String? gameKey,
  }) {
    if (rooms.isEmpty) return const SizedBox.shrink();

    final accentColor = iconColor ?? AppColors.goldCoin;

    void openMorePage() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PartyCategoryRoomsPage(
            categoryName: title,
            categoryIcon: icon,
            categoryColor: accentColor,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header with title and "More >"
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: openMorePage,
                child: Row(
                  children: [
                    Icon(icon, color: accentColor, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      title,
                      style: AppTextStyles.titleBold.copyWith(
                        color: Colors.white,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: openMorePage,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Row(
                    children: [
                      Text(
                        'More',
                        style: AppTextStyles.caption.copyWith(color: Colors.white60),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.chevron_right, size: 16, color: Colors.white60),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // 3-Column Grid for rooms in this section (shows up to 6 rooms)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: rooms.length > 6 ? 6 : rooms.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.72,
            ),
            itemBuilder: (context, index) {
              final room = rooms[index];
              return PartyRoomCard(
                room: room,
                onTap: () => _openRoomWithGame(context, room, gameKey),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSingleChatGrid(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.88,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final host = dummySingleChatHosts[index % dummySingleChatHosts.length];
            return SingleChatCard(
              host: host,
              onTap: () => _openHostSession(context, host),
              onCallTap: () => _openHostSession(context, host),
            );
          },
          childCount: dummySingleChatHosts.length,
        ),
      ),
    );
  }

  Future<void> _openHostSession(BuildContext context, SingleChatHost host) async {
    final ok = await VerificationGate.ensureVerified(
      context,
      reason:
          'Verify your Google, Email, or Phone account before joining or creating a live party room.',
    );
    if (!ok || !context.mounted) return;
    final hostRoom = PartyRoom(
      id: host.id,
      title: '${host.name}\'s Live Chat',
      hostName: host.name,
      hostAvatar: host.avatarUrl,
      countryFlag: host.countryFlag,
      onlineCount: 1,
      category: 'Chatroom',
      seatedAvatars: [host.avatarUrl],
      isLive: host.isOnline,
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LiveAudioRoomPage(room: hostRoom),
      ),
    );
  }

  Future<void> _openCreateRoomModal(BuildContext context) async {
    final ok = await VerificationGate.ensureVerified(
      context,
      reason:
          'Verify your Google, Email, or Phone account before joining or creating a live party room.',
    );
    if (!ok || !context.mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => CreateRoomDialog(
        onCreate: (title, category, startWithVideo) {
          final profile = context.read<ProfileBloc>().state.profile;
          final myName = profile.nickname.isNotEmpty ? profile.nickname : 'Host';
          final myAvatar = profile.avatarUrl.isNotEmpty
              ? profile.avatarUrl
              : R2Config.getPublicUrl('avatars/host_tania_royal.jpg');
          final myFlag = profile.countryFlag.isNotEmpty ? profile.countryFlag : '🇧🇩';
          final roomId = 'room_${DateTime.now().millisecondsSinceEpoch}';

          final newRoom = PartyRoom(
            id: roomId,
            title: title.trim().isNotEmpty ? title.trim() : '$myName\'s Party Arena',
            hostName: myName,
            hostAvatar: myAvatar,
            countryFlag: myFlag,
            onlineCount: 1,
            category: category,
            seatedAvatars: [myAvatar],
            isLive: true,
          );

          context.read<PartyBloc>().add(
                CreateNewRoomEvent(
                  title: newRoom.title,
                  category: newRoom.category,
                  roomId: roomId,
                ),
              );

          // Automatically promote new Live Room into 24h Stories so followers can join with 1 tap
          context.read<MomentsBloc>().add(
                CreateStoryEvent(
                  caption: '🔴 LIVE now in "${newRoom.title}" — tap to join stage!',
                  bgGradientIndex: 1,
                  roomId: roomId,
                  roomTitle: newRoom.title,
                  roomCategory: newRoom.category,
                  roomOnlineCount: 1,
                ),
              );

          // Direct Navigation into the created room!
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => LiveAudioRoomPage(
                room: newRoom,
                initialVideoMode: startWithVideo,
              ),
            ),
          );
        },
      ),
    );
  }
}
